// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// Smooth scrolling: turns the stick's target speed into scroll events.
//
// The ideas here come from Mac Mouse Fix by Noah Nuebling
// (github.com/noah-nuebling/mac-mouse-fix), which does beautiful smooth scrolling:
// sending events in step with the display's refresh, marking them as a trackpad
// gesture (so apps scroll natively and bounce at the edges), and trackpad-like
// momentum. This is our own code, written from scratch.

import AppKit

/// Drives the scroll loop from the display's refresh (60 or 120 Hz), so scrolling
/// moves in step with the screen. Falls back to a timer if there's no display.
final class FrameClock: NSObject {
    private var link: CADisplayLink?
    private var timer: Timer?
    private let tick: () -> Void

    init(_ tick: @escaping () -> Void) { self.tick = tick }

    var running: Bool { link != nil || timer != nil }

    func start() {
        stop()
        if let screen = Screens.underPointer() ?? NSScreen.main {
            let l = screen.displayLink(target: self, selector: #selector(frame(_:)))
            l.add(to: .main, forMode: .common)
            link = l
        } else {
            let t = Timer(timeInterval: 1.0 / 120, repeats: true) { [weak self] _ in self?.tick() }
            RunLoop.main.add(t, forMode: .common)
            timer = t
        }
    }

    func stop() {
        link?.invalidate(); link = nil
        timer?.invalidate(); timer = nil
    }

    @objc private func frame(_ link: CADisplayLink) { tick() }
}

/// How scroll events are presented to apps.
enum ScrollStyle: String, CaseIterable, Identifiable {
    case trackpad   // pixel deltas marked as a trackpad gesture: native feel, bounce at edges
    case smooth     // pixel deltas without gesture phases: smooth, no bounce
    case classic    // whole lines, like a notched mouse wheel
    var id: String { rawValue }
    var title: String {
        switch self {
        case .trackpad: "Trackpad"
        case .smooth: "Smooth wheel"
        case .classic: "Classic wheel"
        }
    }
}

/// Smoothing, trackpad-style gesture phases, and optional glide.
final class ScrollMotion {
    var smoothing = 0.06       // seconds to ease toward the stick's speed; 0 = none
    var style = ScrollStyle.smooth
    private let lineHeight = 40.0   // pixels per notch in the classic style
    var glide = false          // keep going after the stick is let go
    var glideLength = 0.45     // seconds for the glide to fade (time constant)

    private enum State { case idle, gesture, momentum }
    private var state = State.idle
    private var vx = 0.0, vy = 0.0       // eased velocity, pixels per second (wheel direction)
    private var remX = 0.0, remY = 0.0   // sub-pixel leftovers
    private var gestureStarted = false, momentumStarted = false

    /// Nothing moving or left to finish.
    var isIdle: Bool { state == .idle }

    /// One display frame. `targetX/Y` is what the stick asks for (0 when let go).
    func frame(targetX: Double, targetY: Double, dt: Double) {
        let pushing = targetX != 0 || targetY != 0
        if sink == nil, pushing || state != .idle { Stats.shared.add(.scrollSeconds, dt) }
        let ease = smoothing <= 0.001 ? 1 : 1 - exp(-dt / smoothing)

        if pushing {
            if state == .momentum { endMomentum() }
            state = .gesture
            vx += (targetX - vx) * ease
            vy += (targetY - vy) * ease
            emit(dt: dt, phase: gestureStarted ? 2 : 1, momentum: 0)
        } else if state == .gesture {
            if glide, (vx * vx + vy * vy).squareRoot() > 60 {
                endGesture()
                state = .momentum
            } else {
                vx -= vx * ease; vy -= vy * ease   // ease to a stop
                if (vx * vx + vy * vy).squareRoot() < 20 { endGesture(); reset() }
                else { emit(dt: dt, phase: 2, momentum: 0) }
            }
        } else if state == .momentum {
            let fade = exp(-dt / max(0.05, glideLength))   // friction, like a trackpad flick
            vx *= fade; vy *= fade
            if (vx * vx + vy * vy).squareRoot() < 15 { endMomentum() }
            else { emit(dt: dt, phase: 0, momentum: momentumStarted ? 2 : 1) }
        }
    }

    /// Stop at once (leaving the layer).
    func stop() {
        if state == .gesture { endGesture() }
        if state == .momentum { endMomentum() }
        reset()
    }

    private func reset() { state = .idle; vx = 0; vy = 0; remX = 0; remY = 0 }

    private func emit(dt: Double, phase: Int64, momentum: Int64) {
        remX += vx * dt; remY += vy * dt
        let unit = style == .classic ? lineHeight : 1
        let dx = Int32((remX / unit).rounded(.towardZero)), dy = Int32((remY / unit).rounded(.towardZero))
        // Like a real trackpad, never send a zero-length step mid-gesture.
        guard dx != 0 || dy != 0 else { return }
        remX -= Double(dx) * unit; remY -= Double(dy) * unit
        post(dx: dx, dy: dy, phase: phase, momentum: momentum)
        if phase == 1 { gestureStarted = true }
        if momentum == 1 { momentumStarted = true }
    }

    private func endGesture() {
        if gestureStarted { post(dx: 0, dy: 0, phase: 4, momentum: 0) }
        gestureStarted = false
        remX = 0; remY = 0
    }

    private func endMomentum() {
        if momentumStarted { post(dx: 0, dy: 0, phase: 0, momentum: 3) }
        momentumStarted = false
        reset()
    }

    /// For tests: receive events here instead of posting them.
    var sink: ((_ dx: Int32, _ dy: Int32, _ phase: Int64, _ momentum: Int64) -> Void)?

    private func post(dx: Int32, dy: Int32, phase: Int64, momentum: Int64) {
        if let sink { sink(dx, dy, phase, momentum); return }
        let unit = style == .classic ? lineHeight : 1
        Stats.shared.add(.scrollPoints, (abs(Double(dx)) + abs(Double(dy))) * unit)
        if style != .trackpad, phase == 4 || momentum == 3 { return }   // wheels have no "end" marker
        guard let e = CGEvent(scrollWheelEvent2Source: nil, units: style == .classic ? .line : .pixel, wheelCount: 2,
                              wheel1: dy, wheel2: dx, wheel3: 0) else { return }
        // Aim at the window under the pointer, on whichever display that is.
        if let here = CGEvent(source: nil)?.location { e.location = here }
        e.setIntegerValueField(.scrollWheelEventIsContinuous, value: style == .classic ? 0 : 1)
        if style == .trackpad {
            e.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase)
            e.setIntegerValueField(.scrollWheelEventMomentumPhase, value: momentum)
        }
        e.setIntegerValueField(.eventSourceUserData, value: proteusEventMarker)
        e.post(tap: .cghidEventTap)
    }
}
