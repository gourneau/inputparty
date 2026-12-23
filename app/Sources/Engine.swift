// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// Takes what every controller sends, turns its sticks into pointer motion, scrolling or
// volume, and handles its buttons: the mode button, plus any button remaps.
//
// Controllers come in three ways:
//   Gamepads.swift       any gamepad macOS supports.
//   GIPController.swift  a Proteus in gamepad (Xbox) mode, read over USB directly.
//   This file            a Proteus in HID mode, where it acts as a keyboard and mouse.
//
// Standard permissions, no driver or system extension:
//   Accessibility     (ControlAccess: macOS 27 renamed it.) For every controller: we post
//                     the pointer motion, clicks, keys and scrolling. In HID mode a
//                     CGEventTap also drops what the Proteus sent.
//   Input Monitoring  only for a Proteus in HID mode: IOHIDManager reads its own reports,
//                     which tells us which key presses and motion came from it.
//
// Scrolling is analog. A stick's tilt is 0...1 (in HID mode the Proteus sends movement,
// bigger the further you push, and we learn the largest value we see), and a loop
// in step with the display (FrameClock) turns tilt into a smooth scroll speed: dead zone, then a response curve, then a boost
// that builds up while the stick is held at full tilt.

import AppKit
import IOKit
import IOKit.hid
import os

/// What the app is doing, for Console.app (subsystem com.gourneau.InputParty):
/// `log stream --predicate 'subsystem == "com.gourneau.InputParty"'`.
let appLog = Logger(subsystem: "com.gourneau.InputParty", category: "engine")

let byowaveVendor = 0x366C
let proteusHIDProduct = 0x0006
private let matchWindow = 0.1              // s: a key event this close to a Proteus press is the Proteus's
private let moveWindow = 0.05              // s: pointer motion this close to Proteus motion is the Proteus's
private let holdDelay = 0.012              // s: how long an unmatched key waits for a late Proteus report

final class Engine {
    static let shared = Engine()
    private let prefs = Prefs.shared
    private let live = Live.shared
    private let feed = StickFeed.shared

    private var manager: IOHIDManager?
    private var tap: CFMachPort?
    private var devices = 0 {   // the Proteus's HID devices (dongle in HID mode)
        didSet { connectionChanged(from: oldValue, to: devices) }
    }
    private var gipDongles = 0 {   // dongles in controller (Xbox) mode with a working session
        didSet { connectionChanged(from: oldValue, to: gipDongles) }
    }

    private func connectionChanged(from old: Int, to new: Int) {
        live.set(\.connected, devices + gipDongles > 0)
        live.set(\.hidConnected, devices > 0)
        // Plugged in mid-layer: lock its pointer. Unplugged: show the pointer again. Only on a
        // real change: controller mode sets its count on every status packet.
        if old != new { DispatchQueue.main.async { self.updateFreeze() } }
        if devices + gipDongles == 0 { live.set(\.heardInput, false) }
    }

    /// Called on the main thread whenever the layer changes; with the controller's name
    /// while other gamepads are in use and each controller has its own layer.
    var onLayerChange: ((Layer, String?) -> Void)?
    /// Each controller has its own layer: switching on one leaves the others alone, unless
    /// Layers → "Switch layers together" is on. Keyed by controller (Prefs.proteusKey, or a
    /// gamepad's key), or "*" for all of them while they switch together.
    private var layerIndexes: [String: Int] = [:]
    private var layerOrder: [UUID] = []         // the layers those indexes were for, to follow edits
    private var shown: (id: UUID, stick: StickAction)?   // what layerShown() last set up
    /// Buttons holding a layer (while-held layers, or the mode button set to Hold), oldest
    /// first, and the layer to go back to once they're all let go. By slot, like layerIndexes.
    private var holds: [String: [(held: Held, layer: UUID)]] = [:]
    private var holdBase: [String: UUID] = [:]
    /// The controller used last. The windows, menu bar icon, badge and HUD show its layer,
    /// and the Overview's "Switch to" button and the menu switch it.
    private(set) var focus = Prefs.proteusKey
    private func slot(_ source: String) -> String { prefs.linkLayers ? "*" : source }
    func layerIndex(of source: String) -> Int { layerIndexes[slot(source)] ?? 0 }
    var layerIndex: Int { layerIndex(of: focus) }

    func layer(of source: String) -> Layer {
        let layers = prefs.layers
        return layers.isEmpty ? Layer(name: "Pointer", stick: .pointer) : layers[min(layerIndex(of: source), layers.count - 1)]
    }
    var layer: Layer { layer(of: focus) }
    /// What the stick does right now: the layer's, or nothing special while standing aside.
    var action: StickAction { aside ? .pointer : layer.stick }
    /// What a controller's stick does when it follows the layer.
    private func action(of source: String) -> StickAction { aside ? .pointer : layer(of: source).stick }

    /// A controller was used: the windows, badge and pointer handling follow its layer.
    private func focus(on source: String) {
        focusUsed = true
        guard source != focus else { return }
        let before = layer.id
        focus = source
        live.set(\.layerSource, source)
        guard layer.id != before else { return }
        layerShown()
    }

    /// The stick moved, rather than a button: that takes over only once the controller in
    /// use is at rest. Otherwise two sticks pushed at once would trade places every report.
    private func stickFocus(on source: String, now: Double) {
        if source == focus { focusPushed = now; focusUsed = true; return }
        let pushed = gipStates.contains { id, s in   // a stick held still sends nothing new
            key(id) == focus && max(hypot(Double(s.leftX), Double(s.leftY)), hypot(Double(s.rightX), Double(s.rightY))) / 32767
                > max(prefs.gipDeadZone, 0.3)
        }
        guard !pushed, now - focusPushed > 0.3 else { return }
        focusPushed = now
        focus(on: source)
    }
    private var focusPushed = -100.0   // last time the controller in use moved its stick

    /// "Switch layers together" turned on or off: start from the layer in use now.
    func layersLinkChanged() {
        for (s, base) in holdBase { layerIndexes[s] = prefs.layers.firstIndex { $0.id == base } ?? 0 }   // held layers end here
        holds.removeAll(); holdBase.removeAll()
        let i = layerIndexes[prefs.linkLayers ? focus : "*"] ?? 0
        if prefs.linkLayers { layerIndexes["*"] = i }
        else { for k in [Prefs.proteusKey] + padKeys.values { layerIndexes[k] = i } }
        layerShown()
        restick(now: CACurrentMediaTime())
    }

    // MARK: Apps

    /// The app in front is in "Turn off in these apps": buttons, stick and badges leave it alone.
    private(set) var aside = false
    private var appObserver: NSObjectProtocol?

    /// Follow the app in front. No permission needed.
    private func watchApps() {
        guard appObserver == nil else { return }
        appObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] n in
            let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            self?.frontChanged(app?.bundleIdentifier)
        }
        frontChanged(NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
    }

    private func frontChanged(_ id: String?) {
        live.set(\.frontApp, id)
        if let id, id != Bundle.main.bundleIdentifier { live.set(\.lastApp, id) }
        appChanged()
    }

    /// Stand aside, or come back, after the app in front or the list changed.
    func appChanged() {
        let off = live.frontApp.map { prefs.offApps.contains($0) } ?? false
        live.set(\.standingAside, off ? live.frontApp : nil)
        guard off != aside else { return }
        aside = off
        if off {   // let go of anything held, so nothing stays down in the app
            letGoOfExtras()
            for (held, _) in activeOutputs { finishHeld(held, now: CACurrentMediaTime()) }
            releaseCommand()
            motion.stop()
        }
        holdTime = 0; remX = 0; remY = 0; remV = 0
        anchor = CGEvent(source: nil)?.location ?? anchor; anchorGuessed = false
        updateFreeze()
        updateBadge()
        updateTicker()
    }

    /// The remap for a button: the most specific one wins. An app's own beats every-app
    /// ones, then a layer's own, then a controller's own.
    private func remap(_ trigger: Trigger, app: String?, source: String) -> Remap? {
        let id = layer(of: source).id
        var best: (score: Int, remap: Remap)?
        for r in prefs.remaps where r.from == trigger && (r.layer == nil || r.layer == id) && (r.app == nil || r.app == app)
                                    && (r.controller == nil || r.controller == source) {
            let score = (r.app != nil ? 4 : 0) + (r.layer != nil ? 2 : 0) + (r.controller != nil ? 1 : 0)
            if best == nil || score > best!.score { best = (score, r) }
        }
        return best?.remap
    }

    /// Switch a controller's layer (the one used last, if not said).
    func setLayer(_ index: Int, source: String? = nil) {
        let source = source ?? focus
        let count = max(1, prefs.layers.count)
        let i = ((index % count) + count) % count
        focus(on: source)
        guard i != layerIndex(of: source) else { return }
        layerIndexes[slot(source)] = i
        Stats.shared.add(.layerSwitches)
        releaseCommand()
        layerShown()
        restick(now: CACurrentMediaTime())
        onLayerChange?(layer, padsInUse > 0 && !prefs.linkLayers ? Prefs.controllerName(source) : nil)
    }

    /// The layer in view changed (switched, or another controller was picked up).
    private func layerShown() {
        releaseCommand()   // a ⌘Tab from the last layer or controller ends here
        shown = (layer.id, layer.stick)
        holdTime = 0; remX = 0; remY = 0; remV = 0
        live.set(\.layerIndex, layerIndex); live.set(\.action, layer.stick); live.set(\.layerName, layer.name)
        if action != .pointer {
            anchor = CGEvent(source: nil)?.location ?? .zero; anchorGuessed = false
        }
        updateFreeze()
        updateBadge()
        updateTicker()
    }
    /// The next layer the mode button steps to: the next one in the cycle, skipping
    /// layers that have their own button. From outside the cycle, back into it.
    var nextLayerIndex: Int { nextLayerIndex(of: focus) }
    func nextLayerIndex(of source: String) -> Int {
        let layers = prefs.layers, current = layerIndex(of: source)
        guard !layers.isEmpty else { return 0 }
        for offset in 1...layers.count {
            let i = (current + offset) % layers.count
            if layers[i].inCycle { return i }
        }
        return current
    }
    func nextLayer(source: String? = nil) { let s = source ?? focus; setLayer(nextLayerIndex(of: s), source: s) }

    /// Keep the live state right after layers are edited in Settings.
    func layersEdited() {
        // Moved or deleted: each controller stays on the layer it was on.
        let order = prefs.layers.map(\.id)
        if order != layerOrder {
            if !layerOrder.isEmpty {
                for k in [Prefs.proteusKey, "*", focus] + padKeys.values where layerIndexes[k] == nil { layerIndexes[k] = 0 }
                layerIndexes = layerIndexes.mapValues { i in
                    layerOrder.indices.contains(i) ? order.firstIndex(of: layerOrder[i]) ?? 0 : 0
                }
            }
            layerOrder = order
        }
        // The layer in use now does something else (or is another one): set the pointer lock
        // and badge up for it. Not for other edits, like typing its name.
        if shown?.id != layer.id || shown?.stick != layer.stick { layerShown() }
        live.set(\.layerIndex, layerIndex); live.set(\.action, layer.stick); live.set(\.layerName, layer.name)
        restick(now: CACurrentMediaTime())
        updateTicker()
    }
    /// Settings were reset or imported: pick all of it up at once.
    func settingsReplaced(reset: Bool = false) {
        letGoOfExtras()
        remapsEdited()
        layersEdited()
        appChanged()
        if reset { askedAboutGamepads = false }
        syncGamepads()
        updateFreeze()
        updateBadge()
        if live.gipOpen || padsInUse > 0 { prefs.addControllerDefaults() }   // or nothing would click
        if reset { askAboutGamepads() }
    }
    /// True while the settings window is open, so the live preview moves in pointer mode too.
    var previewing = false { didSet { updateTicker() } }

    // Buttons: when each Proteus key/button was last pressed and released, by its HID usage.
    private struct Press {
        var held = false, down = 0.0, up = 0.0
        var ours = false   // this press did something here, so apps don't get the system's copy
    }
    /// A button on one controller (by settings key: the Proteus, or a gamepad's name).
    private struct Held: Hashable { var source: String; var trigger: Trigger }
    private var presses: [Held: Press] = [:]
    private var heldEvents: [CGEvent] = []     // system copies waiting for a late Proteus report
    private var heldOutputButtons: [Int64] = [] // mouse buttons a remap is holding down (for drags)
    private var activeOutputs: [Held: Output] = [:] // what each held button did, so release matches press
    private var lastClick = (button: Int64(-1), time: 0.0, count: Int64(0), at: CGPoint.zero)

    // The extras a remap can turn on. All off unless someone chose them.
    /// Buttons with a second job for holding (Remap.hold), down but not yet a tap or a hold.
    private var undecided: [Held: (remap: Remap, work: DispatchWorkItem)] = [:]
    /// The key repeating while its button is held. One at a time, like a keyboard: the newest.
    private var repeating: (held: Held, timer: Timer)?
    /// Mouse buttons left down by drag lock, and the controller button that did it.
    private var locked: [Int64: Held] = [:]
    /// Slow mode: buttons holding it on, and the one whose press switched it on.
    private var slowHolds: Set<Held> = []
    private var slowBy: Held? { didSet { live.set(\.slowOn, slowBy != nil) } }
    /// How much of the usual speed the pointer and scrolling get right now.
    private var pace: Double { slowBy != nil || !slowHolds.isEmpty ? prefs.slowFactor : 1 }
    /// A repeat always ends by itself, so a controller that dies mid-press can't type forever.
    static let repeatLimit = 10.0   // seconds
    /// Buttons the app in front got itself (it was in "Turn off in these apps"): it gets their release too.
    private var passedDown: Set<Trigger> = []

    // Detect: the next Proteus press is handed to this instead of doing anything.
    private var learner: ((Trigger) -> Void)?
    private var learnTimeout: DispatchWorkItem?

    // Stick
    private var rawX = 0.0, rawY = 0.0, lastX = 0.0, lastY = 0.0
    private var lastMove = 0.0, lastReport = 0.0, reportInterval = 0.02
    private var holdTime = 0.0, remX = 0.0, remY = 0.0, remV = 0.0, lastTick = 0.0, lastPublish = 0.0
    private lazy var clock = FrameClock { [weak self] in self?.tick() }
    private let motion = ScrollMotion()

    // Pointer lock: in a scroll or volume layer the pointer stays put. macOS moves the
    // pointer before any app sees the event, so dropping events isn't enough: we put
    // it back where it was. Motion from another mouse or trackpad moves the anchor.
    private var anchor = CGPoint.zero
    // When we can't tell which device moved the pointer we guess by timing. A guess can
    // be wrong for the first few events of a stick push (the system's copy of the motion
    // can arrive before the Proteus's own report), so remember where the pointer was
    // before that motion began, and go back there if it turns out to be the Proteus's.
    private var guessStart = -100.0, guessLast = -100.0, guessFrom = CGPoint.zero, anchorGuessed = false
    private var lastActivity = -100.0   // last time the Proteus sent anything
    private var badgeAt = CGPoint(x: -1, y: -1), pointerMovedAt = 0.0
    private var badgeWaitsForProteus = false

    // The Proteus's mouse interfaces (when separate from its keyboard), and the ones
    // we're holding exclusively right now.
    private var pointerDevices: [IOHIDDevice] = []
    private var seized: [IOHIDDevice] = []
    private var warping = false

    // Controller (Xbox) mode: each dongle's last state, and the stick that's pushed furthest
    // (-1...1, y down, like the HID stick after normalising).
    private let gip = GIPController()
    private let pads = Gamepads()             // other gamepads (Xbox, PlayStation...), as an extra
    private var gipStarted = false
    private var gipStates: [UInt64: GIPState] = [:]
    private var gipStatus: [UInt64: GIPStatus] = [:]
    private var gipX = 0.0, gipY = 0.0, gipTilt = 0.0
    private var gipAct: StickAction?          // what that stick does, if it has its own job (nil: the layer's)
    private var gipPX = 0.0, gipPY = 0.0, gipPTilt = 0.0   // a stick set to always move the pointer
    private var gipPushed = -100.0            // last time the stick was past the dead zone
    private var jobBadgeAt = 0.0              // last time a stick's own scrolling showed the badge (0: hidden)
    private var jobBadgePoint = CGPoint.zero  // ...and where
    /// How far another mouse can nudge the pointer before the badge steps away (points):
    /// a bump leaves it, a real move takes it away at once.
    private let badgeNudge = 6.0
    private var pointerRem = CGPoint.zero     // sub-pixel pointer motion carried to the next frame
    private let gipPointerCurve = 2.0         // fine control near the center, fast at the edge

    // App switcher and Spaces layers: a firm flick is one step; holding repeats.
    private var stepKey: (horizontal: Bool, dir: Int)?
    private var stepArmed = true, nextRepeat = 0.0
    private var commandHeld = false, lastStep = 0.0
    /// Motion this soon after the stick moved is the stick's; anything later is another
    /// mouse or trackpad, which then moves the pointer right away (setting: "Other mice").
    private var stickActive: Double { max(0.015, prefs.yieldAfter) }

    // MARK: Setup

    /// Check permissions and connect whatever we're now allowed to. Safe to call often.
    /// `--args -demo YES`: show everything as set up and connected, with the stick pushed,
    /// for documentation screenshots. Nothing is read or sent.
    private let demo = UserDefaults.standard.bool(forKey: "demo")

    func refresh() {
        if demo {
            // Setup's steps: -demoNotAllowed YES, or -demoControl YES / -demoInput YES for just one.
            let d = UserDefaults.standard, all = !d.bool(forKey: "demoNotAllowed")
            let input = all || d.bool(forKey: "demoInput"), control = all || d.bool(forKey: "demoControl")
            live.set(\.inputMonitoring, input); live.set(\.accessibility, control)
            live.set(\.tapOn, control); live.set(\.hidOpen, input && Demo.hid && !d.bool(forKey: "demoRefused") && !d.bool(forKey: "demoBusy"))
            live.set(\.hidRefused, input && d.bool(forKey: "demoRefused")); live.set(\.hidBusy, input && d.bool(forKey: "demoBusy"))
            if Demo.pads || Demo.none {
                live.set(\.layerSource, Prefs.padKey("Xbox Wireless Controller"))
                live.set(\.gamepads, Demo.none ? [] : [GamepadInfo(id: 1 << 62, name: "Xbox Wireless Controller", battery: 2)])
                feed.set(\.stick, .zero); feed.set(\.speed, live.padsInUse ? 1240 : 0); feed.set(\.boost, live.padsInUse ? 1.6 : 1)
                feed.set(\.sticks, !live.padsInUse ? [] : [
                    LiveStick(id: "pad:Xbox Wireless Controller|L", controller: "Xbox Wireless Controller", left: true, point: CGPoint(x: 0.1, y: -0.8), job: nil),
                    LiveStick(id: "pad:Xbox Wireless Controller|R", controller: "Xbox Wireless Controller", left: false, point: CGPoint(x: 0, y: 0), job: nil)])
                return
            }
            if Demo.hid {
                live.set(\.usbProducts, [proteusHIDProduct])
                live.set(\.connected, live.hidOpen); live.set(\.hidConnected, live.hidOpen)
                live.set(\.heardInput, live.hidOpen); live.set(\.controllerActive, live.hidOpen)
            } else {   // as the Proteus ships, and on its USB cable too
                live.set(\.connected, true); live.set(\.heardInput, true); live.set(\.controllerActive, true)
                live.set(\.usbProducts, [proteusGIPProduct])
                live.set(\.gipOpen, true); live.set(\.gipLinked, true); live.set(\.gipBattery, 2)
                live.set(\.cable, .demo)
            }
            feed.set(\.stick, CGPoint(x: 0.18, y: -0.72)); feed.set(\.speed, 1240); feed.set(\.boost, 1.6)
            live.set(\.gamepads, Demo.hid ? [] : [GamepadInfo(id: 1 << 62, name: "Pro Controller", battery: 2)])
            if UserDefaults.standard.bool(forKey: "demoSticks") {
                feed.set(\.sticks, [
                    LiveStick(id: "proteus|L", controller: "Proteus", left: true, point: CGPoint(x: 0.1, y: -0.8), job: nil),
                    LiveStick(id: "pad:Pro Controller|L", controller: "Pro Controller", left: true, point: CGPoint(x: 0.5, y: 0.3), job: .pointer),
                    LiveStick(id: "pad:Pro Controller|R", controller: "Pro Controller", left: false, point: CGPoint(x: 0, y: 0.6), job: .scroll)])
            }
            return
        }
        let inputOK = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
        let control = ControlAccess.check(), axOK = control.on
        live.set(\.inputMonitoring, inputOK)
        live.set(\.usbProducts, Engine.byowaveUSBProducts())
        live.set(\.controllerActive, CACurrentMediaTime() - lastActivity < 60)
        live.set(\.karabinerRunning, NSWorkspace.shared.runningApplications.contains {
            $0.bundleIdentifier?.hasPrefix("org.pqrs.Karabiner") == true
        })
        live.set(\.accessibility, axOK)
        live.set(\.accessLimited, axOK && !control.everyApp)
        live.rememberProteus()
        if !gipStarted {   // neither needs a permission
            gipStarted = true
            startGIP()
            watchApps()
            ProteusCable.shared.onChange = { [weak self] info in self?.live.set(\.cable, info) }
            ProteusCable.shared.start()
        }
        syncGamepads()
        prefs.expireTraining()
        // A permission turned off in System Settings while we run: let go of what it gave
        // us, so turning it back on starts clean (and Setup can say what's missing).
        // (Allowed for only some apps, the tap hears nothing from the rest: that's no better.)
        let mayControl = axOK && control.everyApp
        if !mayControl, let t = tap {
            CFMachPortInvalidate(t)
            tap = nil
        }
        if !inputOK, let m = manager {
            releasePointer()
            IOHIDManagerUnscheduleFromRunLoop(m, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
            IOHIDManagerClose(m, IOOptionBits(kIOHIDOptionsTypeNone))
            manager = nil
            pointerDevices.removeAll()
            devices = 0
            releaseHeld { !$0.trigger.isGIP }
        }
        if !inputOK || !live.usbProducts.contains(proteusHIDProduct) { hidRefusals = 0; hidError = kIOReturnSuccess }   // plugged in again: start over
        if manager == nil, inputOK, hidRefusals < 2 { openHID() }
        live.set(\.hidRefused, hidRefusals >= 2)
        live.set(\.hidBusy, manager == nil && hidError != kIOReturnSuccess && hidError != kIOReturnNotPermitted)
        if tap == nil, mayControl { installTap() }
        if let tap, mayControl, !CGEvent.tapIsEnabled(tap: tap) { CGEvent.tapEnable(tap: tap, enable: true) }
        live.set(\.hidOpen, manager != nil)
        live.set(\.tapOn, tap != nil && mayControl)
        focusSomething()
        // Its display went to sleep or was unplugged, and the clock with it: start it on another.
        if clock.running, CACurrentMediaTime() - lastTick > 1 { restartClock() }
    }

    private func restartClock() {
        lastTick = CACurrentMediaTime()
        clock.start()
    }

    /// Displays were added, removed or rearranged, or the Mac woke up.
    func displaysChanged() {
        if clock.running { restartClock() }
        guard action != .pointer else { return }
        let here = CGEvent(source: nil)?.location ?? anchor   // where we hold the pointer may be gone
        anchor = Screens.clampToDisplays(here, from: here); anchorGuessed = false
        updateBadge()
    }

    /// The Mac is going to sleep: let go of everything, as the dongle may not come back the same.
    func willSleep() {
        releaseHeld { _ in true }
        releaseCommand()
        motion.stop()
    }

    /// Let go of buttons whose release will never arrive (unplugged, permission gone, asleep).
    private func releaseHeld(where match: (Held) -> Bool) {
        let now = CACurrentMediaTime()
        controllerOff(where: match)
        for (held, press) in presses where press.held && match(held) {
            button(held.trigger, down: false, now: now, source: held.source)
        }
        rawX = 0; rawY = 0
    }

    private func openHID() {
        let m = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerSetDeviceMatching(m, [kIOHIDVendorIDKey: byowaveVendor,
                                          kIOHIDProductIDKey: proteusHIDProduct] as CFDictionary)
        let me = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(m, { ctx, result, _, device in
            let engine = Unmanaged<Engine>.fromOpaque(ctx!).takeUnretainedValue()
            if result == kIOReturnNotPermitted { engine.hidWasRefused(); return }
            if Engine.isPointerOnly(device) { engine.pointerDevices.append(device) }
            engine.devices += 1
        }, me)
        IOHIDManagerRegisterDeviceRemovalCallback(m, { ctx, _, _, device in
            let engine = Unmanaged<Engine>.fromOpaque(ctx!).takeUnretainedValue()
            engine.pointerDevices.removeAll { $0 == device }
            engine.releasePointer()   // our hold on its mouse died with it; updateFreeze() takes what's left
            engine.devices = max(0, engine.devices - 1)
            // Controller mode's buttons share the Proteus's key but not this device.
            engine.releaseHeld { !$0.trigger.isGIP }
            engine.passedDown.removeAll()
        }, me)
        IOHIDManagerRegisterInputValueCallback(m, { ctx, _, _, value in
            Unmanaged<Engine>.fromOpaque(ctx!).takeUnretainedValue().hidValue(value)
        }, me)
        IOHIDManagerScheduleWithRunLoop(m, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        let result = IOHIDManagerOpen(m, IOOptionBits(kIOHIDOptionsTypeNone))
        if result == kIOReturnSuccess {
            manager = m
        } else {
            // Only a refusal needs a restart. Anything else (another app has it, say) can clear up
            // by itself, so go on trying, once a second.
            if result == kIOReturnNotPermitted { hidRefusals += 1 }
            if result != hidError { appLog.error("Can't open the Proteus in HID mode: 0x\(String(UInt32(bitPattern: result), radix: 16), privacy: .public)") }
            hidError = result
            IOHIDManagerUnscheduleFromRunLoop(m, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        }
    }

    /// Times macOS has turned us away from the dongle although Input Monitoring reads as on.
    /// It gets one more try with a new manager (the old one remembers the refusal); after
    /// that it takes a restart, which Setup offers.
    private var hidRefusals = 0
    private var hidError = kIOReturnSuccess   // the last one logged
    private func hidWasRefused() {
        DispatchQueue.main.async {   // not from inside the manager's own callback
            guard let m = self.manager else { return }
            self.hidRefusals += 1
            appLog.error("macOS refused the Proteus's HID device (\(self.hidRefusals, privacy: .public))")
            IOHIDManagerUnscheduleFromRunLoop(m, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
            IOHIDManagerClose(m, IOOptionBits(kIOHIDOptionsTypeNone))
            self.manager = nil
            self.pointerDevices.removeAll()
            self.devices = 0
        }
    }

    private func installTap() {
        let types: [CGEventType] = [.keyDown, .keyUp, .mouseMoved,
                                    .leftMouseDragged, .rightMouseDragged, .otherMouseDragged,
                                    .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp,
                                    .otherMouseDown, .otherMouseUp]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                        options: .defaultTap, eventsOfInterest: mask,
                                        callback: { _, type, event, ctx in
            Unmanaged<Engine>.fromOpaque(ctx!).takeUnretainedValue().filter(type, event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
        tap = t
    }

    // MARK: Proteus input (its own HID reports)

    private func hidValue(_ value: IOHIDValue) {
        let element = IOHIDValueGetElement(value)
        let page = IOHIDElementGetUsagePage(element), usage = IOHIDElementGetUsage(element)
        let v = IOHIDValueGetIntegerValue(value)
        let now = CACurrentMediaTime()
        if v != 0 {
            lastActivity = now
            if page == 0x01 { stickFocus(on: Prefs.proteusKey, now: now) }   // (a button takes focus itself)
            if badgeWaitsForProteus { badgeWaitsForProteus = false; pointerMovedAt = 0 }   // back on the Proteus
            if !live.heardInput { live.set(\.heardInput, true) }   // the controller is on
        }

        if page == 0x07 || page == 0x09 {   // a key or a mouse button
            guard Trigger.usable(page: page, usage: usage) else { return }
            button(Trigger(page: page, usage: usage), down: v != 0, now: now)
        } else if page == 0x01, usage == 0x30 || usage == 0x31 {   // X, Y movement
            let gap = now - lastReport
            if gap > 0.002 {
                if gap < 0.2 { reportInterval += (gap - reportInterval) * 0.2 }
                lastReport = now
            }
            let delta = Double(v)
            if usage == 0x30 { rawX = delta; lastX = now } else { rawY = delta; lastY = now }
            if v != 0 {
                lastMove = now
                if action != .pointer, prefs.lockPointer {
                    // We may have just guessed the start of this push was another mouse.
                    if anchorGuessed, now - guessStart < 0.05 { anchor = guessFrom; anchorGuessed = false; updateBadge() }
                    holdPointer()
                }
            }
            if abs(delta) > prefs.stickMax { prefs.stickMax = abs(delta) }   // learn full tilt
        }
    }

    // MARK: Controller (Xbox) mode

    private func startGIP() {
        gip.onState = { [weak self] id, state in self?.gipInput(id, state) }
        gip.onStatus = { [weak self] id, status in self?.gipStatusChanged(id, status) }
        gip.log = { appLog.notice("Proteus controller mode: \($0, privacy: .public)") }
        gip.start()
        // Other gamepads: always shown, used only when allowed. Their input feeds the same
        // pipeline under ids of their own; they don't count as a Proteus dongle.
        pads.onState = { [weak self] id, state in self?.gipInput(id, state, proteus: false) }
        pads.onRelease = { [weak self] id in self?.padReleased(id) }
        pads.onList = { [weak self] list in self?.padsChanged(list) }
        pads.log = { appLog.notice("Gamepad: \($0, privacy: .public)") }
        pads.start()
        syncGamepads()
    }

    private var askedAboutGamepads = false
    /// Other gamepads whose input is being used.
    private var padsInUse: Int { pads.inUse ? live.gamepads.count : 0 }

    /// Follow the setting (on, off, or ask). Called every refresh and when it changes.
    func syncGamepads() {
        pads.rescan()
        let use = prefs.gamepadUse == .on
        guard pads.inUse != use else { return }
        pads.inUse = use
        if use, !live.gamepads.isEmpty { prefs.addControllerDefaults() }
        focusSomething()
        updateFreeze()
    }

    /// Use the gamepads macOS supports, or leave them to games.
    func useGamepads(_ on: Bool) {
        prefs.gamepadUse = on ? .on : .off
        syncGamepads()
    }

    private var focusUsed = false   // some controller has been used since launch

    /// The windows and the menu follow the controller used last. Until one has been, follow
    /// one that's here: a Proteus that's working (or about to), then a gamepad in use. (Not
    /// after that: a controller napping shouldn't move the menu, the badge or the pointer
    /// over to another one by itself.)
    private func focusSomething() {
        guard !focusUsed else { return }
        let usb = live.usbProducts
        let proteus = devices > 0 || (gipDongles > 0 && !live.gipAsleep)
            || (usb.contains(proteusGIPProduct) && gipDongles == 0 && live.gipError == nil)
            || (usb.contains(proteusHIDProduct) && live.inputMonitoring && hidRefusals < 2)
        let here = (proteus ? [Prefs.proteusKey] : []) + (padsInUse > 0 ? live.gamepads.map { Prefs.padKey($0.name) } : [])
        if let first = here.first, !here.contains(focus) { focus(on: first); focusUsed = false }
    }

    private func padsChanged(_ list: [GamepadInfo]) {
        let grew = list.count > live.gamepads.count
        padKeys = Dictionary(list.map { ($0.id, Prefs.padKey($0.name)) }, uniquingKeysWith: { a, _ in a })
        live.set(\.gamepads, list)
        if pads.inUse, grew { prefs.addControllerDefaults() }
        focusSomething()
        warnAboutBatteries()
        updateFreeze()
        if grew { askAboutGamepads() }
    }

    /// Setup is open: it has its own "Use It" button, so don't pop a question over it.
    /// When it closes, askAboutGamepads() runs again.
    var holdGamepadQuestion = false

    /// The first time another gamepad shows up, ask whether to use it (once per launch at most).
    func askAboutGamepads() {
        guard !holdGamepadQuestion, prefs.gamepadUse == .ask, !askedAboutGamepads, let pad = live.gamepads.last else { return }
        askedAboutGamepads = true
        // Not DispatchQueue.main.async: a modal alert inside that holds up the main queue, and
        // with it all controller-mode input, so a pushed stick would run on until it's answered.
        RunLoop.main.perform(inModes: [.common]) { [weak self] in
            guard let self, !self.holdGamepadQuestion, self.prefs.gamepadUse == .ask,
                  self.live.gamepads.contains(where: { $0.id == pad.id }) else { self?.askedAboutGamepads = false; return }
            self.prefs.gamepadUse = GamepadPrompt.ask(name: pad.name) ? .on : .off
            self.syncGamepads()
        }
    }

    /// A gamepad went away or was turned off: let go of anything only it was holding.
    private func padReleased(_ id: UInt64) {
        guard gipStates[id] != nil else { return }
        deviceGone(id)
    }

    /// Let go of what only this device was holding. Another with the same key (a second
    /// dongle, or a gamepad of the same name) may still hold the same button or a drag lock.
    private func deviceGone(_ id: UInt64) {
        let source = key(id), before = buttons(of: source)
        gipStates[id] = nil
        let last = !gipStates.keys.contains { key($0) == source }
        let down = GIPState(buttons: buttons(of: source))
        // Before gipChanged, or a press that was still undecided would be sent as a tap.
        for (held, u) in undecided where held.source == source && held.trigger.isGIP
            && (last || GIPButton(rawValue: held.trigger.usage).map(down.pressed) != true) {
            u.work.cancel(); undecided[held] = nil
        }
        if last { controllerOff { $0.source == source && $0.trigger.isGIP } }
        gipChanged(source: source, buttonsBefore: before, now: CACurrentMediaTime())
    }

    /// A controller is gone or switched off: end what it started, slow mode included.
    private func controllerOff(where match: (Held) -> Bool) {
        letGoOfExtras(where: match)
        if let h = slowBy, match(h) { slowBy = nil }
    }

    private func gipStatusChanged(_ id: UInt64, _ status: GIPStatus?) {
        gipStatus[id] = status
        if status == nil || status?.open == false, gipStates[id] != nil {
            deviceGone(id)
        }
        let open = gipStatus.values.filter(\.open)
        // The controller switched off: its buttons came up by themselves, but not a drag lock.
        if status?.linked == false, !open.contains(where: { $0.linked == true }) {
            controllerOff { $0.source == Prefs.proteusKey && $0.trigger.isGIP }
        }
        gipDongles = open.count
        live.set(\.gipOpen, !open.isEmpty)
        live.set(\.gipLinked, open.contains { $0.linked == true })
        live.set(\.gipAsleep, !open.isEmpty && open.allSatisfy { $0.linked == false })
        live.set(\.gipBattery, open.first { $0.linked == true && $0.batteryType != 0 }?.batteryLevel)
        live.set(\.gipError, open.isEmpty ? gipStatus.values.compactMap(\.error).first : nil)
        warnAboutBatteries()
        if !open.isEmpty {
            prefs.addControllerDefaults()
            live.rememberProteus()
        }
    }

    private var warnedLow: Set<String> = []
    /// Say once that a controller in use is running low (off unless turned on in Indicator).
    /// It can say so again only after a charge: a level on the edge goes back and forth, and
    /// one that went to sleep comes back just as low.
    private func warnAboutBatteries() {
        let batteries = live.batteries
        warnedLow = warnedLow.filter { name in
            let same = batteries.filter { $0.name == name }
            return same.isEmpty || same.contains { $0.level < 2 && !$0.charging }
        }
        guard prefs.warnBattery else { return }
        for b in batteries where b.level == 0 && !b.charging && warnedLow.insert(b.name).inserted {
            HUD.shared.say("battery.25percent", "\(b.name) battery is low", for: 4)
        }
    }

    /// Which controller an input id is, for settings: a gamepad by name, else the Proteus.
    private func key(_ id: UInt64) -> String { padKeys[id] ?? Prefs.proteusKey }
    /// One controller's buttons, across every device with its key (two Proteus dongles,
    /// or two gamepads of the same name): a button is down while any of them holds it.
    private func buttons(of source: String) -> UInt32 {
        gipStates.reduce(0) { key($1.key) == source ? $0 | $1.value.buttons : $0 }
    }

    /// `proteus` is false for other gamepads: they drive the same pipeline, but don't
    /// count as the Proteus being on and responding.
    private func gipInput(_ id: UInt64, _ state: GIPState, proteus: Bool = true) {
        let old = gipStates[id]
        let source = key(id), buttonsBefore = buttons(of: source)
        gipStates[id] = state
        let now = CACurrentMediaTime()
        // The first report after power-on is just the resting state; after that, any
        // change means someone is using the controller.
        // A stick resting a little off center jitters; only a button or a real push counts.
        let used = old.map { $0.buttons != state.buttons } ?? false
            || [(state.leftX, state.leftY), (state.rightX, state.rightY)].contains { x, y in
                hypot(Double(x), Double(y)) / 32767 > prefs.gipDeadZone }
        if let old, old != state, used {
            if [(state.leftX, state.leftY), (state.rightX, state.rightY)].contains(where: { x, y in
                hypot(Double(x), Double(y)) / 32767 > prefs.gipDeadZone }) { stickFocus(on: source, now: now) }
            if badgeWaitsForProteus { badgeWaitsForProteus = false; pointerMovedAt = 0 }
            if proteus {
                lastActivity = now
                if !live.heardInput { live.set(\.heardInput, true) }
            }
        }
        gipChanged(source: source, buttonsBefore: buttonsBefore, now: now)
    }

    /// After a dongle's state changed or went away: press and release what changed across
    /// all dongles together (so one controller letting go doesn't release another's
    /// held button), and recompute the stick.
    private func gipChanged(source: String, buttonsBefore: UInt32, now: Double) {
        let before = GIPState(buttons: buttonsBefore), after = GIPState(buttons: buttons(of: source))
        for b in GIPButton.allCases where before.pressed(b) != after.pressed(b) {
            button(Trigger(gip: b), down: after.pressed(b), now: now, source: source)
        }
        restick(now: now)
    }

    /// Route the sticks: one with its own job (Controller → Sticks, per controller) does
    /// that whatever the layer; the others follow their own controller's layer. Sticks
    /// moving the pointer all do so together; of the rest, the one pushed furthest wins.
    private func restick(now: Double) {
        var other = (x: 0.0, y: 0.0, tilt: 0.0), pointer = (x: 0.0, y: 0.0, tilt: 0.0)
        var otherAct: StickAction?
        for (id, s) in gipStates {
            let source = key(id), jobs = prefs.jobs(source), follows = action(of: source)
            for (job, (x, y)) in [(jobs.left, (s.leftX, s.leftY)), (jobs.right, (s.rightX, s.rightY))] {
                let role = aside ? .pointer : job ?? follows
                let nx = Double(x) / 32767, ny = -Double(y) / 32767   // GIP: up is positive
                var v = (x: nx, y: ny, tilt: (nx * nx + ny * ny).squareRoot())
                if v.tilt > 1 { v = (v.x / v.tilt, v.y / v.tilt, 1) }
                if role == .pointer {
                    if v.tilt > pointer.tilt { pointer = v }
                } else if v.tilt > other.tilt {
                    other = v
                    if v.tilt > prefs.gipDeadZone { otherAct = role }
                }
            }
        }
        (gipX, gipY, gipTilt) = other
        (gipPX, gipPY, gipPTilt) = pointer
        if other.tilt > prefs.gipDeadZone { gipAct = otherAct }   // kept after letting go, so a scroll can glide out
        if max(gipTilt, gipPTilt) > prefs.gipDeadZone, !aside {
            gipPushed = now
            updateTicker()   // pointer layers only tick while the stick is pushed
        }
    }

    /// Pointer layers in controller mode: nothing moves the pointer but us. Dead zone,
    /// response curve, speed; posted as ordinary mouse motion (or a drag while a
    /// remapped click is held), kept on the displays.
    private func movePointer(_ nx: Double, _ ny: Double, dt: Double) {
        let tilt = (nx * nx + ny * ny).squareRoot()
        let dz = min(prefs.gipDeadZone, 0.9)
        guard tilt > dz else { pointerRem = .zero; return }
        let t = (min(tilt, 1) - dz) / (1 - dz)
        let speed = pow(t, gipPointerCurve) * prefs.gipPointerSpeed * pace
        pointerRem.x += nx / tilt * speed * dt
        pointerRem.y += ny / tilt * speed * dt
        let dx = pointerRem.x.rounded(.towardZero), dy = pointerRem.y.rounded(.towardZero)
        guard dx != 0 || dy != 0, let here = CGEvent(source: nil)?.location else { return }
        pointerRem.x -= dx; pointerRem.y -= dy
        let to = Screens.clampToDisplays(CGPoint(x: here.x + dx, y: here.y + dy), from: here)
        anchor = to; anchorGuessed = false   // we moved it, so this is where it's held now
        let held = heldOutputButtons.last
        let type: CGEventType = switch held {
        case nil: .mouseMoved
        case 0: .leftMouseDragged
        case 1: .rightMouseDragged
        default: .otherMouseDragged
        }
        guard let e = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: to,
                              mouseButton: CGMouseButton(rawValue: UInt32(held ?? 0)) ?? .left) else { return }
        if let held { e.setIntegerValueField(.mouseEventButtonNumber, value: held) }
        e.setIntegerValueField(.mouseEventDeltaX, value: Int64(to.x - here.x))   // for apps that read deltas
        e.setIntegerValueField(.mouseEventDeltaY, value: Int64(to.y - here.y))
        e.setIntegerValueField(.eventSourceUserData, value: proteusEventMarker)
        e.post(tap: .cghidEventTap)
    }

    // MARK: Buttons

    /// A button on a controller went down or up. `source` is which controller (its
    /// settings key); HID input is always the Proteus.
    private func button(_ trigger: Trigger, down: Bool, now: Double, source: String = Prefs.proteusKey) {
        let me = Held(source: source, trigger: trigger)
        var p = presses[me] ?? Press()
        guard p.held != down else { return }
        p.held = down
        if down {
            p.down = now
            p.ours = learner != nil || live.testing
                || (!aside && (prefs.isModeButton(trigger) || remap(trigger, app: live.frontApp, source: source) != nil))
        } else { p.up = now }
        presses[me] = p
        if down { focus(on: source) }   // this controller's layer is the one in play now
        live.set(\.held, Set(presses.filter(\.value.held).map(\.key.trigger)))
        // Release undoes whatever the press did, even if the layer, the app in front or the
        // settings changed in between.
        if !down {
            PressBadge.shared.released(trigger)
            holdToStop?.cancel()
            if let quick = undecided.removeValue(forKey: me) {   // let go in time: a tap
                quick.work.cancel()
                tap(quick.remap.to, by: me, now: now)
            }
            finishHeld(me, now: now)
            return
        }

        if let learn = learner {
            learner = nil; learnTimeout?.cancel(); live.set(\.learning, nil)
            report(trigger, "Detected", mapped: true, source: source)
            learn(trigger)
            return
        }
        // Testing (Buttons → Try it): show what the press would do, and do nothing.
        if live.testing {
            let (result, mapped) = describe(trigger, app: live.testingApp ?? live.frontApp, source: source)
            report(trigger, result, mapped: mapped, source: source)
            // The way out for someone whose controller is their only mouse.
            holdToStop?.cancel()
            let stop = DispatchWorkItem { [weak self] in self?.setTesting(false) }
            holdToStop = stop
            DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: stop)
            return
        }
        // An app in "Turn off in these apps" is in front: leave its buttons alone.
        if aside { return }

        // Another button is down that holds a layer or slow mode, but not for long enough to
        // count yet: pressing this one too says it's meant as a hold.
        for (other, u) in undecided where other.source == source {
            if let hold = u.remap.hold, hold.momentary, hold.kind == .slow || hold.kind == .layer { decideHold(other) }
        }

        let (result, mapped) = describe(trigger, app: live.frontApp, source: source)
        report(trigger, result, mapped: mapped, source: source)
        if prefs.isModeButton(trigger) {
            let next = nextLayerIndex(of: source)
            if prefs.behavior == .hold, prefs.layers.indices.contains(next) {   // next layer only while held
                activeOutputs[me] = Output(kind: .layer, layer: prefs.layers[next].id, momentary: true)
                holdLayer(next, by: me)
            } else {
                setLayer(next, source: source)
            }
            return
        }
        guard let r = remap(trigger, app: live.frontApp, source: source) else { return }
        Stats.shared.add(.buttonPresses)
        guard r.hold != nil else { begin(r.to, by: me, now: now); return }
        let work = DispatchWorkItem { [weak self] in self?.decideHold(me) }
        undecided[me] = (r, work)
        DispatchQueue.main.asyncAfter(deadline: .now() + prefs.holdTime, execute: work)
    }

    /// Start what a button does, for as long as it's held.
    private func begin(_ out: Output, by me: Held, now: Double) {
        if out.kind == .mouse {
            let b = Self.mouseButton(out)
            // Any press of a mouse button that drag lock left down lets go of it, and only that.
            if locked[b] != nil { unlock(b, now: now); return }
            // Another button may be holding it down already: then this one just joins in.
            let isDown = stillDown(out)
            if out.lock {
                locked[b] = me
                if !isDown { post(out, down: true, now: now) }
                HUD.shared.say("lock.fill", "\(Output.buttonName(out.button)) held")
                return
            }
            activeOutputs[me] = out
            if !isDown { post(out, down: true, now: now) }
            return
        }
        activeOutputs[me] = out
        switch out.kind {
        case .layer:
            guard let target = prefs.layers.firstIndex(where: { $0.id == out.layer }) else { return }
            if out.momentary { holdLayer(target, by: me) } else { setLayer(target, source: me.source) }
        case .slow:
            if out.momentary { slowHolds.insert(me) } else { switchSlow(by: me) }
        case .key, .action, .mouse:
            post(out, down: true, now: now)
            if out.kind == .key, out.repeats { startRepeating(out, by: me) }
        }
    }

    /// A quick press of a button that also has a job for holding. A layer or slow mode
    /// "while held" can't be tapped, so a tap switches to it.
    private func tap(_ out: Output, by me: Held, now: Double) {
        var out = out
        out.momentary = false; out.repeats = false
        begin(out, by: me, now: now)
        finishHeld(me, now: now)
    }

    /// Held long enough (or another button was pressed on top): do what holding does.
    private func decideHold(_ me: Held) {
        guard let u = undecided.removeValue(forKey: me), let hold = u.remap.hold else { return }
        u.work.cancel()
        report(me.trigger, inWords(hold), mapped: true, source: me.source)
        begin(hold, by: me, now: CACurrentMediaTime())
    }

    private func switchSlow(by me: Held?) {
        slowBy = slowBy == nil ? me : nil
        HUD.shared.say(slowBy != nil ? "tortoise.fill" : "hare.fill", slowBy != nil ? "Slow mode on" : "Slow mode off")
    }
    /// From the menu, for when the button that switched it on isn't handy.
    func endSlowMode() { if slowBy != nil { switchSlow(by: nil) } }

    /// Remaps were edited, imported or reset: end what no button could end any more.
    func remapsEdited() {
        // Slow mode, if nothing can switch it now. (A tap always switches, whatever the
        // remap says about "while held".)
        let canSwitch = prefs.remaps.contains { r in
            (r.to.kind == .slow && (!r.to.momentary || r.hold != nil)) || (r.hold?.kind == .slow && r.hold?.momentary == false)
        }
        if !canSwitch { endSlowMode() }
        // A drag lock whose button doesn't do that any more.
        for (b, held) in locked where !prefs.remaps.contains(where: { r in
            r.from == held.trigger && (r.controller == nil || r.controller == held.source)
                && [r.to, r.hold].contains { $0?.kind == .mouse && $0.map(Self.mouseButton) == b }
        }) { unlock(b, now: CACurrentMediaTime()) }
    }

    private static func mouseButton(_ out: Output) -> Int64 { Int64(max(1, min(32, out.button)) - 1) }

    /// Some held button (or a drag lock) is keeping this mouse button or key down. Only the
    /// last one to let go sends the release, so two buttons can share a click or a key.
    private func stillDown(_ out: Output) -> Bool {
        if out.kind == .mouse, locked[Self.mouseButton(out)] != nil { return true }
        return activeOutputs.values.contains { o in
            guard o.kind == out.kind else { return false }
            switch out.kind {
            case .mouse: return Self.mouseButton(o) == Self.mouseButton(out)
            case .key: return o.key == out.key && o.command == out.command && o.option == out.option
                && o.control == out.control && o.shift == out.shift
            default: return false
            }
        }
    }

    /// Let go of a mouse button that drag lock left down.
    private func unlock(_ b: Int64, now: Double) {
        guard locked.removeValue(forKey: b) != nil else { return }
        let out = Output(kind: .mouse, button: Int(b) + 1)
        if !stillDown(out) { post(out, down: false, now: now) }
    }

    /// Repeat a held key at the Mac's own key repeat speed. If key repeat is off in System
    /// Settings its delay is endless; this was asked for button by button, so still repeat.
    private func startRepeating(_ out: Output, by me: Held) {
        repeating?.timer.invalidate()
        let every = min(max(NSEvent.keyRepeatInterval, 0.03), 0.15)
        let start = Date().addingTimeInterval(min(max(NSEvent.keyRepeatDelay, 0.2), 1))
        let end = start.addingTimeInterval(Self.repeatLimit)
        let timer = Timer(fire: start, interval: every, repeats: true) { [weak self] t in
            guard let self, self.repeating?.held == me, self.activeOutputs[me] != nil, Date() < end else { t.invalidate(); return }
            self.sendKey(out, down: true, again: true)
        }
        RunLoop.main.add(timer, forMode: .common)
        repeating = (me, timer)
    }

    /// Let go of the extras: a press still waiting to be a tap or a hold is dropped (not
    /// sent), and a drag lock is let go. For when the controller goes away, the Mac sleeps,
    /// an app in "Turn off in these apps" comes to the front, or we quit.
    private func letGoOfExtras(where match: (Held) -> Bool = { _ in true }) {
        for (held, u) in undecided where match(held) { u.work.cancel(); undecided[held] = nil }
        for (b, held) in locked where match(held) { unlock(b, now: CACurrentMediaTime()) }
    }

    /// A layer for as long as a button is held.
    private func holdLayer(_ index: Int, by held: Held) {
        let s = slot(held.source)
        if holds[s] == nil { holdBase[s] = layer(of: held.source).id }
        holds[s, default: []].append((held, prefs.layers[index].id))
        setLayer(index, source: held.source)
    }

    /// Let go of it: back to the layer another button still holds, or the one from before.
    private func endHold(_ held: Held) {
        guard let (s, list) = holds.first(where: { $0.value.contains { $0.held == held } }),
              let i = list.firstIndex(where: { $0.held == held }) else { return }
        var rest = list
        rest.remove(at: i)
        holds[s] = rest.isEmpty ? nil : rest
        if !rest.isEmpty, i < rest.count { return }   // a newer one is still held: its layer stays
        let back = rest.last?.layer ?? holdBase.removeValue(forKey: s)
        setLayer(prefs.layers.firstIndex { $0.id == back } ?? 0, source: held.source)
    }

    private var testTimeout: DispatchWorkItem?, holdToStop: DispatchWorkItem?
    static let testingLasts = 60.0   // seconds
    /// Testing (Buttons → Try it). While it's on no button clicks, so it always ends by
    /// itself: someone with only the controller can't press Stop.
    func setTesting(_ on: Bool) {
        testTimeout?.cancel(); testTimeout = nil
        holdToStop?.cancel(); holdToStop = nil
        live.set(\.testing, on)
        guard on else { return }
        letGoOfExtras()
        let end = DispatchWorkItem { [weak self] in self?.setTesting(false) }
        testTimeout = end
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.testingLasts, execute: end)
    }

    /// What a press does in the current layer, in words.
    private func describe(_ trigger: Trigger, app: String?, source: String) -> (String, Bool) {
        if prefs.isModeButton(trigger) { return ("Mode button: switches layers", true) }
        if let r = remap(trigger, app: app, source: source) {
            guard let hold = r.hold else { return (inWords(r.to), true) }
            var quick = r.to
            quick.momentary = false; quick.repeats = false   // as tap() does it
            return ("\(inWords(quick)) · hold: \(inWords(hold))", true)
        }
        if trigger.page == 0x07 {
            return (prefs.blockUnmapped ? "Not remapped, blocked" : "Not remapped, types \(trigger.name)", false)
        }
        return ("Not remapped", false)
    }

    private func inWords(_ out: Output) -> String {
        switch out.kind {
        case .layer:
            let target = prefs.layers.first { $0.id == out.layer }?.name ?? "a layer"
            return out.momentary ? "\(target) while held" : "Go to \(target)"
        case .slow: return out.momentary ? "Slow while held" : "Slow mode on or off"
        default: return out.name
        }
    }

    private var pressCount = 0
    /// A button let go: undo whatever its press did, even if the layer or app changed since.
    private func finishHeld(_ held: Held, now: Double) {
        guard let out = activeOutputs.removeValue(forKey: held) else { return }
        if repeating?.held == held { repeating?.timer.invalidate(); repeating = nil }
        switch out.kind {
        case .layer: if out.momentary { endHold(held) }
        case .slow: slowHolds.remove(held)
        case .mouse, .key, .action: if !stillDown(out) { post(out, down: false, now: now) }
        }
    }

    /// Show a press and what it did on the Buttons page.
    private func report(_ trigger: Trigger, _ result: String, mapped: Bool, source: String) {
        pressCount += 1
        live.set(\.lastPress, LastPress(trigger: trigger, source: source, result: result, mapped: mapped, seq: pressCount))
        PressBadge.shared.pressed(trigger, result: result, mapped: mapped)
    }

    /// Hand the next Proteus button press to `done` (for Detect in Settings).
    func learn(id: UUID, _ done: @escaping (Trigger) -> Void) {
        letGoOfExtras()
        learner = done
        live.set(\.learning, id)
        learnTimeout?.cancel()
        let timeout = DispatchWorkItem { [weak self] in self?.cancelLearning() }
        learnTimeout = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 15, execute: timeout)
    }

    func cancelLearning() {
        learner = nil; learnTimeout?.cancel(); live.set(\.learning, nil)
    }

    // MARK: Remap output

    private func post(_ out: Output, down: Bool, now: Double) {
        let event: CGEvent?
        switch out.kind {
        case .mouse:
            let b = Self.mouseButton(out)
            let type: CGEventType = b == 0 ? (down ? .leftMouseDown : .leftMouseUp)
                : b == 1 ? (down ? .rightMouseDown : .rightMouseUp)
                : (down ? .otherMouseDown : .otherMouseUp)
            // While the pointer is held still, click exactly where it's held, even if a
            // push of the stick has nudged it for an instant before being put back.
            let locked = action != .pointer && prefs.lockPointer && warping
            if locked { holdPointer() }
            let at = locked ? anchor : CGEvent(source: nil)?.location ?? .zero
            event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: at,
                            mouseButton: CGMouseButton(rawValue: UInt32(b)) ?? .center)
            event?.setIntegerValueField(.mouseEventButtonNumber, value: b)
            if down {   // two quick presses in one spot (give or take a wobble) make a double-click
                let again = lastClick.button == b && now - lastClick.time < NSEvent.doubleClickInterval
                    && hypot(at.x - lastClick.at.x, at.y - lastClick.at.y) < 10
                lastClick = (b, now, again ? lastClick.count + 1 : 1, at)
                heldOutputButtons.append(b)
            } else {
                heldOutputButtons.removeAll { $0 == b }
            }
            event?.setIntegerValueField(.mouseEventClickState, value: lastClick.button == b ? lastClick.count : 1)
        case .layer, .slow:
            return
        case .action:
            if down { out.system.perform() }
            return
        case .key:
            sendKey(out, down: down)
            return
        }
        guard let event else { return }
        event.setIntegerValueField(.eventSourceUserData, value: proteusEventMarker)
        event.post(tap: .cghidEventTap)
    }

    /// A key like a keyboard sends it: modifiers down, key down ... key up, modifiers up.
    /// `again`: a repeat, with everything still down.
    private func sendKey(_ out: Output, down: Bool, again: Bool = false) {
        guard let code = Trigger.keyCodes[out.key] else { return }
        var flags: CGEventFlags = []
        if out.command { flags.insert(.maskCommand) }
        if out.option { flags.insert(.maskAlternate) }
        if out.control { flags.insert(.maskControl) }
        if out.shift { flags.insert(.maskShift) }
        if down, !again { Keys.modifiers(flags, down: true) }
        Keys.post(CGKeyCode(code), down: down, flags: flags, again: again)
        if !down { Keys.modifiers(flags, down: false) }
    }

    // MARK: Scrolling

    /// Some controller's stick has a job of its own (Controller → Sticks).
    private var stepAction = StickAction.appSwitcher   // which kind of stepping the stick is doing
    /// Other gamepads' ids, to their settings key (by name).
    private var padKeys: [UInt64: String] = [:]

    private func updateTicker() {
        if action != .scroll, gipAct != .scroll { motion.stop() }
        if action != .pointer || previewing || (!aside && max(gipTilt, gipPTilt) > prefs.gipDeadZone) {
            guard !clock.running else { return }
            lastTick = CACurrentMediaTime()
            clock.start()
        } else {
            // Only the clock lets go of ⌘ and winds a scroll down, so finish both first.
            releaseCommand()
            motion.stop()
            clock.stop()
            if !demo { feed.set(\.stick, .zero); feed.set(\.speed, 0); feed.set(\.boost, 1); feed.set(\.sticks, []) }
        }
    }

    private func tick() {
        let now = CACurrentMediaTime()
        let dt = min(0.05, now - lastTick)
        lastTick = now
        if action != .pointer, prefs.lockPointer, now - lastMove < stickActive { holdPointer() }
        // The badge steps aside while another mouse moves the pointer, and pops back
        // next to it once the pointer has been still for a moment.
        if action != .pointer, prefs.pointerBadge, let here = CGEvent(source: nil)?.location {
            if hypot(here.x - badgeAt.x, here.y - badgeAt.y) > badgeNudge {
                badgeAt = here; pointerMovedAt = now
                if prefs.badgeHidesOnMove { PointerBadge.shared.hide() }
                else { PointerBadge.shared.show(at: here, action: action) }   // follow the pointer
            } else if !PointerBadge.shared.visible, !badgeWaitsForProteus, now - pointerMovedAt > prefs.badgeReturn {
                PointerBadge.shared.show(at: here, action: action)
            }
        }
        // ⌘Tab: once the stick has rested a moment, let go of ⌘ to pick the app.
        if commandHeld, now - lastStep > 0.45, now - max(lastMove, gipPushed) > 0.15 { releaseCommand() }

        // The stick is "released" once reports stop arriving.
        let stale = max(0.035, reportInterval * 2.5)
        let full = max(1, prefs.stickMax)
        var nx = (now - lastX < stale ? rawX : 0) / full
        var ny = (now - lastY < stale ? rawY : 0) / full
        // Controller mode: an absolute stick, already -1...1. HID motion wins while it's arriving.
        let useGIP = gipDongles + padsInUse > 0 && nx == 0 && ny == 0
        var act = action   // what this stick does: the layer's, or its own job
        if useGIP {
            nx = gipX; ny = gipY
            if !aside, let job = gipAct { act = job }   // its job, or its own controller's layer
        }
        // A stick held still sends nothing new, but it's still pushed.
        if useGIP, max(gipTilt, gipPTilt) > prefs.gipDeadZone { gipPushed = now }
        // The stick set to always move the pointer.
        if useGIP, !aside, gipPTilt > prefs.gipDeadZone { movePointer(gipPX, gipPY, dt: dt) }
        // A stick scrolling (or on volume) by its own setting, outside such a layer: show
        // the badge by the pointer while it works, and put it away soon after.
        if useGIP, !aside, act != action, act != .pointer, action == .pointer, prefs.pointerBadge {
            let here = CGEvent(source: nil)?.location ?? jobBadgePoint
            if gipTilt > prefs.gipDeadZone {   // scrolling: by the pointer, wherever it goes
                jobBadgeAt = now; jobBadgePoint = here
                PointerBadge.shared.show(at: here, action: act)
            } else if jobBadgeAt > 0, now - jobBadgeAt > 0.8
                        || hypot(here.x - jobBadgePoint.x, here.y - jobBadgePoint.y) > badgeNudge {
                // Done scrolling, or the pointer has moved off (the other stick, or a mouse).
                jobBadgeAt = 0
                PointerBadge.shared.hide()
            }
        }
        let tilt = (nx * nx + ny * ny).squareRoot()
        if tilt > 1 { nx /= tilt; ny /= tilt }
        if act == .pointer {
            if useGIP, !aside, gipTilt > prefs.gipDeadZone { movePointer(nx, ny, dt: dt) }
            // Nothing left to do in a pointer layer once the sticks are centered.
            if !previewing, aside || max(gipTilt, gipPTilt) <= prefs.gipDeadZone { updateTicker(); return }
        } else if action == .pointer, !previewing, now - gipPushed > 2, motion.isIdle {
            updateTicker(); return   // a stick's own scrolling has had time to settle
        }

        var speed = 0.0, boost = 1.0, level = 0.0   // level: 0...1 of the curve, for the badge's ring
        var targetX = 0.0, targetY = 0.0   // scroll speed the stick asks for, px/s
        // An absolute stick rests a little off center, so it gets at least its own dead zone.
        let dz = min(useGIP ? prefs.gipDeadZone : prefs.deadZone, 0.9)
        if tilt > dz {
            let t = (min(tilt, 1) - dz) / (1 - dz)
            if prefs.boost, tilt >= prefs.boostThreshold { holdTime += dt } else { holdTime = max(0, holdTime - dt * 4) }
            if prefs.boost {
                let r = min(1, holdTime / max(0.1, prefs.boostRamp))
                boost = 1 + (prefs.maxBoost - 1) * r * r * (3 - 2 * r)   // smoothstep
            }
            level = pow(t, prefs.curve)
            if act == .scroll, pace < 1 { boost = 1; holdTime = 0 }   // slow mode: no speeding up
            speed = level * prefs.topSpeed * boost * (act == .scroll ? pace : 1)

            if act == .appSwitcher || act == .spaces {
                stepAction = act
                step(nx: nx, ny: ny, tilt: t, boost: boost, now: now)
                publishPreview(now, nx, ny, 0, boost)
                return
            }

            if act == .volume {
                // Up for louder, down for quieter; the further you push, the faster.
                let rate = pow(t, prefs.curve) * prefs.volumeRate / 100 * boost   // fraction per second
                speed = rate * 100
                if abs(ny) >= abs(nx) {
                    let change = (ny < 0 ? 1 : -1) * (prefs.reverse ? -1 : 1) * rate * dt
                    Stats.shared.add(.volumeSeconds, dt)
                    if let level = SystemVolume.get(), SystemVolume.set(level + Float(change)) {
                        let now = SystemVolume.get() ?? level
                        HUD.shared.showLevel(now)
                        PointerBadge.shared.level(Double(now), hot: false, toward: CGVector(dx: 0, dy: ny))
                    } else {
                        remV += change * 64   // fall back to 1/64 volume key steps
                        while abs(remV) >= 1 {
                            Media.volumeStep(up: remV > 0)
                            remV -= remV > 0 ? 1 : -1
                        }
                    }
                }
                publishPreview(now, nx, ny, speed, boost)
                return
            }

            var ux = prefs.horizontal ? nx : 0, uy = ny
            if prefs.horizontal, prefs.axisLock { if abs(uy) >= abs(ux) { ux = 0 } else { uy = 0 } }
            let len = (ux * ux + uy * uy).squareRoot()
            if act == .scroll, len > 0 {
                // Stick direction is the direction you travel through the page.
                let sign = prefs.reverse ? 1.0 : -1.0
                targetX = sign * ux / len * speed
                targetY = sign * uy / len * speed
            }
        } else {
            holdTime = 0
            stepArmed = true; stepKey = nil
            if act == .volume { PointerBadge.shared.level(0, hot: false) }
        }

        if act == .scroll {
            // Which way you travel through the page (whatever Reverse says): the opposite
            // of the scroll's sign. Deeper glow the further you push; orange with boost.
            PointerBadge.shared.level(level, hot: boost > 1.05, toward: CGVector(dx: -targetX, dy: -targetY))
            motion.smoothing = prefs.smoothing
            motion.style = prefs.scrollStyle
            motion.glide = prefs.glide
            motion.glideLength = prefs.glideLength
            motion.frame(targetX: targetX, targetY: targetY, dt: dt)
        }
        publishPreview(now, nx, ny, speed, boost)
    }

    private func publishPreview(_ now: Double, _ nx: Double, _ ny: Double, _ speed: Double, _ boost: Double) {
        guard previewing, live.pane == Pane.overview.rawValue, !demo, now - lastPublish > 1.0 / 30 else { return }
        lastPublish = now
        feed.set(\.stick, CGPoint(x: nx, y: ny)); feed.set(\.speed, speed); feed.set(\.boost, boost)
        feed.set(\.sticks, liveSticks())
    }

    /// Controller mode: each stick in use, raw, for the Overview. Two dongles (or two
    /// gamepads of one name) share a controller's settings, so they show as one: the
    /// further push wins. Gamepads always have two sticks. The Proteus reports two, but
    /// most builds have one thumbstick, so its right one shows once it has been pushed.
    private func liveSticks() -> [LiveStick] {
        var best: [String: LiveStick] = [:]
        for (id, s) in gipStates {
            let k = key(id), jobs = prefs.jobs(k)
            for (left, x, y) in [(true, s.leftX, s.leftY), (false, s.rightX, s.rightY)] {
                var p = CGPoint(x: Double(x) / 32767, y: -Double(y) / 32767)   // GIP: up is positive
                let tilt = hypot(p.x, p.y)
                if tilt > 1 { p = CGPoint(x: p.x / tilt, y: p.y / tilt) }
                if !left, padKeys[id] == nil {
                    if tilt > max(prefs.gipDeadZone, 0.3) { proteusRightSeen = true }
                    if !proteusRightSeen { continue }
                }
                let sid = k + (left ? "|L" : "|R")
                if let b = best[sid], hypot(b.point.x, b.point.y) >= hypot(p.x, p.y) { continue }
                best[sid] = LiveStick(id: sid, controller: Prefs.controllerName(k), left: left, point: p,
                                      job: (left ? jobs.left : jobs.right) ?? action(of: k))
            }
        }
        let rank = { (s: LiveStick) in (s.controller == "Proteus" ? 0 : 1, s.controller, s.left ? 0 : 1) }
        return best.values.sorted { rank($0) < rank($1) }
    }
    private var proteusRightSeen = false

    // MARK: App switcher and Spaces

    private func step(nx: Double, ny: Double, tilt: Double, boost: Double, now: Double) {
        // Ease off to re-arm, so each firm flick is exactly one step.
        guard tilt > 0.35 else { stepArmed = true; stepKey = nil; return }
        let horizontal = abs(nx) >= abs(ny)
        let dir = horizontal ? (nx > 0 ? 1 : -1) : (ny > 0 ? 1 : -1)   // y: down is +1
        if stepKey == nil || stepKey!.horizontal != horizontal || stepKey!.dir != dir {
            stepKey = (horizontal, dir); stepArmed = true
        }
        lastStep = now
        if stepArmed {
            stepArmed = false
            fireStep(horizontal: horizontal, dir: dir)
            nextRepeat = now + 0.4
            return
        }
        // Held past the edge: keep stepping, faster the further you push.
        let repeats = stepAction == .appSwitcher || horizontal   // Mission Control / Exposé fire once
        guard repeats, now >= nextRepeat else { return }
        fireStep(horizontal: horizontal, dir: dir)
        let rate = stepAction == .spaces ? 2.5 : (3 + 9 * tilt * tilt) * boost
        nextRepeat = now + 1 / rate
    }

    private func fireStep(horizontal: Bool, dir: Int) {
        Stats.shared.add(stepAction == .spaces ? .spaceSteps : .appSteps)
        switch (stepAction, horizontal) {
        case (.appSwitcher, true):
            if !commandHeld { Keys.modifiers(.maskCommand, down: true); commandHeld = true }
            Keys.post(Keys.tab, down: true, flags: dir > 0 ? .maskCommand : [.maskCommand, .maskShift])
            Keys.post(Keys.tab, down: false, flags: dir > 0 ? .maskCommand : [.maskCommand, .maskShift])
        case (.appSwitcher, false):
            guard !commandHeld else { return }   // the ⌘Tab switcher is open
            Keys.chord(Keys.grave, dir > 0 ? .maskCommand : [.maskCommand, .maskShift])
        case (.spaces, true):
            Keys.chord(dir > 0 ? Keys.right : Keys.left, .maskControl)
        case (.spaces, false):
            Keys.chord(dir < 0 ? Keys.up : Keys.down, .maskControl)
        default:
            break
        }
    }

    func releaseCommand() {
        guard commandHeld else { return }
        commandHeld = false
        Keys.modifiers(.maskCommand, down: false)
    }

    /// Freeze the Proteus's pointer in stick layers (if the lock is on); thaw it otherwise.
    /// Keep the pointer still in stick layers (see PointerFreeze.swift); let it go otherwise.
    func updateFreeze() {
        if action != .pointer, prefs.lockPointer, devices > 0 {
            if seizePointer() {
                if warping { WarpSuppression.release(); warping = false }
            } else if !warping {
                WarpSuppression.engage(); warping = true
            }
            live.set(\.pointerFrozen, !seized.isEmpty)
        } else {
            releasePointer()
            if warping { WarpSuppression.release(); warping = false }
            live.set(\.pointerFrozen, false)
        }
        // (Controller mode never moves the pointer by itself, so there's nothing to lock;
        // hiding it still applies.)
        if action != .pointer, prefs.hidePointer, devices + gipDongles + padsInUse > 0 { PointerVisibility.hide() } else { PointerVisibility.show() }
    }

    /// Let go of everything (on quit).
    func releaseAll() {
        // First what buttons are holding down: once we've quit, nothing else will release it.
        onLayerChange = nil   // (without announcing a layer on the way out)
        letGoOfExtras()
        for (held, _) in activeOutputs { finishHeld(held, now: CACurrentMediaTime()) }
        motion.stop()
        gip.stop()   // and leave the dongle unconfigured, as we found it
        pads.stop()
        releaseCommand()
        releasePointer()
        if warping { WarpSuppression.release(); warping = false }
        PointerVisibility.show()
    }

    /// Product IDs of the Byowave devices on USB: 6 dongle in HID mode, 5 dongle in
    /// Xbox (GIP) mode, 2 charger cable. Works even when there's no HID device to open.
    static func byowaveUSBProducts() -> Set<Int> {
        var found = Set<Int>()
        let match = IOServiceMatching("IOUSBHostDevice") as NSMutableDictionary
        match[kIOPropertyMatchKey] = ["idVendor": byowaveVendor]   // USB matching ignores a bare idVendor
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, match, &iterator) == KERN_SUCCESS else { return found }
        defer { IOObjectRelease(iterator) }
        while true {
            let service = IOIteratorNext(iterator)
            guard service != 0 else { break }
            if let pid = IORegistryEntryCreateCFProperty(service, "idProduct" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? Int { found.insert(pid) }
            IOObjectRelease(service)
        }
        return found
    }

    /// A mouse that isn't also a keyboard: macOS lets a normal app seize those.
    static func isPointerOnly(_ device: IOHIDDevice) -> Bool {
        let mouse = IOHIDDeviceConformsTo(device, 0x01, 0x02) || IOHIDDeviceConformsTo(device, 0x01, 0x01)
        let keys = IOHIDDeviceConformsTo(device, 0x01, 0x06) || IOHIDDeviceConformsTo(device, 0x01, 0x07)
        return mouse && !keys
    }

    /// Open the Proteus's mouse exclusively, so macOS gets no movement from it.
    private func seizePointer() -> Bool {
        if !seized.isEmpty { return true }
        let me = Unmanaged.passUnretained(self).toOpaque()
        for device in pointerDevices {
            let service = IOHIDDeviceGetService(device)
            guard service != 0, let d = IOHIDDeviceCreate(kCFAllocatorDefault, service) else { continue }
            IOHIDDeviceRegisterInputValueCallback(d, { ctx, _, _, value in
                Unmanaged<Engine>.fromOpaque(ctx!).takeUnretainedValue().hidValue(value)
            }, me)
            IOHIDDeviceScheduleWithRunLoop(d, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
            if IOHIDDeviceOpen(d, IOOptionBits(kIOHIDOptionsTypeSeizeDevice)) == kIOReturnSuccess {
                seized.append(d)
            } else {
                IOHIDDeviceUnscheduleFromRunLoop(d, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
            }
        }
        return !seized.isEmpty
    }

    private func releasePointer() {
        for d in seized {
            IOHIDDeviceClose(d, IOOptionBits(kIOHIDOptionsTypeSeizeDevice))
            IOHIDDeviceUnscheduleFromRunLoop(d, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        }
        seized.removeAll()
    }

    /// Put the pointer back at the anchor. With event suppression on, doing this on
    /// every movement keeps it completely still (no-op while the mouse is seized).
    private func holdPointer() {
        guard seized.isEmpty else { return }
        CGWarpMouseCursorPosition(anchor)
    }

    private func updateBadge() {
        if action != .pointer, prefs.pointerBadge {
            badgeAt = anchor
            PointerBadge.shared.show(at: anchor, action: action)
        } else {
            PointerBadge.shared.hide()
        }
    }

    // MARK: Event filter (everything the system delivers)

    private func filter(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return pass
        }
        if event.getIntegerValueField(.eventSourceUserData) == proteusEventMarker { return pass }
        let now = CACurrentMediaTime()

        switch type {
        case .keyDown, .keyUp,
             .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp, .otherMouseDown, .otherMouseUp:
            let trigger: Trigger?
            if type == .keyDown || type == .keyUp {
                trigger = Trigger.usageForKeyCode[event.getIntegerValueField(.keyboardEventKeycode)]
                    .map { Trigger(page: 0x07, usage: $0) }
            } else {
                trigger = Trigger(page: 0x09, usage: UInt32(event.getIntegerValueField(.mouseEventButtonNumber) + 1))
            }
            // Ask the event which device sent it. The Proteus's own key: ours for sure, at
            // any time (so an unmapped key never slips through after a pause). Another
            // keyboard or mouse: not ours, so it goes straight through without waiting.
            let sender = EventSender.isProteus(event)
            let isUp = [.keyUp, .leftMouseUp, .rightMouseUp, .otherMouseUp].contains(type)
            // An app got this press itself, so it gets the release, even if another app is in
            // front by now (a click on another window does that).
            if sender == true, isUp, let trigger, passedDown.remove(trigger) != nil { gotThrough(event); return pass }
            if sender == true, let trigger, claims(trigger, sure: true) { return nil }
            if sender == false, heldEvents.isEmpty { gotThrough(event); return pass }
            let claimed = trigger.map { claims($0) } ?? false
            // Keep order: while a key is held back, hold back the keys after it too.
            let mustQueue = !heldEvents.isEmpty && (type == .keyDown || type == .keyUp)
            guard claimed || mustQueue else {
                if sender == true, !isUp, let trigger { passedDown.insert(trigger) }
                gotThrough(event)
                return pass
            }
            if claimed, let trigger, isProteus(trigger, type, now) { return nil }
            // The system's copy can arrive a moment before the Proteus's own report.
            // Hold it briefly: if the report shows up it was the Proteus, otherwise replay it.
            if let copy = event.copy() {
                heldEvents.append(copy)
                if heldEvents.count == 1 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + holdDelay) { [weak self] in self?.replayHeldEvents() }
                }
            }
            return nil
        default:   // pointer motion
            // A stick's own scrolling put the badge up and you've moved your mouse clearly
            // away: it goes now (it comes back where you are if the stick keeps scrolling).
            if jobBadgeAt > 0, EventSender.isProteus(event) != true,
               hypot(event.location.x - jobBadgePoint.x, event.location.y - jobBadgePoint.y) > badgeNudge {
                jobBadgeAt = 0
                PointerBadge.shared.hide()
            }
            if action != .pointer {
                // Ask the event which device sent it; if it can't say, go by timing.
                let sender = EventSender.isProteus(event)
                if sender ?? (now - lastMove < stickActive) {   // the Proteus's: apps don't see it, pointer stays
                    if prefs.lockPointer { holdPointer() }
                    return nil
                }
                if prefs.lockPointer {   // a trackpad or mouse: let it move the pointer
                    if sender == nil {
                        if now - guessLast > 0.1 { guessStart = now; guessFrom = anchor }   // a new burst of motion
                        guessLast = now; anchorGuessed = true
                    } else {
                        anchorGuessed = false
                    }
                    anchor = event.location
                }
                pointerMovedAt = now
                if prefs.pointerBadge, prefs.badgeHidesOnMove,   // out of the way at once, past a nudge
                   hypot(event.location.x - badgeAt.x, event.location.y - badgeAt.y) > badgeNudge {
                    PointerBadge.shared.hide()
                    // You've switched to another mouse: stay hidden until the Proteus is used again.
                    if prefs.badgeWaitsForProteus { badgeWaitsForProteus = true }
                }
            }
            if type == .mouseMoved, let b = heldOutputButtons.last {    // a remapped click is held: drag
                event.type = b == 0 ? .leftMouseDragged : b == 1 ? .rightMouseDragged : .otherMouseDragged
                event.setIntegerValueField(.mouseEventButtonNumber, value: b)
            }
            return pass
        }
    }

    /// An event that wasn't ours is on its way to the apps. If it lets go of a mouse button
    /// that drag lock was holding down (a click with another mouse, say), the drag has ended.
    private func gotThrough(_ event: CGEvent) {
        guard [.leftMouseUp, .rightMouseUp, .otherMouseUp].contains(event.type) else { return }
        let b = event.getIntegerValueField(.mouseEventButtonNumber)
        if locked.removeValue(forKey: b) != nil { heldOutputButtons.removeAll { $0 == b } }
    }

    /// Buttons this app handles when they come from the Proteus.
    /// `sure`: the event says it came from the Proteus, so no need to have heard from it lately.
    private func claims(_ t: Trigger, sure: Bool = false) -> Bool {
        guard devices > 0, manager != nil else { return false }
        if live.learning != nil || live.testing { return true }
        if aside { return false }   // the app in front gets the Proteus's own keys and clicks
        // Usually its report came first and this press has been dealt with: go by that, even if
        // it changed the layer. If the system's copy got here first, by what it would do now.
        let now = CACurrentMediaTime()
        if let p = presses[Held(source: Prefs.proteusKey, trigger: t)],
           p.held || now - p.down < matchWindow || now - p.up < matchWindow {
            if p.ours { return true }
        } else if t == prefs.trigger || remap(t, app: live.frontApp, source: Prefs.proteusKey) != nil { return true }
        // "Block unmapped keys": every key the Proteus sends is ours, so nothing beeps.
        // Only while the Proteus is in use, so typing on the keyboard otherwise isn't delayed.
        return prefs.blockUnmapped && t.page == 0x07 && (sure || now - lastActivity < 2)
    }

    private func isProteus(_ t: Trigger, _ type: CGEventType, _ now: Double) -> Bool {
        guard let p = presses[Held(source: Prefs.proteusKey, trigger: t)] else { return false }
        let isUp = [.keyUp, .leftMouseUp, .rightMouseUp, .otherMouseUp].contains(type)
        return p.held || now - p.down < matchWindow || (isUp && now - p.up < matchWindow)
    }

    private func replayHeldEvents() {
        let now = CACurrentMediaTime()
        for e in heldEvents {
            let t: Trigger? = e.type == .keyDown || e.type == .keyUp
                ? Trigger.usageForKeyCode[e.getIntegerValueField(.keyboardEventKeycode)].map { Trigger(page: 0x07, usage: $0) }
                : Trigger(page: 0x09, usage: UInt32(e.getIntegerValueField(.mouseEventButtonNumber) + 1))
            if let t, claims(t), isProteus(t, e.type, now) { continue }
            gotThrough(e)
            e.setIntegerValueField(.eventSourceUserData, value: proteusEventMarker)
            e.post(tap: .cghidEventTap)
        }
        heldEvents.removeAll()
    }
}
