// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 Joshua Gourneau
//
// Tests for the engine and settings, run by ../test.sh. Events are recorded, never sent.
// Three parts that don't depend on each other, so they can run side by side: "basics",
// "extras" (tap or hold, key repeat, drag lock, slow mode) and "shared" (two buttons or
// controllers doing the same thing, and what's left when one goes). With no argument, all.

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
let part = CommandLine.arguments.dropFirst().first
let R = Trigger(gip: .rb), Y2 = Trigger(gip: .y)
func remapOnly(_ r: [Remap]) { p.remaps = r; e.setLayer(0, source: hid) }
if part == nil || part == "basics" {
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
let before = e.shown?.stick; p.layers[0].stick = .scroll; e.layersEdited(); check("edit re-applied", before == .pointer && e.shown?.stick == .scroll && e.clock.running)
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
}
if part == nil || part == "extras" {
// tap or hold: a tap on release, the hold after a moment, dropped when the controller goes
p.holdTime = 0.15; p.layers = [P, S, V, A]; e.layersEdited()
remapOnly([Remap(from: R, to: Output(kind: .key, key: 0x28), hold: Output(kind: .mouse, button: 1))])
log = []; press(R, true); check("nothing yet", log.isEmpty, log); press(R, false); check("tap", log == ["K36","k36"], log)
log = []; press(R, true); spin(0.25); check("hold", log == ["L1"], log); press(R, false); check("hold ends", log == ["L1","l"], log)
log = []; press(R, true); e.releaseHeld { _ in true }; spin(0.25); check("unplugged while deciding: nothing", log.isEmpty && e.undecided.isEmpty, log)
log = []; press(R, true); e.setTesting(true); press(R, false); spin(0.25); check("testing while deciding: nothing", log.isEmpty, log); e.setTesting(false)
// a second button turns a layer hold into a hold at once
remapOnly([Remap(from: R, to: Output(kind: .key, key: 0x28), hold: Output(kind: .layer, layer: S.id, momentary: true)),
           Remap(from: Y2, to: Output(kind: .mouse, button: 2)), Remap(from: Y2, to: Output(kind: .key, key: 4), layer: S.id)])
log = []; press(R, true); press(Y2, true); check("second button gets the held layer", e.layer.name == "S" && log == ["K0"], log)
press(Y2, false); press(R, false); check("and back", e.layer.name == "P" && log == ["K0","k0"], log)
remapOnly([Remap(from: R, to: Output(kind: .layer, layer: S.id, momentary: true), hold: Output(kind: .slow, momentary: true))])
press(R, true); press(R, false); check("tapped layer switches", e.layer.name == "S"); e.setLayer(0)
press(R, true); spin(0.25); check("slow while held", e.pace == p.slowFactor); press(R, false); check("full speed again", e.pace == 1)
// slow mode as a switch
remapOnly([Remap(from: R, to: Output(kind: .slow))])
press(R, true); press(R, false); check("slow on", e.pace < 1); press(R, true); press(R, false); check("slow off", e.pace == 1)
// key repeat: repeats while held, stops on release, one at a time
remapOnly([Remap(from: R, to: Output(kind: .key, key: 0x51, repeats: true)), Remap(from: Y2, to: Output(kind: .key, key: 0x52, repeats: true))])
let wait = min(max(NSEvent.keyRepeatDelay, 0.2), 1) + 0.4
log = []; press(R, true); spin(wait); let many = log.filter { $0 == "K125" }.count; press(R, false)
check("repeats", many > 2 && log.last == "k125" && e.repeating == nil, log); log = []; spin(0.3); check("stops on release", log.isEmpty, log)
press(R, true); press(Y2, true); log = []; spin(wait); check("newest key repeats", !log.contains("K125") && log.contains("K126"), log); press(R, false); press(Y2, false)
press(R, true); spin(wait); e.releaseHeld { _ in true }; log = []; spin(0.3); check("unplugged: stops", log.isEmpty && e.activeOutputs.isEmpty, log)
remapOnly([Remap(from: R, to: Output(kind: .key, key: 0x51))]); log = []; press(R, true); spin(wait); press(R, false); check("no repeat unless asked", log == ["K125","k125"], log)
// drag lock: stays down, the next press lets go, and so does going away
remapOnly([Remap(from: R, to: Output(kind: .mouse, button: 1, lock: true)), Remap(from: Y2, to: Output(kind: .mouse, button: 1))])
log = []; press(R, true); press(R, false); check("locked", log == ["L1"] && e.heldOutputButtons == [0], log); press(R, true); press(R, false); check("unlocked", log == ["L1","l"] && e.locked.isEmpty && e.heldOutputButtons.isEmpty, log)
press(R, true); press(R, false); log = []; press(Y2, true); press(Y2, false); check("a plain click lets go, and only that", log == ["l"] && e.locked.isEmpty, log)
press(R, true); press(R, false); log = []; e.willSleep(); check("sleep lets go of the drag", log == ["l"] && e.locked.isEmpty, log)
press(R, true); press(R, false); log = []; e.gipStatusChanged(9, { var s = GIPStatus(); s.open = true; s.linked = false; return s }()); check("controller off lets go", log == ["l"], log); e.gipStatusChanged(9, nil)
// it all survives a save and a file; an unknown hold loses only the hold
p.remaps = [Remap(from: R, to: Output(kind: .key, key: 0x51, repeats: true), hold: Output(kind: .slow, momentary: true)), Remap(from: Y2, to: Output(kind: .mouse, lock: true))]
let extras = p.remaps, file = p.exportData()!; p.load(); check("saved", p.remaps == extras)
check("exported", p.importData(file) == 0 && p.remaps == extras)
var f2 = try! JSONSerialization.jsonObject(with: file) as! [String: Any]; var r2 = f2["remaps"] as! [[String: Any]]; r2[0]["hold"] = ["kind": "teleport"]; f2["remaps"] = r2
check("unknown hold", p.importData(try! JSONSerialization.data(withJSONObject: f2)) == 1 && p.remaps.count == 2 && p.remaps[0].hold == nil && p.remaps[0].to.repeats)
f2["remaps"] = [["id": UUID().uuidString, "from": ["page": 7, "usage": 5], "to": ["kind": "key", "key": 6]]]; f2["app"] = "Proteus Mac"
check("a file from before the new name", p.importData(try! JSONSerialization.data(withJSONObject: f2)) == 0 && p.remaps.count == 1 && p.remaps[0].hold == nil && !p.remaps[0].to.repeats)
f2["app"] = "Something Else"; check("someone else's file refused", p.importData(try! JSONSerialization.data(withJSONObject: f2)) == nil)
// quit with a drag locked and a press undecided
remapOnly([Remap(from: R, to: Output(kind: .mouse, button: 1, lock: true)), Remap(from: Y2, to: Output(kind: .key, key: 0x28), hold: Output(kind: .slow, momentary: true))])
press(R, true); press(R, false); press(Y2, true); log = []; e.releaseAll(); spin(0.25); check("quit lets go of extras", log == ["l"], log)
}
if part == nil || part == "shared" {
func fresh() { log = []; e.lastClick.time = 0 }   // or quick clicks count as double clicks
p.holdTime = 0.15; p.layers = [P, S, V, A]; e.layersEdited()
let click = Output(kind: .mouse, button: 1), lock = Output(kind: .mouse, button: 1, lock: true)
// two buttons holding the same click or key: down once, up once, when the last lets go
remapOnly([Remap(from: R, to: click), Remap(from: Y2, to: click)])
fresh(); press(R, true); press(Y2, true); press(R, false); check("first of two lets go: still down", log == ["L1"], log); press(Y2, false); check("last of two lets go", log == ["L1","l"], log)
remapOnly([Remap(from: R, to: Output(kind: .key, key: 0x28)), Remap(from: Y2, to: Output(kind: .key, key: 0x28))])
press(R, true); press(Y2, true); fresh(); press(Y2, false); check("a shared key stays down", log.isEmpty, log); press(R, false); check("then comes up", log == ["k36"], log)
// drag lock while the same click is already held
remapOnly([Remap(from: R, to: click), Remap(from: Y2, to: lock)])
fresh(); press(R, true); press(Y2, true); press(Y2, false); check("lock takes over a held click", log == ["L1"] && e.locked.count == 1, log)
press(R, false); check("letting go keeps the lock", log == ["L1"], log); press(Y2, true); press(Y2, false); check("and it unlocks", log == ["L1","l"] && e.locked.isEmpty, log)
// a drag lock whose remap is removed, or changed to a plain click
press(Y2, true); press(Y2, false); fresh(); p.remaps = [Remap(from: R, to: click)]; e.remapsEdited(); check("removing its remap unlocks", log == ["l"] && e.locked.isEmpty, log)
remapOnly([Remap(from: Y2, to: lock)]); press(Y2, true); press(Y2, false); fresh(); e.remapsEdited(); check("other edits leave the lock", log.isEmpty && e.locked.count == 1, log)
e.settingsReplaced(); check("new settings let go", log == ["l"] && e.locked.isEmpty, log)
// slow mode can't be left on with nothing to end it
let slow = Output(kind: .slow)
remapOnly([Remap(from: R, to: slow)]); press(R, true); press(R, false); e.remapsEdited(); check("slow stays on", e.pace < 1 && live.slowOn)
p.remaps = []; e.remapsEdited(); check("removing its button ends slow", e.pace == 1 && !live.slowOn)
remapOnly([Remap(from: R, to: slow)]); press(R, true); press(R, false); e.endSlowMode(); check("the menu ends slow", e.pace == 1)
press(R, true); press(R, false); e.willSleep(); check("sleep ends slow", e.pace == 1)
remapOnly([Remap(from: R, to: Output(kind: .slow, momentary: true), hold: click)]); press(R, true); press(R, false); e.remapsEdited()
check("a tap switches slow, whatever it says", e.pace < 1); press(R, true); press(R, false); check("and back", e.pace == 1)
// a second button decides a hold early only if it lasts while held
remapOnly([Remap(from: R, to: Output(kind: .key, key: 0x28), hold: slow), Remap(from: Y2, to: click)])
fresh(); press(R, true); press(Y2, true); press(Y2, false); press(R, false); check("a quick chord doesn't switch slow", e.pace == 1 && log == ["L1","l","K36","k36"], log)
// two gamepads with the same name: one goes, the other keeps what it's holding
e.padKeys = [1: "pad:X", 2: "pad:X"]; live.gamepads = [GamepadInfo(id: 1, name: "X"), GamepadInfo(id: 2, name: "X")]; e.pads.inUse = true
remapOnly([Remap(from: R, to: click), Remap(from: Y2, to: slow)])
var a = GIPState(), b = GIPState(); e.gipInput(1, a, proteus: false); e.gipInput(2, b, proteus: false)
a.set(.rb, true); b.set(.rb, true); fresh(); e.gipInput(1, a, proteus: false); e.gipInput(2, b, proteus: false); check("same button on both: one click", log == ["L1"], log)
b.set(.y, true); e.gipInput(2, b, proteus: false); b.set(.y, false); e.gipInput(2, b, proteus: false)
e.padReleased(1); check("one goes, the other holds on", log == ["L1"] && e.pace < 1, log)
e.padReleased(2); check("both gone: all let go", log == ["L1","l"] && e.activeOutputs.isEmpty && e.pace == 1, log)
// HID: whose press it was is settled when it's pressed, even if it changes the layer
remapOnly([Remap(from: T(4), to: Output(kind: .layer, layer: S.id), layer: P.id)]); e.devices = 1
press(T(4), true); check("a layer's own button is ours", e.layer.name == "S" && e.presses[Engine.Held(source: hid, trigger: T(4))]?.ours == true); press(T(4), false)
press(T(4), true); check("and not in the other layer", e.presses[Engine.Held(source: hid, trigger: T(4))]?.ours == false); press(T(4), false); e.setLayer(0); e.devices = 0
// files: made for 1.15 to read too, nothing about this Mac's controllers, bad parts left out
p.remaps = [Remap(from: R, to: click)]; p.gamepadUse = .on
let out = p.exportData()!, o = try! JSONSerialization.jsonObject(with: out) as! [String: Any]
check("1.15 can read it", o["app"] as? String == "Proteus Mac" && o["exportedBy"] as? String == "InputParty")
check("gamepad choice isn't shared", (o["settings"] as! [String: Any])["gamepadUse"] == nil)
var w = o; w["settings"] = ["gamepadUse": "off"]
let one = (o["remaps"] as! [[String: Any]])[0]
func with(_ to: [String: Any]) -> [String: Any] { var c = one; c["to"] = to; return c }
w["remaps"] = [one, one, with(["kind": "mouse", "button": 99]), with(["kind": "key", "key": 60000]), with(["kind": 7])]
var l = o["layers"] as! [[String: Any]]; l[1]["stick"] = "juggle"; l.append(l[0]); w["layers"] = l
let skipped = p.importData(try! JSONSerialization.data(withJSONObject: w))
check("bad buttons and keys left out", skipped == 4 && p.remaps.count == 2, (skipped as Any, p.remaps.count))
check("no two with one id", Set(p.remaps.map(\.id)).count == 2 && Set(p.layers.map(\.id)).count == p.layers.count && p.layers.count == 5)
check("gamepad choice stays", p.gamepadUse == .on)
check("the second of two is shadowed", !p.shadowed(p.remaps[0]) && p.shadowed(p.remaps[1]))
}
print(fails == 0 ? "ALL PASS" : "\(fails) FAILED"); exit(fails == 0 ? 0 : 1)
