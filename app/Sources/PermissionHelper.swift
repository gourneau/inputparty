// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// Giving the app its permissions: the app's icon, ready to drag into the list in System
// Settings, in Setup and on a small panel that stays beside the System Settings window.

import AppKit
import Combine
import SwiftUI

/// This app, as something to drag: System Settings' privacy lists take the file itself.
struct AppDragIcon: NSViewRepresentable {
    var size: CGFloat = 64

    func makeNSView(context: Context) -> Source { Source(size: size) }
    func updateNSView(_ view: Source, context: Context) {}
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: Source, context: Context) -> CGSize? { CGSize(width: size, height: size) }

    final class Source: NSView, NSDraggingSource {
        private let icon = NSApp.applicationIconImage ?? NSImage()
        private let size: CGFloat
        private var dragging = false { didSet { needsDisplay = true } }

        init(size: CGFloat) {
            self.size = size
            super.init(frame: NSRect(x: 0, y: 0, width: size, height: size))
            setAccessibilityElement(true)
            setAccessibilityRole(.image)
            setAccessibilityLabel("InputParty, to drag into the list in System Settings")
        }
        required init?(coder: NSCoder) { fatalError() }

        override func draw(_ dirtyRect: NSRect) { icon.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: dragging ? 0.35 : 1) }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }   // the panel is never in front
        override var mouseDownCanMoveWindow: Bool { false }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
        override func mouseDown(with event: NSEvent) {}   // ours, so the drag comes here too

        override func mouseDragged(with event: NSEvent) {
            guard !dragging else { return }
            let item = NSDraggingItem(pasteboardWriter: Bundle.main.bundleURL as NSURL)
            item.setDraggingFrame(bounds, contents: icon)
            dragging = true
            beginDraggingSession(with: [item], event: event, source: self)
        }

        func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
            context == .outsideApplication ? [.copy, .link, .generic] : []   // never .move or .delete: it's the app itself
        }
        func draggingSession(_ session: NSDraggingSession, endedAt point: NSPoint, operation: NSDragOperation) { dragging = false }
    }
}

/// Beside the System Settings window while a permission is being given: the icon to drag,
/// in reach of the list. Goes away once it's allowed or System Settings is closed.
final class PermissionHelper {
    static let shared = PermissionHelper()

    enum Permission { case inputMonitoring, accessibility }
    enum Side { case below, right, left, over }

    private var panel: NSPanel?
    private var timer: Timer?
    private var permission = Permission.accessibility
    private var shownAt = Date()
    private var seenSettings = false
    private var side: Side?

    func show(_ permission: Permission) {
        close()
        self.permission = permission
        shownAt = Date(); seenSettings = false
        let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in self?.follow() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func close() {
        timer?.invalidate(); timer = nil
        panel?.orderOut(nil); panel = nil
        side = nil
    }

    private var allowed: Bool { permission == .accessibility ? Live.shared.accessibility : Live.shared.inputMonitoring }

    private func follow() {
        if allowed {
            close()
            // Input Monitoring ends with a question from macOS; don't cover it.
            if permission == .accessibility { NSApp.activate() }
            return
        }
        guard let settings = Self.settingsWindow() else {
            // It can take a while to open. After that, a missing window means it was closed.
            if seenSettings || Date().timeIntervalSince(shownAt) > 20 { close() }
            return
        }
        seenSettings = true
        guard NSEvent.pressedMouseButtons == 0 else { return }   // hold still during the drag
        place(beside: settings)
    }

    private func place(beside w: NSRect) {
        guard let screen = NSScreen.screens.max(by: { $0.frame.intersection(w).area < $1.frame.intersection(w).area })?.visibleFrame else { return }
        let wide = Self.size(.below), narrow = Self.size(.right), gap: CGFloat = 10
        let side: Side = w.minY - gap - wide.height >= screen.minY ? .below
            : w.maxX + gap + narrow.width <= screen.maxX ? .right
            : w.minX - gap - narrow.width >= screen.minX ? .left : .over
        let size = Self.size(side)
        // The list is on the right of the window, past the sidebar.
        let listX = min(max(w.minX + 230 + (w.width - 230 - size.width) / 2, screen.minX), screen.maxX - size.width)
        let origin: NSPoint = switch side {
        case .below: NSPoint(x: listX, y: w.minY - gap - size.height)
        case .over: NSPoint(x: listX, y: max(w.minY, screen.minY) + gap)
        case .right: NSPoint(x: w.maxX + gap, y: min(max(w.midY - size.height / 2, screen.minY), screen.maxY - size.height))
        case .left: NSPoint(x: w.minX - gap - size.width, y: min(max(w.midY - size.height / 2, screen.minY), screen.maxY - size.height))
        }
        let p = panel ?? make()
        if self.side != side {
            self.side = side
            fill(p, side)
        }
        let frame = NSRect(origin: origin, size: size)
        if p.frame != frame { p.setFrame(frame, display: true) }
        if !p.isVisible { p.orderFrontRegardless() }
    }

    private func make() -> NSPanel {
        let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        p.level = .floating
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel = p
        return p
    }

    private func fill(_ p: NSPanel, _ side: Side) {
        let host = NSHostingView(rootView: PermissionPanelView(side: side) { [weak self] in self?.close() })
        host.sizingOptions = []   // the panel's size is ours, not SwiftUI's
        p.contentView = host
    }

    static func size(_ side: Side) -> NSSize {
        side == .right || side == .left ? NSSize(width: 220, height: 250) : NSSize(width: 430, height: 116)
    }

    /// Where System Settings' main window is, in screen coordinates. (Window positions need no permission.)
    private static func settingsWindow() -> NSRect? {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.systempreferences").first,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]],
              let top = NSScreen.screens.first?.frame.maxY else { return nil }
        return list.filter { $0[kCGWindowOwnerPID as String] as? pid_t == app.processIdentifier && $0[kCGWindowLayer as String] as? Int == 0 }
            .compactMap { ($0[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) } }
            .filter { $0.width > 400 && $0.height > 300 }
            .max { $0.area < $1.area }
            .map { NSRect(x: $0.minX, y: top - $0.maxY, width: $0.width, height: $0.height) }
    }

    /// For checking its layout (-demo YES -previewPermission below|right|left, or follow, with
    /// -demoNotAllowed YES and System Settings open).
    func preview(_ name: String) {
        if name == "follow" { show(.accessibility); return }
        let side: Side = name == "right" ? .right : name == "left" ? .left : .below
        let p = make()
        fill(p, side)
        p.setFrame(NSRect(origin: NSPoint(x: 200, y: 200), size: Self.size(side)), display: true)
        p.orderFrontRegardless()
    }
}

private extension CGRect { var area: CGFloat { isNull ? 0 : width * height } }

struct PermissionPanelView: View {
    let side: PermissionHelper.Side
    var close: () -> Void

    private var arrow: String { side == .right ? "arrow.left" : side == .left ? "arrow.right" : "arrow.up" }

    var body: some View {
        let tall = side == .right || side == .left
        let layout = tall ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 16))
        layout {
            AppDragIcon(size: 72)
            VStack(alignment: tall ? .center : .leading, spacing: 4) {
                Label("Drag this into the list", systemImage: arrow).font(.headline)
                Text("If InputParty is already there, just turn it on.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(tall ? .center : .leading)
            if !tall { Spacer(minLength: 0) }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial, in: .rect(cornerRadius: 22))
        .overlay(alignment: .topTrailing) {
            Button(action: close) { Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).frame(width: 28, height: 28).contentShape(.rect) }
                .buttonStyle(.plain).foregroundStyle(.secondary).padding(6)
                .accessibilityLabel("Close")
        }
    }
}

/// In Setup, under the button that opens System Settings.
struct DragIntoListHelp: View {
    var body: some View {
        HStack(spacing: 14) {
            AppDragIcon(size: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text("Then drag this icon into the list").font(.callout.weight(.medium))
                Text("If InputParty is already there, just turn it on. Rather not drag? Click + under the list and choose it from Applications.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 4)
    }
}
