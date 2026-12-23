// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// InputParty: a menu bar app that turns a game controller into a mouse, scroller and
// keyboard. See Engine.swift.

import AppKit
import ScreenCaptureKit
import Combine
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let engine = Engine.shared
    private let live = Live.shared
    private var settingsWindow: NSWindow?
    private var setupWindow: NSWindow?
    private var watchers = Set<AnyCancellable>()
    private var shownIcon: (action: StickAction, ready: Bool, asleep: Bool)?

    func applicationDidFinishLaunching(_ note: Notification) {
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        if Demo.on { start() } else { takeOver() }
    }

    /// Two copies at once would both act on every press: ask older ones to quit, and start
    /// once they have (they let go of held buttons and the dongle on the way out).
    private func takeOver(tries: Int = 0) {
        let me = NSRunningApplication.current
        let age = { (a: NSRunningApplication) in (a.launchDate ?? .distantPast, a.processIdentifier) }
        let older = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "com.gourneau.InputParty")
            .filter { $0.processIdentifier != me.processIdentifier && !$0.isTerminated && age($0) < age(me) }
        guard !older.isEmpty else { start(); return }
        if tries == 0 { older.forEach { $0.terminate() } }
        guard tries < 100 else {
            let a = NSAlert()
            a.messageText = "InputParty is already running"
            a.informativeText = "The other copy didn't quit, so this one will. Quit it from its menu bar icon, then open this one again."
            NSApp.activate()
            a.runModal()
            NSApp.terminate(nil)
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { self.takeOver(tries: tries + 1) }
    }

    private func start() {
        let d = UserDefaults.standard
        live.restartedFor = Demo.on ? d.string(forKey: "demoRestartedFor") : d.string(forKey: "restartedFor")
        if !Demo.on { d.removeObject(forKey: "restartedFor") }
        engine.onLayerChange = { layer, controller in Feedback.layerChanged(layer, controller: controller) }
        engine.layersEdited()
        live.objectWillChange
            .sink { [weak self] in DispatchQueue.main.async { self?.updateIcon() } }
            .store(in: &watchers)
        Prefs.shared.$layers
            .sink { [weak self] _ in DispatchQueue.main.async { self?.engine.layersEdited(); self?.updateIcon() } }
            .store(in: &watchers)
        Prefs.shared.$remaps
            .sink { [weak self] _ in DispatchQueue.main.async { self?.engine.remapsEdited() } }
            .store(in: &watchers)

        WarpSuppression.release()   // in case the app stopped mid-scroll last time
        engine.refresh()
        updateIcon()
        // Permissions get granted in System Settings while we run, and the dongle
        // comes and goes, so keep checking.
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.engine.refresh(); self?.checkPermissions() }
        RunLoop.main.add(timer, forMode: .common)

        // Displays come and go (and get rearranged); keep our windows on a screen.
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            self?.engine.displaysChanged()
            for w in [self?.settingsWindow, self?.setupWindow].compactMap({ $0 }) where w.isVisible {
                Screens.keepOnScreen(w)
            }
        }

        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in self?.engine.willSleep() }
        for woke in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            workspace.addObserver(forName: woke, object: nil, queue: .main) { [weak self] _ in self?.engine.displaysChanged() }
        }

        // `--args -updateSelfTest YES` runs check → download → install, for testing the updater.
        if UserDefaults.standard.bool(forKey: "updateSelfTest") {
            Updater.shared.$state
                .sink { state in
                    switch state {
                    case .available: DispatchQueue.main.async { Updater.shared.download() }
                    case .downloaded: DispatchQueue.main.async { Updater.shared.installAndRelaunch() }
                    default: break
                    }
                }
                .store(in: &watchers)
            Updater.shared.check(userAsked: true)
        } else {
            Updater.shared.check(userAsked: false)
        }
        let daily = Timer(timeInterval: 3600, repeats: true) { _ in Updater.shared.check(userAsked: false) }
        RunLoop.main.add(daily, forMode: .common)

        if UserDefaults.standard.string(forKey: "startPane") != nil { showSettings() }
        // `--args -demo YES -previewPress YES`: pop up a held press of A by the pointer (for screenshots).
        if Demo.on, UserDefaults.standard.bool(forKey: "previewPress") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                PressBadge.shared.pressed(Trigger(gip: .a), result: "Left click", mapped: true)
            }
        }
        // `--args -demo YES -previewPermission below`: the icon to drag into System Settings (or right, left).
        if Demo.on, let side = UserDefaults.standard.string(forKey: "previewPermission") {
            PermissionHelper.shared.preview(side)
        }
        // `--args -demo YES -previewScroll 0.7`: the scroll badge by the pointer, scrolling
        // down at that much of full speed (over 0.9 shows boost).
        let scrollPreview = UserDefaults.standard.double(forKey: "previewScroll")
        if Demo.on, scrollPreview > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                PointerBadge.shared.show(at: CGEvent(source: nil)?.location ?? .zero, action: .scroll)
                PointerBadge.shared.level(scrollPreview, hot: scrollPreview > 0.9, toward: CGVector(dx: 0, dy: 1))
            }
        }
        // `--args -demo YES -snapshot <folder>`: after a moment, draw each of the app's
        // windows into <folder> as PNGs, then quit. The app draws itself, so this needs no
        // Screen Recording permission (for docs and checking layouts).
        if Demo.on, let folder = UserDefaults.standard.string(forKey: "snapshot") {
            // -snapshotGlass YES: as they look on screen, glass and all, with the app in front
            // for a moment (for docs). Also needs no permission: they're the app's own windows.
            let glass = UserDefaults.standard.bool(forKey: "snapshotGlass")
            if glass { NSApp.activate(ignoringOtherApps: true) }
            DispatchQueue.main.asyncAfter(deadline: .now() + UserDefaults.standard.double(forKey: "snapshotDelay") + 2) {
                Task { @MainActor in
                    if glass { await Snapshot.asSeen(to: URL(fileURLWithPath: folder)) }
                    else { Snapshot.windows(to: URL(fileURLWithPath: folder)) }
                    NSApp.terminate(nil)
                }
            }
        }
        // Setup opens the first time, whenever a permission that's needed is missing, and
        // where it was if the app restarted in the middle of it.
        permissions = (live.inputMonitoring, live.accessibility && !live.accessLimited)
        inputWasMissing = live.inputMonitoringNeeded && !live.inputMonitoring
        wasLimited = live.accessLimited
        let missing = !permissions.access || inputWasMissing
        let firstTime = !Demo.on && !d.bool(forKey: "setupSeen")
        let resume = Demo.on ? nil : SetupProgress.load()
        if let resume {
            live.setupNews = resume.news(input: working.input, control: working.control)
            live.setupPage = missing || live.setupNews != nil ? 0 : resume.page
        }
        let open = { [weak self] in
            if missing || firstTime || resume != nil || d.bool(forKey: "showSetup") { self?.showSetup() }
            if !Demo.on { d.set(true, forKey: "setupSeen") }
        }
        if !Demo.on, !d.bool(forKey: "updateSelfTest"), AppFolder.shouldOffer {
            // From Downloads, say: move to Applications before Setup, as the permission is for where
            // it stays. The engine is already running, so a controller that works can answer this.
            // (Not DispatchQueue.main.async: see askAboutGamepads.)
            askingToMove = true
            engine.holdGamepadQuestion = true
            RunLoop.main.perform(inModes: [.common]) { [weak self] in
                guard let self, !AppFolder.offerToMove() else { return }   // moved: this copy is about to quit
                self.askingToMove = false
                self.engine.holdGamepadQuestion = false
                open()
                self.engine.askAboutGamepads()   // (waits if Setup opened)
            }
        } else { open() }
        if Demo.on, d.bool(forKey: "demoResumed") {
            live.setupNews = SetupProgress().news(input: live.inputMonitoring && Demo.hid, control: live.accessibility)
        }
        live.$setupPage.dropFirst()
            .sink { [weak self] _ in DispatchQueue.main.async { self?.keepSetupProgress() } }
            .store(in: &watchers)
    }

    private var askingToMove = false

    /// What each permission is for works, not only reads as on.
    private var working: (input: Bool, control: Bool) { (live.inputMonitoringNeeded && live.hidOpen, live.tapOn) }

    /// While Setup is open, remember where it is and what worked when it opened, in case the
    /// app restarts: then it can say what has come on since.
    private func keepSetupProgress() {
        guard !Demo.on, setupWindow?.isVisible == true else { return }
        let now = SetupProgress(page: live.setupPage, input: working.input && keptProgress?.input ?? true,
                                control: working.control && keptProgress?.control ?? true)
        if now != keptProgress { now.save(); keptProgress = now }
    }
    private var keptProgress: SetupProgress?

    func applicationDidResignActive(_ note: Notification) { engine.cancelLearning() }

    private var quitting = false   // Setup's window going away then isn't you closing it

    func applicationWillTerminate(_ note: Notification) {
        quitting = true
        Stats.shared.flush()
        engine.releaseAll()   // never leave ⌘ held, the mouse seized, or the pointer hidden
    }

    /// Look for a newer release: when asked, or once a day if allowed.
    @objc func checkForUpdates() {
        Updater.shared.check(userAsked: true)
        showSettings(pane: "general")
    }

    @objc private func openUpdates() { showSettings(pane: "general") }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        live.ready && setupWindow?.isVisible != true ? showSettings() : showSetup()
        return false
    }

    /// Permissions as last seen, to notice one being turned off while we run.
    private var permissions = (input: false, access: false)

    private var inputWasMissing = false, askedForInput = false
    private var lostInput = false    // what live.permissionLost is about: Input Monitoring, or control
    private var wasLimited = false
    private var ticks = 0

    /// Every second. A permission went away (someone turned it off in System Settings, or
    /// macOS reset it) and controllers stop working: say so in Setup, once each time.
    private func checkPermissions() {
        guard !askingToMove else { return }
        let now = (input: live.inputMonitoring, access: live.accessibility && !live.accessLimited)
        let needsInput = live.inputMonitoringNeeded
        // The restart did it: from here on, turning it off is news again.
        if live.restartedFor == "control" && live.tapOn || live.restartedFor == "input" && live.hidConnected { live.restartedFor = nil }
        if permissions.access && !now.access {
            // After a restart that didn't help, Setup says to take the app out of the list and add it again.
            if live.restartedFor == "control" { live.openedControlList = true }
            else {
                live.permissionLost = live.accessibility
                    ? "InputParty is now allowed to control only some apps, so your controller won't work in the others. Allow all of them below."
                    : "\(ControlAccess.name) was turned off, so InputParty can't move the pointer, click or type. Turn it back on below. If you meant to, you can quit InputParty instead."
                lostInput = false
                live.setupPage = 0
                showSetup()
            }
        } else if permissions.input && !now.input && needsInput {
            if live.restartedFor == "input" { live.openedInputList = true }
            else {
                live.permissionLost = "Input Monitoring was turned off, so InputParty can't read your Proteus in HID mode. Turn it back on below."
                lostInput = true
                live.setupPage = 0
                showSetup()
            }
        }
        // It came on just now, so an earlier restart that didn't help says nothing about it.
        if now.access && !permissions.access && live.restartedFor == "control" { live.restartedFor = nil }
        if now.input && !permissions.input && live.restartedFor == "input" { live.restartedFor = nil }
        if lostInput ? now.input || !needsInput : now.access { live.set(\.permissionLost, nil) }
        // Allowed just now, but only for some apps, with Setup out of the way: say what's missing.
        if live.accessLimited, !wasLimited, setupWindow?.isVisible != true { showSetup() }
        wasLimited = live.accessLimited
        // A Proteus in HID mode turned up, and it's the first thing here to need Input
        // Monitoring. Once per launch: it can also come and go by itself.
        let inputMissing = needsInput && !now.input
        if inputMissing, !inputWasMissing, !askedForInput, now.access {
            live.setupPage = 0
            showSetup()
        }
        if inputMissing { askedForInput = true }
        inputWasMissing = inputMissing
        permissions = now
        keepSetupProgress()

        // Waiting for a switch in System Settings: macOS may tell a fresh copy of the app about
        // it before it tells this one. Ask when Setup opens, then every other second while
        // System Settings is open too.
        if now.access { live.set(\.openedControlList, false); live.set(\.freshControl, false) }
        if now.input { live.set(\.openedInputList, false); live.set(\.freshInput, false) }
        ticks += 1
        let missing = !now.access || inputMissing, watching = setupWindow?.isVisible == true || PermissionHelper.shared.showing
        if !Demo.on, missing, askFresh || (watching && ticks % 2 == 0 && PermissionHelper.settingsOpen) {
            askFresh = false
            FreshAccess.ask { [weak self] input, control in self?.freshAnswer(input: input, control: control) }
        }
    }

    private var askFresh = false
    private var lastFresh: (input: Bool, control: Bool)?

    /// What a freshly started copy is allowed. More than this one: a restart will do it.
    private func freshAnswer(input: Bool, control: Bool) {
        let input = input && live.inputMonitoringNeeded && !live.inputMonitoring, control = control && !live.accessibility
        // It wasn't on when this copy started, so an earlier restart that didn't help says nothing about it.
        if let last = lastFresh {
            if control, !last.control, live.restartedFor == "control" { live.restartedFor = nil }
            if input, !last.input, live.restartedFor == "input" { live.restartedFor = nil }
        }
        lastFresh = (input, control)
        let news = (control && !live.freshControl) || (input && !live.freshInput)
        live.set(\.freshInput, input)
        live.set(\.freshControl, control)
        if news, setupWindow?.isVisible != true { showSetup() }   // closed to get at System Settings: here's the restart
    }

    private func updateIcon() {
        let state = (action: live.action, ready: live.ready && (live.connected || live.padsInUse) && live.standingAside == nil, asleep: live.ready && live.controllerAsleep)
        guard shownIcon == nil || shownIcon! != state else { return }
        shownIcon = state
        statusItem.button?.image = state.asleep ? MenuIcon.asleep() : MenuIcon.image(action: state.action, ready: state.ready)
        statusItem.button?.toolTip = state.asleep ? "Proteus asleep: press the power button (the triangle) to wake it" : nil
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let status = live.trouble
            ?? (live.controllerAsleep ? "Proteus asleep · press its power button"
            : live.testing ? "Testing buttons · they only show what they'd do"
            : live.standingAside != nil ? "Off in \(Apps.name(live.standingAside!)) · Settings → Buttons"
            : live.connectedText)
        menu.addItem(withTitle: status, action: nil, keyEquivalent: "")
        if let low = live.lowBattery {
            menu.addItem(withTitle: low, action: nil, keyEquivalent: "").image =
                NSImage(systemSymbolName: "battery.25percent", accessibilityDescription: nil)
        }
        if live.slowOn {
            item(menu, "Turn Off Slow Mode", #selector(endSlowMode), key: "").image =
                NSImage(systemSymbolName: "tortoise", accessibilityDescription: nil)
        }
        menu.addItem(.separator())
        for (i, layer) in Prefs.shared.layers.enumerated() {
            let it = item(menu, layer.name, #selector(chooseLayer(_:)), key: "")
            it.tag = i
            it.state = i == engine.layerIndex ? .on : .off
            it.image = NSImage(systemSymbolName: layer.stick.symbol, accessibilityDescription: nil)
        }
        menu.addItem(.separator())
        if !live.ready { item(menu, "Finish setup…", #selector(openSetup), key: "") }
        else if live.hidBlocked { item(menu, "Finish setting up the Proteus…", #selector(openSetup), key: "") }
        if let update = Updater.shared.available {
            item(menu, "Update Available: \(update.version)…", #selector(openUpdates), key: "")
        }
        item(menu, "Settings…", #selector(openSettings), key: ",")
        item(menu, "Setup & permissions…", #selector(openSetup), key: "")
        menu.addItem(.separator())
        item(menu, "Check for Updates…", #selector(checkForUpdates), key: "")
        item(menu, "Quit InputParty", #selector(NSApplication.terminate(_:)), key: "q").target = NSApp
    }

    @discardableResult
    private func item(_ menu: NSMenu, _ title: String, _ action: Selector, key: String) -> NSMenuItem {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func chooseLayer(_ sender: NSMenuItem) { engine.setLayer(sender.tag) }
    @objc private func endSlowMode() { engine.endSlowMode() }
    @objc private func openSettings() { showSettings() }
    @objc private func openSetup() { showSetup() }

    // MARK: Windows

    private func showSettings(pane: String? = nil) {
        if let pane { live.pane = pane }
        if settingsWindow == nil {
            // Resizable; the sidebar is a fixed column (SettingsView), so it never moves.
            let w = window((Pane(rawValue: live.pane) ?? .overview).title, SettingsView(openSetup: { [weak self] in self?.showSetup() }),
                           resizable: true)
            // Tall enough for the whole Overview without scrolling, but never taller than the screen.
            let visible = Screens.underPointer()?.visibleFrame.height ?? 900
            w.setContentSize(NSSize(width: 900, height: min(940, visible - 40)))   // the whole Overview
            let tall = UserDefaults.standard.double(forKey: "snapshotHeight")   // -snapshotHeight: whole pages
            if tall > 0 { w.setContentSize(NSSize(width: 900, height: tall)) }
            w.contentMinSize = NSSize(width: 680, height: 480)   // as SettingsView's frame
            w.toolbarStyle = .unified
            settingsWindow = w
        }
        engine.previewing = true
        present(settingsWindow!)
    }

    private func showSetup() {
        if setupWindow == nil {
            let w = window("InputParty Setup", SetupView(close: { [weak self] in self?.setupWindow?.close() },
                                                          openSettings: { [weak self] pane in self?.showSettings(pane: pane) }),
                           resizable: true)
            // Big enough to show every step at once, but never taller than the screen.
            let visible = Screens.underPointer()?.visibleFrame.height ?? 900
            w.setContentSize(NSSize(width: 700, height: min(860, visible - 60)))
            w.contentMinSize = NSSize(width: 600, height: 480)
            setupWindow = w
        }
        else if !setupWindow!.isVisible { live.setupPage = 0 }   // opened again: start with the steps
        if !setupWindow!.isVisible { askFresh = true }
        engine.holdGamepadQuestion = true
        present(setupWindow!)
        keepSetupProgress()
    }

    private func window<V: View>(_ title: String, _ view: V, resizable: Bool) -> NSWindow {
        let host = NSHostingController(rootView: view)
        host.sceneBridgingOptions = [.title, .toolbars]
        // We size the window ourselves; otherwise SwiftUI resizes it after it's been
        // centered, which leaves it small and off-center.
        host.sizingOptions = []
        let w = NSWindow(contentViewController: host)
        w.title = title
        w.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        if resizable { w.styleMask.insert(.resizable) }
        w.titlebarAppearsTransparent = true
        w.isReleasedWhenClosed = false
        w.delegate = self
        return w
    }

    /// Opening a window centers it on the display the pointer is on, at its final
    /// size. If it's already open, it just comes to the front where it is.
    private func present(_ w: NSWindow) {
        if w.isVisible { Screens.keepOnScreen(w) } else { Screens.center(w, on: Screens.underPointer()) }
        // A menu bar app is hidden from ⌘Tab and the Dock. While a window is open, show up
        // there like a normal app, so you can switch back to it.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        w.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ note: Notification) {
        let closing = note.object as? NSWindow
        if closing === settingsWindow {
            // The window is kept, so its pages don't know they're gone.
            engine.previewing = false
            engine.setTesting(false)
            engine.cancelLearning()
        }
        if closing === setupWindow, !quitting {
            if !Demo.on { SetupProgress.clear() }
            keptProgress = nil
            live.set(\.setupNews, nil)
            // Setup's own gamepad choice wasn't answered: ask now that it's out of the way.
            engine.holdGamepadQuestion = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.engine.askAboutGamepads() }
        }
        // Last window closed: back to living only in the menu bar.
        let stillOpen = [settingsWindow, setupWindow].contains { $0 != nil && $0 !== closing && $0!.isVisible }
        if !stillOpen { DispatchQueue.main.async { NSApp.setActivationPolicy(.accessory) } }
    }

    /// Restart to pick up a permission ("control" or "input"). Setup opens again by itself.
    static func relaunch(for permission: String) {
        guard !Demo.on else { return }   // (it shares the real app's settings)
        UserDefaults.standard.set(permission, forKey: "restartedFor")
        guard !Updater.relaunch(Bundle.main.bundleURL) else { return }
        UserDefaults.standard.removeObject(forKey: "restartedFor")
        let a = NSAlert()
        a.messageText = "InputParty couldn't restart itself"
        a.informativeText = "Quit it from its menu bar icon, then open it again from Applications."
        a.runModal()
    }
}

FreshAccess.answerIfAsked()   // (this run only answers a question, see there)

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()


/// Pictures of the app's own windows, drawn by the app (see -snapshot).
enum Snapshot {
    static func windows(to folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (i, w) in NSApp.windows.enumerated() where w.isVisible && w.frame.width > 20 {
            guard let view = w.contentView?.superview ?? w.contentView,   // with the title bar
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { continue }
            view.cacheDisplay(in: view.bounds, to: rep)
            let name = (w.title.isEmpty ? String(describing: type(of: w)) + "-\(i)" : w.title)
                .replacingOccurrences(of: " ", with: "-")
            try? rep.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(name + ".png"))
        }
    }

    /// The same windows, captured from the screen by macOS. `currentProcess` covers only
    /// this app's own windows, so it asks for no Screen Recording permission.
    @MainActor static func asSeen(to folder: URL) async {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard let content = try? await SCShareableContent.currentProcess else { return }
        for w in NSApp.windows where w.isVisible && (w.styleMask.contains(.titled) || w.level == .floating) {
            guard let own = content.windows.first(where: { Int($0.windowID) == w.windowNumber }) else { continue }
            let config = SCStreamConfiguration()
            config.width = Int(w.frame.width * 2); config.height = Int(w.frame.height * 2)
            config.showsCursor = false; config.ignoreShadowsSingleWindow = true
            config.backgroundColor = .clear; config.shouldBeOpaque = false
            guard let image = try? await SCScreenshotManager.captureImage(
                contentFilter: SCContentFilter(desktopIndependentWindow: own), configuration: config) else { continue }
            try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?
                .write(to: folder.appendingPathComponent("window.png"))
        }
    }
}
