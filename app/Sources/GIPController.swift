// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// Controller (Xbox) mode: the Proteus dongle set to Byowave's "Xbox" output shows up
// as USB 366C:0005, an Xbox One style controller that speaks GIP (the Gaming Input
// Protocol). macOS has no driver for it, so it sits there unconfigured. We drive it
// from user space with Apple's IOUSBHost framework: no driver, no entitlement, no
// permission prompt, and no setup in Byowave's configurator.
//
// What we send is only what an Xbox or Windows sends to any controller when it
// connects: power on, LED on, "authentication done", and acknowledgements when a
// packet asks for one. Never a Byowave configuration command, never the serial
// number request. Linux's xpad.c and SDL's SDL_hidapi_xboxone.c were the references
// for the protocol (both list the Proteus as an Xbox One controller); this code is
// our own.
//
// This file stands alone (Foundation, IOKit and IOUSBHost only), so it can be built
// into a test harness by itself. Engine.swift turns its state into pointer motion,
// scrolling and button presses.

import Foundation
import IOKit
import IOUSBHost
import os

let proteusGIPProduct = 0x0005             // the dongle in controller (Xbox) mode
private let gipVendor = 0x366C             // Byowave

/// A controller button, numbered for good: the number is the Trigger usage saved in
/// remaps (page 0xFF47), so never renumber these.
enum GIPButton: UInt32, CaseIterable {
    case a = 1, b, x, y, lb, rb, view, menu, guide, share, l3, r3
    case dpadUp, dpadDown, dpadLeft, dpadRight, lt, rt

    var name: String {
        switch self {
        case .a: "A"
        case .b: "B"
        case .x: "X"
        case .y: "Y"
        case .lb: "LB"
        case .rb: "RB"
        case .view: "View"
        case .menu: "Menu"
        case .guide: "Guide"
        case .share: "Share"
        case .l3: "L3 (left stick click)"
        case .r3: "R3 (right stick click)"
        case .dpadUp: "D-pad Up"
        case .dpadDown: "D-pad Down"
        case .dpadLeft: "D-pad Left"
        case .dpadRight: "D-pad Right"
        case .lt: "LT"
        case .rt: "RT"
        }
    }
    var mask: UInt32 { 1 << rawValue }
}

/// Everything the controller reports. Sticks are absolute: -32768...32767, up positive.
struct GIPState: Equatable {
    var buttons: UInt32 = 0
    var leftTrigger: UInt16 = 0, rightTrigger: UInt16 = 0   // 0...1023
    var leftX: Int16 = 0, leftY: Int16 = 0, rightX: Int16 = 0, rightY: Int16 = 0

    func pressed(_ b: GIPButton) -> Bool { buttons & b.mask != 0 }
    /// A stick pushed past ~10%: it keeps reporting while held, so silence means trouble.
    var sticksPushed: Bool {
        let far = { (v: Int16) in abs(Int(v)) > 3300 }
        return far(leftX) || far(leftY) || far(rightX) || far(rightY)
    }
    mutating func set(_ b: GIPButton, _ down: Bool) { if down { buttons |= b.mask } else { buttons &= ~b.mask } }
}

/// How one dongle is doing, for the windows (and the test harness).
struct GIPStatus: Equatable {
    var open = false                // configured, pipes open, init sent
    var error: String?              // why it couldn't be opened
    var linked: Bool?               // the dongle's status packet: a controller is connected to it
    var batteryType: Int?           // 0 none, 1 standard, 2 rechargeable
    var batteryLevel: Int?          // 0 low, 1 normal, 2 high, 3 full
    var firmware: String?           // from the announce packet
    var announces = 0
    var inputReports = 0
    var inputLength: Int?           // payload length of the 0x20 report
    var otherClients: Set<UInt8> = []   // GIP client ids other than 0 seen (a second controller?)
}

/// Finds every Proteus dongle in controller mode, as it's plugged in, and runs one
/// session for each. Use from the main thread; callbacks (log too) arrive on the main thread.
final class GIPController {
    /// New input from a dongle (by its registry entry id). Only sent when something changed.
    var onState: ((UInt64, GIPState) -> Void)?
    /// A dongle's status changed; nil when it was unplugged.
    var onStatus: ((UInt64, GIPStatus?) -> Void)?
    /// Diagnostics. Never given the controller's address or serial number.
    var log: ((String) -> Void)?

    private var port: IONotificationPortRef?
    private var iterators: [io_iterator_t] = []
    private var sessions: [UInt64: GIPSession] = [:]

    func start() {
        guard port == nil, let p = IONotificationPortCreate(kIOMainPortDefault) else { return }
        port = p
        IONotificationPortSetDispatchQueue(p, .main)
        let me = Unmanaged.passUnretained(self).toOpaque()
        for (kind, arrived) in [(kIOFirstMatchNotification, true), (kIOTerminatedNotification, false)] {
            var it: io_iterator_t = 0
            let cb: IOServiceMatchingCallback = arrived
                ? { ctx, it in Unmanaged<GIPController>.fromOpaque(ctx!).takeUnretainedValue().arrived(it) }
                : { ctx, it in Unmanaged<GIPController>.fromOpaque(ctx!).takeUnretainedValue().left(it) }
            guard IOServiceAddMatchingNotification(p, kind, GIPController.matching() as CFDictionary, cb, me, &it) == KERN_SUCCESS
            else { continue }
            iterators.append(it)
            arrived ? self.arrived(it) : left(it)   // what's already there, and arms the notification
        }
    }

    /// Close every dongle cleanly (on quit): back to unconfigured, as we found it.
    func stop() {
        for s in sessions.values { s.close(unplugged: false) }
        sessions.removeAll()
        for it in iterators { IOObjectRelease(it) }
        iterators.removeAll()
        if let port { IONotificationPortDestroy(port) }
        port = nil
    }

    private static func matching() -> NSMutableDictionary {
        let m = IOServiceMatching("IOUSBHostDevice") as NSMutableDictionary
        // USB matching ignores bare idVendor/idProduct; they go in a property match.
        m[kIOPropertyMatchKey] = ["idVendor": gipVendor, "idProduct": proteusGIPProduct]
        return m
    }

    private func arrived(_ it: io_iterator_t) {
        while case let service = IOIteratorNext(it), service != 0 {
            var id: UInt64 = 0
            IORegistryEntryGetRegistryEntryID(service, &id)
            guard sessions[id] == nil else { IOObjectRelease(service); continue }
            let s = GIPSession(id: id, service: service)   // keeps the reference
            s.onState = { [weak self] state in
                guard let self, self.sessions[id] != nil else { return }   // unplugged: onStatus(nil) said so
                self.onState?(id, state)
            }
            s.onStatus = { [weak self] status in
                guard let self, self.sessions[id] != nil else { return }
                self.onStatus?(id, status)
            }
            // Sessions log from their own queue; hand it to the main thread like the rest.
            s.log = { [weak self] line in
                DispatchQueue.main.async { self?.log?("dongle \(String(id, radix: 16)): \(line)") }
            }
            // Still plugged in but stopped answering (after sleep, say): start over.
            s.onLost = { [weak self, weak s] in
                guard let self, let s, self.sessions[id] === s else { return }
                self.open(s, attempt: 1)
            }
            sessions[id] = s
            log?("dongle \(String(id, radix: 16)) plugged in")
            open(s, attempt: 0)
        }
    }

    private func left(_ it: io_iterator_t) {
        while case let service = IOIteratorNext(it), service != 0 {
            var id: UInt64 = 0
            IORegistryEntryGetRegistryEntryID(service, &id)
            IOObjectRelease(service)
            guard let s = sessions.removeValue(forKey: id) else { continue }
            log?("dongle \(String(id, radix: 16)) unplugged")
            s.close(unplugged: true)
            onStatus?(id, nil)
        }
    }

    /// Open off the main thread. If it fails (another app has the dongle, say), try
    /// again every few seconds for as long as it's plugged in.
    private func open(_ s: GIPSession, attempt: Int) {
        s.open { [weak self, weak s] ok in
            guard let self, let s, !ok, self.sessions[s.id] === s else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + (attempt < 3 ? 2 : 5)) { [weak self, weak s] in
                guard let self, let s, self.sessions[s.id] === s else { return }
                self.open(s, attempt: attempt + 1)
            }
        }
    }
}

/// One dongle. All USB work happens on its own serial queue.
private final class GIPSession {
    let id: UInt64
    var onState: ((GIPState) -> Void)?
    var onStatus: ((GIPStatus) -> Void)?
    var onLost: (() -> Void)?
    var log: ((String) -> Void)?

    private let service: io_service_t
    private let q: DispatchQueue
    private var device: IOUSBHostDevice?
    private var interfaceService: io_service_t = 0
    private var iface: IOUSBHostInterface?
    private var inPipe: IOUSBHostPipe?
    private var outPipe: IOUSBHostPipe?
    private var inSize = 64
    private var stopping = false
    private var readErrors = 0
    private var didConfigure = false   // we set configuration 1, so closing should undo it
    /// Set by close() without waiting for the queue, so a slow open gives up promptly
    /// instead of keeping the main thread waiting.
    private let cancelled = OSAllocatedUnfairLock(initialState: false)

    private var seq: UInt8 = 0
    private var outQueue: [[UInt8]] = []
    private var writing = false, writeID = 0
    private var chunkTotals: [UInt8: Int] = [:]   // command → total length of a chunked transfer

    private var state = GIPState()
    private var status = GIPStatus()

    /// The controller only reports changes, but a pushed stick is never perfectly still, so
    /// it reports many times a second while held (the longest gap seen: about 0.5 s). If the
    /// stick is pushed and the reports stop, the controller is gone (switched off, out of
    /// range, asleep): let go at once, instead of waiting ~5 s for the dongle to say so.
    /// Otherwise the pointer or page keeps moving on its own.
    private static let staleAfter = 0.6
    private var lastInput = DispatchTime.now()
    private var watchdog: DispatchSourceTimer?

    init(id: UInt64, service: io_service_t) {
        self.id = id
        self.service = service
        q = DispatchQueue(label: "proteus.gip.\(String(id, radix: 16))")
    }

    deinit { IOObjectRelease(service) }

    // MARK: Opening and closing

    /// Use from the main thread (like close), so a close that follows always wins.
    func open(_ done: @escaping (Bool) -> Void) {
        cancelled.withLock { $0 = false }
        q.async {
            // Already open (a second recovery for the same failure, say): nothing to do.
            guard self.device == nil else { DispatchQueue.main.async { done(true) }; return }
            self.stopping = false
            let ok: Bool
            do { try self.bringUp(); ok = true } catch {
                let message = GIPSession.describe(error)
                self.log?("open failed: \(message)")
                // Someone else has the interface (a driver that matched it, another app):
                // leave the configuration alone rather than pull it out from under them.
                if UInt32(truncatingIfNeeded: (error as NSError).code) == 0xE00002C5 { self.didConfigure = false }
                self.teardown(unplugged: false)
                self.status.open = false
                self.status.error = message
                ok = false
            }
            self.publishStatus()
            DispatchQueue.main.async { done(ok) }
        }
    }

    private func bringUp() throws {
        if cancelled.withLock({ $0 }) { throw GIPError("closed while opening") }
        let dev = try IOUSBHostDevice(__ioService: service, options: [], queue: q, interestHandler: nil)
        device = dev

        // One configuration, one interface: vendor class FF, subclass 47 (GIP), protocol D0,
        // with an interrupt IN and an interrupt OUT endpoint. Read the addresses, don't assume.
        let cfg = try dev.configurationDescriptor(with: 0)
        guard let gip = GIPSession.gipInterface(cfg) else { throw GIPError("no controller interface on the dongle") }
        inSize = max(64, gip.inSize)

        // macOS never configures a vendor-class device, so we do.
        if dev.configurationDescriptor?.pointee.bConfigurationValue != cfg.pointee.bConfigurationValue {
            try dev.__configure(withValue: Int(cfg.pointee.bConfigurationValue), matchInterfaces: true)
            didConfigure = true
        }
        // The interface appears in the registry a moment after configuring.
        for _ in 0..<60 {
            if cancelled.withLock({ $0 }) { throw GIPError("closed while opening") }
            interfaceService = GIPSession.findInterface(of: service, number: gip.number)
            if interfaceService != 0 { break }
            Thread.sleep(forTimeInterval: 0.05)
        }
        guard interfaceService != 0 else { throw GIPError("the dongle's interface never appeared") }
        let i = try IOUSBHostInterface(__ioService: interfaceService, options: [], queue: q, interestHandler: nil)
        iface = i
        inPipe = try i.copyPipe(withAddress: Int(gip.inAddress))
        outPipe = try i.copyPipe(withAddress: Int(gip.outAddress))

        status = GIPStatus(open: true)
        state = GIPState()
        readErrors = 0
        // Two reads in flight, so nothing is missed while one is being handled.
        read(); read()
        startWatchdog()
        // This dongle doesn't always announce itself (it remembers the session across
        // opens), so start the controller right away; an announce later starts it again.
        sendInit()
        log?("open")
    }

    /// Close: stop the pipes, and (unless it was unplugged, or we found it already
    /// configured) put the dongle back unconfigured, the way macOS leaves it.
    /// Use from the main thread (never this session's queue).
    func close(unplugged: Bool) {
        cancelled.withLock { $0 = true }   // an open in progress stops waiting first
        let pipes = q.sync { stopping = true; return [inPipe, outPipe] }
        // Synchronous aborts wait for completions on our queue, so not on that queue.
        for pipe in pipes { try? pipe?.__abort(with: .synchronous) }
        q.sync { teardown(unplugged: unplugged) }
    }

    private func teardown(unplugged: Bool) {
        stopping = true
        watchdog?.cancel(); watchdog = nil
        inPipe = nil; outPipe = nil
        iface?.destroy(); iface = nil
        if interfaceService != 0 { IOObjectRelease(interfaceService); interfaceService = 0 }
        if let device {
            // Only undo our own configuration: if someone else configured it (and maybe
            // holds the interface), leave it alone.
            if !unplugged, didConfigure { try? device.__configure(withValue: 0, matchInterfaces: false) }
            device.destroy()
        }
        device = nil
        didConfigure = false
        outQueue.removeAll(); writing = false
        if state != GIPState() { state = GIPState(); let s = state; DispatchQueue.main.async { self.onState?(s) } }
    }

    // MARK: Reading

    private func read() {
        guard !stopping, let pipe = inPipe, let iface else { return }
        do {
            // Its length is fixed: an ioData buffer can't be resized (that throws).
            let data = try iface.ioData(withCapacity: inSize)
            try pipe.enqueueIORequest(with: data, completionTimeout: 0) { [weak self] result, count in
                guard let self, !self.stopping else { return }
                if result == kIOReturnSuccess {
                    self.readErrors = 0
                    if count > 0 { self.received([UInt8](data.subdata(with: NSRange(location: 0, length: count)))) }
                    self.q.async { self.read() }
                } else if result == kIOReturnNoDevice || result == kIOReturnNotAttached {
                    return   // unplugged (the unplug notification cleans up)
                // (Aborted, when we're not closing, is macOS or a cleared stall: read again.)
                } else {
                    self.readFailed(result)
                }
            }
        } catch {
            // Couldn't even start a read: the same as a failed one, or this chain ends for good.
            readFailed(kern_return_t(truncatingIfNeeded: (error as NSError).code))
        }
    }

    /// A glitch: try again a little later; give up and start over if it keeps happening.
    private func readFailed(_ result: kern_return_t) {
        guard !stopping else { return }
        let code = UInt32(bitPattern: result)
        if code == 0xE00002C0 || code == 0xE00002D9 { return }   // unplugged: the notification cleans up
        readErrors += 1
        log?(String(format: "read error 0x%08x", code))
        if code == 0xE000404F { try? inPipe?.clearStall() }   // kIOUSBPipeStalled: clear it, or every read fails
        guard readErrors < 50 else {
            // Once only: the other read in flight sees this and stops, so there's one recovery.
            stopping = true
            status.open = false; status.error = "the dongle stopped responding"
            publishStatus()
            // Close from outside our queue (aborting waits on it), then start over.
            DispatchQueue.main.async {
                self.close(unplugged: false)
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.onLost?() }
            }
            return
        }
        q.asyncAfter(deadline: .now() + 0.05) { self.read() }
    }

    /// One transfer can hold several GIP packets back to back.
    private func received(_ data: [UInt8]) {
        var at = 0
        while data.count - at >= 4 {
            let command = data[at], options = data[at + 1], sequence = data[at + 2]
            var i = at + 3
            guard let length = GIPSession.varint(data, &i) else { return }
            var chunkField = 0
            if options & 0x80 != 0 { guard let v = GIPSession.varint(data, &i) else { return }; chunkField = v }
            guard i + length <= data.count else { return }   // truncated: drop the rest
            packet(command, options, sequence, chunkField, Array(data[i..<(i + length)]))
            at = i + length
        }
    }

    private func packet(_ command: UInt8, _ options: UInt8, _ sequence: UInt8, _ chunkField: Int, _ payload: [UInt8]) {
        let client = options & 0x0F
        let internalPacket = options & 0x20 != 0
        if options & 0x10 != 0 { acknowledge(command, options, sequence, chunkField, payload.count) }

        // Client 0 is the controller. Anything else is an accessory or a second
        // controller; note it (that's how a second controller would show up), but don't act on it.
        if client != 0 {
            if status.otherClients.insert(client).inserted {
                log?(String(format: "packets from another GIP client (id %d), command 0x%02x", client, command))
                publishStatus()
            }
            return
        }
        guard options & 0x80 == 0 else { return }   // chunked transfers only carry metadata we don't ask for

        switch (command, internalPacket) {
        case (0x02, true) where payload.count >= 28:   // announce: the controller (re)connected
            status.announces += 1
            let u16 = { (i: Int) in Int(payload[i]) | Int(payload[i + 1]) << 8 }
            status.firmware = "\(u16(12)).\(u16(14)).\(u16(16)).\(u16(18))"
            // Bytes 0-5 are the controller's wireless address: never logged.
            log?(String(format: "announce %04x:%04x firmware %@", u16(8), u16(10), status.firmware!))
            release()
            sendInit()
            publishStatus()
        case (0x03, true) where payload.count >= 1:    // status, about every 20 s
            let b = Int(payload[0])
            let linked = b & 0x80 != 0
            if status.linked == true, !linked { release() }   // the controller went away
            status.linked = linked
            status.batteryType = (b >> 2) & 3
            status.batteryLevel = b & 3
            publishStatus()
        case (0x07, true) where payload.count >= 2:    // the Guide button
            var s = state
            s.set(.guide, payload[0] & 0x01 != 0)
            update(s)
        case (0x20, false) where payload.count >= 14:  // input
            status.inputReports += 1
            lastInput = .now()
            if status.inputLength != payload.count { status.inputLength = payload.count; publishStatus() }
            update(GIPSession.parseInput(payload, previous: state))
        default:
            break
        }
    }

    /// Xbox One input layout (the same one xpad and SDL read).
    static func parseInput(_ p: [UInt8], previous: GIPState) -> GIPState {
        var s = GIPState()
        let lo = p[0], hi = p[1]
        let bits: [(UInt8, Int, GIPButton)] = [
            (lo, 2, .menu), (lo, 3, .view), (lo, 4, .a), (lo, 5, .b), (lo, 6, .x), (lo, 7, .y),
            (hi, 0, .dpadUp), (hi, 1, .dpadDown), (hi, 2, .dpadLeft), (hi, 3, .dpadRight),
            (hi, 4, .lb), (hi, 5, .rb), (hi, 6, .l3), (hi, 7, .r3),
        ]
        for (byte, bit, button) in bits where byte & (1 << bit) != 0 { s.set(button, true) }
        let u16 = { (i: Int) in UInt16(p[i]) | UInt16(p[i + 1]) << 8 }
        s.leftTrigger = u16(2) & 0x3FF
        s.rightTrigger = u16(4) & 0x3FF
        s.leftX = Int16(bitPattern: u16(6)); s.leftY = Int16(bitPattern: u16(8))
        s.rightX = Int16(bitPattern: u16(10)); s.rightY = Int16(bitPattern: u16(12))
        // Share sits 18 bytes from the end of the payload (xpad's MAP_SHARE_BUTTON).
        if p.count >= 18, p[p.count - 18] & 0x01 != 0 { s.set(.share, true) }
        // The Guide button arrives in its own packet; keep it.
        s.set(.guide, previous.pressed(.guide))
        // Triggers as buttons, with a little hysteresis so a half-pull doesn't chatter.
        for (value, button) in [(s.leftTrigger, GIPButton.lt), (s.rightTrigger, .rt)] {
            s.set(button, previous.pressed(button) ? value >= 256 : value >= 384)
        }
        return s
    }

    private func update(_ s: GIPState) {
        guard s != state else { return }
        state = s
        DispatchQueue.main.async { self.onState?(s) }
    }

    /// Everything up (the controller left, or started again).
    private func release() { update(GIPState()) }

    private func startWatchdog() {
        watchdog?.cancel()
        let t = DispatchSource.makeTimerSource(queue: q)
        t.schedule(deadline: .now() + 0.1, repeating: 0.1)
        t.setEventHandler { [weak self] in
            guard let self, !self.stopping, self.state.sticksPushed else { return }
            let quiet = Double(DispatchTime.now().uptimeNanoseconds - self.lastInput.uptimeNanoseconds) / 1e9
            if quiet > GIPSession.staleAfter {
                self.log?(String(format: "no reports for %.1f s with the stick pushed: letting go", quiet))
                self.release()
            }
        }
        t.resume()
        watchdog = t
    }

    private func publishStatus() {
        let s = status
        DispatchQueue.main.async { self.onStatus?(s) }
    }

    // MARK: Writing

    /// Power on, LED on, authentication done: what xpad sends this controller.
    private func sendInit() {
        send(0x05, [0x00])               // power on
        send(0x0A, [0x00, 0x01, 0x14])   // LED on, brightness 20
        send(0x06, [0x01, 0x00])         // authentication done
    }

    /// Our packets: internal, numbered 1...255 (0 is never used).
    private func send(_ command: UInt8, _ payload: [UInt8]) {
        seq = seq == 255 ? 1 : seq + 1
        queue([command, 0x20, seq, UInt8(payload.count)] + payload)
    }

    /// An acknowledgement echoes the packet's sequence number, command and how much arrived.
    private func acknowledge(_ command: UInt8, _ options: UInt8, _ sequence: UInt8, _ chunkField: Int, _ length: Int) {
        var received = length, remaining = 0
        if options & 0x80 != 0 {
            if options & 0x40 != 0 { chunkTotals[command] = chunkField; received = length }   // first chunk: total
            else { received = chunkField + length }                                          // later: offset
            remaining = max(0, (chunkTotals[command] ?? received) - received)
        }
        let client = options & 0x0F
        queue([0x01, 0x20 | client, sequence, 0x09,
               0x00, command, 0x20 | client, UInt8(received & 0xFF), UInt8(received >> 8 & 0xFF),
               0x00, 0x00, UInt8(remaining & 0xFF), UInt8(remaining >> 8 & 0xFF)])
    }

    /// One write at a time, the next when the last one finishes (like xpad).
    private var retriedWrite = false
    private func queue(_ bytes: [UInt8]) {
        outQueue.append(bytes)
        pump()
    }

    private func pump() {
        guard !writing, !stopping, !outQueue.isEmpty, let pipe = outPipe, let iface else { return }
        let bytes = outQueue.removeFirst()
        do {
            let data = try iface.ioData(withCapacity: bytes.count)   // exactly this size
            data.replaceBytes(in: NSRange(location: 0, length: bytes.count), withBytes: bytes)
            writing = true
            writeID += 1
            let mine = writeID
            try pipe.enqueueIORequest(with: data, completionTimeout: 0) { [weak self] result, _ in
                guard let self, self.writeID == mine else { return }
                self.writing = false
                if result == kIOReturnSuccess {
                    self.retriedWrite = false
                } else if !self.stopping, ![kIOReturnAborted, kIOReturnNoDevice, kIOReturnNotAttached].contains(result) {
                    // An error halts the pipe until it's cleared. Send this packet once more, then move on.
                    self.log?(String(format: "write error 0x%08x", UInt32(bitPattern: result)))
                    try? self.outPipe?.clearStall()
                    if !self.retriedWrite { self.outQueue.insert(bytes, at: 0) }
                    self.retriedWrite.toggle()
                }
                self.q.async { self.pump() }
            }
            // Interrupt transfers can't have a timeout, so if the dongle never takes it, give up after 0.5 s.
            q.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                guard let self, self.writing, self.writeID == mine else { return }
                self.log?("write timed out")
                self.writeID += 1
                self.writing = false
                try? self.outPipe?.__abort(with: .asynchronous)
                self.pump()
            }
        } catch {
            // This packet is dropped; carry on with the rest of the queue.
            writing = false
            log?("write failed: \(GIPSession.describe(error))")
            q.async { self.pump() }
        }
    }

    // MARK: Helpers

    private struct Interface { let number: UInt8; let inAddress: UInt8; let outAddress: UInt8; let inSize: Int }

    /// Interface 0, alternate setting 0, class FF/47/D0, with interrupt IN and OUT.
    private static func gipInterface(_ cfg: UnsafePointer<IOUSBConfigurationDescriptor>) -> Interface? {
        let total = Int(UInt16(littleEndian: cfg.pointee.wTotalLength))
        let raw = UnsafeRawPointer(cfg)
        var at = 0
        var current: (number: UInt8, gip: Bool)?
        var inAddress: UInt8?, outAddress: UInt8?, inSize = 64
        while at + 2 <= total {
            let len = Int(raw.load(fromByteOffset: at, as: UInt8.self))
            guard len >= 2, at + len <= total else { break }
            let b = { (i: Int) in raw.load(fromByteOffset: at + i, as: UInt8.self) }
            if b(1) == 4, len >= 9 {   // interface
                if let current, current.gip, let inAddress, let outAddress {
                    return Interface(number: current.number, inAddress: inAddress, outAddress: outAddress, inSize: inSize)
                }
                current = (b(2), b(3) == 0 && b(5) == 0xFF && b(6) == 0x47 && b(7) == 0xD0)
                inAddress = nil; outAddress = nil
            } else if b(1) == 5, len >= 7, current?.gip == true, b(3) & 3 == 3 {   // interrupt endpoint
                if b(2) & 0x80 != 0 {
                    if inAddress == nil { inAddress = b(2); inSize = Int(b(4)) | Int(b(5) & 0x07) << 8 }
                } else if outAddress == nil {
                    outAddress = b(2)
                }
            }
            at += len
        }
        if let current, current.gip, let inAddress, let outAddress {
            return Interface(number: current.number, inAddress: inAddress, outAddress: outAddress, inSize: inSize)
        }
        return nil
    }

    private static func findInterface(of device: io_service_t, number: UInt8) -> io_service_t {
        var it: io_iterator_t = 0
        guard IORegistryEntryGetChildIterator(device, kIOServicePlane, &it) == KERN_SUCCESS else { return 0 }
        defer { IOObjectRelease(it) }
        while case let child = IOIteratorNext(it), child != 0 {
            let n = IORegistryEntryCreateCFProperty(child, "bInterfaceNumber" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? Int
            if IOObjectConformsTo(child, "IOUSBHostInterface") != 0, n == Int(number) { return child }
            IOObjectRelease(child)
        }
        return 0
    }

    /// GIP lengths are LEB128 varints.
    private static func varint(_ data: [UInt8], _ i: inout Int) -> Int? {
        var value = 0, shift = 0
        while i < data.count, shift < 28 {
            let b = data[i]; i += 1
            value |= Int(b & 0x7F) << shift
            if b & 0x80 == 0 { return value }
            shift += 7
        }
        return nil
    }

    static func describe(_ error: Error) -> String {
        if let e = error as? GIPError { return e.message }
        let code = UInt32(truncatingIfNeeded: (error as NSError).code)
        switch code {
        case 0xE00002C5: return "another app has the dongle open"   // kIOReturnExclusiveAccess
        case 0xE00002C0, 0xE00002D9: return "the dongle was unplugged"   // no device / not attached
        case 0xE00002C1, 0xE00002E2: return "macOS didn't allow access to the dongle"   // not privileged / not permitted
        default: return String(format: "USB error 0x%08x", code)
        }
    }
}

private struct GIPError: Error {
    let message: String
    init(_ message: String) { self.message = message }
}
