// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// What macOS lets the app do, and getting through giving it: what the permission is called
// on this version of macOS, whether it's really on, and where Setup was if the app has to
// restart in the middle.

import ApplicationServices
import Foundation
import IOKit.hid

/// The permission to move the pointer, click, scroll and press keys: every controller needs
/// it. It was "Accessibility" for years. macOS 27 renamed it, and 27.3 replaced the switch
/// with a list where each app is allowed to control chosen apps, or all of them.
enum ControlAccess {
    enum Style: String { case accessibility, deviceControl, override }

    static let style: Style = {
        let d = UserDefaults.standard   // -demo YES -demoAccess override: how it looks on 27.3
        if d.bool(forKey: "demo"), let s = d.string(forKey: "demoAccess").flatMap(Style.init) { return s }
        if #available(macOS 27.3, *) { return .override }
        if #available(macOS 27.0, *) { return .deviceControl }
        return .accessibility
    }()

    /// What System Settings calls it here.
    static var name: String {
        switch style {
        case .accessibility: "Accessibility"
        case .deviceControl: "Device Control and Data Access"
        case .override: "System & App Protection Override"
        }
    }

    /// On at all, and (27.3 and later) on for every app. With only chosen apps allowed macOS
    /// still says "trusted", but other apps' events never reach us.
    static func check() -> (on: Bool, everyApp: Bool) {
        guard AXIsProcessTrusted() else { return (false, false) }
        guard let key = symbol("kAXTrustedCheckOptionTargetBundleIdentifier"),
              let all = symbol("kAXTrustedCheckTargetAllApplications") else { return (true, true) }
        return (true, AXIsProcessTrustedWithOptions([key: all] as CFDictionary))
    }

    /// Ask, which also puts the app where System Settings can offer it.
    static func request() {
        if style == .override { CGRequestPostEventAccess() }   // 27.3 lists it under "Recently Requested"
        else { _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary) }
    }

    /// New in 27.3, so looked up as we run: nil on anything older.
    private static func symbol(_ name: String) -> CFString? {
        dlsym(UnsafeMutableRawPointer(bitPattern: -2), name)?.assumingMemoryBound(to: CFString.self).pointee   // -2: RTLD_DEFAULT
    }
}

/// The permissions as a newly started app would see them. macOS can go on telling a running
/// app "no" after you've said yes, until it restarts, so Setup asks a fresh process: this
/// same program, which answers and exits before it becomes an app.
enum FreshAccess {
    private static let flag = "--check-access"
    private static let base: Int32 = 64   // so a crash or a plain error isn't taken for an answer

    static func answerIfAsked() {
        guard CommandLine.arguments.dropFirst().first == flag else { return }
        let input = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
        exit(base + (input ? 1 : 0) + (AXIsProcessTrusted() ? 2 : 0))
    }

    static func decode(_ code: Int32) -> (input: Bool, control: Bool)? {
        guard (base...base + 3).contains(code) else { return nil }
        return ((code - base) & 1 != 0, (code - base) & 2 != 0)
    }

    private static var asking = false
    /// Calls back on the main thread, or not at all if it couldn't be asked.
    static func ask(_ done: @escaping (_ input: Bool, _ control: Bool) -> Void) {
        guard !asking, let program = Bundle.main.executableURL else { return }
        asking = true
        let p = Process()
        p.executableURL = program
        p.arguments = [flag]
        p.terminationHandler = { p in
            let answer = p.terminationReason == .exit ? decode(p.terminationStatus) : nil
            DispatchQueue.main.async {
                asking = false
                if let answer { done(answer.input, answer.control) }
            }
        }
        do { try p.run() } catch { asking = false }
    }
}

/// Where Setup was, kept while its window is open. Turning on a permission can end with
/// macOS quitting and reopening the app, and Setup should then be right where it was.
struct SetupProgress: Equatable {
    var page = 0
    var input = false, control = false   // the permissions as they were, to say what changed

    private static let key = "setupProgress"

    static func load(_ d: UserDefaults = .standard) -> SetupProgress? {
        guard let s = d.dictionary(forKey: key) else { return nil }
        return SetupProgress(page: s["page"] as? Int == 1 ? 1 : 0, input: s["input"] as? Bool ?? false, control: s["control"] as? Bool ?? false)
    }
    func save(_ d: UserDefaults = .standard) { d.set(["page": page, "input": input, "control": control], forKey: Self.key) }
    static func clear(_ d: UserDefaults = .standard) { d.removeObject(forKey: key) }

    /// What to say on coming back: which permission came on. nil if neither did.
    func news(input nowInput: Bool, control nowControl: Bool) -> String? {
        let on = [!control && nowControl ? ControlAccess.name : nil, !input && nowInput ? "Input Monitoring" : nil].compactMap { $0 }
        return on.isEmpty ? nil : "You're back, and \(on.joined(separator: " and ")) \(on.count == 1 ? "is" : "are") on."
    }
}
