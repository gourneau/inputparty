// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// The Settings and Setup windows. Built for macOS 26 and later: standard
// controls and a sidebar pick up Liquid Glass on their own, and glass is used
// for the few floating controls (status pill, primary buttons), not content.

import AppKit
import IOKit.hid
import ServiceManagement
import SwiftUI

// MARK: Settings

enum Pane: String, CaseIterable, Identifiable {
    case overview, controller, scrolling, acceleration, modeButton, buttons, indicator, stats, general
    var id: String { rawValue }
    var title: String {
        switch self {
        case .overview: "Overview"
        case .controller: "Controller"
        case .scrolling: "Scrolling"
        case .acceleration: "Acceleration"
        case .modeButton: "Layers"
        case .buttons: "Buttons"
        case .indicator: "Indicator"
        case .stats: "Stats"
        case .general: "General"
        }
    }
    var symbol: String {
        switch self {
        case .overview: "house"
        case .controller: "gamecontroller"
        case .scrolling: "arrow.up.and.down"
        case .acceleration: "gauge.with.dots.needle.67percent"
        case .modeButton: "square.3.layers.3d"
        case .buttons: "hand.tap"
        case .indicator: "bell.badge"
        case .stats: "chart.bar.xaxis"
        case .general: "gearshape"
        }
    }
}

struct SettingsView: View {
    var openSetup: () -> Void
    // `open -a "InputParty" --args -startPane buttons` opens a page directly (handy for screenshots).
    @ObservedObject private var live = Live.shared
    private var pane: Binding<Pane?> {
        Binding(get: { Pane(rawValue: live.pane) ?? .overview }, set: { live.pane = ($0 ?? .overview).rawValue })
    }

    var body: some View {
        // A fixed sidebar and the page, side by side. Not a split view: there's no divider
        // to drag and nothing to collapse, so the page list never moves or goes missing.
        HStack(spacing: 0) {
            List(Pane.allCases, selection: pane) { p in
                Label(p.title, systemImage: p.symbol).tag(p)
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .frame(width: 200)
            .background(SidebarMaterial().ignoresSafeArea())
            .onChange(of: live.pane) { Engine.shared.cancelLearning() }   // its Detect button is gone
            Divider().ignoresSafeArea()
            NavigationStack {
                Group {
                    switch pane.wrappedValue ?? .overview {
                    case .overview: OverviewPane(openSetup: openSetup)
                    case .controller: ControllerPane()
                    case .scrolling: ScrollingPane()
                    case .acceleration: AccelerationPane()
                    case .modeButton: LayersPane()
                    case .buttons: ButtonsPane()
                    case .indicator: IndicatorPane()
                    case .stats: StatsPane()
                    case .general: GeneralPane(openSetup: openSetup)
                    }
                }
                .navigationTitle((pane.wrappedValue ?? .overview).title)
                // Pages scroll under a solid bar, so their text never runs into the title.
                .scrollEdgeEffectStyle(.hard, for: .top)
                // Pages only scroll up and down, and don't rubber-band when they fit.
                .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// The standard sidebar background, behind the page list.
struct SidebarMaterial: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .sidebar
        v.blendingMode = .behindWindow
        v.state = .followsWindowActiveState
        return v
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

/// Status in one line for the Overview: the layer, or what's in the way. (The menu says the
/// same about trouble, and otherwise what's connected.)
func statusText(_ live: Live) -> (String, Color) {
    if let trouble = live.trouble { return (trouble, live.ready ? .secondary : .orange) }
    if live.controllerAsleep { return ("Proteus asleep", .secondary) }
    if live.testing { return ("Testing buttons", .orange) }
    if let app = live.standingAside { return ("Off in \(Apps.name(app))", .secondary) }
    let color: Color = live.action == .pointer ? .blue : live.action == .scroll ? .green : .purple
    return (live.layerName, color)
}

struct OverviewPane: View {
    @ObservedObject var live = Live.shared
    @ObservedObject var prefs = Prefs.shared
    var openSetup: () -> Void

    var body: some View {
        let (status, color) = statusText(live)
        ScrollView(.vertical) {
            VStack(spacing: 28) {
                VStack(spacing: 12) {
                    Text("InputParty").font(.title.weight(.semibold))
                    HStack(spacing: 8) {
                        Circle().fill(color).frame(width: 9, height: 9)
                        Text(status).font(.callout.weight(.medium))
                    }
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .glassEffect(.regular, in: .capsule)
                    ControllerChips()   // what's connected
                    // A Proteus in HID mode has a mode button of its own; everything else shares one.
                    SwitchHint(trigger: live.modeButton,
                               behavior: prefs.behavior, stick: live.stickName)
                        .padding(.top, 4)
                }

                // (With nothing but gamepads in use, the chips above say it all.)
                if live.proteusHere || !live.padsInUse || !live.ready { ConnectionCard(openSetup: openSetup) }

                StickCard()

                GlassEffectContainer(spacing: 12) {
                    HStack(spacing: 12) {
                        let next = prefs.layers.isEmpty ? nil : prefs.layers[min(Engine.shared.nextLayerIndex, prefs.layers.count - 1)]
                        Button {
                            Engine.shared.nextLayer()
                        } label: {
                            Label("Switch to \(next?.name ?? "Next Layer")", systemImage: next?.stick.symbol ?? "square.3.layers.3d")
                                .padding(.horizontal, 6)
                        }
                        .buttonStyle(.glassProminent)
                        .disabled(prefs.layers.count < 2)
                    }
                    .controlSize(.large)
                }
            }
            .padding(32)
            .frame(maxWidth: .infinity)
        }
    }
}

/// The live stick preview. A view of its own, so the rest of the page doesn't redraw with it.
struct StickCard: View {
    @ObservedObject var live = Live.shared
    @ObservedObject var feed = StickFeed.shared
    @ObservedObject var prefs = Prefs.shared

    var body: some View {
        // One stick, or a row of them when controllers are in use (each labelled).
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 32) { stickPreviews; stickMetrics }
            VStack(spacing: 24) { stickPreviews; stickMetrics }
        }
        .padding(24)
        .frame(minWidth: 0, maxWidth: .infinity)
        .background(.fill.quinary, in: .rect(cornerRadius: 24))
    }

    /// The stick (HID mode), or every stick of the controllers in use (controller mode),
    /// each labelled with its side, what it does, and, with several controllers, whose it is.
    @ViewBuilder private var stickPreviews: some View {
        if feed.sticks.isEmpty {
            StickPreview(point: feed.stick, deadZone: prefs.deadZone,
                         threshold: prefs.boost ? prefs.boostThreshold : nil,
                         active: live.action != .pointer, size: 150)
        } else {
            let several = Set(feed.sticks.map(\.controller)).count > 1
            let size: CGFloat = feed.sticks.count == 1 ? 150 : feed.sticks.count == 2 ? 120 : 96
            HStack(alignment: .top, spacing: 20) {
                ForEach(feed.sticks) { s in
                    let job = s.job ?? live.action
                    let pair = feed.sticks.contains { $0.controller == s.controller && $0.left != s.left }
                    VStack(spacing: 6) {
                        StickPreview(point: s.point, deadZone: prefs.gipDeadZone,
                                     threshold: job != .pointer && prefs.boost ? prefs.boostThreshold : nil,
                                     active: job != .pointer, size: size)
                        Text(several ? s.controller : (pair ? (s.left ? "Left Stick" : "Right Stick") : "Stick"))
                            .font(.caption.weight(.medium)).lineLimit(1)
                        Text((several && pair ? (s.left ? "Left · " : "Right · ") : "") + job.short)
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .frame(width: max(size, 96))
                }
            }
        }
    }

    private var stickMetrics: some View {
        VStack(alignment: .leading, spacing: 16) {
            if live.action == .appSwitcher || live.action == .spaces {
                Metric(title: "Stick", value: "Flick", unit: "to step")
            } else if live.action == .volume {
                Metric(title: "Volume speed", value: String(format: "%.0f", feed.speed), unit: "%/s")
            } else {
                Metric(title: "Scroll speed", value: "\(Int(feed.speed))", unit: "px/s")
            }
            Metric(title: "Hold boost", value: String(format: "%.1f", feed.boost), unit: "×")
            Text(live.connected || live.padsInUse
                 ? "Push a stick to see how it responds. In a scroll layer the page moves too."
                 : live.hidBlocked ? "Finish Setup to see the Proteus's stick here."
                 : live.gamepads.last.map { "\($0.name) isn't in use. Click Use It to see its sticks here." }
                 ?? "Connect a controller to see its sticks here.")
                .font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minWidth: 0, maxWidth: 260, alignment: .leading)
    }
}

/// What's connected and working, a controller at a time, and any permission that's missing.
struct ConnectionCard: View {
    @ObservedObject var live = Live.shared
    var openSetup: () -> Void

    var body: some View {
        let usb = live.usbProducts
        let dongleHID = live.hidConnected || usb.contains(proteusHIDProduct)
        let dongleGIP = live.gipOpen || usb.contains(proteusGIPProduct)
        let dongle = dongleHID || dongleGIP
        let cable = usb.contains(proteusCableProduct)
        VStack(alignment: .leading, spacing: 8) {
            GamepadRows()
            if !live.proteusHere && live.gamepads.isEmpty {
                Row(state: .off, text: live.proteusSeen
                    ? "Plug in your Proteus's dongle, or connect any other controller by USB or Bluetooth."
                    : "Connect a controller by USB or Bluetooth. For a Byowave Proteus, plug in its wireless dongle.")
            }
            // A Proteus has two ways in: its wireless dongle (in either mode), and the USB cable.
            if dongleHID {
                Row(state: .ok, text: "Proteus dongle plugged in, in HID mode")
            }
            if dongleGIP {
                if live.gipOpen {
                    Row(state: .ok, text: "Proteus dongle plugged in, in gamepad mode")
                } else if let error = live.gipError {
                    Row(state: .warn, text: "The Proteus dongle is in gamepad mode, but InputParty can't open it: \(error). Trying again…")
                } else {
                    Row(state: .info, text: "The Proteus dongle is in gamepad mode. Connecting…")
                }
            }
            if cable {
                Row(state: dongle ? .ok : .info, text: dongle
                    ? "Proteus USB cable connected too: charging, and Byowave's configurator can reach it"
                    : "Proteus connected by USB cable")
            }
            if live.hidBlocked {
                HStack {
                    Row(state: .warn, text: live.inputMonitoring ? "Input Monitoring is on, but InputParty can't read the Proteus yet"
                        : "In HID mode the Proteus also needs Input Monitoring")
                    if live.tapOn {   // (or there's a button below)
                        Button("Finish Setup…", action: openSetup).buttonStyle(.glass).controlSize(.small)
                    }
                }
            } else if live.heardInput && live.controllerActive {
                Row(state: .ok, text: "Proteus on and responding")
            } else if live.heardInput {
                Row(state: .off, text: "Proteus quiet for a while. If it's off, press the power button (the triangle) on its power cube.")
            } else if live.gipOpen && live.gipLinked {
                Row(state: .info, text: "The dongle says the Proteus is on. Move the stick or press a button to try it.")
            } else if live.gipOpen {
                Row(state: .warn, text: "Proteus off or asleep. Turn it on with the power button (the triangle) on its power cube, then press any button.")
            } else if dongleHID {
                Row(state: .info, text: "Nothing from the Proteus yet. Press any button to check it. If it's off, turn it on with the power button (the triangle) on its power cube.")
            } else if cable {
                Row(state: .warn, text: "Over the cable the Proteus charges and talks to Byowave's configurator, but its stick and buttons don't reach your Mac. Plug in its wireless dongle too (the cable can stay connected).")
            }
            if (dongleHID && !live.hidBlocked || live.gipOpen) && !(live.heardInput && live.controllerActive) {
                LightsGuide()
            }
            if !live.tapOn {
                HStack {
                    Row(state: .warn, text: live.accessibility ? "\(ControlAccess.name) isn't finished" : "InputParty needs a permission: \(ControlAccess.name)")
                    Button("Finish Setup…", action: openSetup).buttonStyle(.glass).controlSize(.small)
                }
            }
        }
        .font(.callout)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.fill.quinary, in: .rect(cornerRadius: 16))
    }

    enum State { case ok, warn, off, info }

    /// Gamepads that are connected but not in use, with a way to use them. (In use, they're
    /// the chips at the top of the Overview.)
    struct GamepadRows: View {
        @ObservedObject var live = Live.shared
        @ObservedObject var prefs = Prefs.shared
        var body: some View {
            ForEach(live.gamepads) { pad in
                if prefs.gamepadUse != .on {
                    HStack {
                        Row(state: .info, text: "\(pad.name) connected, not in use")
                        Button("Use It") { Engine.shared.useGamepads(true) }
                            .buttonStyle(.glass).controlSize(.small)
                    }
                }
            }
        }
    }

    /// What the power cube's lights mean (per SpecialEffect's GameAccess guide).
    struct LightsGuide: View {
        var body: some View {
            VStack(alignment: .leading, spacing: 4) {
                Text("The Proteus's lights").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                light([.blue], "Blue: connected to the dongle. You're good to go.")
                light([.red, .yellow, .green, .blue, .purple], "Rainbow: syncing modules you just added. It turns blue when they're all connected.")
                light([.gray], "Not turning blue: a module isn't seated properly. Snap it on again.")
                Link("More about the Proteus's lights", destination: URL(string: "https://gameaccess.info/byowave-proteus-controller/")!)
                    .font(.caption)
            }
            .padding(.leading, 26)
        }

        private func light(_ colors: [Color], _ text: String) -> some View {
            HStack(spacing: 8) {
                Circle().fill(AngularGradient(colors: colors + [colors[0]], center: .center))
                    .frame(width: 10, height: 10)
                Text(text).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    struct Row: View {
        let state: State
        let text: String
        var body: some View {
            let (symbol, color): (String, Color) = switch state {
            case .ok: ("checkmark.circle.fill", .green)
            case .warn: ("exclamationmark.circle.fill", .orange)
            case .off: ("circle.dotted", .secondary)
            case .info: ("info.circle.fill", .blue)
            }
            Label { Text(text).fixedSize(horizontal: false, vertical: true) } icon: {
                Image(systemName: symbol).foregroundStyle(color)
            }
        }
    }
}

/// The first time a gamepad connects: ask whether InputParty should use it.
enum GamepadPrompt {
    static func ask(name: String) -> Bool {
        NSApp.activate()
        let a = NSAlert()
        a.messageText = "Use “\(name)” to control your Mac?"
        let p = Prefs.shared
        let asItComes = p.gipTrigger == .gipStickClick && (p.clicksWithAB || !p.remaps.contains { $0.from?.isGIP == true })
        a.informativeText = (asItComes
            ? "To start with, the left stick moves the pointer, and pressing it in switches to scrolling. A clicks and B right-clicks (Cross and Circle on a PlayStation controller). You can change all of it."
            : "It works with the layers and button remaps you already have.") + " Games still get the controller's input too.\n\nTurn this on or off any time in Settings → Controller."
        a.addButton(withTitle: "Use It")
        a.addButton(withTitle: "Not Now")
        return a.runModal() == .alertFirstButtonReturn
    }
}

/// Export, import and factory reset, with the panels and confirmations they need.
enum SettingsFile {
    static func export() {
        guard let data = Prefs.shared.exportData() else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "InputParty Settings.json"
        panel.message = "Save your InputParty setup to share or keep."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try data.write(to: url) } catch { alert("Couldn't save the file.", error.localizedDescription) }
    }

    static func importFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.message = "Choose an InputParty settings file. It replaces your current setup."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let data = try? Data(contentsOf: url), let skipped = Prefs.shared.importData(data) else {
            alert("That isn't an InputParty settings file.", "Export one from Settings → General.")
            return
        }
        Engine.shared.settingsReplaced()
        if skipped > 0 {
            alert("Imported, except for \(skipped == 1 ? "one thing" : "\(skipped) things") InputParty couldn't read.",
                  "The file may be from a newer version, or have been edited. Check your layers and remaps.")
        }
    }

    static func confirmReset() {
        let a = NSAlert()
        a.messageText = "Reset everything to factory settings?"
        a.informativeText = "Your layers, button remaps, mode button and all other settings go back to how a fresh install starts. Export first if you want to keep them."
        a.addButton(withTitle: "Reset")
        a.addButton(withTitle: "Cancel")
        a.buttons.first?.hasDestructiveAction = true
        guard a.runModal() == .alertFirstButtonReturn else { return }
        Prefs.shared.resetToFactory()
        Engine.shared.settingsReplaced(reset: true)
    }

    private static func alert(_ title: String, _ detail: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = detail
        a.runModal()
    }
}

/// The update flow: version, check, download with progress, install and relaunch.
struct UpdatesView: View {
    @ObservedObject var updater = Updater.shared

    var body: some View {
        LabeledContent("Installed", value: Updates.current)
        switch updater.state {
        case .idle, .upToDate, .checking, .failed:
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(statusText).foregroundStyle(failed ? Color.orange : .secondary)
                    if let date = updater.lastChecked {
                        Text("Last checked \(date.formatted(.relative(presentation: .named)))")
                            .font(.caption).foregroundStyle(.tertiary)
                    }
                }
                Spacer()
                if case .checking = updater.state { ProgressView().controlSize(.small) }
                Button("Check Now") { updater.check(userAsked: true) }
                    .buttonStyle(.glass)
                    .disabled(updater.state == .checking)
            }
        case .available(let release):
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Version \(release.version) is available").font(.headline)
                    Link("What's new", destination: release.page).font(.callout)
                }
                Spacer()
                if release.zip != nil {
                    Button("Download") { updater.download() }.buttonStyle(.glassProminent)
                } else {
                    Button("Open Release Page") { NSWorkspace.shared.open(release.page) }.buttonStyle(.glass)
                }
            }
        case .downloading(let release, let received, let total):
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Downloading \(release.version)…")
                    Spacer()
                    Button("Cancel") { updater.cancel() }.buttonStyle(.glass).controlSize(.small)
                }
                ProgressView(value: total > 0 ? Double(received) / Double(total) : nil)
                Text(total > 0 ? "\(megabytes(received)) of \(megabytes(total))" : megabytes(received))
                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }
        case .downloaded(let release, let zip):
            VStack(alignment: .leading, spacing: 8) {
                Label("Version \(release.version) is downloaded to your Downloads folder.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                if let error = updater.lastError {
                    Text(error).font(.callout).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([zip]) }.buttonStyle(.glass)
                    Spacer()
                    if updater.canInstallInPlace {
                        Button("Install and Relaunch") { updater.installAndRelaunch() }.buttonStyle(.glassProminent)
                    }
                }
                if !updater.canInstallInPlace {
                    Text("To install: quit InputParty, open the zip, and drag the new app into Applications.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        case .installing:
            HStack { ProgressView().controlSize(.small); Text("Installing…") }
        }
    }

    private var failed: Bool { if case .failed = updater.state { true } else { false } }
    private var statusText: String {
        switch updater.state {
        case .checking: "Checking GitHub for updates…"
        case .upToDate: "You're up to date."
        case .failed(let message): message
        default: "Updates come from GitHub Releases."
        }
    }
    private func megabytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

/// "Press the stick in to switch layers", with the key it sends.
struct SwitchHint: View {
    let trigger: Trigger
    let behavior: ButtonBehavior
    let stick: String   // "the stick", or "the left stick"

    var body: some View {
        let verb = behavior == .hold ? "Hold" : "Press"
        let isDefault = trigger == .stickClick || trigger == .gipStickClick
        VStack(spacing: 2) {
            HStack(spacing: 6) {
                Text(isDefault ? "\(verb) \(stick) in to switch layers" : "\(verb) \(trigger.name) to switch layers")
                if isDefault {
                    Text(trigger.isGIP ? "(L3)" : "(E)").font(.system(.callout, design: .rounded).weight(.semibold))
                }
            }
            Text(isDefault ? "The default. Change it in Layers." : "Change it in Layers.")
                .font(.caption)
        }
        .font(.callout)
        .foregroundStyle(.secondary)
    }
}

struct Metric: View {
    let title: String, value: String, unit: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary).textCase(.uppercase)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.system(size: 30, weight: .semibold, design: .rounded)).monospacedDigit()
                    .contentTransition(.numericText())
                Text(unit).foregroundStyle(.secondary)
            }
        }
    }
}

struct ScrollingPane: View {
    @ObservedObject var prefs = Prefs.shared
    @ObservedObject var live = Live.shared
    var body: some View {
        Form {
            Section {
                SliderRow(title: "Top speed", value: $prefs.topSpeed, range: 300...6000) { "\(Int($0)) px/s" }
                SliderRow(title: "Response curve", value: $prefs.curve, range: 1...3.5) {
                    $0 < 1.3 ? "Linear" : $0 < 2.3 ? String(format: "Gentle (%.1f)", $0) : String(format: "Precise (%.1f)", $0)
                }
                if live.hidSeen {
                    SliderRow(title: "Dead zone (Proteus in HID mode)", value: $prefs.deadZone, range: 0...0.4) { "\(Int($0 * 100))%" }
                }
            } header: {
                Text("Speed")
            } footer: {
                Text("The further you push the stick, the faster it scrolls. A higher curve keeps small pushes slow for fine control.")
            }
            Section {
                Picker("Scroll style", selection: $prefs.scrollStyle) {
                    ForEach(ScrollStyle.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                SliderRow(title: "Smoothing", value: $prefs.smoothing, range: 0...0.2) {
                    $0 < 0.005 ? "Off" : "\(Int(($0 * 1000).rounded())) ms"
                }
                Toggle("Glide after you let go", isOn: $prefs.glide)
                if prefs.glide {
                    SliderRow(title: "Glide length", value: $prefs.glideLength, range: 0.15...1.2) {
                        $0 < 0.35 ? "Short" : $0 < 0.7 ? "Medium" : "Long"
                    }
                }
            } header: {
                Text("Feel")
            } footer: {
                Text("Trackpad: apps scroll as smoothly as with a trackpad, with the bounce at the top and bottom of a page. Smooth wheel: smooth, without the bounce. Classic wheel: notched steps, like an old mouse wheel. Smoothing eases speed changes. Glide keeps a page moving for a moment after you let go, like a trackpad flick. Thanks to Mac Mouse Fix for the ideas.")
            }
            Section("Direction") {
                Toggle("Scroll sideways too", isOn: $prefs.horizontal)
                Toggle("Lock to one direction at a time", isOn: $prefs.axisLock).disabled(!prefs.horizontal)
                Toggle("Reverse direction", isOn: $prefs.reverse)
            }
            Section {
                if live.hidSeen { Toggle("Keep the pointer still while scrolling (Proteus in HID mode)", isOn: $prefs.lockPointer) }
                Toggle("Show a scroll badge next to the pointer", isOn: $prefs.pointerBadge)
                if prefs.pointerBadge {
                    Toggle("Glow with the scroll speed", isOn: $prefs.badgeSpeed)
                        .help("The badge shades the side you're scrolling toward, deeper the faster you go.")
                    Toggle("Hide the badge while the pointer moves", isOn: $prefs.badgeHidesOnMove)
                    if prefs.badgeHidesOnMove {
                        Toggle("Wait for the controller before bringing it back", isOn: $prefs.badgeWaitsForProteus)
                            .help("After you use another mouse, the badge stays hidden until you use the controller again")
                        SliderRow(title: "Then bring it back once the pointer is still for", value: $prefs.badgeReturn, range: 0.1...3) {
                            String(format: "%.1f s", $0)
                        }
                    }
                }
                Toggle("Hide the pointer while scrolling", isOn: $prefs.hidePointer)
                if live.hidSeen {
                    SliderRow(title: "Fallback: other mice take over after the Proteus's stick rests", value: $prefs.yieldAfter, range: 0.015...0.3) {
                        "\(Int(($0 * 1000).rounded())) ms"
                    }
                    .disabled(!prefs.lockPointer)
                }
            } header: {
                Text("Pointer")
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Your mouse and trackpad keep working while you scroll with the controller. The badge stands in for a scroll cursor.")
                    if live.hidSeen {
                        Text("With the Proteus in HID mode, the pointer is held where it is in scroll and volume layers, so the page under it doesn't change. Your trackpad still moves it, right away: each movement is matched to the device that made it. (The fallback delay is only used when macOS can't say which device it was, for example through Karabiner.)")
                    }
                    if live.hidConnected, live.action != .pointer, prefs.lockPointer {
                        Text(live.pointerFrozen ? "Now: holding the Proteus's mouse, so it can't move the pointer."
                                                : "Now: putting the pointer back on every movement (the Proteus's mouse can't be held on its own).")
                    }
                }
            }
            Section {
                SliderRow(title: "Pointer speed at full tilt", value: $prefs.gipPointerSpeed, range: 150...4000) { "\(Int($0)) px/s" }
                SliderRow(title: "Dead zone", value: $prefs.gipDeadZone, range: 0.03...0.35) { "\(Int(($0 * 100).rounded()))%" }
            } header: {
                Text("Moving the pointer")
            } footer: {
                Text("In pointer layers, the further you push the stick, the faster the pointer goes. The dead zone ignores small movements, so a stick that rests a little off center doesn't drift. It applies to scrolling too." + (live.hidSeen ? " With the Proteus in HID mode macOS moves the pointer, so these don't apply." : ""))
            }
        }
        .formStyle(.grouped)
    }
}

struct AccelerationPane: View {
    @ObservedObject var prefs = Prefs.shared
    var body: some View {
        Form {
            Section {
                Toggle("Speed up while held at full tilt", isOn: $prefs.boost)
            } footer: {
                Text("Keep the stick pushed to the edge and scrolling keeps getting faster, up to the top boost. Ease off and it drops back.")
            }
            Section {
                SliderRow(title: "Counts as full tilt from", value: $prefs.boostThreshold, range: 0.5...1) { "\(Int($0 * 100))%" }
                SliderRow(title: "Time to top boost", value: $prefs.boostRamp, range: 0.3...5) { String(format: "%.1f s", $0) }
                SliderRow(title: "Top boost", value: $prefs.maxBoost, range: 1.5...10) { String(format: "%.1f×", $0) }
            }
            .disabled(!prefs.boost)
        }
        .formStyle(.grouped)
    }
}

struct LayersPane: View {
    @ObservedObject var prefs = Prefs.shared
    @ObservedObject var live = Live.shared

    private func setModeButton(_ t: Trigger) {
        let set = { if t.isGIP { prefs.gipTrigger = t } else { prefs.trigger = t } }
        // Pressing A to click Cancel lands here too, and would take away the only click.
        let clicks = t == Trigger(page: 0x09, usage: 1)
            || prefs.remaps.contains { $0.from == t && $0.to.kind == .mouse && $0.to.button == 1 }
        guard clicks, !prefs.isModeButton(t) else { set(); return }
        RunLoop.main.perform(inModes: [.common]) {   // (see Engine.askAboutGamepads: not main.async)
            let a = NSAlert()
            a.messageText = "Use \(t.name) to switch layers?"
            a.informativeText = "It's your left click now. As the mode button it won't click any more, so make sure you have another way to click."
            a.addButton(withTitle: "Keep It as Click")
            a.addButton(withTitle: "Use as Mode Button")
            if a.runModal() == .alertSecondButtonReturn { set() }
        }
    }

    var body: some View {
        Form {
            Section {
                ForEach(Array(prefs.layers.indices), id: \.self) { i in
                    LayerRow(index: i, current: i == live.layerIndex)
                }
                HStack {
                    Spacer()
                    Button {
                        prefs.layers.append(Layer(name: "Layer \(prefs.layers.count + 1)", stick: .scroll))
                    } label: {
                        Label("Add Layer", systemImage: "plus")
                    }
                    .buttonStyle(.glass)
                }
            } header: {
                Text("Layers")
            } footer: {
                Text("Each layer decides what the sticks do (unless you give a stick its own job in Settings → Controller), and can have its own button remaps (Settings → Buttons). The mode button steps through the layers in its cycle, in this order. Give any layer its own button to jump straight to it: While held uses the layer only while you hold the button; Switch changes to it and stays.")
            }
            if live.namesInUse.count > 1 || prefs.linkLayers {
                Section {
                    Toggle("Switch layers together", isOn: Binding(
                        get: { prefs.linkLayers },
                        set: { prefs.linkLayers = $0; Engine.shared.layersLinkChanged() }))
                    LabeledContent("Layer in use") {
                        Text(prefs.linkLayers ? live.layerName
                             : "\(live.layerName) · \(Prefs.controllerName(live.layerSource))")
                    }
                } header: {
                    Text("Several Controllers")
                } footer: {
                    Text("Each controller has its own layer: switching on one leaves the others where they were, and the highlighted layer above is the one on the controller you used last. Turn on Switch layers together to have every controller change layer at once.")
                }
            }
            Section {
                // A press on a Proteus in HID mode sets its button, any other the one for everything else.
                LabeledContent("Button") {
                    DetectButton(id: Prefs.gipModeButtonID, current: prefs.gipTrigger, labelWidth: 150) { setModeButton($0) }
                }
                if live.hidSeen {
                    LabeledContent("Button (Proteus in HID mode)") {
                        DetectButton(id: Prefs.modeButtonID, current: prefs.trigger, what: "switching layers with the Proteus in HID mode", labelWidth: 150) { setModeButton($0) }
                    }
                }
                Picker("Pressing it", selection: $prefs.behavior) {
                    Text("Goes to the next layer").tag(ButtonBehavior.toggle)
                    Text("Holds the next layer").tag(ButtonBehavior.hold)
                }
                if live.hidSeen, prefs.trigger != .stickClick {
                    HStack {
                        Spacer()
                        Button("Use the stick click (E) in HID mode") { prefs.trigger = .stickClick }.buttonStyle(.borderless)
                    }
                }
                if prefs.gipTrigger != .gipStickClick {
                    HStack {
                        Spacer()
                        Button("Use the left stick click (L3)") { prefs.gipTrigger = .gipStickClick }
                            .buttonStyle(.borderless)
                    }
                }
            } header: {
                Text("Mode button")
            } footer: {
                Text("Pressing the left stick in (L3) switches layers, unless you choose another button: click Detect and press it. Only a press on a controller counts, not your keyboard. To jump straight to a layer, give it its own button above." + (live.hidSeen ? " In HID mode the Proteus sends keys instead: its stick click sends E." : ""))
            }
            if prefs.layers.contains(where: { $0.stick == .volume }) {
                Section {
                    SliderRow(title: "Volume speed at full tilt", value: $prefs.volumeRate, range: 5...150) {
                        "\(Int($0))% per second"
                    }
                } header: {
                    Text("Volume layers")
                } footer: {
                    Text("Push up for louder and down for quieter. The further you push, the faster it changes.")
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct LayerRow: View {
    let index: Int
    let current: Bool
    @ObservedObject var prefs = Prefs.shared

    var body: some View {
        if index < prefs.layers.count {
            let layer = $prefs.layers[index]
            VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text("\(index + 1)")
                    .font(.system(.callout, design: .rounded).weight(current ? .heavy : .semibold))
                    .frame(width: 24, height: 24)
                    .overlay(alignment: .bottomTrailing) {   // in use: a check too, not just the colour
                        if current {
                            Image(systemName: "checkmark.circle.fill").font(.system(size: 11, weight: .bold))
                                .symbolRenderingMode(.palette).foregroundStyle(.white, .green)
                                .offset(x: 5, y: 4)
                        }
                    }
                    .help(current ? "In use now" : "")
                    .background(current ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.fill.secondary), in: .circle)
                    .foregroundStyle(current ? .white : .primary)
                    .accessibilityLabel("Layer \(index + 1)\(current ? ", in use" : "")")
                TextField("Layer name", text: layer.name, prompt: Text("Name"))
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.leading)
                    .frame(width: 150)
                    .focusEffectDisabled()
                Picker("What the stick does in \(prefs.layers[index].name)", selection: layer.stick) {
                    ForEach(StickAction.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
                Spacer()
                Button { move(-1) } label: { Image(systemName: "chevron.up") }
                    .buttonStyle(.borderless).disabled(index == 0).help("Move up")
                    .accessibilityLabel("Move \(prefs.layers[index].name) up")
                Button { move(1) } label: { Image(systemName: "chevron.down") }
                    .buttonStyle(.borderless).disabled(index == prefs.layers.count - 1).help("Move down")
                    .accessibilityLabel("Move \(prefs.layers[index].name) down")
                Button(role: .destructive) { remove(prefs.layers[index]) } label: {
                    Image(systemName: "minus.circle.fill").padding(4).contentShape(.rect)
                }
                    .buttonStyle(.borderless).disabled(prefs.layers.count <= 1).help("Remove this layer")
                    .accessibilityLabel("Remove the \(prefs.layers[index].name) layer")
                    .padding(.leading, 8)   // away from Move down
            }
            if let help = prefs.layers[index].stick.help {
                Text(help).font(.caption).foregroundStyle(.secondary)
                    .padding(.leading, 34)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 12) {
                Toggle("In cycle", isOn: layer.inCycle)
                    .toggleStyle(.checkbox)
                    .fixedSize()
                    .help("The mode button steps through layers that are in its cycle")
                Spacer()
                LayerButton(layer: prefs.layers[index])
            }
            .font(.callout)
            .padding(.leading, 34)
            }
        }
    }

    /// Remove a layer, its own remaps, and the buttons that went to it (they'd do nothing).
    private func remove(_ layer: Layer) {
        let goes = { (r: Remap) in r.layer == layer.id || (r.to.kind == .layer && r.to.layer == layer.id) }
        let holdsIt = { (r: Remap) in r.hold?.kind == .layer && r.hold?.layer == layer.id }
        let count = prefs.remaps.filter(goes).count
        let holds = prefs.remaps.filter { holdsIt($0) && !goes($0) }.count
        if count + holds > 0 {
            let a = NSAlert()
            a.messageText = "Remove the “\(layer.name)” layer?"
            a.informativeText = [
                count == 0 ? nil : count == 1 ? "One button remap goes with it." : "\(count) button remaps go with it.",
                holds == 0 ? nil : holds == 1 ? "One button loses what it does when held." : "\(holds) buttons lose what they do when held.",
                "This can't be undone."].compactMap { $0 }.joined(separator: " ")
            a.addButton(withTitle: "Remove").hasDestructiveAction = true
            a.addButton(withTitle: "Cancel")
            guard a.runModal() == .alertFirstButtonReturn else { return }
        }
        guard prefs.layers.count > 1 else { return }
        prefs.layers.removeAll { $0.id == layer.id }
        prefs.remaps.removeAll(where: goes)
        for i in prefs.remaps.indices where holdsIt(prefs.remaps[i]) { prefs.remaps[i].hold = nil }   // its tap stays
    }

    func move(_ by: Int) {
        let to = index + by
        guard prefs.layers.indices.contains(to) else { return }
        prefs.layers.swapAt(index, to)
    }
}

/// A Proteus button that jumps straight to a layer: Detect it, then choose Hold (only
/// while held) or Press (switch and stay). Stored as an every-layer "go to layer" remap.
struct LayerButton: View {
    let layer: Layer
    @ObservedObject var prefs = Prefs.shared

    private var index: Int? {
        prefs.remaps.firstIndex { $0.to.kind == .layer && $0.to.layer == layer.id && $0.layer == nil && $0.hold == nil
            && $0.app == nil && $0.controller == nil }
    }

    /// Use this button for the layer. If it already does something else everywhere, ask
    /// first: that other remap would win, and it may be someone's only click.
    private func detected(_ trigger: Trigger) {
        let mine = index.map { prefs.remaps[$0].id }
        guard let other = prefs.remaps.first(where: { $0.from == trigger && $0.id != mine
                                                      && $0.layer == nil && $0.app == nil && $0.controller == nil }) else { assign(trigger); return }
        // Not straight from the press: a modal alert there would hold up the controller's input.
        RunLoop.main.perform(inModes: [.common]) {
            let a = NSAlert()
            a.messageText = "\(trigger.name) already has a job: \(other.to.name)"
            a.informativeText = "Use it for the \(layer.name) layer instead? You can give \(other.to.name) another button on the Buttons page."
            a.addButton(withTitle: "Use for \(layer.name)")
            a.addButton(withTitle: "Cancel")
            guard a.runModal() == .alertFirstButtonReturn else { return }
            prefs.remaps.removeAll { $0.id == other.id }
            assign(trigger)
        }
    }
    private func assign(_ trigger: Trigger) {
        if let i = index { prefs.remaps[i].from = trigger }
        else { prefs.remaps.append(Remap(from: trigger, to: Output(kind: .layer, layer: layer.id, momentary: true))) }
    }

    var body: some View {
        HStack(spacing: 8) {
            Text("Own button").foregroundStyle(.secondary).fixedSize()
            DetectButton(id: layer.id, current: index.flatMap { prefs.remaps[$0].from }, what: "the \(layer.name) layer", labelWidth: 96) { detected($0) }
            // Always laid out the same, so nothing jumps when a button is set.
            Picker("How \(layer.name)'s own button works", selection: Binding(
                get: { index.map { prefs.remaps[$0].to.momentary } ?? true },
                set: { v in if let i = index { prefs.remaps[i].to.momentary = v } })) {
                Text("While held").tag(true)
                Text("Switch").tag(false)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .disabled(index == nil)
            Button { if let i = index { prefs.remaps.remove(at: i) } } label: { Image(systemName: "xmark.circle.fill") }
                .buttonStyle(.borderless).help("Remove this button")
                .accessibilityLabel("Remove \(layer.name)'s own button")
                .opacity(index == nil ? 0 : 1)
                .disabled(index == nil)
        }
    }
}

/// Shows a controller button and lets you set it by pressing it.
struct DetectButton: View {
    let id: UUID
    let current: Trigger?
    var what = "switching layers"   // what it's for, for VoiceOver
    var labelWidth: CGFloat = 120
    let onDetect: (Trigger) -> Void
    @ObservedObject var live = Live.shared

    var body: some View {
        let waiting = live.learning == id
        HStack(spacing: 10) {
            Text(waiting ? "Press a button…" : current?.capName ?? "Not set")
                .foregroundStyle(waiting ? Color.orange : current == nil ? .secondary : .primary)
                .lineLimit(1)
                .frame(width: labelWidth, alignment: .trailing)   // fixed, so nothing shifts while waiting
            Button {
                if waiting { Engine.shared.cancelLearning() } else { Engine.shared.learn(id: id) { onDetect($0) } }
            } label: {
                Text(waiting ? "Cancel" : "Detect…").frame(width: 58)
            }
            .buttonStyle(.glass)
            .disabled(!live.canDetect)
            .help(live.canDetect ? "Then press the button on the controller" : !live.ready ? "Finish Setup first"
                  : live.gamepads.last.map { "Turn on \($0.name) in Settings → Controller first" } ?? "Connect a controller first")
            .accessibilityLabel(waiting ? "Cancel" : "Detect button for \(what), now \(current?.name ?? "not set")")
        }
    }
}

struct ButtonsPane: View {
    @ObservedObject var prefs = Prefs.shared
    @ObservedObject var live = Live.shared
    @State private var scope: UUID? = nil   // nil = every layer
    @State private var appScope: String? = nil   // nil = every app
    @State private var controllerScope: String? = nil   // nil = every controller
    @State private var pickedApps: [String] = []   // chosen in the app menu, maybe with no remaps yet
    @State private var tipsOpen = false

    var body: some View {
        Form {
            Section {
                LivePress()
                HStack(spacing: 12) {
                    Text(live.testing
                         ? "Testing: buttons only show what they'd do\(appScope.map { " in " + Apps.name($0) } ?? ""). Nothing clicks, types or switches layers. To stop, hold any button for 2 seconds, or wait a minute."
                         : "Test safely: buttons show what they'd do here, without doing it.")
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    if live.testing {
                        Button("Stop Testing") { Engine.shared.setTesting(false) }
                            .buttonStyle(.glassProminent).tint(.orange)
                    } else {
                        Button("Start Testing") { Engine.shared.setTesting(true) }
                            .buttonStyle(.glass)
                    }
                }
            } header: {
                HStack {
                    Text("Try it")
                    if live.testing {
                        Label("Testing", systemImage: "flask.fill")
                            .font(.caption.weight(.semibold)).foregroundStyle(.orange)
                    }
                }
            }

            Section {
                scopeBar
                if !prefs.remaps.contains(where: inScope) {
                    Label(emptyText, systemImage: "hand.tap")
                        .foregroundStyle(.secondary)
                }
                ForEach(prefs.remaps.filter(inScope).map(\.id), id: \.self) { id in
                    if let remap = binding(for: id) {
                        RemapRow(remap: remap) { prefs.remaps.removeAll { $0.id == id } }
                    }
                }
            } header: {
                HStack {
                    Text("Remaps")
                    Spacer()
                    Button(action: add) { Label("Add Remap", systemImage: "plus.circle.fill") }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.tint)
                        .controlSize(.small)
                }
            } footer: {
                Text("Click a button's key to detect it again, and what it does to change it. The most specific remap wins: an app's own over every-app ones, then a layer's own, then a controller's own. Holding a button mapped to a click drags, and two quick presses double-click.")
            }

            if usesHold || usesSlow {
                Section {
                    if usesHold {
                        SliderRow(title: "Counts as held after", value: $prefs.holdTime, range: 0.15...1) { String(format: "%.2f s", $0) }
                    }
                    if usesSlow {
                        SliderRow(title: "Slow mode speed", value: $prefs.slowFactor, range: 0.1...0.8) { "\(Int(($0 * 100).rounded()))%" }
                    }
                } header: {
                    Text(usesHold && usesSlow ? "Holding and slow mode" : usesHold ? "Holding" : "Slow mode")
                } footer: {
                    if usesSlow {
                        Text("Slow mode slows the pointer and scrolling, for small targets." + (live.hidSeen ? " With the Proteus in HID mode it slows scrolling only, because macOS moves the pointer." : ""))
                    }
                }
            }

            Section {
                if prefs.offApps.isEmpty {
                    Text("None. InputParty works in every app.").foregroundStyle(.secondary)
                }
                ForEach(prefs.offApps, id: \.self) { id in
                    HStack {
                        AppLabel(id: id)
                        if live.standingAside == id {
                            Text("In front now").font(.caption).foregroundStyle(.orange)
                        }
                        Spacer()
                        Button { prefs.offApps.removeAll { $0 == id } } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                        .help("Turn InputParty back on in \(Apps.name(id))")
                    }
                }
            } header: {
                HStack {
                    Text("Turn off in these apps")
                    Spacer()
                    AppMenu(title: "Add App", exclude: prefs.offApps) { prefs.offApps.append($0) }
                        .controlSize(.small)
                }
            } footer: {
                Text("While one of these apps is in front, InputParty stands aside: your controller goes straight to the app, with nothing remapped. Handy for games." + (live.proteusSeen ? " In gamepad mode macOS can't read a Proteus without InputParty, so it does nothing there. In HID mode it sends its own keys and mouse." : ""))
            }

            if live.hidSeen {
                Section {
                    Toggle("Block Proteus keys that aren't remapped (HID mode)", isOn: $prefs.blockUnmapped)
                } footer: {
                    Text("In HID mode the Proteus types keys, like a keyboard. On: buttons you haven't remapped do nothing, so they can't type stray letters or make apps beep. Off: they send whatever they're set to in Byowave's configurator.")
                }
            }

            Section {
                DisclosureGroup("Tips", isExpanded: $tipsOpen) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Each remap has options, behind the sliders button: do something else when held, repeat a key while held, or drag lock (press once to hold the mouse button down, again to let go). Slow Mode, under Mouse in the menu, slows the pointer for small targets.")
                        Text("Mouse buttons 6–32 and F13–F20 are great for shortcuts: no real mouse or Mac keyboard sends them, so apps like dictation or launchers can use them without clashing with anything." + (live.hidSeen ? " With the Proteus in HID mode, map its buttons to F13–F20 in Byowave's configurator and remap those here, so your keyboard stays untouched." : ""))
                        Text("Buttons start out as A = left click, B = right click, D-pad = arrow keys and Menu = Return, and pressing the left stick in (L3) switches layers. On a PlayStation controller those are Cross, Circle and Options. Change or remove any of them here. Buttons with no remap do nothing." + (live.hidSeen ? " A Proteus in HID mode starts with what's saved on it instead." : ""))
                    }
                    .font(.callout).foregroundStyle(.secondary)
                    .padding(.top, 4)
                }
            }
        }
        .formStyle(.grouped)
        // Testing only lasts while you're here: leaving the page, closing Settings or
        // switching to another app turns it off, so the buttons are never left dead.
        .onDisappear { Engine.shared.setTesting(false); live.testingApp = nil }
        .onChange(of: appScope, initial: true) { live.testingApp = appScope }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            Engine.shared.setTesting(false)
        }
        .onChange(of: prefs.layers) {   // the layer being shown was deleted
            if let scope, !prefs.layers.contains(where: { $0.id == scope }) { self.scope = nil }
        }
    }

    private var usesHold: Bool { prefs.remaps.contains { $0.hold != nil } }
    private var usesSlow: Bool { prefs.remaps.contains { $0.to.kind == .slow || $0.hold?.kind == .slow } }

    private func binding(for id: UUID) -> Binding<Remap>? {
        guard prefs.remaps.contains(where: { $0.id == id }) else { return nil }
        return Binding(
            get: { prefs.remaps.first { $0.id == id } ?? Remap() },
            set: { new in if let i = prefs.remaps.firstIndex(where: { $0.id == id }) { prefs.remaps[i] = new } })
    }

    /// Which remaps to show (and which a new one is for): a layer, a controller and an
    /// app, each "every" or one, as menus in one row, so any number of each fits.
    private var scopeBar: some View {
        HStack(spacing: 8) {
            Text("Showing").foregroundStyle(.secondary)
            Spacer()
            Picker("Layer", selection: $scope) {
                Label(scopeTitle("Every layer", nil), systemImage: "square.3.layers.3d").tag(UUID?.none)
                Divider()
                ForEach(prefs.layers) { Label(scopeTitle($0.name, $0.id), systemImage: $0.stick.symbol).tag(UUID?.some($0.id)) }
            }
            .labelsHidden().fixedSize()
            .help("Remaps for every layer, or one layer's own")
            if controllerKeys.count > 1 {
                Picker("Controller", selection: $controllerScope) {
                    Label(controllerTitle("Every controller", nil), systemImage: "gamecontroller").tag(String?.none)
                    Divider()
                    ForEach(controllerKeys, id: \.self) { key in
                        Label(controllerTitle(Prefs.controllerName(key), key),
                              systemImage: key == Prefs.proteusKey ? "cube.transparent" : "gamecontroller.fill").tag(String?.some(key))
                    }
                }
                .labelsHidden().fixedSize()
                .help("Remaps for every controller, or one controller's own")
            }
            appPicker
        }
    }

    private func inScope(_ r: Remap) -> Bool { r.layer == scope && r.app == appScope && r.controller == controllerScope }

    private func scopeTitle(_ name: String, _ id: UUID?) -> String {
        let n = prefs.remaps.filter { $0.layer == id && $0.app == appScope && $0.controller == controllerScope }.count
        return n > 0 ? "\(name) · \(n)" : name
    }

    private var emptyText: String {
        var parts: [String] = []
        if let scope, let layer = prefs.layers.first(where: { $0.id == scope }) { parts.append("the \(layer.name) layer") }
        if let controllerScope { parts.append("the " + Prefs.controllerName(controllerScope)) }
        if let appScope { parts.append(Apps.name(appScope)) }
        return parts.isEmpty ? "No remaps yet. Click Add Remap, then press a button on your controller."
            : "No remaps just for \(parts.joined(separator: " with ")). Broader remaps still apply."
    }

    /// The Proteus if there's been one, gamepads connected now, and any controller that has
    /// remaps of its own.
    private var controllerKeys: [String] {
        var seen = Set<String>()
        return ((live.proteusSeen ? [Prefs.proteusKey] : []) + live.gamepads.map { Prefs.padKey($0.name) } + prefs.remaps.compactMap(\.controller)
                + [controllerScope].compactMap { $0 })   // the one shown, even if it just disconnected
            .filter { seen.insert($0).inserted }
    }

    private func controllerTitle(_ name: String, _ key: String?) -> String {
        let n = prefs.remaps.filter { $0.controller == key && $0.layer == scope && $0.app == appScope }.count
        return n > 0 ? "\(name) · \(n)" : name
    }

    /// Apps that have remaps of their own, or were just picked.
    private var scopedApps: [String] {
        var seen = Set<String>()
        return (prefs.remaps.compactMap(\.app) + pickedApps + [appScope].compactMap { $0 })
            .filter { seen.insert($0).inserted }
            .sorted { Apps.name($0).localizedStandardCompare(Apps.name($1)) == .orderedAscending }
    }

    /// Every app, or one app's own remaps; adding an app is in the same menu.
    private var appPicker: some View {
        Menu {
            Button { appScope = nil } label: { Label("Every App", systemImage: appScope == nil ? "checkmark" : "macwindow") }
            if !scopedApps.isEmpty { Divider() }
            ForEach(scopedApps, id: \.self) { id in
                let n = prefs.remaps.filter { $0.app == id }.count
                Button { appScope = id } label: {
                    Label { Text((appScope == id ? "✓ " : "") + (n > 0 ? "\(Apps.name(id)) · \(n)" : Apps.name(id))) }
                        icon: { Image(nsImage: Apps.icon(id)) }
                }
            }
            Divider()
            Menu("Add App") {
                AppMenuItems(exclude: scopedApps) { id in
                    if !pickedApps.contains(id) { pickedApps.append(id) }
                    appScope = id
                }
            }
        } label: {
            if let appScope { AppLabel(id: appScope) } else { Label("Every App", systemImage: "macwindow") }
        }
        .fixedSize()
        .help("Remaps for every app, or one app's own")
    }

    /// A new remap, waiting for its button right away.
    private func add() {
        let new = Remap(layer: scope, app: appScope, controller: controllerScope)
        prefs.remaps.append(new)
        guard live.canDetect else { return }
        Engine.shared.learn(id: new.id) { trigger in
            if let i = prefs.remaps.firstIndex(where: { $0.id == new.id }) { prefs.remaps[i].from = trigger }
        }
    }
}

/// The latest press and what it did, live, so you can see what each button does.
struct LivePress: View {
    @ObservedObject var live = Live.shared

    var body: some View {
        HStack(spacing: 10) {
            if let press = live.lastPress {
                ButtonCap(trigger: press.trigger, lit: live.held.contains(press.trigger))
                Image(systemName: "arrow.right").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text(press.result)
                    .foregroundStyle(press.mapped ? .primary : .secondary)
                    .id(press.seq)
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .leading)))
                if live.namesInUse.count > 1 {   // more than one controller: say which
                    Text("on the " + Prefs.controllerName(press.source))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if !live.held.isEmpty {
                    Text("Held: " + live.held.map { $0.name }.sorted().joined(separator: ", "))
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            } else {
                Image(systemName: "hand.tap").foregroundStyle(.secondary)
                Text(live.connected || live.padsInUse
                     ? "Press a button on \(live.namesInUse.count > 1 ? "any" : "your") controller to see what it does."
                     : live.gamepads.last.map { "\($0.name) is connected but not in use. Turn it on in Settings → Controller." }
                     ?? "Connect a controller to see its buttons here.")
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
        .frame(minHeight: 26)
        .animation(.snappy(duration: 0.2), value: live.lastPress)
        .animation(.snappy(duration: 0.12), value: live.held)
        .accessibilityElement(children: .combine)
    }
}

/// A controller button, drawn like the thing you press: Xbox-coloured A/B/X/Y in
/// controller mode, a keycap for everything else. Lights up while held.
struct ButtonCap: View {
    let trigger: Trigger?
    var lit = false
    var waiting = false
    var mono = false   // black and white, like the menu bar, instead of Xbox colours

    var body: some View {
        Group {
            if waiting {
                cap(Text("Press a button…").foregroundStyle(.orange), dashed: true)
            } else if mono, let t = trigger, t.isGIP, let b = GIPButton(rawValue: t.usage), b.faceColor != nil {
                Text(b.name)
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(.primary)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(.fill.secondary))
                    .overlay(Circle().strokeBorder(.primary.opacity(lit ? 0.8 : 0.35), lineWidth: lit ? 2 : 1))
            } else if let t = trigger, t.isGIP, let b = GIPButton(rawValue: t.usage), let color = b.faceColor {
                Text(b.name)
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(b == .y ? Color.black.opacity(0.85) : .white)   // white on yellow is hard to read
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(color.gradient))
                    .overlay(Circle().strokeBorder(.white.opacity(0.25), lineWidth: 0.75))
                    .overlay(Circle().strokeBorder(lit ? Color.white.opacity(0.9) : .clear, lineWidth: 2))
                    .shadow(color: lit ? color.opacity(0.8) : .clear, radius: 6)
            } else if let t = trigger {
                cap(HStack(spacing: 4) {
                    if t.isMouseButton { Image(systemName: "computermouse") }
                    Text(t.capName)
                }
                .foregroundStyle(lit ? Color.white : .primary), dashed: false)
            } else {
                cap(Text("Detect…").foregroundStyle(.secondary), dashed: true)
            }
        }
        .scaleEffect(lit ? 0.92 : 1)
        .animation(.spring(duration: 0.18), value: lit)
    }

    private func cap(_ label: some View, dashed: Bool) -> some View {
        label
            .font(.system(.callout, design: .rounded).weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 8)
            .frame(minWidth: 30, minHeight: 24)
            .background(RoundedRectangle(cornerRadius: 6)
                .fill(lit ? AnyShapeStyle(Color.accentColor.gradient) : AnyShapeStyle(.fill.tertiary)))
            .overlay(RoundedRectangle(cornerRadius: 6)
                .strokeBorder(.separator, style: StrokeStyle(lineWidth: 1, dash: dashed ? [3, 2] : [])))
            .shadow(color: lit ? Color.accentColor.opacity(0.6) : .black.opacity(0.12), radius: lit ? 6 : 0.5, y: lit ? 0 : 1)
    }
}

extension GIPButton {
    /// The colours of the Xbox face buttons.
    var faceColor: Color? {
        switch self {
        case .a: Color(red: 0x10 / 255, green: 0x7C / 255, blue: 0x10 / 255)
        case .b: Color(red: 0xD1 / 255, green: 0x34 / 255, blue: 0x38 / 255)
        case .x: Color(red: 0x00 / 255, green: 0x78 / 255, blue: 0xD4 / 255)
        case .y: Color(red: 0xE6 / 255, green: 0xA7 / 255, blue: 0x00 / 255)
        default: nil
        }
    }
}

extension Trigger {
    /// A short name for a keycap.
    var capName: String {
        if self == .stickClick { return "E · stick click" }
        if isGIP, let b = GIPButton(rawValue: usage) {
            switch b {
            case .dpadUp: return "D-pad ↑"
            case .dpadDown: return "D-pad ↓"
            case .dpadLeft: return "D-pad ←"
            case .dpadRight: return "D-pad →"
            case .l3: return "L3 · left stick"
            case .r3: return "R3 · right stick"
            default: return b.name
            }
        }
        if page == 0x07, let arrow = [0x4F: "→", 0x50: "←", 0x51: "↓", 0x52: "↑"][usage] { return arrow }
        return name
    }
}

/// One remap on one line: the button → what it does.
struct RemapRow: View {
    @Binding var remap: Remap
    var delete: () -> Void
    @ObservedObject var prefs = Prefs.shared
    @ObservedObject var live = Live.shared
    @State private var recording: WritableKeyPath<Remap, Output>?   // which output a shortcut is recorded for
    @State private var monitor: Any?
    @State private var options = false

    private var isModeButton: Bool { remap.from.map(prefs.isModeButton) ?? false }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            mainLine
            if remap.hold != nil { holdLine }
        }
        .padding(.vertical, 2)
        .onDisappear(perform: stopRecording)
    }

    /// The button, and what it does (or, with a hold action, what a quick tap does).
    private var mainLine: some View {
        let lit = remap.from.map { live.held.contains($0) } ?? false
        return HStack(spacing: 10) {
            Button(action: detect) {
                ButtonCap(trigger: remap.from, lit: lit, waiting: live.learning == remap.id)
            }
            .buttonStyle(.plain)
            .frame(width: 112, alignment: .leading)
            .help(live.learning == remap.id ? "Press a button on the controller, or click to cancel"
                  : "Click, then press a button on the controller to change which one this is")
            .accessibilityLabel("Button: \(remap.from?.name ?? "not set")")

            Image(systemName: "arrow.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(lit ? Color.accentColor : .secondary)

            if remap.hold != nil { Text("Tap").font(.callout).foregroundStyle(.secondary) }
            OutputMenu(output: $remap.to, recording: recording == \.to, record: { startRecording(\.to) }, picked: stopRecording)

            // A tap can't last, so with a hold action these always switch.
            if remap.to.kind == .layer || remap.to.kind == .slow, remap.hold == nil { momentaryPicker($remap.to) }

            Button { options.toggle() } label: {
                Image(systemName: "slider.horizontal.3").foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help("Options: tap and hold, key repeat, drag lock")
            .accessibilityLabel("Options for \(remap.from?.name ?? "unset button")")
            .popover(isPresented: $options, arrowEdge: .bottom) { optionsPopover }

            Spacer(minLength: 8)

            if isModeButton {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .help("This is the mode button, so it switches layers instead of doing this.")
                    .accessibilityLabel("Warning: this is the mode button, so it switches layers instead")
            } else if prefs.shadowed(remap) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .help("Another remap above already uses this button here, so this one does nothing.")
                    .accessibilityLabel("Warning: another remap already uses this button here, so this one does nothing")
            }
            Button(role: .destructive, action: delete) {
                Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help("Remove this remap")
            .accessibilityLabel("Remove remap for \(remap.from?.name ?? "unset button")")
        }
    }

    /// What holding the button does instead.
    @ViewBuilder private var holdLine: some View {
        if let hold = Binding($remap.hold) {
            HStack(spacing: 10) {
                Text("Hold").font(.callout).foregroundStyle(.secondary)
                OutputMenu(output: hold, recording: recording == \.held, record: { startRecording(\.held) }, picked: stopRecording)
                if hold.wrappedValue.kind == .layer || hold.wrappedValue.kind == .slow { momentaryPicker(hold) }
                Button { stopRecording(); remap.hold = nil } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                    .buttonStyle(.borderless)
                    .help("Do the same thing whether it's tapped or held")
                    .accessibilityLabel("Remove the hold action for \(remap.from?.name ?? "unset button")")
            }
            .padding(.leading, 144)   // under the main line's action
        }
    }

    private func momentaryPicker(_ output: Binding<Output>) -> some View {
        Picker("Switch, or while held", selection: output.momentary) {
            Text("Switch").tag(false)
            Text("While held").tag(true)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.small)
        .fixedSize()
    }

    private func detect() {
        if live.learning == remap.id { Engine.shared.cancelLearning(); return }
        stopRecording()
        Engine.shared.learn(id: remap.id) { remap.from = $0 }
    }

    private var optionsPopover: some View {
        VStack(alignment: .leading, spacing: 14) {
            if remap.to.kind == .key {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Shortcut").font(.headline)
                    HStack(spacing: 12) {
                        Toggle("⌃ Ctrl", isOn: $remap.to.control)
                        Toggle("⌥ Opt", isOn: $remap.to.option)
                        Toggle("⇧ Shift", isOn: $remap.to.shift)
                        Toggle("⌘ Cmd", isOn: $remap.to.command)
                    }
                    Picker("Key", selection: $remap.to.key) {
                        ForEach(Trigger.keyChoices, id: \.self) { Text(Trigger.keyNames[$0] ?? "?").tag($0) }
                    }
                    .frame(width: 220)
                }
                option("Repeat while held", $remap.to.repeats,
                       "Like holding a key on a keyboard, at your Mac's key repeat speed. Good for arrows and Backspace. Stops by itself after \(Int(Engine.repeatLimit)) seconds.")
                    .disabled(remap.hold != nil)
            }
            if remap.to.kind == .mouse {
                option("Drag lock", $remap.to.lock,
                       "Press once to hold the mouse button down, and again to let go, so you can drag without keeping the button pressed.")
            }
            option("Do something else when held", Binding(
                get: { remap.hold != nil },
                set: { on in
                    stopRecording()
                    if on { remap.to.repeats = false }   // a tap is too short to repeat
                    remap.hold = on ? Output(kind: .mouse, button: remap.to.kind == .mouse && remap.to.button == 2 ? 1 : 2) : nil
                }),
                   "A quick tap does one thing, and holding the button does another. The tap then happens when you let go" + (remap.to.kind == .mouse && !remap.to.lock ? ", so this button can't drag." : "."))
        }
        .toggleStyle(.checkbox)
        .padding(16)
        .frame(width: 340, alignment: .leading)
    }

    private func option(_ title: String, _ on: Binding<Bool>, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Toggle(title, isOn: on).accessibilityHint(detail)
            Text(detail).font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 20)
                .accessibilityHidden(true)   // the checkbox reads it
        }
    }

    /// Record a shortcut: the next key pressed on the keyboard, modifiers and all.
    private func startRecording(_ output: WritableKeyPath<Remap, Output>) {
        stopRecording()
        Engine.shared.cancelLearning()
        recording = output
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if output == \.held, remap.hold == nil { stopRecording(); return event }   // it's gone
            let f0 = event.modifierFlags.intersection([.command, .option, .control, .shift])
            if event.keyCode == 53, f0.isEmpty { stopRecording(); return nil }   // bare Escape cancels
            guard let usage = Trigger.usageForKeyCode[Int64(event.keyCode)] else { return nil }
            let f = event.modifierFlags
            var out = remap[keyPath: output]   // only now: cancelling leaves the remap as it was
            out.kind = .key; out.key = usage
            out.command = f.contains(.command); out.option = f.contains(.option)
            out.control = f.contains(.control); out.shift = f.contains(.shift)
            remap[keyPath: output] = out.tidied
            stopRecording()
            return nil   // don't let the shortcut do anything else while recording
        }
    }

    private func stopRecording() {
        recording = nil
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}

private extension Remap {
    /// What holding does, for recording a shortcut into it.
    var held: Output {
        get { hold ?? Output() }
        set { hold = newValue }
    }
}

/// Everything a remap can do, in one menu: clicks, keys, actions and layers.
struct OutputMenu: View {
    @Binding var output: Output
    var recording: Bool
    var record: () -> Void
    var picked: () -> Void   // something was chosen: a shortcut being recorded isn't wanted now
    @ObservedObject var prefs = Prefs.shared

    var body: some View {
        Menu {
            Section("Mouse") {
                ForEach(1...5, id: \.self) { n in
                    item(Output.buttonName(n), output.kind == .mouse && output.button == n) { $0.kind = .mouse; $0.button = n }
                }
                Menu("More Mouse Buttons") {
                    ForEach(6...32, id: \.self) { n in
                        item(Output.buttonName(n), output.kind == .mouse && output.button == n) { $0.kind = .mouse; $0.button = n }
                    }
                }
                item("Slow Mode", output.kind == .slow) { $0.kind = .slow; $0.momentary = true }
            }
            Section("Keyboard") {
                Button("Record Shortcut…", systemImage: "record.circle", action: record)
                Menu("Key") {
                    ForEach(Trigger.keyChoices, id: \.self) { k in
                        item(Trigger.keyNames[k] ?? "?", output.kind == .key && output.key == k) { $0.kind = .key; $0.key = k }
                    }
                }
            }
            Section("Action") {
                ForEach(SystemAction.allCases) { a in
                    item(a.title, output.kind == .action && output.system == a) { $0.kind = .action; $0.system = a }
                }
            }
            if !prefs.layers.isEmpty {
                Section("Layer") {
                    ForEach(prefs.layers) { l in
                        item("Go to \(l.name)", output.kind == .layer && output.layer == l.id) { $0.kind = .layer; $0.layer = l.id }
                    }
                }
            }
        } label: {
            Label(recording ? "Press a shortcut…" : title, systemImage: icon)
                .foregroundStyle(recording ? .orange : .primary)
        }
        .menuStyle(.button)
        .buttonStyle(.bordered)
        .fixedSize()
        .accessibilityLabel("Does: \(recording ? "recording a shortcut" : title)")
        .help(output.kind == .action ? "Uses macOS's standard shortcut. If you've changed it in System Settings → Keyboard → Keyboard Shortcuts, use a key remap instead." : "")
    }

    private var title: String {
        switch output.kind {
        case .layer:
            guard let name = prefs.layers.first(where: { $0.id == output.layer })?.name else { return "Choose a layer…" }
            return "Go to \(name)"
        default:
            return output.name
        }
    }

    private var icon: String {
        switch output.kind {
        case .mouse: "computermouse"
        case .key: "keyboard"
        case .action: "sparkles"
        case .layer: "square.3.layers.3d"
        case .slow: "tortoise"
        }
    }

    private func item(_ title: String, _ selected: Bool, _ apply: @escaping (inout Output) -> Void) -> some View {
        Button {
            picked()
            var o = output
            apply(&o)
            output = o.tidied
        } label: {
            if selected { Label(title, systemImage: "checkmark") } else { Text(title) }
        }
    }
}

/// A word about Aurora Glass, the developer's menu bar app, which InputParty can use
/// to flash the layer name.
struct AuroraGlassPromo: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "sparkles").font(.title3).foregroundStyle(.tint).frame(width: 26)
            VStack(alignment: .leading, spacing: 4) {
                Text("Aurora Glass").font(.headline)
                Text(Aurora.path == nil
                     ? "My menu bar app. Install it and InputParty can flash the layer name on screen with it."
                     : "Installed. Choose Aurora Glass above to flash the layer name with it.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Link(Aurora.path == nil ? "Get Aurora Glass at auroraglass.app" : "auroraglass.app",
                     destination: URL(string: "https://auroraglass.app")!)
                    .font(.callout)
            }
        }
        .padding(.vertical, 4)
    }
}

struct StatsPane: View {
    @ObservedObject var stats = Stats.shared
    @ObservedObject var prefs = Prefs.shared
    @State private var allTime = false

    var body: some View {
        let s = allTime ? stats.total : stats.today
        let metres = (s["scrollPoints"] ?? 0) * Stats.mmPerPoint / 1000
        let seconds = s["scrollSeconds"] ?? 0
        Form {
            Section {
                Picker("Show stats for", selection: $allTime) {
                    Text("Today").tag(false)
                    Text("All time").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                StatBlock(symbol: "arrow.up.and.down", title: "Scrolled", value: FunUnits.distance(metres),
                          detail: FunUnits.distanceComparison(metres) ?? "Nothing yet. Go read something long.")
                StatBlock(symbol: "clock", title: "Time spent scrolling", value: FunUnits.duration(seconds),
                          detail: FunUnits.durationComparison(seconds) ?? "")
                HStack(spacing: 12) {
                    MiniStat(title: "Layer switches", value: s["layerSwitches"] ?? 0)
                    MiniStat(title: "Button presses", value: s["buttonPresses"] ?? 0)
                    MiniStat(title: "App switches", value: s["appSteps"] ?? 0)
                    MiniStat(title: "Space changes", value: s["spaceSteps"] ?? 0)
                }
                .padding(.vertical, 4)
            } header: {
                Text("Your controllers")
            }
            Section {
                Toggle("Keep stats", isOn: $prefs.keepStats)
                Picker("Distances in", selection: $prefs.statsUnits) {
                    ForEach(StatsUnits.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                HStack {
                    Text("Stats stay on this Mac. They're never sent anywhere.")
                        .font(.callout).foregroundStyle(.secondary)
                    Spacer()
                    Button("Reset Stats", role: .destructive) { stats.reset() }
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { stats.flush() }
    }
}

struct StatBlock: View {
    let symbol: String, title: String, value: String, detail: String
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol).font(.title2).foregroundStyle(.tint).frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption).foregroundStyle(.secondary).textCase(.uppercase)
                Text(value).font(.system(size: 30, weight: .semibold, design: .rounded)).monospacedDigit()
                    .contentTransition(.numericText())
                if !detail.isEmpty { Text(detail).foregroundStyle(.secondary) }
            }
        }
        .padding(.vertical, 4)
    }
}

struct MiniStat: View {
    let title: String, value: Double
    var body: some View {
        VStack(spacing: 2) {
            Text(Int(value).formatted()).font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit()
            Text(title).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(.fill.quinary, in: .rect(cornerRadius: 10))
    }
}

struct IndicatorPane: View {
    @ObservedObject var prefs = Prefs.shared
    var body: some View {
        Form {
            Section {
                Picker("Show the layer with", selection: $prefs.indicator) {
                    ForEach(Indicator.allCases) { option in
                        Text(option.title).tag(option)
                            .disabled(option == .aurora && Aurora.path == nil)
                    }
                }
                .pickerStyle(.radioGroup)
                if prefs.indicator == .hud || (prefs.indicator != .iconOnly && Aurora.path == nil) {
                    Picker("Pop-up position", selection: $prefs.hudPlace) {
                        Text("Next to the pointer").tag(HUDPlace.pointer)
                        Text("Bottom of the screen").tag(HUDPlace.bottom)
                    }
                }
                HStack {
                    Text("Try it")
                    Spacer()
                    Button("Preview") { Feedback.layerChanged(Engine.shared.layer) }.buttonStyle(.glass)
                }
                AuroraGlassPromo()
            } header: {
                Text("On screen")
            } footer: {
                Text("The menu bar icon always shows the layer: a stick for pointer, arrows for scroll.")
            }
            Section {
                Toggle("Show the button you press", isOn: $prefs.showPresses)
                Toggle("Show A, B, X and Y in color", isOn: $prefs.pressColors)
                    .disabled(!prefs.showPresses && !prefs.training)
                Toggle("Training mode: also show what each press does", isOn: $prefs.training)
                if prefs.training, prefs.trainingUntil > 0 {
                    Text("Turns itself off \(Date(timeIntervalSince1970: prefs.trainingUntil).formatted(.relative(presentation: .named))), or turn it off here any time.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                HStack {
                    Text("Try it")
                    Spacer()
                    Button("Preview") { PressBadge.shared.preview() }.buttonStyle(.glass)
                }
            } header: {
                Text("Button presses")
            } footer: {
                Text("Each press pops up next to the pointer, where the scroll badge sits, so you can see which button you hit. Buttons go by their Xbox names: on a PlayStation controller, Cross is A, Circle is B, Square is X and Triangle is Y. Training mode adds what each press did (Left click, Go to Scroll…), to help you learn your layout.")
            }
            Section {
                Toggle("Tell me when a controller's battery is low", isOn: $prefs.warnBattery)
            } header: {
                Text("Battery")
            } footer: {
                Text("Pops up once, for any controller in use that reports its battery. The menu shows a low battery either way." + (Live.shared.hidSeen ? " A Proteus reports it in gamepad mode, not in HID mode." : ""))
            }
            Section {
                Toggle("Play a sound when the layer changes", isOn: $prefs.sound)
                if prefs.sound {
                    ForEach($prefs.layers) { $layer in
                        SoundPicker(title: layer.name, selection: $layer.sound, volume: prefs.soundVolume)
                    }
                    SliderRow(title: "Volume", value: $prefs.soundVolume, range: 0.05...1) { "\(Int($0 * 100))%" }
                }
            } header: {
                Text("Sound")
            } footer: {
                Text("Off by default. Pick any of the Mac's alert sounds; to add your own, put them in ~/Library/Sounds.")
            }
        }
        .formStyle(.grouped)
    }
}

struct GeneralPane: View {
    @ObservedObject var prefs = Prefs.shared
    @ObservedObject var live = Live.shared
    var openSetup: () -> Void

    var body: some View {
        Form {
            Section {
                LoginToggle()
            }
            Section {
                CheckRow(title: ControlAccess.name, ok: live.accessibility && live.tapOn && !live.accessLimited)
                if live.inputMonitoringNeeded {
                    CheckRow(title: "Input Monitoring (Proteus in HID mode)", ok: live.inputMonitoring && live.hidOpen)
                }
                CheckRow(title: "Controller connected", ok: live.connected || live.padsInUse)
                HStack {
                    Spacer()
                    Button("Setup & Permissions…", action: openSetup).buttonStyle(.glass)
                }
            } header: {
                Text("Setup")
            }
            if live.hidSeen {
                Section {
                    LabeledContent("Full tilt", value: "\(Int(prefs.stickMax)) per report")
                    HStack {
                        Text("Learned automatically. If the stick never reaches the edge of the preview, reset and push it all the way once.")
                            .font(.callout).foregroundStyle(.secondary)
                        Spacer()
                        Button("Reset") { prefs.stickMax = 1 }
                    }
                } header: {
                    Text("Proteus stick range (HID mode)")
                }
            }
            Section {
                HStack {
                    Text("Save your setup to a file to keep or share, or load one someone shared.")
                        .font(.callout).foregroundStyle(.secondary)
                    Spacer()
                    Button("Export…") { SettingsFile.export() }.buttonStyle(.glass)
                    Button("Import…") { SettingsFile.importFile() }.buttonStyle(.glass)
                }
                HStack {
                    Text("Start over with everything as it was on a fresh install.")
                        .font(.callout).foregroundStyle(.secondary)
                    Spacer()
                    Button("Reset to Factory Settings…", role: .destructive) { SettingsFile.confirmReset() }
                }
            } header: {
                Text("Your settings")
            }
            Section {
                UpdatesView()
                Toggle("Check for updates automatically", isOn: $prefs.checkUpdates)
            } header: {
                Text("Updates")
            }
            Section("About") {
                LabeledContent("Made by", value: "Joshua Gourneau")
                LabeledContent("Also from the developer") {
                    Link("Aurora Glass", destination: URL(string: "https://auroraglass.app")!)
                }
                LabeledContent("Source") {
                    Link("github.com/gourneau/inputparty", destination: URL(string: "https://github.com/gourneau/inputparty")!)
                }
                LabeledContent("License", value: "Apache 2.0")
            }
        }
        .formStyle(.grouped)
    }
}

/// Open at login, as macOS has it (it can also be changed or refused in System Settings).
struct LoginToggle: View {
    static let moveFirst = "Move InputParty to Applications first. macOS is running it from a temporary copy."
    var explains = true   // say why it's off (Setup says so itself)
    @State private var status = SMAppService.mainApp.status
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Open at login", isOn: Binding(get: { status == .enabled }, set: set))
                .disabled(AppFolder.temporary)   // it would remember a copy that's about to be gone
            if AppFolder.temporary, explains {
                Text(Self.moveFirst).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            } else if status == .requiresApproval {
                Button("Allow it in System Settings…") { SMAppService.openSystemSettingsLoginItems() }
                    .buttonStyle(.link).font(.caption)
            } else if let problem {
                Text(problem).font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear { status = SMAppService.mainApp.status }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            status = SMAppService.mainApp.status
        }
    }

    private func set(_ on: Bool) {
        problem = nil
        do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
        catch { problem = "macOS said no: \(error.localizedDescription)" }
        status = SMAppService.mainApp.status
        if (status == .enabled) == on { problem = nil }   // it was that way already
    }
}

/// Pick a sound; choosing one plays it, and the speaker button plays it again.
struct SoundPicker: View {
    let title: String
    @Binding var selection: String
    let volume: Double
    private let names = Sounds.names

    var body: some View {
        HStack {
            Picker(title, selection: $selection) {
                ForEach(names, id: \.self) { Text($0).tag($0) }
                Text("None").tag("")
                if !selection.isEmpty && !names.contains(selection) { Text(selection).tag(selection) }
            }
            .onChange(of: selection) { _, name in if !name.isEmpty { Sounds.play(name, volume: volume) } }
            Button {
                Sounds.play(selection, volume: volume)
            } label: {
                Image(systemName: "speaker.wave.2.fill")
            }
            .buttonStyle(.borderless)
            .help("Play \(selection)")
        }
    }
}

struct CheckRow: View {
    let title: String, ok: Bool
    var body: some View {
        LabeledContent(title) {
            Label(ok ? "Done" : "Not yet", systemImage: ok ? "checkmark.circle.fill" : "circle.dashed")
                .foregroundStyle(ok ? .green : .secondary)
        }
    }
}

struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let format: (Double) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(format(value)).monospacedDigit().foregroundStyle(.secondary)
            }
            Slider(value: $value, in: range) { Text(title) }.labelsHidden()
                .accessibilityValue(format(value))
        }
        .padding(.vertical, 2)
    }
}

/// The stick from above: its position, the dead zone and the full-tilt ring.
struct StickPreview: View {
    var point: CGPoint
    var deadZone: Double
    var threshold: Double?
    var active: Bool
    var size: CGFloat = 112

    var body: some View {
        let puck = size * 0.2
        ZStack {
            Circle().fill(.fill.tertiary)
            Circle().strokeBorder(.separator, lineWidth: 1)
            Circle().fill(.fill.secondary).frame(width: size * deadZone, height: size * deadZone)
            if let threshold {
                Circle().stroke(Color.orange.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    .frame(width: size * threshold, height: size * threshold)
            }
            Circle()
                .fill(active ? AnyShapeStyle(Color.accentColor.gradient) : AnyShapeStyle(Color.gray.gradient))
                .frame(width: puck, height: puck)
                .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
                .offset(x: point.x * (size - puck) / 2, y: point.y * (size - puck) / 2)
                .animation(.linear(duration: 1.0 / 30), value: point)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Stick position")
    }
}

// MARK: Setup

struct SetupView: View {
    @ObservedObject var live = Live.shared
    @ObservedObject var prefs = Prefs.shared
    var close: () -> Void
    var openSettings: (String) -> Void = { _ in }
    /// 0: the steps, a controller and its permissions. 1: a few optional choices.
    private var page: Int { get { live.setupPage } nonmutating set { live.setupPage = newValue } }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                Group {
                    if page == 0 { permissionsPage } else { choicesPage }
                }
                .padding(.horizontal, 32).padding(.top, 24).padding(.bottom, 16)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            Divider()
            bottomBar
        }
        .animation(.smooth, value: live.ready)
        .animation(.smooth, value: live.connected)
        .animation(.smooth, value: page)
        .scrollEdgeEffectStyle(.hard, for: .top)   // text scrolls under a solid bar, not into the title
    }

    private var controllerDone: Bool { live.padsInUse || (live.connected && live.heardInput) }
    private var controlDone: Bool { live.accessibility && live.tapOn && !live.accessLimited }
    private var allDone: Bool { controllerDone && controlDone && !live.hidBlocked }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {   // which page
                ForEach(0..<2) { i in
                    Circle().fill(i == page ? AnyShapeStyle(.tint) : AnyShapeStyle(.fill.secondary)).frame(width: 7, height: 7)
                }
            }
            Spacer()
            if page == 0 {
                Button(allDone ? "Close" : "Skip for Now", action: close)
                    .buttonStyle(.glass).controlSize(.large)
                Button("Continue") { page = 1 }
                    .buttonStyle(.glassProminent).controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            } else {
                Button("Back") { page = 0 }
                    .buttonStyle(.glass).controlSize(.large)
                Button("Done", action: close)
                    .buttonStyle(.glassProminent).controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 14)
    }

    // MARK: Page 2: make it yours

    private enum Training: Hashable { case off, week, always }
    private var training: Binding<Training> {
        Binding(get: { !prefs.training ? .off : prefs.trainingUntil > 0 ? .week : .always },
                set: {
                    switch $0 {
                    case .off: prefs.training = false
                    case .week: prefs.train(for: 7 * 24 * 3600)
                    case .always: prefs.training = true
                    }
                })
    }

    private var choicesPage: some View {
        VStack(spacing: 22) {
            VStack(spacing: 8) {
                Image(systemName: "slider.horizontal.3").font(.system(size: 40)).foregroundStyle(.tint)
                Text("Make It Yours").font(.title.weight(.semibold))
                Text("A few choices to start with. All optional: skip any of them, and change them any time in Settings.")
                    .foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            VStack(spacing: 12) {
                Choice(symbol: "graduationcap", title: "Training mode", more: "indicator", openSettings: openSettings,
                       detail: "While you learn the controller, each button you press pops up by the pointer with what it did, like “Left click” or “Go to Scroll”. Recommended for your first week.") {
                    Picker("Training mode", selection: training) {
                        Text("Off").tag(Training.off)
                        Text("First Week").tag(Training.week)
                        Text("Always").tag(Training.always)
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                    if prefs.training, prefs.trainingUntil > 0 {
                        Text("Turns itself off \(Date(timeIntervalSince1970: prefs.trainingUntil).formatted(.relative(presentation: .named))).")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Choice(symbol: "hand.tap", title: "Show the button you press", more: "indicator", openSettings: openSettings,
                       detail: "A little badge by the pointer each time you press a button.", inline: true) {
                    Toggle("Show the button you press", isOn: $prefs.showPresses).labelsHidden().toggleStyle(.switch)
                }
                Choice(symbol: "arrow.up.and.down", title: "Scroll badge", more: "scrolling", openSettings: openSettings,
                       detail: "In the Scroll layer, a badge by the pointer that glows on the side you're scrolling toward, more the faster you go.", inline: true) {
                    Toggle("Scroll badge", isOn: $prefs.pointerBadge).labelsHidden().toggleStyle(.switch)
                }
                Choice(symbol: "square.3.layers.3d", title: "The mode button", more: "modeButton", openSettings: openSettings,
                       detail: "Pressing \(live.modeButtonIsDefault ? live.stickName + " in" : live.modeButton.name) steps to the next layer (Pointer, Scroll…). Or hold it for the next layer, and let go to come back.") {
                    Picker("The mode button", selection: $prefs.behavior) {
                        Text("Press to Switch").tag(ButtonBehavior.toggle)
                        Text("Hold").tag(ButtonBehavior.hold)
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                }
                Choice(symbol: "speaker.wave.2", title: "Sounds", more: "indicator", openSettings: openSettings,
                       detail: "A short sound when the layer changes, so you know without looking.", inline: true) {
                    Toggle("Sounds", isOn: $prefs.sound).labelsHidden().toggleStyle(.switch)
                }
                Choice(symbol: "gamecontroller", title: live.proteusHere ? "Other controllers" : "Gamepads", more: "controller", openSettings: openSettings,
                       detail: "Use Xbox, PlayStation and other controllers macOS supports, with the same layers and buttons. Off leaves them to games." + (live.gamepads.isEmpty ? "" : " Connected now: " + live.gamepads.map(\.name).joined(separator: ", ") + "."), inline: true) {
                    Toggle(live.proteusHere ? "Use other controllers" : "Use gamepads", isOn: Binding(get: { prefs.gamepadUse == .on }, set: { Engine.shared.useGamepads($0) }))
                        .labelsHidden().toggleStyle(.switch)
                }
                Choice(symbol: "power", title: "Open at login", more: "general", openSettings: openSettings,
                       detail: AppFolder.temporary ? LoginToggle.moveFirst : "Start InputParty when you log in, so your controller always works.", inline: true) {
                    LoginToggle(explains: false).labelsHidden().toggleStyle(.switch)
                }
            }
            Button("Open All Settings…") { openSettings("overview") }
                .buttonStyle(.link)
        }
    }

    // MARK: Page 1: a controller, and what it needs

    /// The controller comes first: it decides which permissions are needed. Nearly always
    /// that's one. Input Monitoring is only for a Proteus in HID mode, and only shown then.
    private var permissionsPage: some View {
        VStack(spacing: 22) {
            VStack(spacing: 8) {
                Text("Set Up InputParty").font(.title.weight(.semibold))
                Text("\(live.inputMonitoringNeeded ? "Three" : "Two") steps. Each one checks itself off as you go.")
                    .foregroundStyle(.secondary)
            }

            if let lost = live.permissionLost {
                notice(lost, symbol: "exclamationmark.triangle.fill", color: .orange)
            } else if let news = live.setupNews {
                notice(news + (allDone ? "" : " Here's what's left."), symbol: "checkmark.circle.fill", color: .green)
            }

            VStack(spacing: 12) {
                connectStep
                controlStep
                if live.inputMonitoringNeeded { inputStep }
            }

            if allDone {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(.green).font(.title2)
                    Text("All set. " + tryIt).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 18).padding(.vertical, 12)
                .glassEffect(.regular.tint(.green.opacity(0.25)), in: .capsule)
            }
        }
    }

    private func notice(_ text: String, symbol: String, color: Color) -> some View {
        Label { Text(text).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: symbol).foregroundStyle(color) }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .glassEffect(.regular.tint(color.opacity(0.18)), in: .rect(cornerRadius: 16))
    }

    /// The first thing to try, in words that need no explaining while the settings are the ones it came with.
    private var tryIt: String {
        let next = prefs.layers.isEmpty ? nil : prefs.layers[min(Engine.shared.nextLayerIndex, prefs.layers.count - 1)]
        if live.modeButtonIsDefault, prefs.behavior == .toggle, live.action == .pointer, next?.stick == .scroll {
            let click = !live.onHID && prefs.clicksWithAB ? " A clicks and B right-clicks (Cross and Circle on a PlayStation controller)." : ""
            return "Push \(live.stickName) to move the pointer, and press it in to switch to scrolling." + click
        }
        return "\(prefs.behavior == .hold ? "Hold" : "Press") \(live.modeButton.name) to switch layers. Now in the \(live.layerName) layer."
    }

    private var connectStep: some View {
        Step(number: 1, done: controllerDone, title: controllerDone ? live.connectedText : "Connect your controller",
             detail: "Connect an Xbox, PlayStation, Switch Pro, 8BitDo or other controller by USB or Bluetooth. For a Byowave Proteus, plug in its wireless dongle.") {
            if !live.gamepads.isEmpty {
                ForEach(live.gamepads) { pad in StatusLine(ok: true, text: "\(pad.name) is connected") }
                HStack(spacing: 12) {
                    Button(live.gamepads.count == 1 ? "Use It" : "Use Them") { Engine.shared.useGamepads(true) }
                        .buttonStyle(.glassProminent)
                    Text("Games still get its input too.").font(.callout).foregroundStyle(.secondary)
                }
            }
            if live.proteusHere { proteusLines }
            if live.gamepads.isEmpty && !live.proteusHere {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Waiting for a controller…").foregroundStyle(.secondary)
                }
                Button("Open Bluetooth Settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings")!)
                }
                .buttonStyle(.glass)
            }
        }
    }

    /// Where a Proteus is up to: its dongle, then the controller itself.
    @ViewBuilder private var proteusLines: some View {
        let usb = live.usbProducts
        VStack(alignment: .leading, spacing: 6) {
            if live.connected {
                StatusLine(ok: true, text: live.gipOpen && !live.hidConnected ? "Proteus dongle plugged in, in gamepad mode" : "Proteus dongle plugged in, in HID mode")
                StatusLine(ok: live.heardInput, text: live.heardInput ? "Proteus on and responding"
                           : "Turn the Proteus on with the power button (the triangle) on its power cube, then press any button")
            } else if live.hidBlocked {
                StatusLine(ok: true, text: "Proteus dongle plugged in, in HID mode. It can be read once the steps below are done.")
            } else if usb.contains(proteusGIPProduct) {
                StatusLine(ok: false, text: live.gipError.map { "The Proteus dongle is plugged in, but InputParty can't open it: \($0). Trying again… If that doesn't help, quit other apps that use the Proteus, or unplug the dongle and plug it back in." }
                           ?? "The Proteus dongle is plugged in. Connecting…")
            } else {
                StatusLine(ok: false, text: "The Proteus is on its USB cable. That charges it and lets Byowave's configurator reach it, but its stick and buttons only reach your Mac through the wireless dongle: plug that in too.")
            }
        }
        if live.inputMonitoringNeeded && !live.hidBusy { karabinerWarning }   // (else it's in step 3)
        if live.inputMonitoringNeeded {
            Text("In HID mode, set the stick to mouse in Byowave's configurator, over the charger cable.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button("Open Byowave's Configurator") {
                NSWorkspace.shared.open(URL(string: "https://proteusapp.byowave.com/proteus")!)
            }
            .buttonStyle(.glass)
        }
    }

    @ViewBuilder private var karabinerWarning: some View {
        if live.karabinerRunning {
            Label("Karabiner-Elements is running. If it's set to modify the Proteus, it hides the Proteus from InputParty: turn off “Modify events” for it in Karabiner → Devices.",
                  systemImage: "exclamationmark.triangle")
                .font(.callout).foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var controlStep: some View {
        Step(number: 2, done: controlDone, title: controlDone ? "\(ControlAccess.name) is on" : "Allow \(ControlAccess.name)",
             detail: "Lets InputParty move the pointer, click, scroll and press keys for you."
                + (ControlAccess.style == .deviceControl ? " (Older versions of macOS call it Accessibility.)" : "")
                + (ControlAccess.style == .override ? " macOS warns about everything this permission could allow. InputParty doesn't read your files, photos or messages." : "")) {
            if live.accessLimited {
                Text("InputParty can only control some apps, and your controller should work in all of them. In the list, click ⓘ next to InputParty and turn on “Control Your Entire Mac and All Apps”. If you can't, take InputParty out with − and add it again.")
                    .font(.callout).fixedSize(horizontal: false, vertical: true)
                Button("Open System Settings", action: openControlList).buttonStyle(.glassProminent)
                alreadyOn(for: "control")
            } else if live.accessibility || live.freshControl {
                restart(for: "control", list: openControlList)
            } else {
                Button("Open System Settings", action: openControlList).buttonStyle(.glassProminent)
                if ControlAccess.style == .override { OverrideSteps() } else { DragIntoListHelp() }
                if live.restartedFor == "control" { stale }
                if live.restartedFor == "control" || live.openedControlList { alreadyOn(for: "control") }
            }
        }
    }

    private var inputStep: some View {
        Step(number: 3, done: live.hidOpen, title: live.hidOpen ? "Input Monitoring is on" : "Allow Input Monitoring for the Proteus",
             detail: "Your Proteus is in HID mode, where it acts as a keyboard and mouse. This lets InputParty tell its stick and buttons apart from your own keyboard and trackpad. It only listens to the Proteus, and never records or sends anything. (In gamepad mode, the way it ships, it doesn't need this.)") {
            if live.hidBusy {
                Text("It's on, but another app seems to be using the Proteus. InputParty keeps trying.")
                    .font(.callout).fixedSize(horizontal: false, vertical: true)
                karabinerWarning
            } else if live.hidRefused || live.freshInput {
                restart(for: "input", list: openInputList)
            } else if live.inputMonitoring {
                Text("It's on. Connecting to the Proteus…").font(.callout)
            } else if !controlDone {
                Text("Finish step 2 first. That can be enough, and then this checks itself off.")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                Button("Open System Settings", action: openInputList).buttonStyle(.glassProminent)
                DragIntoListHelp()
                Text("macOS then offers to quit and reopen InputParty. Choose Quit & Reopen, and Setup comes back to this step. If it doesn't, open InputParty from Applications.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if live.restartedFor == "input" { stale }
                if live.restartedFor == "input" || live.openedInputList { alreadyOn(for: "input") }
            }
        }
    }

    /// It's on, but macOS hasn't let this running copy have it. One restart fixes that; if it
    /// didn't, another won't either, so say what does.
    @ViewBuilder private func restart(for permission: String, list: @escaping () -> Void) -> some View {
        if live.restartedFor == permission {
            Text(permission == "input"
                 ? "It's on, but InputParty still can't read the Proteus. Unplug the dongle and plug it back in. If that doesn't help, take InputParty out of the list with − and add it again."
                 : "It's on, but macOS still won't let InputParty use it. Take InputParty out of the list with − and add it again.")
                .font(.callout).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button("Open System Settings", action: list).buttonStyle(.glassProminent)
                Button("Restart InputParty") { AppDelegate.relaunch(for: permission) }.buttonStyle(.glass)
            }
        } else {
            Text("It's on. InputParty needs to restart to use it, and Setup opens again by itself.")
                .font(.callout).fixedSize(horizontal: false, vertical: true)
            Button("Restart InputParty") { AppDelegate.relaunch(for: permission) }.buttonStyle(.glassProminent)
        }
    }

    private func alreadyOn(for permission: String) -> some View {
        HStack(spacing: 6) {
            Text("Turned it on, and nothing changed here?").foregroundStyle(.secondary)
            Button("Restart InputParty") { AppDelegate.relaunch(for: permission) }.buttonStyle(.link)
        }
        .font(.callout)
    }

    private var stale: some View {
        Text("If InputParty is on in the list and this still isn't checked off, take it out with − and add it again.")
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private func openControlList() {
        ControlAccess.request()   // that's also what adds the app to the list
        openPrivacy("Privacy_Accessibility")
        live.openedControlList = true
        PermissionHelper.shared.show(.accessibility)
    }

    private func openInputList() {
        // Ask first: that's what adds the app to the list. Open Settings a moment later,
        // once the list has caught up.
        IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
        live.openedInputList = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            openPrivacy("Privacy_ListenEvent")
            PermissionHelper.shared.show(.inputMonitoring)
        }
    }

    func openPrivacy(_ pane: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
    }
}

/// One optional choice in Setup: what it is, its control, and a link to the rest of it.
struct Choice<Control: View>: View {
    let symbol: String
    let title: String
    let more: String          // the Settings page with everything about it
    var openSettings: (String) -> Void
    let detail: String
    var inline = false        // a switch: beside the title instead of below
    @ViewBuilder var control: Control

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.tint)
                .frame(width: 30, height: 30)
                .background(Circle().fill(.fill.secondary))
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .center) {
                    Text(title).font(.headline)
                    Spacer()
                    if inline { control }   // a switch sits by its title
                }
                Text(detail).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .firstTextBaseline) {
                    if !inline { VStack(alignment: .leading, spacing: 4) { control } }
                    Spacer()
                    Button("More in Settings") { openSettings(more) }
                        .buttonStyle(.link).font(.callout)
                }
                .padding(.top, 2)
            }
        }
        .padding(16)
        .background(.fill.quinary, in: .rect(cornerRadius: 18))
    }
}

/// A green check or an empty circle, with a line of text.
struct StatusLine: View {
    let ok: Bool
    let text: String
    var body: some View {
        Label(text, systemImage: ok ? "checkmark.circle.fill" : "circle.dotted")
            .foregroundStyle(ok ? Color.green : .secondary)
    }
}

struct Step<Actions: View>: View {
    let number: Int
    let done: Bool
    let title: String
    let detail: String
    @ViewBuilder var actions: Actions

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().fill(done ? AnyShapeStyle(Color.green.gradient) : AnyShapeStyle(.fill.secondary))
                    .frame(width: 30, height: 30)
                if done {
                    Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                } else {
                    Text("\(number)").font(.system(size: 14, weight: .semibold, design: .rounded))
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.headline)
                if !done {
                    Text(detail).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    actions
                }
            }
            .frame(minHeight: 30)   // as the circle, so a finished step's title lines up with it
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(.fill.quinary, in: .rect(cornerRadius: 18))
        .opacity(done ? 0.75 : 1)
    }
}


// MARK: Controller

/// Where there's no battery icon to say what "Good" is about.
func batteryWords(_ s: String) -> String { "Battery " + (s == "OK" ? s : s.lowercased()) }

/// Battery as words and an icon: a percentage over the cable, or the dongle's 0-3 level.
func gamepadBattery(_ pad: GamepadInfo) -> (String, String)? {
    guard let level = pad.battery else { return nil }
    if pad.charging { return ("Charging", "battery.100percent.bolt") }
    let i = max(0, min(3, level))
    return (["Low", "OK", "Good", "Full"][i], ["battery.25percent", "battery.50percent", "battery.75percent", "battery.100percent"][i])
}

func batteryText(_ live: Live) -> (String, String)? {
    if let pct = live.cable?.battery {
        return ("\(pct)%, charging", "battery.100percent.bolt")
    }
    if let level = live.gipBattery {
        let words = ["Low", "OK", "Good", "Full"][max(0, min(3, level))]
        let icon = ["battery.25percent", "battery.50percent", "battery.75percent", "battery.100percent"][max(0, min(3, level))]
        return (words, icon)
    }
    return nil
}

struct ControllerPane: View {
    @ObservedObject var live = Live.shared
    @ObservedObject var prefs = Prefs.shared

    private var proteusState: String {
        if live.hidBlocked { return "Needs setup" }
        if live.connected { return [live.modeName, batteryText(live).map { batteryWords($0.0) }].compactMap { $0 }.joined(separator: " · ") }
        if live.inputMonitoringNeeded || live.usbProducts.contains(proteusGIPProduct) { return live.gipError == nil ? "Connecting…" : "Can't open its dongle" }
        return "On its USB cable. Plug in its dongle to use it."
    }

    /// The Proteus if there's been one, then each gamepad connected now (one per name:
    /// settings go by name).
    private var stickControllers: [(key: String, name: String, symbol: String)] {
        var list = live.proteusSeen ? [(key: Prefs.proteusKey, name: "Proteus", symbol: "cube.transparent")] : []
        for pad in live.gamepads where !list.contains(where: { $0.key == Prefs.padKey(pad.name) }) {
            list.append((Prefs.padKey(pad.name), pad.name, "gamecontroller"))
        }
        return list
    }
    @State private var light = Color(red: 22 / 255, green: 89 / 255, blue: 106 / 255)
    @State private var lightLoaded = false

    var body: some View {
        Form {
            Section {
                if live.proteusHere {
                    LabeledContent {
                        Text(proteusState).foregroundStyle(.secondary)
                    } label: { Label("Proteus", systemImage: "cube.transparent") }
                }
                ForEach(live.gamepads) { pad in
                    LabeledContent {
                        if prefs.gamepadUse != .on { Text("Not in use").foregroundStyle(.secondary) }
                        else if let (words, icon) = gamepadBattery(pad) { Label(words, systemImage: icon) }
                        else { Text("Connected").foregroundStyle(.secondary) }
                    } label: { Label(pad.name, systemImage: "gamecontroller") }
                }
                if !live.proteusHere && live.gamepads.isEmpty {
                    Text("No controller connected").foregroundStyle(.secondary)
                }
                Toggle("Use Xbox, PlayStation and other controllers", isOn: Binding(
                    get: { prefs.gamepadUse == .on }, set: { Engine.shared.useGamepads($0) }))
            } header: {
                Text("Connected")
            } footer: {
                Text("Works with Xbox, PlayStation, Switch Pro, 8BitDo and other controllers macOS supports, over USB or Bluetooth. Games still get the controller's input too, so turn this off if it gets in the way while you play." + (live.proteusSeen ? " A Proteus works either way." : ""))
            }

            // Sticks: one section per controller, each with its own setting.
            ForEach(stickControllers, id: \.key) { c in
                Section {
                    StickJobsEditor(key: c.key)
                } header: {
                    Label("Sticks · \(c.name)", systemImage: c.symbol)
                } footer: {
                    if c.key == stickControllers.last?.key {
                        Text("Each controller has its own setting. A stick that follows the layer does what the layer says (Pointer, Scroll…), and the mode button switches it; give a stick its own job and it always does that. With one stick on the pointer and the other scrolling, you can do both at once." + (live.hidSeen ? " In HID mode the Proteus has one stick, which always follows the layer." : ""))
                    }
                }
            }

            if live.proteusSeen {
            Section {
                LabeledContent("Mode") {
                    if let mode = live.modeName {
                        Label(mode, systemImage: live.gipOpen ? "gamecontroller.fill" : "keyboard")
                    } else {
                        Text("Not connected").foregroundStyle(.secondary)
                    }
                }
                LabeledContent("Battery") {
                    if let (words, icon) = batteryText(live) {
                        Label(words, systemImage: icon)
                    } else {
                        Text(live.cable != nil ? "Reading…" : "Shown in gamepad mode, or with the USB cable")
                            .foregroundStyle(.secondary)
                    }
                }
                LabeledContent("USB cable") {
                    Text(live.cable != nil ? "Connected" : "Not connected").foregroundStyle(live.cable != nil ? .primary : .secondary)
                }
            } header: {
                Label("Proteus", systemImage: "cube.transparent")
            } footer: {
                Text("Gamepad mode (Byowave calls it Xbox) is how the Proteus ships, and works with no setup. In HID mode it acts as a keyboard and mouse, using the mappings saved on it. In gamepad mode the dongle reports the battery as a rough level; with the USB cable plugged in you see the percentage.")
            }

            Section {
                if let cable = live.cable, cable.complete, !cable.modules.isEmpty {
                    BuildTree(modules: cable.modules)
                } else {
                    Label(live.cable == nil ? "Plug the Proteus into this Mac with its USB cable to see how it's built."
                                            : "Reading the controller…",
                          systemImage: "cable.connector")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Proteus build")
            } footer: {
                if let cable = live.cable, cable.complete {
                    Text("Read from the controller: each block and where it's attached. Snap blocks on or off and this updates. Firmware \(cable.firmware).")
                }
            }

            Section {
                HStack {
                    ColorPicker("Light color", selection: $light, supportsOpacity: false)
                    Spacer()
                    Button("Set Light") { setLight(light) }
                        .buttonStyle(.glassProminent)
                }
                HStack {
                    ForEach(LightPreset.all) { preset in
                        Button { light = preset.color; setLight(preset.color) } label: {
                            Circle().fill(preset.color).frame(width: 22, height: 22)
                                .overlay(Circle().strokeBorder(.white.opacity(0.4), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .help(preset.name)
                        .accessibilityLabel("\(preset.name) light")
                    }
                    Spacer()
                    Button("Byowave Default") {
                        light = LightPreset.byowave.color; setLight(LightPreset.byowave.color)
                    }
                }
            } header: {
                Text("Proteus light")
            } footer: {
                Text(live.cable == nil
                     ? "Needs the USB cable: the color is set over it. (In gamepad mode the dongle can't change the light.)"
                     : "Changes the light on the controller's blocks right away. The power cube's own ring shows whether it's connected, so it stays blue.")
            }
            .disabled(live.cable?.complete != true)
            } else {
                Section {
                    Label("Have one? Plug in its wireless dongle or its USB cable. InputParty supports it directly: its battery, its blocks and its light show up here.", systemImage: "cube.transparent")
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Byowave Proteus")
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { loadLight() }
        .onChange(of: live.cable?.led ?? []) { loadLight() }
    }

    private func loadLight() {
        guard let led = live.cable?.led, led.count == 3, !lightLoaded else { return }
        light = Color(red: Double(led[0]) / 255, green: Double(led[1]) / 255, blue: Double(led[2]) / 255)
        lightLoaded = true
    }

    private func setLight(_ color: Color) {
        guard let c = NSColor(color).usingColorSpace(.sRGB) else { return }
        ProteusCable.shared.setLight(r: Int((c.redComponent * 255).rounded()), g: Int((c.greenComponent * 255).rounded()),
                                     b: Int((c.blueComponent * 255).rounded()))
    }
}

struct LightPreset: Identifiable {
    let name: String
    let color: Color
    var id: String { name }
    static let byowave = LightPreset(name: "Byowave teal", color: Color(red: 22 / 255, green: 89 / 255, blue: 106 / 255))
    static let all = [
        LightPreset(name: "Blue", color: Color(red: 0, green: 0.35, blue: 1)),
        LightPreset(name: "Purple", color: Color(red: 0.6, green: 0.2, blue: 1)),
        LightPreset(name: "Pink", color: Color(red: 1, green: 0.2, blue: 0.6)),
        LightPreset(name: "Orange", color: Color(red: 1, green: 0.45, blue: 0)),
        LightPreset(name: "Green", color: Color(red: 0.1, green: 0.9, blue: 0.3)),
        LightPreset(name: "White", color: .white),
    ]
}

/// The blocks as a tree: each one under the block it's attached to.
struct BuildTree: View {
    let modules: [ProteusModule]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(rows, id: \.module.id) { row in
                HStack(spacing: 10) {
                    Image(systemName: row.module.symbol)
                        .frame(width: 22).foregroundStyle(.tint)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(row.module.name).font(.body.weight(.medium))
                        if let parent = row.parent {
                            Text("On the \(ProteusModule.faceName(row.module.face)) of the \(parent.name.lowercased())")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            Text("Everything else attaches to this").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.leading, CGFloat(row.depth) * 26)
            }
        }
        .padding(.vertical, 4)
    }

    private struct Row { let module: ProteusModule; let parent: ProteusModule?; let depth: Int }

    private var rows: [Row] {
        var out: [Row] = []
        func walk(_ m: ProteusModule, depth: Int) {
            guard out.count < 40, !out.contains(where: { $0.module.id == m.id }) else { return }
            out.append(Row(module: m, parent: modules.first { $0.id == m.parent }, depth: depth))
            for child in modules.filter({ $0.parent == m.id }).sorted(by: { ($0.face ?? 9) < ($1.face ?? 9) }) {
                walk(child, depth: depth + 1)
            }
        }
        for root in modules.filter({ $0.parent == nil || !modules.map(\.id).contains($0.parent!) }) { walk(root, depth: 0) }
        return out
    }
}


/// An app's icon and name.
struct AppLabel: View {
    let id: String
    var body: some View {
        Label {
            Text(Apps.name(id))
        } icon: {
            Image(nsImage: Apps.icon(id)).resizable().frame(width: 16, height: 16)
        }
    }
}

/// Pick an app: the one you were just in, the ones running now, or any app in Finder.
struct AppMenu: View {
    let title: String
    var exclude: [String] = []
    let picked: (String) -> Void
    @ObservedObject var live = Live.shared

    var body: some View {
        Menu {
            AppMenuItems(exclude: exclude, picked: picked)
        } label: {
            Label(title, systemImage: "plus.circle.fill")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }
}

/// The apps to pick from, for a menu: the last one used, the running ones, or any.
struct AppMenuItems: View {
    var exclude: [String] = []
    let picked: (String) -> Void
    @ObservedObject var live = Live.shared

    var body: some View {
        let running = Apps.running().filter { !exclude.contains($0) }
        if let last = live.lastApp, !exclude.contains(last) {
            Section("Last Used") { item(last) }
        }
        Section("Running") {
            ForEach(running.filter { $0 != live.lastApp }, id: \.self) { item($0) }
        }
        Divider()
        Button("Choose Another App…") { if let id = Apps.choose(), !exclude.contains(id) { picked(id) } }
    }

    private func item(_ id: String) -> some View {
        Button { picked(id) } label: {
            Label { Text(Apps.name(id)) } icon: { Image(nsImage: Apps.icon(id)) }
        }
    }
}


/// One controller's two sticks: follow the layer, or always do one thing.
struct StickJobsEditor: View {
    let key: String
    @ObservedObject var prefs = Prefs.shared

    private func binding(_ path: WritableKeyPath<StickJobs, StickAction?>) -> Binding<StickAction?> {
        Binding(get: { prefs.jobs(key)[keyPath: path] },
                set: { var j = prefs.jobs(key); j[keyPath: path] = $0; prefs.setJobs(key, j) })
    }

    var body: some View {
        picker("Left stick", binding(\.left))
        picker("Right stick", binding(\.right))
        if prefs.jobs(key).isEmpty {
            HStack {
                Text("Try: left stick moves the pointer, right stick scrolls").foregroundStyle(.secondary)
                Spacer()
                Button("Use This") { prefs.setJobs(key, StickJobs(left: .pointer, right: .scroll)) }
                    .buttonStyle(.glass)
            }
        }
    }

    private func picker(_ title: String, _ job: Binding<StickAction?>) -> some View {
        Picker(title, selection: job) {
            Text("Follows the layer").tag(StickAction?.none)
            Divider()
            ForEach(StickAction.allCases) { action in
                Label(action.title, systemImage: action.symbol).tag(StickAction?.some(action))
            }
        }
    }
}

/// The controllers connected now, as chips: a Proteus and any gamepads, whether
/// each is working, and what its sticks do. Click one for the Controller page.
struct ControllerChips: View {
    @ObservedObject var live = Live.shared
    @ObservedObject var prefs = Prefs.shared

    var body: some View {
        HStack(spacing: 10) {
            if live.proteusHere {
                // The dongle says which mode it's in. In HID mode it can't say whether the
                // controller is on: we only know once a press or a push comes through.
                var detail: [String] { [live.hidBlocked ? (live.inputMonitoring ? "Can't be read yet" : "Needs Input Monitoring") : live.modeName.map { live.waitingForInput ? $0 + ", not heard yet" : $0 },
                                        batteryText(live).map { batteryWords($0.0) }].compactMap { $0 } }
                chip(symbol: "cube.transparent", name: "Proteus",
                     detail: (detail + [prefs.jobs(Prefs.proteusKey).summary].compactMap { $0 }).joined(separator: " · "),
                     state: live.controllerAsleep ? .asleep : live.heardInput ? .working : .waiting)
            }
            ForEach(live.gamepads) { pad in
                let inUse = prefs.gamepadUse == .on
                chip(symbol: "gamecontroller.fill", name: pad.name,
                     detail: ([inUse ? nil : "Not in use", gamepadBattery(pad).map { batteryWords($0.0) }, prefs.jobs(Prefs.padKey(pad.name)).summary]
                        .compactMap { $0 }).joined(separator: " · "),
                     state: inUse ? .working : .off)
            }
        }
    }

    enum ChipState { case working, waiting, asleep, off }

    private func chip(symbol: String, name: String, detail: String, state: ChipState) -> some View {
        Button { live.pane = Pane.controller.rawValue } label: {
            HStack(spacing: 8) {
                Image(systemName: symbol).font(.system(size: 15, weight: .semibold))
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Circle().fill(state == .working ? Color.green : state == .asleep ? .orange : .secondary)
                            .frame(width: 6, height: 6)
                        Text(name).font(.callout.weight(.semibold))
                        if state == .asleep { Text("asleep").font(.caption).foregroundStyle(.orange) }
                    }
                    if !detail.isEmpty {
                        Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
            .glassEffect(.regular, in: .capsule)
            .opacity(state == .off ? 0.7 : 1)
        }
        .buttonStyle(.plain)
        .help("\(name): open the Controller page")
    }
}
