// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// Other gamepads, as an extra: Xbox, PlayStation, Switch Pro and the other controllers
// macOS supports itself, read through Apple's GameController framework (USB or
// Bluetooth). When they're turned on (Settings → Controller, or the prompt the first
// time one connects), each one's input becomes a GIPState, the same thing the Proteus's
// controller (Xbox) mode produces, so layers, remaps and the mode button work the same
// way, with the same defaults (left stick click switches layers, A and B click).
//
// The Proteus doesn't come through here. macOS has no driver for it in controller
// mode, so GIPController.swift reads it directly, and in HID mode it's a keyboard and
// mouse. Nothing in this file changes how the Proteus works.

import Foundation
import GameController

/// A gamepad macOS knows about, for the windows.
struct GamepadInfo: Equatable, Identifiable {
    let id: UInt64
    var name: String
    var battery: Int?   // 0 low ... 3 full, as GIP reports it
    var charging = false
}

final class Gamepads {
    /// New input from a gamepad in use (by an id of our own). Only sent when something changed.
    var onState: ((UInt64, GIPState) -> Void)?
    /// Stop using this gamepad's input: it went away, or gamepads were turned off.
    var onRelease: ((UInt64) -> Void)?
    /// What's connected, whether or not it's in use.
    var onList: (([GamepadInfo]) -> Void)?
    var log: ((String) -> Void)?

    /// Whether to use their input. Connections are watched either way, to show them.
    var inUse = false {
        didSet {
            guard inUse != oldValue else { return }
            if inUse {
                for (id, c) in controllers { if let pad = c.extendedGamepad { input(id, c, pad) } }
            } else {
                for id in states.keys { onRelease?(id) }
                states.removeAll()
            }
        }
    }

    private var ids: [ObjectIdentifier: UInt64] = [:]
    private var controllers: [UInt64: GCController] = [:]
    private var states: [UInt64: GIPState] = [:]
    private var infos: [UInt64: GamepadInfo] = [:]
    private var nextID: UInt64 = 1 << 62   // well apart from the dongles' registry entry ids
    private var observers: [NSObjectProtocol] = []
    private var skipped: Set<ObjectIdentifier> = []
    /// When each gamepad last reported any change, and which ones we've let go of for going quiet.
    private var heardAt: [UInt64: Double] = [:]
    private var quiet: Set<UInt64> = []
    /// A wireless gamepad whose battery dies just stops talking: macOS can take many seconds
    /// to call it disconnected, and until then its last stick position stands. A thumb on a
    /// stick always wiggles a little, so a stick held over this long with no change at all
    /// is treated as let go. The next real movement picks it straight back up.
    static let quietAfter = 1.5
    /// At the very edge a stick can't wiggle, so a real hold can look the same: wait longer.
    static let quietAfterAtEdge = 4.0

    func start() {
        guard observers.isEmpty else { return }
        GCController.shouldMonitorBackgroundEvents = true   // a menu bar app is never frontmost
        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] n in
            if let c = n.object as? GCController { self?.connected(c) }
        })
        observers.append(nc.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] n in
            if let c = n.object as? GCController { self?.disconnected(c) }
        })
        GCController.startWirelessControllerDiscovery {}
        GCController.controllers().forEach(connected)
        log?("watching for gamepads; \(GCController.controllers().count) connected now")
    }

    /// The connect notification doesn't always reach a background (menu bar) app, so
    /// also look at the list now and then. Cheap; called every second.
    func rescan() {
        guard !observers.isEmpty else { return }
        let now = GCController.controllers()
        let present = Set(now.map(ObjectIdentifier.init))
        skipped.formIntersection(present)   // a new gamepad can get a gone one's address
        for c in now where ids[ObjectIdentifier(c)] == nil { connected(c) }
        for c in controllers.values where !present.contains(ObjectIdentifier(c)) { disconnected(c) }
        letGoOfQuietSticks()
    }

    private func letGoOfQuietSticks() {
        let now = CACurrentMediaTime()
        for (id, s) in states where !quiet.contains(id) && now - (heardAt[id] ?? now) > Self.quietAfter {
            let tilt = [(s.leftX, s.leftY), (s.rightX, s.rightY)].map { hypot(Double($0), Double($1)) / 32767 }.max() ?? 0
            guard tilt > 0.1, tilt < 0.98 || now - (heardAt[id] ?? now) > Self.quietAfterAtEdge else { continue }
            // Plugged in: its battery can't have died, so it means it.
            if let b = controllers[id]?.battery, b.batteryState == .charging || b.batteryState == .full { continue }
            var rest = s
            rest.leftX = 0; rest.leftY = 0; rest.rightX = 0; rest.rightY = 0
            quiet.insert(id)
            states[id] = rest
            log?("\(infos[id]?.name ?? "Gamepad") went quiet with a stick pushed; letting go of the stick")
            onState?(id, rest)
        }
    }

    /// Let go of every gamepad (on quit), releasing anything they held.
    func stop() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
        GCController.controllers().forEach(disconnected)
    }

    private func connected(_ c: GCController) {
        let key = ObjectIdentifier(c)
        let name = c.vendorName ?? "Gamepad"
        guard ids[key] == nil, !skipped.contains(key) else { return }
        guard let pad = c.extendedGamepad, !name.localizedCaseInsensitiveContains("byowave") else {
            skipped.insert(key)   // not a full-size gamepad, or the Proteus (it has its own path)
            log?("\(name) skipped (\(c.productCategory))")
            return
        }
        let id = nextID
        nextID += 1
        ids[key] = id
        controllers[id] = c
        log?("\(name) connected (\(c.productCategory))")
        pad.valueChangedHandler = { [weak self, weak c] pad, _ in
            guard let self, let c else { return }
            self.heardAt[id] = CACurrentMediaTime()
            self.quiet.remove(id)
            self.input(id, c, pad)
        }
        input(id, c, pad)   // shows it, and its resting state if in use
    }

    private func disconnected(_ c: GCController) {
        guard let id = ids.removeValue(forKey: ObjectIdentifier(c)) else { return }
        c.extendedGamepad?.valueChangedHandler = nil
        controllers[id] = nil
        infos[id] = nil
        heardAt[id] = nil
        quiet.remove(id)
        log?("\(c.vendorName ?? "Gamepad") disconnected")
        if states.removeValue(forKey: id) != nil { onRelease?(id) }
        sendList()
    }

    private func input(_ id: UInt64, _ c: GCController, _ pad: GCExtendedGamepad) {
        var info = GamepadInfo(id: id, name: c.vendorName ?? "Gamepad")
        if let b = c.battery, b.batteryState != .unknown {
            info.battery = min(3, Int(b.batteryLevel * 4))
            info.charging = b.batteryState == .charging
        }
        if infos[id] != info { infos[id] = info; sendList() }
        guard inUse else { return }
        let state = Self.state(pad, previous: states[id] ?? GIPState())
        if states[id] != state { states[id] = state; onState?(id, state) }
    }

    private func sendList() {
        onList?(infos.values.sorted { $0.id < $1.id })
    }

    /// The gamepad in the Xbox layout. On a PlayStation controller Cross is A, Circle B,
    /// Square X, Triangle Y, Create View and Options Menu.
    static func state(_ p: GCExtendedGamepad, previous: GIPState) -> GIPState {
        var s = GIPState()
        let buttons: [(GCControllerButtonInput?, GIPButton)] = [
            (p.buttonA, .a), (p.buttonB, .b), (p.buttonX, .x), (p.buttonY, .y),
            (p.leftShoulder, .lb), (p.rightShoulder, .rb),
            (p.buttonOptions, .view), (p.buttonMenu, .menu), (p.buttonHome, .guide),
            (p.leftThumbstickButton, .l3), (p.rightThumbstickButton, .r3),
            (p.dpad.up, .dpadUp), (p.dpad.down, .dpadDown), (p.dpad.left, .dpadLeft), (p.dpad.right, .dpadRight),
        ]
        for (button, gip) in buttons where button?.isPressed == true { s.set(gip, true) }
        if let xbox = p as? GCXboxGamepad, xbox.buttonShare?.isPressed == true { s.set(.share, true) }

        let axis = { (v: Float) in Int16(clamping: Int((max(-1, min(1, v)) * 32767).rounded())) }
        s.leftX = axis(p.leftThumbstick.xAxis.value); s.leftY = axis(p.leftThumbstick.yAxis.value)   // up is positive, as in GIP
        s.rightX = axis(p.rightThumbstick.xAxis.value); s.rightY = axis(p.rightThumbstick.yAxis.value)
        s.leftTrigger = UInt16(max(0, min(1, p.leftTrigger.value)) * 1023)
        s.rightTrigger = UInt16(max(0, min(1, p.rightTrigger.value)) * 1023)
        // Triggers as buttons, with the same hysteresis as the Proteus (GIPSession.parseInput).
        for (value, button) in [(s.leftTrigger, GIPButton.lt), (s.rightTrigger, .rt)] {
            s.set(button, previous.pressed(button) ? value >= 256 : value >= 384)
        }
        return s
    }
}
