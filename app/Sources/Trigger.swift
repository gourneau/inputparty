// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// The mode button: whatever key or mouse button the Proteus sends for it, as a
// HID usage. "Detect" in Settings fills this in from a real press, so it works
// with any Proteus mapping (the stick click included).
//
// In controller (Xbox) mode the buttons aren't HID usages at all; they get their own
// made-up page, 0xFF47 (after the GIP interface subclass), numbered by GIPButton.

import CoreGraphics
import Foundation

struct Trigger: Codable, Hashable {
    var page: UInt32    // 0x07 keyboard, 0x09 button (mouse), 0xFF47 controller (Xbox) mode
    var usage: UInt32

    init(page: UInt32, usage: UInt32) { self.page = page; self.usage = usage }
    init(gip button: GIPButton) { page = Trigger.gipPage; usage = button.rawValue }

    static let gipPage: UInt32 = 0xFF47
    var isGIP: Bool { page == Trigger.gipPage }
    /// The mode button in controller mode, out of the box: pressing the left stick in.
    static let gipStickClick = Trigger(gip: .l3)

    static let backspace = Trigger(page: 0x07, usage: 0x2A)
    /// What the Proteus sends when you press the stick in, out of the box.
    static let stickClick = Trigger(page: 0x07, usage: 0x08)   // E

    var isMouseButton: Bool { page == 0x09 }
    /// 0 = left, 1 = right, 2 = middle, 3... = extra buttons (CGEvent numbering).
    var mouseButton: Int64? { isMouseButton && usage >= 1 ? Int64(usage) - 1 : nil }
    var keyCode: Int64? { page == 0x07 ? Trigger.keyCodes[usage] : nil }

    /// Keys we can use: anything with a macOS key code. Modifier keys are left out.
    static func usable(page: UInt32, usage: UInt32) -> Bool {
        (page == 0x07 && keyCodes[usage] != nil) || (page == 0x09 && usage >= 1 && usage <= 32)
    }

    var name: String {
        if self == .stickClick { return "E (stick click)" }
        if isGIP { return GIPButton(rawValue: usage)?.name ?? "Controller button \(usage)" }
        if isMouseButton {
            switch usage {
            case 1: return "Left click"
            case 2: return "Right click"
            case 3: return "Middle click"
            default: return "Mouse button \(usage)"
            }
        }
        return Trigger.keyNames[usage] ?? String(format: "Key 0x%02X", usage)
    }

    static let usageForKeyCode: [Int64: UInt32] =
        Dictionary(keyCodes.map { ($1, $0) }, uniquingKeysWith: { a, _ in a })

    /// Keys offered as remap outputs, in keyboard order.
    static let keyChoices: [UInt32] = keyCodes.keys.sorted()

    // HID keyboard usage → macOS virtual key code.
    static let keyCodes: [UInt32: Int64] = {
        var m: [UInt32: Int64] = [:]
        let letters: [Int64] = [0, 11, 8, 2, 14, 3, 5, 4, 34, 38, 40, 37, 46, 45, 31, 35, 12, 15, 1, 17, 32, 9, 13, 7, 16, 6]
        for (i, code) in letters.enumerated() { m[0x04 + UInt32(i)] = code }          // a–z
        let digits: [Int64] = [18, 19, 20, 21, 23, 22, 26, 28, 25, 29]
        for (i, code) in digits.enumerated() { m[0x1E + UInt32(i)] = code }           // 1–9, 0
        let fkeys: [Int64] = [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111]
        for (i, code) in fkeys.enumerated() { m[0x3A + UInt32(i)] = code }            // F1–F12
        let f13up: [Int64] = [105, 107, 113, 106, 64, 79, 80, 90]
        for (i, code) in f13up.enumerated() { m[0x68 + UInt32(i)] = code }            // F13–F20
        let rest: [UInt32: Int64] = [
            0x28: 36, 0x29: 53, 0x2A: 51, 0x2B: 48, 0x2C: 49, 0x2D: 27, 0x2E: 24, 0x2F: 33,
            0x30: 30, 0x31: 42, 0x33: 41, 0x34: 39, 0x35: 50, 0x36: 43, 0x37: 47, 0x38: 44,
            0x49: 114, 0x4A: 115, 0x4B: 116, 0x4C: 117, 0x4D: 119, 0x4E: 121,
            0x4F: 124, 0x50: 123, 0x51: 125, 0x52: 126,
        ]
        m.merge(rest) { a, _ in a }
        return m
    }()

    static let keyNames: [UInt32: String] = {
        var n: [UInt32: String] = [:]
        for i in 0..<26 { n[0x04 + UInt32(i)] = String(UnicodeScalar(UInt8(65 + i))) }
        for i in 0..<9 { n[0x1E + UInt32(i)] = "\(i + 1)" }
        n[0x27] = "0"
        for i in 0..<12 { n[0x3A + UInt32(i)] = "F\(i + 1)" }
        for i in 0..<8 { n[0x68 + UInt32(i)] = "F\(i + 13)" }
        let rest: [UInt32: String] = [
            0x28: "Return", 0x29: "Escape", 0x2A: "Backspace", 0x2B: "Tab", 0x2C: "Space",
            0x2D: "-", 0x2E: "=", 0x2F: "[", 0x30: "]", 0x31: "\\", 0x33: ";", 0x34: "'",
            0x35: "`", 0x36: ",", 0x37: ".", 0x38: "/", 0x49: "Insert", 0x4A: "Home",
            0x4B: "Page Up", 0x4C: "Forward Delete", 0x4D: "End", 0x4E: "Page Down",
            0x4F: "Right Arrow", 0x50: "Left Arrow", 0x51: "Down Arrow", 0x52: "Up Arrow",
        ]
        n.merge(rest) { a, _ in a }
        return n
    }()
}

/// What a remapped Proteus button does.
struct Output: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable { case mouse, key, layer, action, slow }
    var kind: Kind = .mouse
    var button = 1                  // mouse button, 1 = left ... 32
    var key: UInt32 = 0x28          // HID keyboard usage (Return)
    var command = false, option = false, control = false, shift = false
    var layer: UUID?                // "go to layer"
    var momentary = false           // "go to layer" and "slow": only while the button is held
    var system: SystemAction = .missionControl   // "action"
    var repeats = false             // a key: repeat while the button is held, like a keyboard
    var lock = false                // a mouse button: stays down until the next press (drag lock)

    init(kind: Kind = .mouse, button: Int = 1, key: UInt32 = 0x28, command: Bool = false, option: Bool = false,
         control: Bool = false, shift: Bool = false, layer: UUID? = nil, momentary: Bool = false,
         system: SystemAction = .missionControl, repeats: Bool = false, lock: Bool = false) {
        self.kind = kind; self.button = button; self.key = key
        self.repeats = repeats; self.lock = lock
        self.command = command; self.option = option; self.control = control; self.shift = shift
        self.layer = layer; self.momentary = momentary; self.system = system
    }

    // Tolerant decoding, so settings saved by older versions still load.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = (try? c.decodeIfPresent(Kind.self, forKey: .kind)) ?? .mouse
        button = (try? c.decodeIfPresent(Int.self, forKey: .button)) ?? 1
        key = (try? c.decodeIfPresent(UInt32.self, forKey: .key)) ?? 0x28
        command = (try? c.decodeIfPresent(Bool.self, forKey: .command)) ?? false
        option = (try? c.decodeIfPresent(Bool.self, forKey: .option)) ?? false
        control = (try? c.decodeIfPresent(Bool.self, forKey: .control)) ?? false
        shift = (try? c.decodeIfPresent(Bool.self, forKey: .shift)) ?? false
        layer = try? c.decodeIfPresent(UUID.self, forKey: .layer)
        momentary = (try? c.decodeIfPresent(Bool.self, forKey: .momentary)) ?? false
        system = (try? c.decodeIfPresent(SystemAction.self, forKey: .system)) ?? .missionControl
        repeats = (try? c.decodeIfPresent(Bool.self, forKey: .repeats)) ?? false
        lock = (try? c.decodeIfPresent(Bool.self, forKey: .lock)) ?? false
    }

    /// The same output, minus options that belong to another kind.
    var tidied: Output {
        var o = self
        if kind != .key { o.repeats = false }
        if kind != .mouse { o.lock = false }
        return o
    }

    static func buttonName(_ n: Int) -> String {
        switch n {
        case 1: "Left click"
        case 2: "Right click"
        case 3: "Middle click"
        case 4: "Back (button 4)"
        case 5: "Forward (button 5)"
        default: "Mouse button \(n)"
        }
    }

    var name: String {
        switch kind {
        case .mouse: return Output.buttonName(button) + (lock ? " · drag lock" : "")
        case .key:
            let mods = (control ? "⌃" : "") + (option ? "⌥" : "") + (shift ? "⇧" : "") + (command ? "⌘" : "")
            return mods + (Trigger.keyNames[key] ?? "Key") + (repeats ? " · repeats" : "")
        case .layer:
            return "Go to layer"
        case .action:
            return system.title
        case .slow:
            return "Slow mode"
        }
    }
}

struct Remap: Codable, Identifiable, Equatable {
    var id = UUID()
    var from: Trigger?
    var to = Output()
    var layer: UUID?    // nil = every layer; a layer's own remap wins over an every-layer one
    var app: String?    // bundle id; nil = every app; an app's own remap wins over all of the above
    var controller: String?   // Prefs.proteusKey or Prefs.padKey(name); nil = every controller
    var hold: Output?   // held down, it does this instead, and `to` is for a quick tap; nil = no difference

    /// A Mac starting point for controller (Xbox) mode, where nothing is mapped by
    /// Byowave's configurator: A clicks, B right-clicks, the D-pad is the arrow keys and
    /// Menu is Return. (The left stick click switches layers; see Prefs.gipTrigger.)
    static let controllerDefaults: [Remap] = [
        Remap(from: Trigger(gip: .a), to: Output(kind: .mouse, button: 1)),
        Remap(from: Trigger(gip: .b), to: Output(kind: .mouse, button: 2)),
        Remap(from: Trigger(gip: .dpadUp), to: Output(kind: .key, key: 0x52)),
        Remap(from: Trigger(gip: .dpadDown), to: Output(kind: .key, key: 0x51)),
        Remap(from: Trigger(gip: .dpadLeft), to: Output(kind: .key, key: 0x50)),
        Remap(from: Trigger(gip: .dpadRight), to: Output(kind: .key, key: 0x4F)),
        Remap(from: Trigger(gip: .menu), to: Output(kind: .key, key: 0x28)),
    ]
}

/// What a two-stick controller's sticks do: nil follows the layer.
struct StickJobs: Codable, Equatable {
    var left: StickAction?
    var right: StickAction?
    var isEmpty: Bool { left == nil && right == nil }
    /// "Left: Pointer · Right: Scroll", or nil when both follow the layer.
    var summary: String? {
        isEmpty ? nil : "Left: \(left?.short ?? "Layer") · Right: \(right?.short ?? "Layer")"
    }
}

/// What the stick does in a layer.
enum StickAction: String, Codable, CaseIterable, Identifiable {
    case pointer, scroll, volume, appSwitcher, spaces
    var id: String { rawValue }
    var title: String {
        switch self {
        case .pointer: "Moves the pointer"
        case .scroll: "Scrolls"
        case .volume: "Changes the volume"
        case .appSwitcher: "Switches apps and windows"
        case .spaces: "Moves between Spaces"
        }
    }
    /// One word, for small places.
    var short: String {
        switch self {
        case .pointer: "Pointer"
        case .scroll: "Scroll"
        case .volume: "Volume"
        case .appSwitcher: "Apps"
        case .spaces: "Spaces"
        }
    }
    var symbol: String {
        switch self {
        case .pointer: "cursorarrow"
        case .scroll: "arrow.up.and.down"
        case .volume: "speaker.wave.2"
        case .appSwitcher: "macwindow.on.rectangle"
        case .spaces: "rectangle.split.3x1"
        }
    }
    /// What pushing the stick does, for the Layers page.
    var help: String? {
        switch self {
        case .appSwitcher: "Flick right or left to step through apps (⌘Tab); let go to pick one. Flick down or up for the next or previous window of the current app (⌘`)."
        case .spaces: "Flick right or left to change Space. Flick up for Mission Control, down for this app's windows."
        default: nil
        }
    }
}

/// A layer: what the stick does, its own remaps (see Remap.layer) and its sound.
struct Layer: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var stick: StickAction
    var sound = ""      // "" = none
    var inCycle = true  // the mode button steps through it; otherwise reach it with its own button

    init(name: String, stick: StickAction, sound: String = "", inCycle: Bool = true) {
        self.name = name; self.stick = stick; self.sound = sound; self.inCycle = inCycle
    }

    // Tolerant decoding, so layers saved by older versions still load.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decodeIfPresent(UUID.self, forKey: .id)) ?? UUID()
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? "Layer"
        stick = (try? c.decodeIfPresent(StickAction.self, forKey: .stick)) ?? .pointer
        sound = (try? c.decodeIfPresent(String.self, forKey: .sound)) ?? ""
        inCycle = (try? c.decodeIfPresent(Bool.self, forKey: .inCycle)) ?? true
    }
}
