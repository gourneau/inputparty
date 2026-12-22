// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// The Proteus on its USB cable (366C:0002): the data channel Byowave's configurator
// uses. Over it we read the controller's details (firmware, light colour, output mode),
// how its blocks are put together, and its battery level, and set the light colour.
// See PROTOCOL.md §3. We only send: 02 01 and 02 02 (read-only), and 03 01 (light
// colour), and only that last one when the user picks a colour.

import Foundation
import IOKit.hid

let proteusCableProduct = 0x0002   // the controller itself, on its USB cable

/// One block of the controller, as the controller describes it.
struct ProteusModule: Identifiable, Equatable {
    let id: Int
    let type: Int
    let firmware: String
    let rotation: Int
    let parent: Int?     // the block it's attached to (nil: the root)
    let face: Int?       // which face of that block

    var name: String {
        switch type {
        case 0: "Power cube"
        case 1: "Second power cube"
        case 2: "Spacer"
        case 3: "Edge"
        case 4: "Charge spacer"
        case 5: "Analog stick (right)"
        case 6: "Analog stick"
        case 7: "D-pad"
        case 8: "Four buttons"
        case 9: "Two buttons"
        case 10: "One button"
        case 11: "Trigger (right)"
        case 12: "Trigger (left)"
        case 13: "Menu buttons"
        case 14: "Mini stick"
        case 15: "Gyro"
        default: "Block type \(type)"
        }
    }

    var symbol: String {
        switch type {
        case 0, 1: "battery.75percent"
        case 4: "cable.connector"
        case 5, 6, 14: "l.joystick"
        case 7: "dpad"
        case 8, 9, 10: "circle.grid.2x2"
        case 11, 12: "l2.rectangle.roundedtop"
        case 13: "line.3.horizontal.circle"
        case 15: "gyroscope"
        default: "cube"
        }
    }

    static func faceName(_ face: Int?) -> String {
        switch face {
        case 0: "top"
        case 1: "bottom"
        case 2: "front"
        case 3: "back"
        case 4: "left side"
        case 5: "right side"
        default: "side"
        }
    }
}

/// What the cable told us.
struct CableInfo: Equatable {
    var firmware = ""
    var led: [Int] = []            // R, G, B
    var outputMode: Int?           // 0 gamepad (GIP), 1 HID
    var modules: [ProteusModule] = []
    var battery: Int?              // percent, from the controller's once-a-second report
    var complete = false           // header and every page received

    /// A real one-handed build, for documentation screenshots.
    static let demo: CableInfo = {
        func block(_ id: Int, _ type: Int, on parent: Int? = nil, _ face: Int? = nil) -> ProteusModule {
            ProteusModule(id: id, type: type, firmware: "1.2.42", rotation: 0, parent: parent, face: face)
        }
        return CableInfo(firmware: "1.2.42", led: [38, 90, 110], outputMode: 0,
                         modules: [block(1, 6), block(2, 8, on: 1, 1), block(0, 0, on: 1, 3),
                                   block(3, 4, on: 0, 1), block(4, 13, on: 3, 1), block(5, 7, on: 0, 2)],
                         battery: 66, complete: true)
    }()
}

final class ProteusCable {
    static let shared = ProteusCable()
    /// Called on the main thread with the latest details (nil: unplugged).
    var onChange: ((CableInfo?) -> Void)?

    private var manager: IOHIDManager?
    private var device: IOHIDDevice?
    private let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)
    private var info = CableInfo()
    private var expectedPages = 0
    private var pages: [Int: [ProteusModule]] = [:]

    func start() {
        guard manager == nil else { return }
        let m = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerSetDeviceMatching(m, [kIOHIDVendorIDKey: byowaveVendor,
                                          kIOHIDProductIDKey: proteusCableProduct] as CFDictionary)
        let me = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(m, { ctx, _, _, d in
            Unmanaged<ProteusCable>.fromOpaque(ctx!).takeUnretainedValue().attached(d)
        }, me)
        IOHIDManagerRegisterDeviceRemovalCallback(m, { ctx, _, _, d in
            Unmanaged<ProteusCable>.fromOpaque(ctx!).takeUnretainedValue().detached(d)
        }, me)
        IOHIDManagerScheduleWithRunLoop(m, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        IOHIDManagerOpen(m, IOOptionBits(kIOHIDOptionsTypeNone))
        manager = m
    }

    /// Ask again for everything (also done when the controller says its blocks changed).
    func refresh() {
        guard device != nil else { return }
        expectedPages = 0; pages = [:]
        info.complete = false
        send([0x02, 0x01])   // header; its reply says how many pages follow
    }

    /// Set the controller's light. Tested: it changes the blocks' light at once, while the
    /// colour the controller reports as saved stays the same, so it looks live-only.
    func setLight(r: Int, g: Int, b: Int) {
        send([0x03, 0x01, UInt8(clamping: r), UInt8(clamping: g), UInt8(clamping: b), 0x01])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.send([0x02, 0x01]) }   // read it back
    }

    var connected: Bool { device != nil }

    // MARK: Private

    private func attached(_ d: IOHIDDevice) {
        guard device == nil, IOHIDDeviceOpen(d, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else { return }
        device = d
        info = CableInfo()
        let me = Unmanaged.passUnretained(self).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(d, buffer, 64, { ctx, _, _, _, _, report, length in
            let bytes = Array(UnsafeBufferPointer(start: report, count: length))
            Unmanaged<ProteusCable>.fromOpaque(ctx!).takeUnretainedValue().received(bytes)
        }, me)
        refresh()
        publish()
    }

    private func detached(_ d: IOHIDDevice) {
        guard d == device else { return }
        device = nil
        info = CableInfo()
        DispatchQueue.main.async { self.onChange?(nil) }
    }

    private func send(_ body: [UInt8]) {
        guard let device else { return }
        var report = [UInt8](repeating: 0, count: 64)
        report[0] = 0xFF
        for (i, b) in body.prefix(63).enumerated() { report[i + 1] = b }
        IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, 0xFF, report, report.count)
    }

    /// `bytes` starts with the report ID (0xFF), then the type and subtype.
    private func received(_ bytes: [UInt8]) {
        guard bytes.count >= 3, bytes[0] == 0xFF else { return }
        let body = Array(bytes.dropFirst())
        switch (body[0], body[1]) {
        case (0x02, 0x01):   // the controller's blocks changed
            refresh()
        case (0x02, 0x02) where body.count >= 10:   // header
            info.firmware = "\(body[2]).\(body[3]).\(body[4])"
            info.led = [Int(body[5]), Int(body[6]), Int(body[7])]
            info.outputMode = body[8] <= 1 ? Int(body[8]) : nil
            let wanted = Int(body[9])
            if wanted != expectedPages || !info.complete {
                expectedPages = wanted; pages = [:]
                if body[8] <= 1 { send([0x02, 0x02]) }   // pages, in the current layout only
            }
            publish()
        case (0x02, 0x03) where body.count >= 3:   // a page: two 28-byte block records
            pages[Int(body[2])] = stride(from: 3, to: body.count - 27, by: 28).compactMap { at in
                let r = Array(body[at..<(at + 28)])
                guard r[4] != 0xFF else { return nil }
                return ProteusModule(id: Int(r[0]), type: Int(r[4]), firmware: "\(r[1]).\(r[2]).\(r[3])",
                                     rotation: Int(r[5]), parent: r[6] == 0xFF ? nil : Int(r[6]),
                                     face: r[7] == 0xFF ? nil : Int(r[7]))
            }
            if pages.count >= expectedPages, expectedPages > 0 {
                info.modules = pages.keys.sorted().flatMap { pages[$0]! }
                info.complete = true
            }
            publish()
        case (0x07, _):
            // Unofficial: (block id, value) pairs. The power cube's value rises while
            // charging, so it looks like its battery percentage (PROTOCOL.md §3.5).
            let cube = info.modules.first { $0.type == 0 }?.id ?? 0
            var i = 1
            while i + 1 < body.count {
                if Int(body[i]) == cube {
                    let v = Int(body[i + 1])
                    if (1...100).contains(v), v != info.battery { info.battery = v; publish() }
                    break
                }
                i += 2
            }
        default:
            break
        }
    }

    private func publish() {
        let snapshot = info
        DispatchQueue.main.async { self.onChange?(snapshot) }
    }
}
