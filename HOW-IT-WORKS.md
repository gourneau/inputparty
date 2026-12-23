# How it works

InputParty needs no driver or system extension. It reads any gamepad macOS supports through Apple's `GameController` framework, and it reads the Byowave Proteus itself, over USB, because macOS has no driver for the mode it ships in. Everything feeds one shared pipeline for layers, smooth analog scrolling, volume control, app switching, Spaces, and button remaps:

- **Gamepads macOS supports** — Xbox, PlayStation, Switch Pro, 8BitDo, and MFi controllers (`Gamepads.swift`), converted into one shared input state. Only needs **Accessibility** permission to post pointer motion, clicks, keys, and scrolling.
- **Proteus, gamepad mode (`366c:0005`)** — the factory default (Byowave calls it Xbox mode). Read directly over USB with `IOUSBHost` (`GIPController.swift`). Also needs only **Accessibility**.
- **Proteus, HID mode (`366c:0006`)** — the dongle acts as a standard USB keyboard and mouse using mappings saved on the controller. Combines **Input Monitoring** (`IOHIDManager`) to identify Proteus reports and **Accessibility** (`CGEventTap`) to rewrite or suppress them. The only case that needs Input Monitoring.
- **Proteus, USB charger cable (`366c:0002`)** — carries no stick or button input, only the `0xFF` vendor channel (`Cable.swift`), which InputParty uses to read the controller's block layout, firmware, and charging battery percentage, and to set the live LED color. Byowave's [web configurator](https://proteusapp.byowave.com/proteus) uses the same cable because Chrome's WebHID hides keyboards and mice when the dongle is in HID mode.

InputParty lives in the menu bar and shows up in ⌘Tab and the Dock while a window is open. The app ID is `com.gourneau.InputParty`. Don't change it: macOS ties permissions, settings and updates to it.

```mermaid
flowchart LR
    C["Byowave Proteus"] -->|"radio"| DG["USB dongle — gamepad mode<br/>(366c:0005)"]
    C -->|"radio"| DH["USB dongle — HID mode<br/>(366c:0006)"]
    DG -->|"IOUSBHost (GIP)"| GIP["GIPController"]
    GP["Any gamepad macOS supports<br/>(Xbox, PlayStation, Switch Pro…)"] -->|"GameController"| GPF["Gamepads"]
    DH -->|"HID reports"| HID["IOHIDManager<br/>(Input Monitoring)"]
    DH -->|"macOS input events"| TAP["CGEventTap<br/>(Accessibility)"]
    HID -->|"identifies Proteus keys<br/>and stick tilt"| TAP
    GIP --> PIPE["Shared layers, remaps &<br/>display-synced pipeline"]
    GPF --> PIPE
    HID --> PIPE
    TAP -->|"drops HID originals;<br/>posts clicks, keys, actions"| APP["Your apps"]
    PIPE -->|"pointer, smooth scroll,<br/>clicks, keys, shortcuts"| APP
    PIPE -->|"volume layer"| CA["Core Audio<br/>(system volume)"]
    PIPE -.->|"layer change"| IND["Menu bar, Liquid Glass,<br/>or Aurora Glass"]
    CH["USB cable<br/>(366c:0002)"] -->|"HID report 0xFF"| CAB["ProteusCable<br/>(build, LED, battery %)"]
    CH -.->|"configure only"| W["Proteus web app"]
    W -.->|"saved on controller"| C
```

## Setup and permissions

Setup opens the first time, and at launch whenever something it needs is missing. The controller comes first, because it decides which permissions are needed:

1. **Connect your controller.** Any gamepad macOS supports is listed with a **Use It** button. A Proteus dongle works as it is.
2. **Allow Accessibility** (`Permissions.swift`). Every controller needs it. macOS 27 renamed it Device Control and Data Access, and 27.3 split it in two; InputParty needs the half called System & App Protection Override, because an app allowed to control only some apps gets no events from its tap. Setup uses whichever name this Mac does.
3. **Allow Input Monitoring.** Shown only while a Proteus dongle in HID mode is plugged in.

macOS can keep telling a running app "no" after you've said yes. So when Setup opens with something missing, and while you're in a list it opened, InputParty starts a fresh copy of itself for a moment (`--check-access`), which answers with its exit code and quits. If the copy is allowed and the app isn't, Setup says so and offers **Restart InputParty**. Where you were in Setup is saved, so it comes back to the same step after that restart, or after macOS's own Quit & Reopen, and says what's now on.

Opened from anywhere but an Applications folder, InputParty first offers to move itself there (`AppFolder.swift`). A fresh download needs it most: macOS can run it from a temporary place, where a restart or Open at login wouldn't find it again.

The Overview shows every connected controller and any missing permission. For a Proteus it also shows the dongle's mode, whether the controller is responding, and whether the USB cable is connected.

## Gamepads macOS supports (`Gamepads.swift`)

`Gamepads.swift` reads every gamepad macOS already supports. Apple's `GameController` framework drives Xbox, PlayStation, Switch Pro, and MFi controllers over USB or Bluetooth (Apple's `XboxGamepad.dext` claims wired Microsoft controllers, which is also why the Proteus, a non-Microsoft GIP device, gets no driver). With `GCController.shouldMonitorBackgroundEvents` on, each controller's extended gamepad is converted into the same `GIPState` the Proteus's gamepad mode produces, under an ID of its own, and goes through the same pipeline: buttons on the `0xFF47` page, either stick, the same dead zone and pointer speed. The Proteus never appears there (macOS has no driver for it in gamepad mode, and in HID mode it's a keyboard and mouse), so it isn't read twice. Connections are always watched, so Setup and the Overview can list them. Input is used only once you allow it (`gamepadUse`): click **Use It** in Setup or on the Overview, answer the question InputParty asks when one connects later, or change it in **Settings → Controller**. The Proteus's own mode and battery are tracked separately.

## Proteus: gamepad mode

When the Proteus's dongle is set to Byowave's Xbox output (the factory default), it shows up as `366c:0005`: an Xbox One–style controller speaking **GIP** (Gaming Input Protocol), with one vendor-class interface (`FF/47/D0`) and two interrupt endpoints. macOS has no driver for it and leaves it unconfigured, so nothing reaches the system's event stream. InputParty drives it from user space instead (`GIPController.swift`), with no Input Monitoring permission and no setup in Byowave's configurator:

1. **Open it with `IOUSBHost`.** A matching notification on `IOUSBHostDevice` (vendor `0x366c`, product `0x0005`) starts one session per dongle, each on its own serial queue. The session opens the device (no capture, no entitlement, no permission prompt), sets configuration 1, opens interface 0, and copies the interrupt IN and OUT pipes from the descriptors. Opening it gives InputParty sole use of the dongle while the app runs; on quit, it puts the dongle back unconfigured (unless another process had already configured it).
2. **Start the controller like an Xbox does.** It sends only standard GIP host packets: power on (`05`), LED on (`0A`), authentication done (`06`), and an acknowledgment (`01`) for any packet that asks for one. Because the dongle remembers sessions and doesn't always announce right away, these go out immediately after opening; an announce (`02`) later means the controller (re)connected, so everything is released and the start packets are sent again. It never sends Byowave configuration commands or the serial-number request.
3. **Read its input — with a 0.6 s watchdog.** `20` reports carry the buttons, two 10-bit triggers (converted to button presses with hysteresis), and two absolute 16-bit sticks (the standard Xbox One layout); `07` is the Guide button; `03` status packets (about every 20 s) report whether a controller is linked and give a coarse battery level (0–3). Input only arrives when something changes, and when a controller switches off or drops out, the dongle takes ~5 s to report "not linked". Because a held stick jitters enough to keep reporting many times a second, a watchdog releases everything if a stick is pushed and no report arrives for 0.6 s — preventing runaway pointer motion or scrolling. Packets for other GIP client IDs (a second controller or accessory) are logged and ignored.
4. **Turn it into Mac input.** Because the sticks are absolute, in **pointer** layers InputParty moves the pointer itself in step with the display: dead zone, response curve, and pointer speed, posted as ordinary mouse motion (or drags while a remapped click is held) and clamped to the displays. In the other layers the stick's tilt feeds the same scroll, volume, app-switcher, and Spaces pipeline as HID mode. There is nothing to lock or drop because macOS never sees the controller. Buttons become triggers on their own page (`0xFF47`), so **Detect**, remaps, per-layer remaps, and the mode button all work the same as in HID mode. The left stick click (**L3**) is the default mode button. The first time any gamepad is used, or a Proteus connects in gamepad mode, InputParty adds starter remaps (**A** = left click, **B** = right click, **D-pad** = arrow keys, **Menu** = Return), all editable or removable in **Settings → Buttons**.

Both kinds of dongle can be plugged in at once; each works its own way. Linux's `xpad.c` and SDL's `SDL_hidapi_xboxone.c` (both of which list the Proteus as an Xbox One controller) were the references for the protocol; InputParty's code is its own.

## Proteus: HID mode

In HID mode, the USB dongle (`366c:0006`, vendor `0x366c` / `13932`, product `0x0006` / `6`) presents itself to macOS as a standard USB keyboard and mouse: the stick sends mouse motion and the buttons send the keystrokes saved on the controller.

1. **Input Monitoring identifies Proteus events (`IOHIDManager`).** macOS merges input from all keyboards and mice into a shared event stream. With Input Monitoring permission, `IOHIDManager` reads the Proteus dongle's own HID reports directly (`366c:0006`). That tells InputParty exactly which key presses and motion came from the Proteus, leaving your regular keyboard, mouse, and trackpad untouched.
2. **Accessibility rewrites those events (`CGEventTap`).** With Accessibility permission, a `CGEventTap` intercepts the Proteus's events on the system stream, drops the originals, and posts replacement mouse clicks, keys or recorded shortcuts, system actions, or layer switches. When **Block unmapped keys** is on (the default), any unmapped Proteus key is dropped so it can't type stray letters or cause apps to beep.
3. **Pointer lock and scroll badge.** macOS moves the pointer before any app sees mouse motion, so dropping events can't stop it. In non-pointer stick layers (scroll, volume, app switcher, Spaces), InputParty first tries to open the Proteus's mouse device exclusively (`kIOHIDOptionsTypeSeizeDevice`): macOS lets a normal app seize a mouse (only keyboards need root), so the system gets no movement from it while the app still reads the stick. If the dongle's mouse isn't a separate device, it falls back to Mac Mouse Fix's technique: set the local-events suppression interval to 70 ms and warp the pointer back on every movement. Every movement is matched to the device that made it (the HID sender ID behind each event, which Mac Mouse Fix and Karabiner-Elements also read), so the Proteus can't nudge the pointer by even a pixel while other mice and trackpads move it right away, even mid-scroll. If macOS can't identify the device, timing decides instead (40 ms by default, adjustable). While locked, remapped clicks land right where the pointer is held. A small Liquid Glass **scroll badge** next to the pointer is on by default — it pops in, hides as soon as another mouse moves the pointer, waits for Proteus input (on by default), and returns once the pointer is still for 1 s (all adjustable). Optionally, the pointer can be hidden while scrolling (`SetsCursorInBackground` + `CGDisplayHideCursor`).

```mermaid
sequenceDiagram
    actor You
    participant HID as IOHIDManager
    participant Tap as CGEventTap + Scroll pipeline
    participant Ind as Menu bar / Pop-up
    participant App as Your app
    You->>HID: Press stick in (E from Proteus)
    HID->>Tap: Mode button pressed (Proteus)
    Note over Tap: Layer = Scroll (pointer lock on)
    Tap->>Tap: Drop E key event
    Tap->>Ind: Update icon / optional flash
    You->>HID: Push stick
    HID->>Tap: Stick tilt (Proteus)
    Tap->>Tap: Seize mouse or warp pointer back
    Tap->>App: Display-synced smooth scroll events
    You->>HID: Press stick in (E from Proteus)
    HID->>Tap: Mode button pressed (Proteus)
    Note over Tap: Layer = Pointer
    Tap->>Tap: Drop E key event
    Tap->>Ind: Update icon / optional flash
    You->>HID: Push stick
    Tap->>App: Pointer movement passes through
```

## Proteus: USB cable (`Cable.swift`)

When the controller is plugged in over its USB-C charger cable (`366c:0002`), `ProteusCable` opens its `0xFF` vendor HID channel (63-byte reports, no special permission required; see [PROTOCOL.md §3](PROTOCOL.md#3-the-vendor-channel-0x0002-cable-0x0006-dongle)):

- **Build tree & metadata:** Sends read-only `02 01` (header: firmware, current LED color, output mode, page count) and `02 02` (config pages describing every snapped-on block, its parent, and face) on attach — and re-reads automatically whenever the controller sends a `02 01` change notification after you snap a block on or off.
- **Battery percentage:** Parses the controller's unrequested once-a-second `07` report for the power cube's value, displayed as the charging battery percentage in the Overview and **Settings → Controller**.
- **Live LED color:** Sends `03 01 R G B 01` only when you pick a color or preset in **Settings → Controller**. This changes the blocks' light immediately (the power cube's ring stays blue to indicate connection).

## Shared pipeline

Everything below works the same for every controller, including the Proteus in either mode:

1. **Layers.** Pressing the mode button (**L3** on any gamepad and on a Proteus in gamepad mode, **E** on a Proteus in HID mode, or any button chosen via **Detect**) steps through layers in its cycle or holds the next layer while pressed. Layers can also stay out of the cycle and get their own button (**While held** or **Switch**). Each layer sets the stick to pointer, scroll, volume (via Core Audio), app switcher (flick left/right for ⌘Tab, up/down for ⌘\` windows), or Spaces (left/right for Spaces, up for Mission Control, down for App Exposé), with its own button remaps and optional sound.
2. **Button remaps.** Any button can emit mouse buttons 1–32 (with held clicks dragging and quick presses double-clicking), keys or recorded shortcuts (such as ⌃⌘D), system actions (Mission Control, App Exposé, Show Desktop, next/previous Space, last app, next window — sent using macOS's default shortcuts), or a layer jump. A remap can apply everywhere, or to one layer, app, or controller; the most specific one wins (app, then layer, then controller). Four extras are off until chosen for a button:
   - **Tap or hold** (`Remap.hold`): the press waits. Released within 0.3 s (adjustable) it's a tap; after that it's a hold. If the hold is a **While held** layer or slow mode and another button on that controller is pressed first, it counts as a hold right away.
   - **Key repeat**: uses the Mac's own repeat delay and speed, marks repeats the way a keyboard does, and always stops after 10 seconds.
   - **Drag lock**: the mouse button stays down until the next press. A click from another mouse also ends it.
   - **Slow mode**: scales pointer speed (gamepads, and a Proteus in gamepad mode) and scroll speed, and pauses the full-tilt boost.

   If the controller disconnects, the Mac sleeps, or the app quits, every held key and mouse button is released, and an undecided tap is dropped rather than sent.
3. **Smooth scroll pipeline.** In a scroll layer, scrolling runs in step with the display's refresh and delivers events to the window under the pointer across multiple displays. Stick tilt runs through a dead zone, response curve, and hold-to-accelerate boost, then smoothing (60 ms default) and optional glide (momentum) with configurable length. Output uses **Smooth wheel** (default), **Trackpad** (gesture phases with edge bounce), or **Classic wheel** (notched lines). The pipeline uses ideas studied from [Mac Mouse Fix](https://github.com/noah-nuebling/mac-mouse-fix), written from scratch.
4. **Indicators.** For layer changes, only the menu bar icon updates by default; you can also turn on an [Aurora Glass](https://auroraglass.app) flash, a Liquid Glass pop-up on the active display, or a per-layer sound (all off by default). Next to the pointer, both the Liquid Glass scroll badge (`PointerBadge`) and button-press badges (`PressBadge`, with optional Training mode labels) are on by default. An optional low-battery pop-up is off by default (low battery still shows in the menu).
5. **Local stats.** On by default and stored only on this Mac (never sent anywhere). InputParty converts scrolled distance to real size using the main display's physical size, showing metric or US units (Automatic follows the Mac's region) with fun comparisons (bananas to marathons), along with time spent scrolling (with comparisons from sneezes to transatlantic flights), layer switches, button presses, app switches, and Space changes — tracked for today and all time, with a reset option.
6. **Settings and built-in updater.** **Settings → General** covers open at login, setup status, the stick range of a Proteus in HID mode (once there's been one), JSON export/import (leaving out stick range so setups are shareable), and Reset to Factory Settings. The updater checks GitHub Releases daily or on demand, downloads updates with a progress bar, verifies the new app is signed by the same developer and app ID, then installs and relaunches it.

---

<sub>Where it started: a [Karabiner-Elements rule](legacy/karabiner/), kept for reference and described there. Don't run it alongside InputParty: Karabiner takes exclusive control of the Proteus dongle, so the app can't read it.</sub>
