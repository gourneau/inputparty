// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// Settings (saved in UserDefaults) and live state shown in the windows.

import Foundation
import CoreGraphics

enum ButtonBehavior: String, CaseIterable {
    case toggle, hold
}

/// How a mode change is shown, besides the menu bar icon (which always changes).
enum Indicator: String, CaseIterable, Identifiable {
    case automatic, aurora, hud, iconOnly
    var id: String { rawValue }
    var title: String {
        switch self {
        case .automatic: "Automatic (Aurora Glass if installed)"
        case .aurora: "Aurora Glass"
        case .hud: "Pop-up badge"
        case .iconOnly: "Menu bar icon only"
        }
    }
}

/// Other gamepads (Xbox, PlayStation, Switch Pro...): ask the first time one connects, or not.
enum GamepadUse: String {
    case ask, on, off
}

/// Units for Stats distances.
enum StatsUnits: String, CaseIterable, Identifiable {
    case automatic, metric, us
    var id: String { rawValue }
    var title: String {
        switch self {
        case .automatic: "Automatic"
        case .metric: "Metric"
        case .us: "US"
        }
    }
}

enum HUDPlace: String, CaseIterable {
    case pointer, bottom
}

final class Prefs: ObservableObject {
    static let shared = Prefs()
    static let modeButtonID = UUID()   // identifies the mode button's Detect control
    static let gipModeButtonID = UUID()   // ...and the controller-mode one's
    private let d = UserDefaults.standard

    static let factory: [String: Any] = [
        "triggerPage": 0x07,     // the mode button of a Proteus in HID mode
        "triggerUsage": 0x08,    // E: what pressing the stick in sends by default
        "behavior": ButtonBehavior.toggle.rawValue,
        "topSpeed": 1500.0,      // pixels per second at full tilt, before boost
        "curve": 1.8,            // 1 = linear; higher = finer control near the center
        "deadZone": 0.08,        // fraction of full tilt that does nothing
        "horizontal": true,
        "axisLock": true,        // scroll along one axis at a time
        "reverse": false,
        "boost": true,
        "boostThreshold": 0.85,  // fraction of full tilt that counts as "full"
        "boostRamp": 1.5,        // seconds held at full tilt to reach max boost
        "maxBoost": 4.0,
        "stickMax": 8.0,         // largest per-report movement seen; learned automatically
        "indicator": Indicator.iconOnly.rawValue,
        "hudPlace": HUDPlace.pointer.rawValue,
        "volumeRate": 40.0,      // percent of the range per second at full tilt
        "linkLayers": false,     // each controller has its own layer; true: switching one switches all
        "blockUnmapped": true,   // HID mode: swallow Proteus keys that aren't remapped (no stray typing or beeps)
        "lockPointer": true,     // keep the pointer still in scroll and volume layers
        "pointerBadge": true,    // a small scroll badge next to the locked pointer
        "badgeSpeed": true,      // ...with a ring showing how fast you're scrolling (or the volume)
        "showPresses": true,     // pop up the button you press next to the pointer
        "pressColors": true,     // ...in Xbox colours (off: black and white, like the menu bar)
        "training": false,       // ...and say what each press did, to learn your layout
        "badgeHidesOnMove": true,  // hide it while another mouse moves the pointer
        "badgeReturn": 1.0,      // s the pointer must be still before the badge comes back
        "badgeWaitsForProteus": true,  // after another mouse moves, wait for the controller to be used
        "hidePointer": false,    // hide the pointer in stick layers
        "yieldAfter": 0.04,      // s: other mice take over once the stick has been still this long
        "smoothing": 0.06,       // seconds to ease scroll speed changes
        "scrollStyle": ScrollStyle.smooth.rawValue,   // how scroll events look to apps
        "glide": false,          // keep scrolling briefly after the stick is let go
        "glideLength": 0.45,     // how long the glide lasts (time constant, seconds)
        "keepStats": true,       // fun usage stats, stored only on this Mac
        "statsUnits": StatsUnits.automatic.rawValue,
        "checkUpdates": true,    // look for a newer release on GitHub once a day
        "sound": false,          // off by default
        "soundVolume": 0.5,
        // Gamepads, and the Proteus in gamepad (Xbox) mode
        "gipTriggerPage": Int(Trigger.gipPage),   // its mode button: the left stick click (L3)
        "gipTriggerUsage": Int(GIPButton.l3.rawValue),
        "gipPointerSpeed": 1600.0,   // pixels per second at full tilt in pointer layers
        "gipDeadZone": 0.12,         // fraction of full tilt; an absolute stick rests a little off center
        "gamepadUse": GamepadUse.ask.rawValue,   // gamepads macOS supports: ask when the first one connects
        "trainingUntil": 0.0,        // training mode turns itself off after this (seconds since 1970; 0 = it doesn't)
        "holdTime": 0.3,             // s: a button with a second job for holding counts as held after this long
        "slowFactor": 0.35,          // slow mode: this much of the usual pointer and scroll speed
        "warnBattery": false,        // pop up once when a controller's battery gets low
    ]

    @Published var trigger: Trigger {
        didSet {
            guard !loading else { return }
            d.set(Int(trigger.page), forKey: "triggerPage"); d.set(Int(trigger.usage), forKey: "triggerUsage")
            d.set(true, forKey: "triggerChosen")
        }
    }
    /// The mode button in controller (Xbox) mode. Separate from `trigger`, so the HID
    /// setting stays as it is and both work when both kinds of dongle are plugged in.
    @Published var gipTrigger: Trigger {
        didSet {
            guard !loading else { return }
            d.set(Int(gipTrigger.page), forKey: "gipTriggerPage"); d.set(Int(gipTrigger.usage), forKey: "gipTriggerUsage")
        }
    }
    @Published var gipPointerSpeed: Double { didSet { guard !loading else { return }; d.set(gipPointerSpeed, forKey: "gipPointerSpeed") } }
    @Published var gipDeadZone: Double { didSet { guard !loading else { return }; d.set(gipDeadZone, forKey: "gipDeadZone") } }
    @Published var gamepadUse: GamepadUse { didSet { guard !loading else { return }; d.set(gamepadUse.rawValue, forKey: "gamepadUse") } }

    func isModeButton(_ t: Trigger) -> Bool { t == trigger || t == gipTrigger }

    /// The first time a dongle works in controller mode, give its buttons the Mac
    /// defaults (Remap.controllerDefaults), unless controller buttons are already
    /// remapped. Only once, so removing them sticks. HID remaps are left alone.
    func addControllerDefaults() {
        guard !Demo.on, !d.bool(forKey: "gipDefaultsAdded") else { return }
        d.set(true, forKey: "gipDefaultsAdded")
        guard !remaps.contains(where: { $0.from?.isGIP == true }) else { return }
        remaps += Remap.controllerDefaults.map { var r = $0; r.id = UUID(); return r }
    }

    /// A and B still click and right-click, everywhere, as they come.
    var clicksWithAB: Bool {
        [(GIPButton.a, 1), (.b, 2)].allSatisfy { b, click in
            let all = remaps.filter { $0.from == Trigger(gip: b) }
            return all.count == 1 && all[0].layer == nil && all[0].app == nil && all[0].controller == nil
                && all[0].hold == nil && all[0].to.kind == .mouse && all[0].to.button == click
        }
    }

    /// Button remaps. Kept by "Restore defaults".
    @Published var remaps: [Remap] {
        didSet { guard !loading else { return }; if let data = try? JSONEncoder().encode(remaps) { d.set(data, forKey: "remaps") } }
    }
    /// Apps (bundle ids) where InputParty stands aside while they're in front.
    @Published var offApps: [String] {
        didSet {
            guard !loading else { return }
            if let data = try? JSONEncoder().encode(offApps) { d.set(data, forKey: "offApps") }
            Engine.shared.appChanged()
        }
    }
    @Published var behavior: ButtonBehavior { didSet { guard !loading else { return }; d.set(behavior.rawValue, forKey: "behavior") } }
    @Published var topSpeed: Double { didSet { guard !loading else { return }; d.set(topSpeed, forKey: "topSpeed") } }
    @Published var curve: Double { didSet { guard !loading else { return }; d.set(curve, forKey: "curve") } }
    @Published var deadZone: Double { didSet { guard !loading else { return }; d.set(deadZone, forKey: "deadZone") } }
    @Published var horizontal: Bool { didSet { guard !loading else { return }; d.set(horizontal, forKey: "horizontal") } }
    @Published var axisLock: Bool { didSet { guard !loading else { return }; d.set(axisLock, forKey: "axisLock") } }
    @Published var reverse: Bool { didSet { guard !loading else { return }; d.set(reverse, forKey: "reverse") } }
    @Published var boost: Bool { didSet { guard !loading else { return }; d.set(boost, forKey: "boost") } }
    @Published var boostThreshold: Double { didSet { guard !loading else { return }; d.set(boostThreshold, forKey: "boostThreshold") } }
    @Published var boostRamp: Double { didSet { guard !loading else { return }; d.set(boostRamp, forKey: "boostRamp") } }
    @Published var maxBoost: Double { didSet { guard !loading else { return }; d.set(maxBoost, forKey: "maxBoost") } }
    @Published var stickMax: Double { didSet { guard !loading else { return }; d.set(stickMax, forKey: "stickMax") } }
    @Published var indicator: Indicator { didSet { guard !loading else { return }; d.set(indicator.rawValue, forKey: "indicator") } }
    @Published var hudPlace: HUDPlace { didSet { guard !loading else { return }; d.set(hudPlace.rawValue, forKey: "hudPlace") } }
    /// The layers, in the order the mode button cycles through them.
    @Published var layers: [Layer] {
        didSet { guard !loading else { return }; if let data = try? JSONEncoder().encode(layers) { d.set(data, forKey: "layers") } }
    }
    @Published var volumeRate: Double { didSet { guard !loading else { return }; d.set(volumeRate, forKey: "volumeRate") } }
    @Published var smoothing: Double { didSet { guard !loading else { return }; d.set(smoothing, forKey: "smoothing") } }
    @Published var scrollStyle: ScrollStyle { didSet { guard !loading else { return }; d.set(scrollStyle.rawValue, forKey: "scrollStyle") } }
    @Published var glide: Bool { didSet { guard !loading else { return }; d.set(glide, forKey: "glide") } }
    @Published var glideLength: Double { didSet { guard !loading else { return }; d.set(glideLength, forKey: "glideLength") } }
    @Published var statsUnits: StatsUnits { didSet { guard !loading else { return }; d.set(statsUnits.rawValue, forKey: "statsUnits") } }
    @Published var keepStats: Bool { didSet { guard !loading else { return }; d.set(keepStats, forKey: "keepStats") } }
    @Published var checkUpdates: Bool { didSet { guard !loading else { return }; d.set(checkUpdates, forKey: "checkUpdates") } }
    @Published var linkLayers: Bool { didSet { guard !loading else { return }; d.set(linkLayers, forKey: "linkLayers") } }
    @Published var blockUnmapped: Bool { didSet { guard !loading else { return }; d.set(blockUnmapped, forKey: "blockUnmapped") } }
    @Published var lockPointer: Bool {
        didSet { guard !loading else { return }; d.set(lockPointer, forKey: "lockPointer"); Engine.shared.updateFreeze() }
    }
    @Published var yieldAfter: Double { didSet { guard !loading else { return }; d.set(yieldAfter, forKey: "yieldAfter") } }
    @Published var hidePointer: Bool {
        didSet { guard !loading else { return }; d.set(hidePointer, forKey: "hidePointer"); Engine.shared.updateFreeze() }
    }
    @Published var badgeHidesOnMove: Bool { didSet { guard !loading else { return }; d.set(badgeHidesOnMove, forKey: "badgeHidesOnMove") } }
    @Published var badgeWaitsForProteus: Bool { didSet { guard !loading else { return }; d.set(badgeWaitsForProteus, forKey: "badgeWaitsForProteus") } }
    @Published var badgeReturn: Double { didSet { guard !loading else { return }; d.set(badgeReturn, forKey: "badgeReturn") } }
    @Published var pointerBadge: Bool { didSet { guard !loading else { return }; d.set(pointerBadge, forKey: "pointerBadge") } }
    @Published var badgeSpeed: Bool { didSet { guard !loading else { return }; d.set(badgeSpeed, forKey: "badgeSpeed") } }
    @Published var showPresses: Bool { didSet { guard !loading else { return }; d.set(showPresses, forKey: "showPresses") } }
    @Published var pressColors: Bool { didSet { guard !loading else { return }; d.set(pressColors, forKey: "pressColors") } }
    @Published var training: Bool {
        didSet { guard !loading else { return }; d.set(training, forKey: "training"); trainingUntil = 0 }   // set by hand: no end
    }
    /// Each controller's sticks, by Prefs.controllerKey: "proteus", or a gamepad's name.
    @Published var stickJobs: [String: StickJobs] {
        didSet { guard !loading else { return }; if let data = try? JSONEncoder().encode(stickJobs) { d.set(data, forKey: "stickJobs") } }
    }
    static let proteusKey = "proteus"
    static func padKey(_ name: String) -> String { "pad:" + name }
    /// A controller's name, from its key.
    static func controllerName(_ key: String) -> String { key == proteusKey ? "Proteus" : String(key.dropFirst(4)) }
    /// Another remap for the same button in the same place comes first, so this one does nothing.
    func shadowed(_ r: Remap) -> Bool {
        guard let from = r.from else { return false }
        return remaps.first { $0.from == from && $0.layer == r.layer && $0.app == r.app && $0.controller == r.controller }?.id != r.id
    }

    func jobs(_ key: String) -> StickJobs { stickJobs[key] ?? StickJobs() }
    func setJobs(_ key: String, _ jobs: StickJobs) { stickJobs[key] = jobs.isEmpty ? nil : jobs }
    @Published var trainingUntil: Double { didSet { guard !loading else { return }; d.set(trainingUntil, forKey: "trainingUntil") } }
    /// Training mode for a while (Setup's "First week"), then it turns itself off.
    func train(for seconds: Double) {
        training = true
        trainingUntil = Date().timeIntervalSince1970 + seconds
    }
    /// Turn training mode off once its time is up. Called every second; cheap.
    func expireTraining() {
        if trainingUntil > 0, Date().timeIntervalSince1970 > trainingUntil { training = false }
    }
    @Published var holdTime: Double { didSet { guard !loading else { return }; d.set(holdTime, forKey: "holdTime") } }
    @Published var slowFactor: Double { didSet { guard !loading else { return }; d.set(slowFactor, forKey: "slowFactor") } }
    @Published var warnBattery: Bool { didSet { guard !loading else { return }; d.set(warnBattery, forKey: "warnBattery") } }
    @Published var sound: Bool { didSet { guard !loading else { return }; d.set(sound, forKey: "sound") } }
    @Published var soundVolume: Double { didSet { guard !loading else { return }; d.set(soundVolume, forKey: "soundVolume") } }

    private init() {
        d.register(defaults: Self.factory)
        trigger = .backspace; gipTrigger = .gipStickClick; gipPointerSpeed = 0; gipDeadZone = 0; gamepadUse = .ask; remaps = []; offApps = []; behavior = .toggle; indicator = .automatic; hudPlace = .pointer
        topSpeed = 0; curve = 0; deadZone = 0; horizontal = false; axisLock = false; reverse = false
        boost = false; boostThreshold = 0; boostRamp = 0; maxBoost = 0; stickMax = 0; sound = false
        soundVolume = 0; volumeRate = 0; layers = []; lockPointer = true; pointerBadge = true; badgeSpeed = true; showPresses = true; pressColors = true; training = false; trainingUntil = 0; stickJobs = [:]; badgeHidesOnMove = true; badgeReturn = 1; badgeWaitsForProteus = true; hidePointer = false; yieldAfter = 0; linkLayers = false; blockUnmapped = true; checkUpdates = true; keepStats = true; statsUnits = .automatic; smoothing = 0; scrollStyle = .trackpad; glide = false; glideLength = 0; holdTime = 0; slowFactor = 0; warnBattery = false
        load()
    }

    /// True while reading settings, so reading doesn't write them all back. (Writing them
    /// would freeze today's defaults in place and hide better defaults in later versions.)
    private var loading = false

    /// What each number can be: the same as its slider. A bad one (an edited or damaged
    /// settings file) is pulled into range rather than crashing or breaking the stick.
    private static let ranges: [String: ClosedRange<Double>] = [
        "topSpeed": 300...6000, "curve": 1...3.5, "deadZone": 0...0.4, "boostThreshold": 0.5...1, "boostRamp": 0.3...5,
        "maxBoost": 1.5...10, "volumeRate": 5...150, "smoothing": 0...0.2, "glideLength": 0.15...1.2, "badgeReturn": 0.1...3,
        "yieldAfter": 0.015...0.3, "soundVolume": 0.05...1, "gipPointerSpeed": 150...4000, "gipDeadZone": 0.03...0.35,
        "stickMax": 1...32767, "trainingUntil": 0...1e11, "holdTime": 0.15...1, "slowFactor": 0.1...0.8,
    ]
    private func number(_ key: String) -> Double {
        let v = d.double(forKey: key), range = Self.ranges[key]!
        return v.isFinite ? min(max(v, range.lowerBound), range.upperBound) : Self.factory[key] as? Double ?? range.lowerBound
    }

    private func savedTrigger(_ page: String, _ usage: String) -> Trigger? {
        guard let p = UInt32(exactly: d.integer(forKey: page)), let u = UInt32(exactly: d.integer(forKey: usage)) else { return nil }
        let t = Trigger(page: p, usage: u)
        return t.isGIP ? (GIPButton(rawValue: u) == nil ? nil : t) : Trigger.usable(page: p, usage: u) ? t : nil
    }

    /// Remaps one by one, so one this version can't read (from a newer version, say)
    /// doesn't take the rest with it.
    private static func readRemaps(_ json: Any) -> (good: [Remap], skipped: Int) {
        guard let list = json as? [Any] else { return ([], 1) }
        var dropped = 0, ids = Set<UUID>()
        let good = list.compactMap { item -> Remap? in
            guard var o = item as? [String: Any], let to = o["to"], readable(to) else { return nil }
            if o["id"] == nil { o["id"] = UUID().uuidString }
            // What holding it does, the same way: without that part, the tap still works.
            if let hold = o["hold"], !(hold is NSNull), !readable(hold) { o["hold"] = nil; dropped += 1 }
            guard var remap = read(Remap.self, o) else { return nil }
            if !ids.insert(remap.id).inserted { remap.id = UUID(); ids.insert(remap.id) }   // copied by hand
            return remap
        }
        return (good, list.count - good.count + dropped)
    }
    /// An output this version knows how to do. (Output reads tolerantly; an unknown kind or
    /// action would turn into something else.)
    private static func readable(_ json: Any) -> Bool {
        guard let out = json as? [String: Any] else { return false }
        let present = { (name: String) -> Any? in out[name].flatMap { $0 is NSNull ? nil : $0 } }
        var kind = Output.Kind.mouse
        if let raw = present("kind") {
            guard let known = (raw as? String).flatMap(Output.Kind.init(rawValue:)) else { return false }
            kind = known
        }
        if let raw = present("system"), (raw as? String).flatMap(SystemAction.init(rawValue:)) == nil { return false }
        if kind == .mouse, let raw = present("button"), !(1...32).contains(raw as? Int ?? 0) { return false }
        if kind == .key, let raw = present("key"), (raw as? UInt32).flatMap({ Trigger.keyCodes[$0] }) == nil { return false }
        return true
    }
    private static func read<T: Decodable>(_ type: T.Type, _ json: Any) -> T? {
        guard JSONSerialization.isValidJSONObject(json), let data = try? JSONSerialization.data(withJSONObject: json) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private func load() {
        loading = true
        defer { loading = Demo.on }   // the demo shares the real settings: never write to them
        // Settings from 1.2 and earlier named the mode key; carry it over once.
        let oldKeys: [String: Int] = ["forwardDelete": 0x4C, "f13": 0x68, "f14": 0x69, "f15": 0x6A,
                                      "f16": 0x6B, "f17": 0x6C, "f18": 0x6D, "f19": 0x6E]
        if let old = d.string(forKey: "toggleKey") {
            if let usage = oldKeys[old] { d.set(0x07, forKey: "triggerPage"); d.set(usage, forKey: "triggerUsage") }
            d.removeObject(forKey: "toggleKey")
        }
        trigger = savedTrigger("triggerPage", "triggerUsage") ?? .stickClick
        // 1.4 and earlier saved Backspace as if it were chosen. Unless someone picked a
        // button since, use the stick click (E), the new default.
        if trigger == .backspace, !d.bool(forKey: "triggerChosen") {
            d.removeObject(forKey: "triggerPage"); d.removeObject(forKey: "triggerUsage")
            trigger = .stickClick
        }
        gipTrigger = savedTrigger("gipTriggerPage", "gipTriggerUsage") ?? .gipStickClick
        gipPointerSpeed = number("gipPointerSpeed")
        gipDeadZone = number("gipDeadZone")
        gamepadUse = GamepadUse(rawValue: d.string(forKey: "gamepadUse") ?? "") ?? .ask
        remaps = d.data(forKey: "remaps").flatMap { try? JSONSerialization.jsonObject(with: $0) }.map { Self.readRemaps($0).good } ?? []
        // From before the app kept track (2.2 and earlier): a Proteus in HID mode shows in the
        // settings themselves. Only once, or a setup someone shared would count as having one.
        if !Demo.on, !d.bool(forKey: "hidSeenChecked") {
            d.set(true, forKey: "hidSeenChecked")
            if trigger != .stickClick || remaps.contains(where: { $0.from?.isGIP == false }) { d.set(true, forKey: "hidSeen") }
        }
        if Demo.on, !Demo.hid { remaps = remaps.filter { $0.from?.isGIP != false }; if remaps.isEmpty { remaps = Remap.controllerDefaults } }
        if Demo.on, remaps.isEmpty {   // sample remaps for documentation screenshots
            remaps = [Remap(from: Trigger(page: 7, usage: 0x1B), to: Output(kind: .mouse, button: 1)),
                      Remap(from: Trigger(page: 7, usage: 0x1C), to: Output(kind: .key, key: 0x07, command: true, control: true)),
                      Remap(from: Trigger(page: 7, usage: 0x2C), to: Output(kind: .action, system: .missionControl))]
        }
        offApps = d.data(forKey: "offApps").flatMap { try? JSONDecoder().decode([String].self, from: $0) } ?? []
        behavior = ButtonBehavior(rawValue: d.string(forKey: "behavior") ?? "") ?? .toggle
        indicator = Indicator(rawValue: d.string(forKey: "indicator") ?? "") ?? .iconOnly
        hudPlace = HUDPlace(rawValue: d.string(forKey: "hudPlace") ?? "") ?? .pointer
        topSpeed = number("topSpeed")
        curve = number("curve")
        deadZone = number("deadZone")
        // Up to 2.2 this one counted for scrolling with any controller. Now they each have
        // their own, so carry a raised one over, once.
        if !Demo.on, !d.bool(forKey: "deadZoneCarried") {
            d.set(true, forKey: "deadZoneCarried")
            if deadZone != Self.factory["deadZone"] as? Double, deadZone > gipDeadZone {
                gipDeadZone = min(deadZone, Self.ranges["gipDeadZone"]!.upperBound)
                d.set(gipDeadZone, forKey: "gipDeadZone")
            }
        }
        horizontal = d.bool(forKey: "horizontal")
        axisLock = d.bool(forKey: "axisLock")
        reverse = d.bool(forKey: "reverse")
        boost = d.bool(forKey: "boost")
        boostThreshold = number("boostThreshold")
        boostRamp = number("boostRamp")
        maxBoost = number("maxBoost")
        stickMax = number("stickMax")
        volumeRate = number("volumeRate")
        lockPointer = d.bool(forKey: "lockPointer")
        blockUnmapped = d.bool(forKey: "blockUnmapped")
        linkLayers = d.bool(forKey: "linkLayers")
        checkUpdates = d.bool(forKey: "checkUpdates")
        keepStats = d.bool(forKey: "keepStats")
        statsUnits = StatsUnits(rawValue: d.string(forKey: "statsUnits") ?? "") ?? .automatic
        smoothing = number("smoothing")
        scrollStyle = ScrollStyle(rawValue: d.string(forKey: "scrollStyle") ?? "") ?? .smooth
        glide = d.bool(forKey: "glide")
        glideLength = number("glideLength")
        pointerBadge = d.bool(forKey: "pointerBadge")
        trainingUntil = number("trainingUntil")
        stickJobs = d.data(forKey: "stickJobs").flatMap { try? JSONDecoder().decode([String: StickJobs].self, from: $0) } ?? [:]
        // 1.12 builds had one setting for every controller: it becomes the Proteus's.
        if let l = d.string(forKey: "leftStick"), let r = d.string(forKey: "rightStick") {
            let old = StickJobs(left: StickAction(rawValue: l), right: StickAction(rawValue: r))
            if !old.isEmpty, stickJobs[Self.proteusKey] == nil { stickJobs[Self.proteusKey] = old; d.set(try? JSONEncoder().encode(stickJobs), forKey: "stickJobs") }
            d.removeObject(forKey: "leftStick"); d.removeObject(forKey: "rightStick")
        }
        badgeSpeed = d.bool(forKey: "badgeSpeed")
        showPresses = d.bool(forKey: "showPresses")
        pressColors = d.bool(forKey: "pressColors")
        training = d.bool(forKey: "training")
        badgeHidesOnMove = d.bool(forKey: "badgeHidesOnMove")
        badgeReturn = number("badgeReturn")
        badgeWaitsForProteus = d.bool(forKey: "badgeWaitsForProteus")
        hidePointer = d.bool(forKey: "hidePointer")
        yieldAfter = number("yieldAfter")
        sound = d.bool(forKey: "sound")
        if let data = d.data(forKey: "layers"), let saved = try? JSONDecoder().decode([Layer].self, from: data), !saved.isEmpty {
            layers = saved
        } else {
            // First run, or settings from 1.3 and earlier: Pointer, then the one mode they had.
            let old = d.string(forKey: "stickAction") == "volume" ? StickAction.volume : .scroll
            layers = [Layer(name: "Pointer", stick: .pointer, sound: d.string(forKey: "soundPointer") ?? "Pop"),
                      Layer(name: old == .volume ? "Volume" : "Scroll", stick: old,
                            sound: d.string(forKey: "soundScroll") ?? "Tink")]
            // Save them now, so their IDs stay the same (a layer's own button points at its ID).
            if let data = try? JSONEncoder().encode(layers) { d.set(data, forKey: "layers") }
        }
        soundVolume = number("soundVolume")
        holdTime = number("holdTime")
        slowFactor = number("slowFactor")
        warnBattery = d.bool(forKey: "warnBattery")
    }

    /// Everything back to how a fresh install starts: settings, layers, remaps,
    /// the switch button and the learned stick range.
    func resetToFactory() {
        guard !Demo.on else { return }   // (it shares the real app's settings)
        let all = Array(Self.factory.keys) + ["layers", "remaps", "offApps", "stickJobs", "triggerChosen", "toggleKey", "stickAction",
                                              "soundScroll", "soundPointer", "trackpadStyle", "aurora", "reverse",
                                              "gipDefaultsAdded"]
        for key in all { d.removeObject(forKey: key) }
        load()
    }

    // MARK: Sharing settings

    /// About this Mac's own controllers, so not shared: the stick's range, and whether to use
    /// other gamepads (someone else's "not yet asked" would turn yours off).
    private static let notShared: Set<String> = ["stickMax", "gamepadUse"]

    /// Settings as JSON, to save and share.
    func exportData() -> Data? {
        var settings: [String: Any] = [:]
        for key in Self.factory.keys where !Self.notShared.contains(key) {
            if let value = d.object(forKey: key) { settings[key] = value }
        }
        var file: [String: Any] = ["app": "InputParty", "format": 2, "settings": settings,
                                   "gipDefaultsAdded": d.bool(forKey: "gipDefaultsAdded")]
        for (key, value) in [("layers", try? JSONEncoder().encode(layers)), ("remaps", try? JSONEncoder().encode(remaps)),
                             ("offApps", try? JSONEncoder().encode(offApps)),
                             ("stickJobs", try? JSONEncoder().encode(stickJobs))] {
            if let value, let json = try? JSONSerialization.jsonObject(with: value) { file[key] = json }
        }
        return try? JSONSerialization.data(withJSONObject: file, options: [.prettyPrinted, .sortedKeys])
    }

    /// Load settings exported from InputParty. Returns how many things in it couldn't be
    /// read and were left out, or nil if the file isn't one.
    func importData(_ data: Data) -> Int? {
        guard !Demo.on, let file = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              [file["app"], file["exportedBy"]].contains(where: { $0 as? String == "InputParty" }) else { return nil }
        var skipped = 0
        for (key, value) in settings(file) ?? [:] where Self.factory[key] != nil && !Self.notShared.contains(key) {
            // Only take values of the right kind. (load() keeps numbers in range.)
            let expected = Self.factory[key]!
            if (expected is String && value is String) || (expected is NSNumber && value is NSNumber) {
                d.set(value, forKey: key)
            } else { skipped += 1 }
        }
        // Saved by 2.2 or earlier, when one dead zone counted for every controller: see load().
        if (file["format"] as? Int ?? 1) < 2 { d.removeObject(forKey: "deadZoneCarried") }
        if let json = file["layers"] {
            let list = json as? [Any] ?? []
            var ids = Set<UUID>()
            let good = list.compactMap { item -> Layer? in
                guard var layer = Self.read(Layer.self, item) else { return nil }
                if !ids.insert(layer.id).inserted { layer.id = UUID(); ids.insert(layer.id) }
                // A stick job this version doesn't know becomes the pointer: keep the layer, but say so.
                if let stick = (item as? [String: Any])?["stick"], (stick as? String).flatMap(StickAction.init(rawValue:)) == nil { skipped += 1 }
                return layer
            }
            skipped += max(list.count - good.count, good.isEmpty ? 1 : 0)
            if !good.isEmpty { d.set(try? JSONEncoder().encode(good), forKey: "layers") }
        }
        if let json = file["remaps"] {
            let (good, bad) = Self.readRemaps(json)
            skipped += bad
            if json is [Any] {
                d.set(try? JSONEncoder().encode(good), forKey: "remaps")
                // The starting controller remaps: as in the file, so ones removed there stay
                // removed, and ones never there (an HID-only setup) are still added.
                d.set(file["gipDefaultsAdded"] as? Bool ?? false, forKey: "gipDefaultsAdded")
            }
        }
        if let json = file["offApps"] {
            if let apps = json as? [String] { d.set(try? JSONEncoder().encode(apps), forKey: "offApps") } else { skipped += 1 }
        }
        if let json = file["stickJobs"] {
            var jobs: [String: StickJobs] = [:]
            for (key, value) in json as? [String: Any] ?? [:] {
                guard let sides = value as? [String: Any] else { skipped += 1; continue }
                let side = { (name: String) -> StickAction? in
                    guard let raw = sides[name], !(raw is NSNull) else { return nil }
                    let action = (raw as? String).flatMap(StickAction.init(rawValue:))
                    if action == nil { skipped += 1 }
                    return action
                }
                jobs[key] = StickJobs(left: side("left"), right: side("right"))
            }
            d.set(try? JSONEncoder().encode(jobs), forKey: "stickJobs")
        }
        if settings(file)?["triggerUsage"] != nil { d.set(true, forKey: "triggerChosen") }
        load()
        return skipped
    }

    private func settings(_ file: [String: Any]) -> [String: Any]? { file["settings"] as? [String: Any] }
}

/// One stick of a controller in use, as the Overview shows it.
struct LiveStick: Equatable, Identifiable {
    var id: String          // controller key + side
    var controller: String  // "Proteus", or the gamepad's name
    var left: Bool
    var point: CGPoint      // -1...1 on each axis, y down
    var job: StickAction?   // its own job (Controller → Sticks), or nil: it follows the layer
}

/// A button press and what it did, shown live on the Buttons page.
struct LastPress: Equatable {
    var trigger: Trigger
    var source: String = Prefs.proteusKey   // which controller (Prefs.proteusKey or a gamepad's key)
    var result: String
    var mapped: Bool    // it did something (a remap, the mode button, Detect)
    var seq: Int        // counts presses, so pressing the same button again still flashes
}

/// `--args -demo YES`: everything as set up and connected, for screenshots; nothing is read
/// or sent. Which controllers: a Proteus and a Pro Controller, or -demoHID YES (the Proteus
/// in HID mode), -demoPads YES (only an Xbox controller), -demoNone YES (nothing).
enum Demo {
    static let on = UserDefaults.standard.bool(forKey: "demo")
    static let hid = on && UserDefaults.standard.bool(forKey: "demoHID")
    static let pads = on && UserDefaults.standard.bool(forKey: "demoPads")
    static let none = on && UserDefaults.standard.bool(forKey: "demoNone")
}

/// What the app is doing right now, for the menu bar icon and the windows.
final class Live: ObservableObject {
    static let shared = Live()
    @Published var layerSource = Prefs.proteusKey   // the controller whose layer is shown (used last)
    @Published var layerIndex = 0
    @Published var action = StickAction.pointer   // what the stick does in the current layer
    @Published var layerName = "Pointer"
    @Published var connected = false          // a dongle we can read, in either mode
    @Published var hidConnected = false       // ...in HID mode
    @Published var gipOpen = false            // ...in controller (Xbox) mode, opened and started
    @Published var gipLinked = false          // that dongle says a controller is connected to it
    @Published var gipBattery: Int?           // gamepad mode: the dongle's battery level, 0 (low) to 3 (full)
    @Published var cable: CableInfo?          // the controller on its USB cable: details, blocks, battery
    @Published var gipError: String?          // why a controller-mode dongle couldn't be opened
    @Published var gipAsleep = false          // controller-mode dongles all say no controller is connected
    @Published var inputMonitoring = false
    @Published var accessibility = false      // the permission to control the Mac (see ControlAccess)
    @Published var accessLimited = false      // ...only for some apps (macOS 27.3), which isn't enough
    // Input Monitoring is on, but the Proteus's dongle won't open:
    @Published var hidRefused = false         // ...macOS says no, until we restart
    @Published var hidBusy = false            // ...for another reason, like another app having it
    // Setup, while a permission is being given: which lists were opened, what a freshly
    // started copy sees, and what this one was restarted for.
    @Published var openedControlList = false
    @Published var openedInputList = false
    @Published var freshControl = false
    @Published var freshInput = false
    @Published var restartedFor: String?
    @Published var setupNews: String?         // "You're back, and … is on."
    @Published var hidOpen = false
    @Published var heardInput = false         // the Proteus itself (not just its dongle) has sent something
    @Published var controllerActive = false   // heard from the controller in the last minute
    @Published var usbProducts: Set<Int> = []  // Byowave USB devices plugged in (6 = dongle HID, 5 = dongle Xbox, 2 = charger)
    @Published var pointerFrozen = false    // the Proteus's pointer is frozen at the source
    @Published var karabinerRunning = false
    @Published var gamepads: [GamepadInfo] = []   // other gamepads macOS knows about, in use or not
    @Published var held: Set<Trigger> = []        // Proteus (and gamepad) buttons down right now
    @Published var lastPress: LastPress?          // the latest press and what it did, for the Buttons page
    @Published var testing = false                // Buttons → Try it: presses only show what they'd do
    @Published var slowOn = false                 // slow mode, switched on by a press
    @Published var permissionLost: String?        // a permission was turned off while running: what Setup says
    @Published var testingApp: String?            // ...as if this app were in front (the Buttons page's app filter)
    @Published var frontApp: String?              // bundle id of the app in front
    @Published var lastApp: String?               // ...and of the last one that wasn't InputParty
    @Published var standingAside: String?         // the app in front is in "Turn off in these apps": its id
    @Published var tapOn = false
    @Published var pane = UserDefaults.standard.string(forKey: "startPane") ?? "overview"   // Settings page shown
    @Published var learning: UUID?       // which Detect button is waiting for a press
    @Published var setupPage = UserDefaults.standard.integer(forKey: "setupPage")   // Setup: 0 permissions, 1 choices

    /// How the Proteus is talking to this Mac right now, for the mode badge.
    var modeName: String? {
        let gip = gipOpen, hid = hidConnected
        if gip && hid { return "Gamepad + HID mode" }
        if gip { return "Gamepad mode" }
        if hid { return "HID mode" }
        return nil
    }
    /// The Proteus is off or asleep: in gamepad mode its dongle says so. (In HID mode the
    /// dongle can't tell us, so there it's only "not heard yet": see waitingForInput.)
    var controllerAsleep: Bool {
        // Another gamepad is in use: something is working, so don't look asleep.
        !padsInUse && gipOpen && !hidConnected && gipAsleep
    }
    /// Only a Proteus in HID mode here, and nothing from it yet.
    var waitingForInput: Bool { hidConnected && !gipOpen && !padsInUse && !heardInput }

    /// A Proteus dongle in HID mode is plugged in: the one thing Input Monitoring is for.
    /// Everything else is read directly, and needs only the permission to control the Mac.
    var inputMonitoringNeeded: Bool { hidConnected || usbProducts.contains(proteusHIDProduct) }
    var hidBlocked: Bool { inputMonitoringNeeded && !hidOpen }
    /// Any part of a Proteus is plugged in.
    var proteusHere: Bool { connected || cable != nil || !usbProducts.isDisjoint(with: [proteusHIDProduct, proteusGIPProduct, proteusCableProduct]) }
    /// There has been a Proteus on this Mac, so its own settings are worth showing...
    var proteusSeen: Bool { proteusHere || hidSeen || (!Demo.on && (d.bool(forKey: "proteusSeen") || d.bool(forKey: "gipWorked"))) }
    /// ...and one in HID mode, which has a few settings nothing else needs.
    var hidSeen: Bool {
        if inputMonitoringNeeded { return true }
        if Demo.on { return false }
        return d.bool(forKey: "hidSeen")
    }
    /// Remember what's plugged in, for the two above.
    func rememberProteus() {
        guard !Demo.on, proteusHere else { return }
        if !d.bool(forKey: "proteusSeen") { d.set(true, forKey: "proteusSeen") }
        if inputMonitoringNeeded, !d.bool(forKey: "hidSeen") { d.set(true, forKey: "hidSeen") }
    }
    private var d: UserDefaults { .standard }

    /// A gamepad macOS supports is connected and InputParty is using it.
    var padsInUse: Bool { !gamepads.isEmpty && Prefs.shared.gamepadUse == .on }
    /// Everything allowed that what's connected needs. (With nothing connected, that's just the
    /// one permission. With another controller working, a Proteus still waiting for its own
    /// permission is shown as that, not as the whole app needing setup.)
    var ready: Bool { tapOn && !accessLimited && (!hidBlocked || gipOpen || padsInUse) }

    /// The Proteus was used last, or it's the only one here.
    private var onProteus: Bool { proteusHere && (!padsInUse || (connected && layerSource == Prefs.proteusKey)) }
    /// ...and it's in HID mode, where it has a mode button of its own. Everything else shares one.
    var onHID: Bool { inputMonitoringNeeded && !gipOpen && onProteus }
    var modeButton: Trigger { onHID ? Prefs.shared.trigger : Prefs.shared.gipTrigger }
    var modeButtonIsDefault: Bool { modeButton == (onHID ? .stickClick : .gipStickClick) }
    /// The stick that does the work, as you'd say it: most controllers have two.
    var stickName: String { onProteus ? "the stick" : "the left stick" }

    /// The controllers in use, by name.
    var namesInUse: [String] { (connected ? ["Proteus"] : []) + (padsInUse ? gamepads.map(\.name) : []) }

    /// Why using a controller would do nothing right now, in a few words, or nil if it would work.
    var trouble: String? {
        if !ready { return "Needs setup" }
        if connected || padsInUse { return nil }
        if usbProducts.contains(proteusGIPProduct) { return gipError == nil ? "Connecting to the Proteus…" : "Can't open the Proteus's dongle" }
        if inputMonitoringNeeded { return "Connecting to the Proteus…" }
        if let pad = gamepads.last { return "\(pad.name) connected, not in use" }
        if proteusHere { return "Proteus charging · plug in its dongle to use it" }
        return "No controller connected"
    }
    /// "Proteus and Pro Controller connected".
    var connectedText: String {
        let names = namesInUse
        if names == ["Proteus"] { return "Proteus connected" + (modeName.map { " · \($0)" } ?? "") }
        if names.count > 2 { return "\(names.count) controllers connected" }
        return names.joined(separator: " and ") + " connected"
    }
    /// Some controller's button presses reach us, so Detect works.
    var canDetect: Bool { ready && (connected || padsInUse) }

    /// The controllers in use that report a battery: 0 (low) to 3 (full).
    var batteries: [(name: String, level: Int, charging: Bool)] {
        var list: [(name: String, level: Int, charging: Bool)] = []
        if let level = gipBattery { list.append(("Proteus", level, cable?.battery != nil)) }
        if padsInUse { for pad in gamepads { if let level = pad.battery { list.append((pad.name, level, pad.charging)) } } }
        return list
    }
    /// "Proteus battery low", or nil.
    var lowBattery: String? { batteries.first { $0.level == 0 && !$0.charging }.map { "\($0.name) battery low" } }

    /// Assign only when different, so SwiftUI and the menu bar don't redraw for nothing.
    func set<T: Equatable>(_ path: ReferenceWritableKeyPath<Live, T>, _ value: T) {
        if self[keyPath: path] != value { self[keyPath: path] = value }
    }
}

/// Where the sticks are, up to 30 times a second. Apart from Live, so only the stick
/// preview redraws for it, not every page.
final class StickFeed: ObservableObject {
    static let shared = StickFeed()
    @Published var stick = CGPoint.zero   // -1...1 on each axis, y down
    @Published var sticks: [LiveStick] = []   // controller mode: every stick in use, raw
    @Published var speed = 0.0           // pixels per second
    @Published var boost = 1.0

    func set<T: Equatable>(_ path: ReferenceWritableKeyPath<StickFeed, T>, _ value: T) {
        if self[keyPath: path] != value { self[keyPath: path] = value }
    }
}
