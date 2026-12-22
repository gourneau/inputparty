// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// Tests for the engine and settings, run by ../test.sh. Events are recorded, never sent.

import AppKit
var log: [String] = []
func rec(_ e: CGEvent) {
    switch e.type {
    case .leftMouseDown: log.append("L\(e.getIntegerValueField(.mouseEventClickState))"); case .leftMouseUp: log.append("l")
    case .keyDown: log.append("K\(e.getIntegerValueField(.keyboardEventKeycode))"); case .keyUp: log.append("k\(e.getIntegerValueField(.keyboardEventKeycode))")
    case .scrollWheel: log.append("S"); case .flagsChanged: let c = e.getIntegerValueField(.keyboardEventKeycode); log.append((e.flags.contains(.maskCommand) ? "K" : "k") + "\(c)"); default: log.append("m") }
}
var fails = 0
func check(_ n: String, _ ok: Bool, _ info: Any = "") { print(ok ? "ok  " : "FAIL", n, ok ? "" : info); if !ok { fails += 1 } }
func spin(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
let app = NSApplication.shared
for k in UserDefaults.standard.dictionaryRepresentation().keys { UserDefaults.standard.removeObject(forKey: k) }
let e = Engine.shared, p = Prefs.shared, live = Live.shared
p.pointerBadge = false; p.showPresses = false; p.indicator = .iconOnly
let P = Layer(name: "P", stick: .pointer), S = Layer(name: "S", stick: .scroll), V = Layer(name: "V", stick: .volume), A = Layer(name: "A", stick: .appSwitcher)
p.layers = [P, S, V, A]; e.layersEdited()
let hid = Prefs.proteusKey, t0 = { CACurrentMediaTime() }
func T(_ u: UInt32) -> Trigger { Trigger(page: 7, usage: u) }
func press(_ t: Trigger, _ d: Bool, _ s: String = Prefs.proteusKey) { e.button(t, down: d, now: t0(), source: s) }
p.remaps = [Remap(from: T(4), to: Output(kind: .mouse, button: 1)), Remap(from: T(5), to: Output(kind: .key, key: 6, command: true)),
            Remap(from: T(6), to: Output(kind: .layer, layer: S.id, momentary: true)), Remap(from: T(7), to: Output(kind: .layer, layer: V.id, momentary: true))]
// unplug while holding
e.devices = 1; press(T(4), true); press(T(5), true); press(T(6), true)
check("held", log == ["L1","K55","K8"] && e.layer.name == "S", log)
e.devices = 0; e.releaseHeld { !$0.trigger.isGIP }
check("unplug releases all", Set(log.suffix(3)) == ["l","k8","k55"] && e.layer.name == "P" && e.activeOutputs.isEmpty, log)
log = []; press(T(4), true); check("next press works", log.count == 1, log); press(T(4), false)
// nested holds, both release orders
press(T(6), true); press(T(7), true); check("nested V", e.layer.name == "V")
press(T(7), false); check("back to S", e.layer.name == "S"); press(T(6), false); check("back to P", e.layer.name == "P")
press(T(6), true); press(T(7), true); press(T(6), false); check("older released, V stays", e.layer.name == "V"); press(T(7), false); check("base", e.layer.name == "P")
// mode button hold + stray release
p.behavior = .hold; e.setLayer(2); press(p.trigger, true); check("hold next", e.layer.name == "A"); press(p.trigger, false); check("hold back", e.layer.name == "V")
e.learn(id: UUID()) { _ in }; press(p.trigger, true); press(p.trigger, false); check("learned press doesn't jump", e.layer.name == "V")
press(p.trigger, true); e.setTesting(true); press(p.trigger, false); check("release in testing", e.layer.name == "V"); e.setTesting(false); p.behavior = .toggle
// reorder, delete, edit
p.layers = [V, P, S, A]; e.layersEdited(); check("reorder keeps V", e.layer.name == "V")
p.layers = [P, S, A]; e.layersEdited(); check("deleted -> first", e.layer.name == "P" && live.action == .pointer)
var before = e.shown?.stick; p.layers[0].stick = .scroll; e.layersEdited(); check("edit re-applied", before == .pointer && e.shown?.stick == .scroll && e.clock.running)
p.layers[0].stick = .pointer; e.layersEdited(); check("clock stops", !e.clock.running)
p.behavior = .hold; press(p.trigger, true); let heldL = e.layer.name; p.linkLayers = true; e.layersLinkChanged(); press(p.trigger, false)
check("link mid-hold", heldL == "S" && e.layer.name == "P" && live.layerName == "P", e.layer.name); p.linkLayers = false; e.layersLinkChanged(); p.behavior = .toggle
// app switcher Command across focus change, two pads
e.padKeys = [1: "pad:X", 2: "pad:Y"]; live.gamepads = [GamepadInfo(id: 1, name: "X"), GamepadInfo(id: 2, name: "Y")]; e.pads.inUse = true
e.setLayer(2, source: "pad:X"); check("X on A", e.layer(of: "pad:X").name == "A" && e.layer(of: "pad:Y").name == "P")
log = []; var s = GIPState(); e.gipInput(1, s, proteus: false); s.leftX = 32767; e.gipInput(1, s, proteus: false); spin(0.1)
check("cmd held", e.commandHeld, (e.gipDongles, e.padsInUse, log)); e.gipInput(1, GIPState(), proteus: false)
var y = GIPState(); e.gipInput(2, y, proteus: false); y.set(.x, true); e.gipInput(2, y, proteus: false)
check("focus change frees cmd", !e.commandHeld && log.last == "k55" && !e.clock.running, log); y = GIPState(); e.gipInput(2, y, proteus: false)
// two sticks: no flip-flop
e.setLayer(1, source: "pad:X"); spin(0.35); e.gipInput(1, s, proteus: false); let f0 = e.focus
for i in 0..<6 { y.leftX = Int16(20000 + i); e.gipInput(2, y, proteus: false); s.leftX = Int16(32000 + i); e.gipInput(1, s, proteus: false) }
check("focus steady", f0 == "pad:X" && e.focus == f0, e.focus)
log = []; spin(0.2); check("scrolls", log.contains("S"), log)
e.gipInput(1, GIPState(), proteus: false); spin(0.35); y.leftX = 15000; e.gipInput(2, y, proteus: false); check("then takes over", e.focus == "pad:Y"); e.gipInput(2, GIPState(), proteus: false)
// testing ends by holding
e.setTesting(true); press(T(4), true); spin(1); check("still testing", live.testing); spin(1.2); check("hold ends testing", !live.testing); press(T(4), false)
// double click distance
log = []; press(T(4), true); press(T(4), false); press(T(4), true); press(T(4), false); check("double click", log == ["L1","l","L2","l"], log)
e.lastClick.at.x += 50; log = []; press(T(4), true); press(T(4), false); check("far is single", log.first == "L1", log)
// arrows/F11 flags
let ev = CGEvent(keyboardEventSource: nil, virtualKey: 103, keyDown: true)!; check("F11 has Fn", ev.flags.contains(.maskSecondaryFn))
// import
p.topSpeed = 2222; p.setJobs(hid, StickJobs(left: .pointer, right: .scroll))
let good = p.exportData()!; let n0 = p.remaps.count
p.resetToFactory(); check("reset", p.remaps.isEmpty && p.topSpeed == 1500)
check("round trip", p.importData(good) == 0 && p.remaps.count == n0 && p.topSpeed == 2222 && p.layers.map(\.name) == ["P","S","A"] && p.jobs(hid).right == .scroll)
var j = try! JSONSerialization.jsonObject(with: good) as! [String: Any]
var st = j["settings"] as! [String: Any]; st["triggerPage"] = -1; st["topSpeed"] = 1e300; st["gipDeadZone"] = "x"; j["settings"] = st
var rs = j["remaps"] as! [[String: Any]]; var bad = rs[0]; bad["to"] = ["kind": "teleport"]; rs.append(bad); rs[1]["id"] = nil; j["remaps"] = rs; j["gipDefaultsAdded"] = nil
check("bad file", p.importData(try! JSONSerialization.data(withJSONObject: j)) == 2 && p.trigger == .stickClick && p.topSpeed == 6000 && p.remaps.count == n0)
p.addControllerDefaults(); check("controller defaults return", p.remaps.contains { $0.from == Trigger(gip: .a) })
check("junk refused", p.importData(Data("[]".utf8)) == nil)
// quit while holding
log = []; press(T(5), true); press(T(6), true); e.releaseAll(); check("quit lets go", log == ["K55","K8","k8","k55"], log)
print(fails == 0 ? "ALL PASS" : "\(fails) FAILED"); exit(fails == 0 ? 0 : 1)
