// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// Sending keys and shortcuts the way a keyboard does: modifier keys go down
// first and up last, so system shortcuts (⌘Tab, ⌃→, Mission Control) work.

import CoreGraphics

/// Tags events this app posts so its own event tap lets them through.
let proteusEventMarker: Int64 = 0x5052_4F54

enum Keys {
    static let tab: CGKeyCode = 48, grave: CGKeyCode = 50, f11: CGKeyCode = 103
    static let left: CGKeyCode = 123, right: CGKeyCode = 124, down: CGKeyCode = 125, up: CGKeyCode = 126
    private static let modifierKeys: [(CGEventFlags, CGKeyCode)] =
        [(.maskControl, 59), (.maskAlternate, 58), (.maskShift, 56), (.maskCommand, 55)]

    /// `again`: a repeat of a key that's still down, marked the way a keyboard marks them.
    static func post(_ code: CGKeyCode, down: Bool, flags: CGEventFlags, again: Bool = false) {
        guard let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down) else { return }
        // Keep what the key itself carries on a real keyboard: Fn on arrows, F keys, Home and
        // so on. Shortcuts like Show Desktop (F11) only match with it.
        e.flags = flags.union(e.flags.intersection([.maskSecondaryFn, .maskNumericPad]))
        e.setIntegerValueField(.eventSourceUserData, value: proteusEventMarker)
        if again { e.setIntegerValueField(.keyboardEventAutorepeat, value: 1) }
        e.post(tap: .cghidEventTap)
    }

    /// Press (or release) the modifier keys in `flags`.
    static func modifiers(_ flags: CGEventFlags, down: Bool) {
        var current: CGEventFlags = down ? [] : flags
        for (flag, code) in (down ? modifierKeys : modifierKeys.reversed()) where flags.contains(flag) {
            if down { current.insert(flag) } else { current.remove(flag) }
            post(code, down: down, flags: current)
        }
    }

    /// A whole shortcut: modifiers down, key down and up, modifiers up.
    static func chord(_ code: CGKeyCode, _ flags: CGEventFlags = []) {
        modifiers(flags, down: true)
        post(code, down: true, flags: flags)
        post(code, down: false, flags: flags)
        modifiers(flags, down: false)
    }
}

/// One-press system actions a button can trigger. They use macOS's default shortcuts.
enum SystemAction: String, Codable, CaseIterable, Identifiable {
    case missionControl, appExpose, showDesktop, nextSpace, previousSpace, lastApp, nextWindow
    var id: String { rawValue }
    var title: String {
        switch self {
        case .missionControl: "Mission Control"
        case .appExpose: "App Exposé (this app's windows)"
        case .showDesktop: "Show Desktop"
        case .nextSpace: "Next Space"
        case .previousSpace: "Previous Space"
        case .lastApp: "Last app (⌘Tab)"
        case .nextWindow: "Next window (⌘`)"
        }
    }
    func perform() {
        switch self {
        case .missionControl: Keys.chord(Keys.up, .maskControl)
        case .appExpose: Keys.chord(Keys.down, .maskControl)
        case .showDesktop: Keys.chord(Keys.f11)
        case .nextSpace: Keys.chord(Keys.right, .maskControl)
        case .previousSpace: Keys.chord(Keys.left, .maskControl)
        case .lastApp: Keys.chord(Keys.tab, .maskCommand)
        case .nextWindow: Keys.chord(Keys.grave, .maskCommand)
        }
    }
}
