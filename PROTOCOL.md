# Talking to the Byowave Proteus: USB and protocol notes

What we learned while making [InputParty](README.md) work with the Byowave Proteus. It's written for anyone building their own tools, drivers or integrations.

**How we found this out:**
- **Watching the USB traffic** of a Proteus Builder on macOS 27.
- **Reading the JavaScript** that Byowave's web configurator (proteusapp.byowave.com, configurator v1.3.4) serves publicly.
- **Reading open-source drivers** for the Xbox controller protocol: Linux [`xpad.c`](https://github.com/torvalds/linux/blob/master/drivers/input/joystick/xpad.c), [SDL](https://github.com/libsdl-org/SDL) (`SDL_hidapi_xboxone.c`), [xone](https://github.com/medusalix/xone) and [gip-pad](https://github.com/patodois/gip-pad).

None of this comes from Byowave. It's unofficial and may change with any firmware update.

**Confidence tags:**
- **[tested]**: we checked it against real hardware.
- **[code]**: it's what the configurator or an open-source driver does, but we haven't sent it ourselves.
- **[guess]**: inferred, and unconfirmed.

**Hardware used:**
- Proteus Builder:
  - power cube firmware 1.2.45
  - charge spacer firmware 1.2.42
  - stick module 1.1.12
  - other modules 1.1.5
- V2 dongle, firmware 1.3.13
- Mac on macOS 27

> **Be careful.** Some of the commands below change saved settings, switch the controller's mode, or flash firmware. InputParty only *sends* the read-only requests (`02 01`, `02 02`), the live light color command (`03 01`, only when the user picks a color), and the standard Xbox startup messages. Anything marked persistent or dangerous here is documented so others can understand it, not as a suggestion to send it.

## 1. USB devices

Every Byowave device uses vendor ID **0x366C** (13932).

| Product ID | USB name | What it is |
|---|---|---|
| **0x0005** | Proteus Controller | Wireless dongle in **gamepad (GIP / Xbox One) mode**. This is the factory default. USB class FF/47/D0, the Xbox One signature. No HID interface. macOS has no driver for it. **[tested]** |
| **0x0006** | Proteus Controller | Wireless dongle in **HID mode**. A keyboard, a mouse and a pointer, plus a vendor channel (report ID 0xFF). With no controller connected, only the vendor channel appears. **[tested]** |
| **0x0002** | Proteus Controller Charger | The controller itself on its **USB-C cable**, through the charge spacer. Only a vendor channel (report ID 0xFF); no keyboard, mouse or gamepad. **[tested]** |
| 0x0006 | Byowave Dongle Boot | The dongle's bootloader during a firmware update. **[code]** |

Notes:
- **The cable doesn't carry input.** Over the cable, the controller charges and can be configured, but it doesn't send stick or button input to the computer. Input only reaches the computer through the dongle. **[tested]** This matches [Jacek Fedoryński's write-up](https://blog.jfedor.org/2026/02/byowave-proteus-controller.html).
- **The output mode is stored on the controller.** Byte 8 of the config header (§3.3) holds it. The dongle changes its USB identity to match once the controller connects to it. When the dongle is plugged in with the controller off, we've seen it come up as 0x0005. **[tested]**
- **Matching on macOS:** IOKit's USB matching ignores a bare `idVendor` key. Use `kIOPropertyMatchKey: {idVendor: 0x366C}`, or vendor plus product together. **[tested]**

## 2. Gamepad mode (0x0005): the Xbox One GIP protocol

The Proteus is a standard GIP controller. Linux lists it in `xpad.c` as `{ 0x366c, 0x0005, "ByoWave Proteus Controller", MAP_SHARE_BUTTON, XTYPE_XBOXONE, FLAG_DELAY_INIT }`. SDL3, when built with libusb, supports it too.

### 2.1 USB setup on macOS **[tested]**

A normal app can do all of this, with no root access, no driver and no special entitlement, using `IOUSBHost.framework`:

1. Find the `IOUSBHostDevice` with vendor 0x366C and product 0x0005.
2. Open it without capture.
3. Set configuration 1. macOS leaves vendor-class devices unconfigured.
4. Open interface 0 (class FF, subclass 47, protocol D0), alternate setting 0.
5. Use the interrupt **IN 0x81** and **OUT 0x01** endpoints. Both are 64 bytes, with interval 1, at full speed. Read the addresses from the descriptor rather than hard-coding them.
6. Keep an IN read pending at all times, and send OUT packets one at a time.

Other apps holding the device open can cause `kIOReturnExclusiveAccess` (0xE00002C5). We've seen Chrome do this through WebUSB.

### 2.2 Packet format

Every packet starts with `[command][options][sequence][length]`:

- `options & 0x20`: an internal (system) packet
- `options & 0x10`: the sender wants an acknowledgment
- `options & 0x80`: part of a chunked transfer
- `options & 0x0F`: client ID
- **length:** a variable-length number (LEB128). Every length here is under 128, so it's one byte.

The host numbers its own packets 1…255, never using 0.

### 2.3 Starting up **[tested]**

The controller sends an **announce** (0x02) when it connects. After that, the host sends three internal packets, the ones `xpad` sends for this device:

```
05 20 SS 01 00            power on
0A 20 SS 03 00 01 14      LED on, brightness 20
06 20 SS 02 01 00         authentication done
```

(`SS` is the host's sequence number.)

Input reports (0x20) arrive straight away.
- **Linux waits for the announce before sending these** (`FLAG_DELAY_INIT`), because the dongle ignores startup packets sent before a controller has connected. **[code]**
- **InputParty also sends them once immediately after opening the device,** and again after every announce. **[tested]**

### 2.4 Acknowledgments **[code]**

Any packet with `options & 0x10` set needs an acknowledgment:

```
01 20|client SS 09   00 <command> 20|client <received lo> <received hi> 00 00 <remaining lo> <remaining hi>
```

- `SS` is the sequence number of the packet being acknowledged.
- For a chunked packet, `received` is the number of bytes received so far, and `remaining` the number still to come (0 if the packet isn't chunked).

No keep-alive is needed.

### 2.5 Messages from the controller

| Command | Internal? | Meaning |
|---|---|---|
| 0x02 | yes | **Announce**, 28 bytes. Bytes 0–5 are the wireless address (private, so don't log them). Then 8–9 vendor ID, 10–11 product ID, and 12–19 firmware as four 16-bit little-endian numbers. Each announce means the controller has (re)connected. **[tested]** |
| 0x03 | yes | **Status**, about every 20 seconds. Bit 7 of byte 0 = a controller is linked. Bits 2–3 = battery type, bits 0–1 = battery level (0–3). The Proteus sends `8A` while connected (linked, battery level 2) and `0A` once the controller is switched off. **[tested]** |
| 0x07 | yes | **Guide button.** Bit 0 of byte 0. **[code]** |
| 0x20 | no | **Input**, layout below. The Proteus's payload is 32 bytes (36-byte packets). **[tested]** |

**0x20 input payload** (offsets counted after the 4-byte header). This is the standard Xbox One layout. **[tested]**

| Offset | Content |
|---|---|
| 0 | bit 2 Menu, bit 3 View, bit 4 A, bit 5 B, bit 6 X, bit 7 Y |
| 1 | bit 0 D-pad up, 1 down, 2 left, 3 right, 4 LB, 5 RB, 6 L3, 7 R3 |
| 2–3 | Left trigger, 0–1023 (little-endian) |
| 4–5 | Right trigger, 0–1023 |
| 6–7, 8–9 | Left stick X, Y: signed 16-bit, little-endian. Y is positive when pushed up |
| 10–11, 12–13 | Right stick X, Y |
| length − 18 | bit 0 Share (`MAP_SHARE_BUTTON` in xpad) **[code]** |

**How often input arrives** **[tested]**:
- **At rest:** the controller only reports changes, so a resting controller sends nothing.
- **While a stick is held pushed:** it reports about 50 times a second, because the stick is never perfectly still. The longest gap we measured while holding was 0.54 s.
- **When the controller is switched off or drops out:** the reports simply stop, and the dongle only sends the "not linked" status about **5 seconds later**.

So a host should treat "stick pushed, but no report for ~0.6 s" as the controller being gone. Otherwise the last stick position keeps acting, and the pointer runs away. InputParty does exactly this.

What gamepad mode gives you, compared with HID mode:
- **True analog sticks** (signed 16-bit positions).
- **Every button reported separately**, with no mapping needed.
- **Analog triggers** on the Controller Kit.
- **No rumble and no gyro** over this path. Byowave's software mentions a gyro module, but it isn't sold yet. **[code]**

## 3. The vendor channel (0x0002 cable, 0x0006 dongle)

The cable and the HID-mode dongle both carry one vendor-defined HID channel. Report descriptor:

```
05 0C 09 01 A1 01 85 FF 06 00 FF 09 21 75 08 95 3F 81 02
85 FF 06 01 FF 09 22 75 08 95 3F 91 02 C0
```

This is report ID **0xFF**: 63 bytes in and 63 bytes out, with no feature reports. Byowave's configurator uses it through WebHID. Browsers hide keyboards and mice from WebHID, which is why the configurator needs the cable. **[tested]**

### 3.1 Framing

- **Host to device:** report 0xFF, with body `[opcode, sub-opcode, payload…]`, zero-padded to 63 bytes.
- **Device to host:** report 0xFF, with body `[type, subtype, …]`.

In the tables below, byte positions count from the start of the body, after the report ID.

### 3.2 Commands, host to device

| Body | What it does | Class |
|---|---|---|
| `02 01` | Request the config header. Reply: `02 02`. **[tested]** | read-only |
| `02 02` | Request all config pages. Reply: one `02 03` per page. **[tested]** | read-only |
| `03 01 R G B 01` | Set the light color. The configurator's default is 22, 89, 106. **[tested]** over the cable: the blocks' light (the stick block's ring, for example) changes at once, while the power cube's ring stays blue, which seems to be its connection status. The header still reported the old color afterward, so it seems to be **live, not saved**. Whether the configurator saves it some other way is unknown. | live (apparently) |
| `07 00 id slot value` | Write one setting slot of one module: mappings, stick north angle, inversion, dead zones, gyro. **[code]** | persistent |
| `07 01 id 00 role` | Power cube startup role: 0 auto, 1 fixed primary, 2 fixed secondary. The configurator warns about this one. **[code]** | persistent, caution |
| `07 01 id 01 b` | Function-layer button: 0 hold, 1 toggle. **[code]** | persistent |
| `06 01 …` | Whole-module mapping write, for older firmware. **[code]** | persistent |
| `0A 01` / `0A 03` / `0A 05` | Macro upload: start, 56-byte chunks (each acknowledged with `0A 02`), finish. Slots A–E. **[code]** | persistent |
| `CA 01 id` / `CA 00 id` | Start / stop calibrating a stick. **[code]** | persistent |
| `24 hi lo` | Performance mode: 500 = "High Performance", 2000 = "Eco". Probably the polling interval in µs. **[code]** | unknown |
| `FE 00` / `FE 01` | While the configurator is attached: send button presses on to the dongle, or don't. The configurator resends this every 5 s. **[code]** | live only |
| `FE 00 01` | Ask the controller to disconnect from the dongle (used before a dongle update). **[code]** | disruptive |
| `08 00` / `08 01` | Switch output mode: 00 = gamepad (GIP), 01 = HID. The controller's mode and the dongle's USB identity change. **[tested via the configurator's toggle]** | changes mode |
| `04 01`, `04 06 …` | Reboot into the bootloader; firmware packets (each acknowledged with `04 07 00`). **[code]** | **dangerous** |
| `FD 01` | Used by the configurator's reaction-time mini-game. Purpose unknown. | unknown |

There are no commands for factory reset, rumble, serial number or battery.

### 3.3 Config header (`02 02`) **[tested]**

Over the cable this describes the controller. Over the dongle it describes the dongle itself.

| Body byte | Field |
|---|---|
| 2, 3, 4 | Firmware major, minor, patch |
| 5, 6, 7 | Current LED color R, G, B |
| 8 | Output mode: 0 = gamepad (GIP), 1 = HID. Other values mean older firmware with a different page layout |
| 9 | Number of config pages that follow `02 02` |

Example over the cable: `02 02 01 02 2A 16 59 6A 01 03`, meaning firmware 1.2.42, LED 22/89/106, HID mode, 3 pages.

### 3.4 Config pages (`02 03`): the build's layout **[tested]**

Body byte 2 is the page number. Then come two **28-byte module records** per page:

| Record byte | Field |
|---|---|
| 0 | Module ID (0–29) |
| 1–3 | Module firmware, major.minor.patch |
| 4 | Module type (255 = empty record) |
| 5 | Rotation, a raw value interpreted by the configurator's 3D view. Probably a quarter-turn index **[guess]** |
| 6 | ID of the module it's attached to (255 = none: this module is the root) |
| 7 | Face of that module it's attached to (255 = none) |
| 8–27 | Setting slots 0–19, the values `07 00` writes |

The layout is a **tree**: every module names its parent and the face it sits on.

**Module types:**

| Value | Module |
|---|---|
| 0 | Primary power cube |
| 1 | Secondary power cube |
| 2 | Spacer |
| 3 | Edge |
| 4 | Charge spacer |
| 5 | Analog stick (right) |
| 6 | Analog stick (left) |
| 7 | D-pad |
| 8 | Four-button |
| 9 | Two-button |
| 10 | One-button |
| 11 | Trigger (right) |
| 12 | Trigger (left) |
| 13 | Xbox buttons (Menu/View/Guide/Share) |
| 14 | Mini joystick |
| 15 | Gyro |

**Faces:** 0 top, 1 bottom, 2 front, 3 back, 4 left, 5 right.

**Example, a Builder:**

| ID | Module | Attached to |
|---|---|---|
| 1 | left analog stick | (root) |
| 0 | primary power cube | back of 1 |
| 2 | four-button | bottom of 1 |
| 3 | charge spacer | bottom of 0 |
| 4 | Xbox buttons | bottom of 3 |
| 5 | d-pad | front of 0 |

**Slot meanings** **[code]**:
- **Analog stick:**
  - slot 0: stick click
  - slot 1: which stick it acts as (0 left, 2 right)
  - slot 2: north angle in 22.5° steps
  - slot 3: inversion flags (0x20 X, 0x02 Y)
  - slot 4: dead zone
  - slots 6–7: HID mapping
  - slots 8–11: function-layer mappings
- **Power cube:** slot 0 is the startup role, slot 1 is the function-layer hold/toggle setting.
- **Mapping values in gamepad mode:**
  - 0 left stick, 1 L3, 2 right stick, 3 R3
  - 5 LT, 6 RT, 7 LB, 8 RB
  - 9–12 d-pad up/right/down/left
  - 13 Y, 14 B, 15 A, 16 X
  - 130 function layer, 255 unmapped
- **Mapping values in HID mode:**
  - 22–125: keyboard keys
  - 126–133: mouse
  - 223: WASD
  - 240–244: macros A–E
  - 255: unmapped

### 3.5 Messages from the device

| Body | Meaning |
|---|---|
| `02 01` | The configuration changed, for example a module was snapped on. Re-read the header and pages. **[code]** |
| `02 02`, `02 03` | Header and pages, above. **[tested]** |
| `05 …` | A live button or stick event while the configurator is attached. Byte 2 is the module ID, bytes 3–6 are X/Y as signed 16-bit big-endian numbers, and bytes 11–12 identify a button or trigger. **[code]** We haven't checked whether these arrive without the configurator. |
| `07 …` | **Sent about once a second over the cable, unrequested.** Not parsed by the configurator. The bytes fit 30 (module ID, value) pairs for IDs 0–29. Module 0, the power cube, read 0x3D→0x3F (61→63) while charging, which looks like a **battery percentage** **[guess]** (InputParty displays this as the USB battery percentage in Settings → Controller). The dongle didn't send these during a 5-second listen. |
| `0A 02`, `04 07 00` | Acknowledgments for macro chunks and firmware packets. **[code]** |

## 4. Two controllers, two dongles

- **Akimbo:** Byowave's V2-dongle firmware (beta, March 2026) pairs **two power cubes to one dongle** for split play, one half in each hand. To set it up:
  1. Update the dongle firmware.
  2. Replug the dongle.
  3. Turn both cubes on within 3 minutes.

  How it appears to the host isn't documented. We expect it to look like one controller with the inputs combined, but that's **[guess]**.
- **Two dongles** show up as two separate USB devices with the same vendor and product IDs. You can tell them apart by USB location or serial number. **[code]** InputParty runs one gamepad-mode session per dongle and combines their buttons. In HID mode, macOS (and InputParty) treats them as one keyboard and one mouse.

## 5. Things we don't know yet

- Whether the `07` report really is the battery percentage across all firmware versions, and whether the dongle ever relays it.
- Whether the light color survives a restart. The command changes the light, but the header keeps reporting the old color.
- Whether the HID-mode dongle's data channel passes the light command on to the controller.
- **Gamepad mode can't change the light.** The standard GIP LED command (`0A …`: off, bright, blink) had no visible effect on the Proteus. **[tested]**
- What `FD 01` does, and what the module rotation values mean exactly.
- Whether `05` live events arrive over the cable without first sending something.

Corrections and additions are welcome: [open an issue](https://github.com/gourneau/inputparty/issues).
