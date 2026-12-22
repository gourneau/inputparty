// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// How a layer change is shown: menu bar icons, the pop-up badge, Aurora Glass, a sound.

import AppKit

enum MenuIcon {
    /// A thumbstick seen from above, showing what the stick does in this layer:
    /// a cap (pointer), up and down chevrons (scroll) or a speaker (volume).
    /// The ring is dashed while not ready.
    static func image(action: StickAction, ready: Bool) -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.set()
            let ring = NSBezierPath(ovalIn: NSRect(x: 1.75, y: 1.75, width: 14.5, height: 14.5))
            ring.lineWidth = 1.5
            if !ready { ring.setLineDash([2.2, 1.8], count: 2, phase: 0) }
            ring.stroke()
            switch action {
            case .pointer:
                NSBezierPath(ovalIn: NSRect(x: 5.25, y: 5.25, width: 7.5, height: 7.5)).fill()
            case .scroll:
                let p = NSBezierPath()
                p.lineWidth = 1.7; p.lineCapStyle = .round; p.lineJoinStyle = .round
                p.move(to: NSPoint(x: 5.8, y: 10.4)); p.line(to: NSPoint(x: 9, y: 13.4)); p.line(to: NSPoint(x: 12.2, y: 10.4))
                p.move(to: NSPoint(x: 5.8, y: 7.6)); p.line(to: NSPoint(x: 9, y: 4.6)); p.line(to: NSPoint(x: 12.2, y: 7.6))
                p.stroke()
            case .appSwitcher:   // two overlapping windows
                NSBezierPath(rect: NSRect(x: 5, y: 5.5, width: 5.5, height: 4.5)).fill()
                let back = NSBezierPath(rect: NSRect(x: 7.5, y: 8, width: 5.5, height: 4.5))
                back.lineWidth = 1.2; back.stroke()
            case .spaces:   // three panes side by side
                for x in [4.6, 7.8, 11.0] { NSBezierPath(rect: NSRect(x: x, y: 6.5, width: 2.4, height: 5)).fill() }
            case .volume:   // a small speaker with one wave
                let body = NSBezierPath()
                body.move(to: NSPoint(x: 5, y: 7.4)); body.line(to: NSPoint(x: 7, y: 7.4))
                body.line(to: NSPoint(x: 9.6, y: 5.2)); body.line(to: NSPoint(x: 9.6, y: 12.8))
                body.line(to: NSPoint(x: 7, y: 10.6)); body.line(to: NSPoint(x: 5, y: 10.6)); body.close()
                body.fill()
                let wave = NSBezierPath()
                wave.appendArc(withCenter: NSPoint(x: 9.6, y: 9), radius: 3.2, startAngle: -45, endAngle: 45)
                wave.lineWidth = 1.4; wave.lineCapStyle = .round
                wave.stroke()
            }
            return true
        }
        img.isTemplate = true
        img.accessibilityDescription = "InputParty: stick \(action.title.lowercased())"
        return img
    }

    /// The controller is off or asleep: the ring with closed eyes, and a "z z"
    /// drifting up from its shoulder.
    static func asleep() -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.set()
            let ring = NSBezierPath(ovalIn: NSRect(x: 1, y: 1, width: 12, height: 12))
            ring.lineWidth = 1.4
            ring.stroke()
            for x in [4.8, 9.2] {   // closed eyes: little downward curves
                let eye = NSBezierPath()
                eye.appendArc(withCenter: NSPoint(x: x, y: 7.9), radius: 1.5, startAngle: 200, endAngle: 340)
                eye.lineWidth = 1.2; eye.lineCapStyle = .round
                eye.stroke()
            }
            for (x, y, size) in [(12.6, 11.2, 2.9), (15.4, 15.0, 2.2)] {   // a big z, then a small one
                let z = NSBezierPath()
                z.lineWidth = size > 2.5 ? 1.3 : 1.1; z.lineCapStyle = .round; z.lineJoinStyle = .round
                z.move(to: NSPoint(x: x, y: y + size)); z.line(to: NSPoint(x: x + size, y: y + size))
                z.line(to: NSPoint(x: x, y: y)); z.line(to: NSPoint(x: x + size, y: y))
                z.stroke()
            }
            return true
        }
        img.isTemplate = true
        img.accessibilityDescription = "InputParty: controller asleep"
        return img
    }
}

enum Aurora {
    static let paths = [
        "/Applications/AuroraGlass.app/Contents/MacOS/aurora",
        NSHomeDirectory() + "/Applications/AuroraGlass.app/Contents/MacOS/aurora",
        NSHomeDirectory() + "/.local/bin/aurora",
        "/opt/homebrew/bin/aurora",
        "/usr/local/bin/aurora",
    ]
    static var path: String? { paths.first { FileManager.default.isExecutableFile(atPath: $0) } }

    static func say(_ text: String) -> Bool {
        guard let path else { return false }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = ["say", text, "--visor", "--for", "1"]
        return (try? p.run()) != nil
    }
}

/// A small Liquid Glass badge that appears for a moment on the display the
/// pointer is on, then fades. Shows over full-screen apps and in every Space.
final class HUD {
    static let shared = HUD()
    private var panel: NSPanel?
    private var hideWork: DispatchWorkItem?
    private var levelBar: NSProgressIndicator?
    private var levelIcon: NSImageView?
    private var lastLevelDraw = 0.0

    /// The layer's name and icon after a layer change, with the controller's name
    /// underneath when several controllers each have their own layer.
    func show(layer: Layer, controller: String? = nil, place: HUDPlace) {
        let icon = NSImageView(image: MenuIcon.image(action: layer.stick, ready: true))
        icon.contentTintColor = .labelColor
        let label = NSTextField(labelWithString: layer.name)
        label.font = .systemFont(ofSize: 14, weight: .semibold)
        levelBar = nil; levelIcon = nil
        var text: NSView = label
        if let controller {
            let whose = NSTextField(labelWithString: controller)
            whose.font = .systemFont(ofSize: 11, weight: .medium)
            whose.textColor = .secondaryLabelColor
            let lines = NSStackView(views: [label, whose])
            lines.orientation = .vertical; lines.alignment = .leading; lines.spacing = 1
            text = lines
        }
        present(NSStackView(views: [icon, text]), place: place)
    }

    /// A few words with a symbol, for something you'd otherwise have to guess: slow mode
    /// switched on, a button left down by drag lock, a low battery.
    func say(_ symbol: String, _ text: String, for seconds: Double = 0.8) {
        let icon = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil) ?? NSImage())
        icon.contentTintColor = .labelColor
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 14, weight: .semibold)
        levelBar = nil; levelIcon = nil
        present(NSStackView(views: [icon, label]), place: Prefs.shared.hudPlace)
        if seconds > 0.8 { scheduleHide(after: seconds) }
        // VoiceOver can't see a pop-up in a background app.
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                             userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }

    /// A volume level bar while the stick changes the volume. Stays put while it
    /// updates, and fades once the changes stop.
    func showLevel(_ level: Float) {
        let now = CACurrentMediaTime()
        if let bar = levelBar, let icon = levelIcon, panel?.isVisible == true {
            if now - lastLevelDraw > 1.0 / 30 {
                lastLevelDraw = now
                bar.doubleValue = Double(level) * 100
                icon.image = speaker(level)
            }
            scheduleHide()
            return
        }
        lastLevelDraw = now
        let icon = NSImageView(image: speaker(level))
        icon.contentTintColor = .labelColor
        icon.widthAnchor.constraint(equalToConstant: 22).isActive = true
        let bar = NSProgressIndicator()
        bar.style = .bar
        bar.isIndeterminate = false
        bar.minValue = 0; bar.maxValue = 100
        bar.doubleValue = Double(level) * 100
        bar.widthAnchor.constraint(equalToConstant: 150).isActive = true
        levelBar = bar; levelIcon = icon
        present(NSStackView(views: [icon, bar]), place: Prefs.shared.hudPlace)
    }

    private func speaker(_ level: Float) -> NSImage {
        let name = level <= 0 ? "speaker.slash.fill" : level < 0.34 ? "speaker.wave.1.fill"
            : level < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"
        return NSImage(systemSymbolName: name, accessibilityDescription: "Volume")!
    }

    private func present(_ stack: NSStackView, place: HUDPlace) {
        guard let screen = Screens.underPointer() else { return }
        let panel = self.panel ?? makePanel()
        self.panel = panel
        stack.spacing = 8
        stack.alignment = .centerY
        stack.edgeInsets = NSEdgeInsets(top: 9, left: 14, bottom: 9, right: 16)
        let size = stack.fittingSize

        let glass = NSGlassEffectView(frame: NSRect(origin: .zero, size: size))
        glass.cornerRadius = size.height / 2
        stack.frame = glass.bounds
        stack.autoresizingMask = [.width, .height]
        glass.contentView = stack
        panel.contentView = glass
        panel.setContentSize(size)

        let mouse = NSEvent.mouseLocation, vf = screen.visibleFrame
        let wanted = place == .pointer
            ? NSPoint(x: mouse.x + 18, y: mouse.y - size.height - 18)
            : NSPoint(x: vf.midX - size.width / 2, y: vf.minY + 80)
        panel.setFrameOrigin(Screens.clamp(wanted, size: size, in: vf))
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        scheduleHide()
    }

    private var generation = 0

    private func scheduleHide(after seconds: Double = 0.8) {
        hideWork?.cancel()
        generation += 1
        let mine = generation
        panel?.alphaValue = 1
        let work = DispatchWorkItem { [weak self] in
            guard let panel = self?.panel else { return }
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.25; panel.animator().alphaValue = 0 },
                                                 completionHandler: { [weak self] in
                // Shown again while fading? Then leave it up.
                guard let self, self.generation == mine else { return }
                panel.orderOut(nil)
                self.levelBar = nil; self.levelIcon = nil
            })
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    private func makePanel() -> NSPanel {
        let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: true)
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false   // the glass draws its own
        p.ignoresMouseEvents = true
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        return p
    }
}

/// The Mac's alert sounds, plus any the user added to ~/Library/Sounds.
enum Sounds {
    static let folders = ["/System/Library/Sounds", NSHomeDirectory() + "/Library/Sounds", "/Library/Sounds"]
    static let extensions: Set<String> = ["aiff", "aif", "caf", "wav", "m4a", "mp3"]

    static var all: [String: URL] {
        var found: [String: URL] = [:]
        for folder in folders {
            let urls = (try? FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: folder),
                                                                     includingPropertiesForKeys: nil)) ?? []
            for url in urls where extensions.contains(url.pathExtension.lowercased()) {
                let name = url.deletingPathExtension().lastPathComponent
                if found[name] == nil { found[name] = url }
            }
        }
        return found
    }
    static var names: [String] { all.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending } }

    private static var playing: NSSound?
    static func play(_ name: String, volume: Double) {
        guard let url = all[name], let sound = NSSound(contentsOf: url, byReference: true) else { return }
        playing?.stop()
        sound.volume = Float(volume)
        sound.play()
        playing = sound
    }
}

/// A small badge pinned next to the locked pointer in scroll and volume layers,
/// standing in for a scroll cursor (background apps can't change the real one).
final class PointerBadge {
    static let shared = PointerBadge()
    private var panel: NSPanel?
    private var shownAction: StickAction?

    private var badge: NSView?
    private var icon: NSImageView?
    private var glow: CAGradientLayer?
    private var shown = (level: -1.0, hot: false, dir: CGVector.zero, symbol: "")
    private let badgeSize: CGFloat = 22
    private let room: CGFloat = 34   // panel is a bit bigger than the badge, so the pop can overshoot

    /// `point` is in global display coordinates (top-left origin), like CGEvent locations.
    func show(at point: CGPoint, action: StickAction) {
        let panel = self.panel ?? {
            let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: room, height: room),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
            p.level = .screenSaver
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = false
            p.ignoresMouseEvents = true
            p.hidesOnDeactivate = false
            p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
            p.contentView = NSView(frame: NSRect(x: 0, y: 0, width: room, height: room))
            return p
        }()
        self.panel = panel
        let appearing = !panel.isVisible || shownAction != action
        if shownAction != action {
            shownAction = action
            badge?.removeFromSuperview()
            let inset = (room - badgeSize) / 2
            let glass = NSGlassEffectView(frame: NSRect(x: inset, y: inset, width: badgeSize, height: badgeSize))
            glass.cornerRadius = badgeSize / 2
            let icon = NSImageView(image: NSImage(systemSymbolName: action == .volume ? "speaker.wave.2.fill" : "arrow.up.and.down",
                                                  accessibilityDescription: nil)!)
            self.icon = icon
            shown = (-1, false, .zero, "")
            icon.symbolConfiguration = .init(pointSize: 10, weight: .bold)
            icon.contentTintColor = .labelColor
            icon.frame = glass.bounds
            glass.contentView = icon
            glass.wantsLayer = true
            panel.contentView?.addSubview(glass)
            badge = glass
            addRing(to: panel)
        }
        // Tucked against the pointer's tail, just below and right of its tip.
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let tip = NSPoint(x: point.x + 6, y: primaryHeight - point.y - 6)
        panel.setFrameOrigin(NSPoint(x: tip.x - (room - badgeSize) / 2, y: tip.y - room + (room - badgeSize) / 2))
        panel.orderFrontRegardless()
        if appearing { pop() }
    }

    /// Small circle, grows a little past full size, then settles.
    private func pop() {
        guard let layer = badge?.layer, let frame = badge?.frame else { return }
        layer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        layer.position = CGPoint(x: frame.midX, y: frame.midY)
        let a = CAKeyframeAnimation(keyPath: "transform.scale")
        a.values = [0.25, 1.2, 0.92, 1.0]
        a.keyTimes = [0, 0.45, 0.75, 1]
        a.duration = 0.38
        a.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeInEaseOut),
                             CAMediaTimingFunction(name: .easeInEaseOut)]
        layer.add(a, forKey: "pop")
    }

    /// The speed glow: a soft wash of colour under the glass, on the side you're moving
    /// toward, deeper the faster you go. Masked to a circle a little bigger than the badge,
    /// so a rim of it shows around the edge too.
    private func addRing(to panel: NSPanel) {
        guard let host = panel.contentView else { return }
        host.wantsLayer = true
        glow?.removeFromSuperlayer()
        let g = CAGradientLayer()
        let size = badgeSize + 5
        g.frame = CGRect(x: (room - size) / 2, y: (room - size) / 2, width: size, height: size)
        let mask = CAShapeLayer()
        mask.path = CGPath(ellipseIn: CGRect(x: 0, y: 0, width: size, height: size), transform: nil)
        g.mask = mask
        g.opacity = 0
        host.layer?.insertSublayer(g, at: 0)   // under the glass, which softens it
        glow = g
    }

    /// How fast you're going, 0...1, whether the boost is on, and which way you're
    /// travelling (screen directions, y down; zero when still). Called every frame while
    /// the stick works; only redraws on a visible change.
    func level(_ value: Double, hot: Bool, toward: CGVector = .zero) {
        guard visible, let glow else { return }
        let v = max(0, min(1, value))
        let on = Prefs.shared.badgeSpeed && v > 0.02
        let len = (toward.dx * toward.dx + toward.dy * toward.dy).squareRoot()
        let dir = len > 0 ? CGVector(dx: toward.dx / len, dy: toward.dy / len) : CGVector(dx: 0, dy: 1)
        guard abs(v - shown.level) > 0.015 || hot != shown.hot
              || abs(dir.dx - shown.dir.dx) + abs(dir.dy - shown.dir.dy) > 0.1 else { return }
        CATransaction.begin()
        CATransaction.setAnimationDuration(on ? 0.12 : 0.4)
        // One quiet mid grey: it shows over white pages and dark ones alike (the system's
        // dark or light mode says nothing about what's under the pointer). Boost just
        // deepens it a little.
        let color = NSColor(white: 0.42, alpha: 1)
        let depth = min(1, v * (hot ? 1.15 : 1))
        glow.colors = [color.withAlphaComponent(0.3 + 0.6 * depth).cgColor,
                       color.withAlphaComponent(0.12 * depth).cgColor,
                       color.withAlphaComponent(0).cgColor]
        glow.locations = [0, 0.45, 0.8]
        // Layer space has y up, so a downward move lights the bottom edge.
        glow.startPoint = CGPoint(x: 0.5 + 0.5 * dir.dx, y: 0.5 - 0.5 * dir.dy)
        glow.endPoint = CGPoint(x: 0.5 - 0.5 * dir.dx, y: 0.5 + 0.5 * dir.dy)
        glow.opacity = on ? Float(0.35 + 0.65 * v) : 0
        CATransaction.commit()
        icon?.alphaValue = on ? 0.75 + 0.25 * v : 1
        if shownAction == .scroll {
            let vertical = abs(dir.dy) >= abs(dir.dx)
            let name = !on ? "arrow.up.and.down"
                : vertical ? (dir.dy > 0 ? "arrow.down" : "arrow.up") : (dir.dx > 0 ? "arrow.right" : "arrow.left")
            if name != shown.symbol { icon?.image = NSImage(systemSymbolName: name, accessibilityDescription: nil); shown.symbol = name }
        }
        shown.level = v; shown.hot = hot; shown.dir = dir
    }

    var visible: Bool { panel?.isVisible == true }

    func hide() { panel?.orderOut(nil) }
}

enum Feedback {
    /// `controller`: whose layer changed, when several controllers each have their own.
    static func layerChanged(_ layer: Layer, controller: String? = nil) {
        let prefs = Prefs.shared
        if prefs.sound, !layer.sound.isEmpty { Sounds.play(layer.sound, volume: prefs.soundVolume) }
        switch prefs.indicator {
        case .iconOnly: break
        case .hud: HUD.shared.show(layer: layer, controller: controller, place: prefs.hudPlace)
        case .aurora, .automatic:
            let mark = layer.stick == .scroll ? "↕ " : layer.stick == .volume ? "🔊 " : ""
            let whose = controller.map { " · " + $0.uppercased() } ?? ""
            if !Aurora.say(mark + layer.name.uppercased() + whose) {
                HUD.shared.show(layer: layer, controller: controller, place: prefs.hudPlace)
            }
        }
    }
}
