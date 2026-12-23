# InputParty

<img src="docs/icon.png" width="112" alt="InputParty icon" align="right">

**Use a game controller as your Mac's mouse, scroller and keyboard.** InputParty is a free, open-source menu bar app. You decide what every button and stick does: in every app or just one, in each layer, and on each controller. It works with Xbox, PlayStation, Switch Pro, 8BitDo and other gamepads that macOS supports. It also supports the [Byowave Proteus](https://byowave.com/) directly: macOS has no driver for its standard mode, so InputParty talks to its dongle itself.

**[Download InputParty](https://github.com/gourneau/inputparty/releases/latest/download/InputParty.zip)** · [Website](https://gourneau.github.io/inputparty/) · [Release notes](https://github.com/gourneau/inputparty/releases) · [The story behind it](POST.md)

macOS 26 (Tahoe) or later, Apple silicon and Intel. Signed and notarized. No driver, no system extension, no account.

## Get started

1. **Install it.** [Download InputParty](https://github.com/gourneau/inputparty/releases/latest/download/InputParty.zip), unzip it, move **InputParty** to Applications and open it.
2. **Connect your controller.** Setup opens the first time you run the app, and starts here.
   - **Xbox, PlayStation, Switch Pro, 8BitDo or another gamepad:** connect it by USB or Bluetooth, then click **Use It**.
   - **Byowave Proteus:** plug in its wireless dongle, then press the small power button (the triangle) on the power cube. The ring turns blue when it's connected. There's nothing to turn on.
3. **Give it one permission.** It lets the app move the pointer, click, scroll and press keys. Setup opens the right list in System Settings and shows you what to do there. macOS 26 calls it **Accessibility**, macOS 27 **Device Control and Data Access**, and macOS 27.3 **System & App Protection Override**.

   Only a Proteus in HID mode needs a second one, **Input Monitoring**. Setup adds that step when it sees one. If InputParty has to restart for macOS to let it in, Setup offers a button for that and opens again where you were.
4. **Push the stick.** It moves the pointer. Press the stick in to switch to scrolling, and press it again to switch back. Click the thumbstick icon in the menu bar any time to open **Settings…**.

**A** clicks, **B** right-clicks, the **D-pad** is the arrow keys and **Menu** is Return. On a PlayStation controller, Cross is A and Circle is B. You can change all of it. (A Proteus in HID mode sends whatever you gave it in Byowave's configurator, so there you add your own in **Settings → Buttons**.)

![InputParty's Overview page, with a live view of the stick](docs/settings-overview.png)

## What it does

### Layers: one stick, many jobs

Each layer gives the stick a job: move the **pointer**, **scroll**, change the **volume**, switch **apps and windows**, or move between **Spaces**. The mode button (pressing the stick in, unless you pick another) steps through them. You can also give a layer its own button, to hold or to press.

If you use several controllers, each keeps its own layer. If a controller has two sticks, each stick can have a fixed job, so one can move the pointer while the other scrolls.

![The Layers page](docs/settings-layers.png)

### Buttons: map anything to anything

A button can be a mouse click (mouse buttons 1 to 32), a key or a shortcut, a system action such as Mission Control, or a way into a layer. Click **Add Remap**, press the button, and choose what it does. A remap can apply everywhere, or only to one layer, one app or one controller.

Some options help when holding, dragging or precise pointing is hard. They're all off until you choose them:

- **Tap or hold.** A quick tap does one thing, and holding does another.
- **Drag lock.** Press once to pick something up, and again to drop it.
- **Slow mode.** Slows the pointer and scrolling for small targets, while you hold a button or until you press it again. (With a Proteus in HID mode, it slows scrolling only.)
- **Key repeat.** Hold a button to repeat its key, like on a keyboard.

![The Buttons page](docs/settings-buttons.png)

### Scrolling that follows your thumb

A small push creeps and a full push flies. Keep the stick at the edge and it speeds up. Scrolling runs in step with your display, in one of three styles: smooth wheel, trackpad or classic wheel. Speed, response curve, smoothing and glide are all adjustable. The pointer stays put while you scroll, and your mouse and trackpad keep working as usual.

### Help while you learn

- **Training mode** shows each button you press, and what it did, next to the pointer. Setup can turn it on for your first week.
- **Try it** lets you press buttons safely: it shows what each one would do, without doing it.
- **Turn off in these apps** makes InputParty stand aside, for games for example.

### Byowave Proteus, supported directly

macOS can't read the Proteus in the gamepad mode it ships in, so InputParty talks to its dongle itself. There's no driver to install and nothing to configure first.

- Works in **gamepad (Xbox) mode**, the way the Proteus ships, and in **HID mode**.
- Shows the battery, whether the controller is awake, and what its lights mean.
- With the USB cable connected, shows your build block by block, and sets the color of its lights.

![The Controller page, showing a Proteus build](docs/settings-controller.png)

### Stats, just for fun

See how far you've scrolled, in meters or feet alongside bananas, Eiffel Towers and marathons. Stats stay on your Mac.

![The Stats page](docs/settings-stats.png)

### Adaptive controllers

macOS also supports the [Xbox Adaptive Controller](https://support.apple.com/en-us/111101) and the [PlayStation Access controller](https://support.apple.com/en-us/111100), so InputParty should see them like any other gamepad. I don't have either one to test. If you try one, please [tell me how it goes](https://github.com/gourneau/inputparty/issues).

## Privacy

InputParty has no account, no analytics and no ads. Settings and stats stay on your Mac. It contacts one place: GitHub, to look for a new version once a day. You can turn that off in **Settings → General**.

## If something doesn't work

| What you see | What to try |
|---|---|
| "No controller connected" | Connect one by USB or Bluetooth. For a Proteus, plug in its wireless dongle. |
| "Connected, not in use" | Click **Use It** in Setup or on the Overview page. |
| You gave it the permission, but nothing changed | Choose **Setup & permissions…** in the menu and click **Restart InputParty**. If that doesn't help, remove InputParty from the list in System Settings with − and add it again. |
| "Proteus asleep" | Press the power button (the triangle) on the power cube. |
| "Needs setup" | Choose **Setup & permissions…** in the menu. It shows which permission is missing. |
| The Proteus works over the dongle but not over the cable | That's normal. The cable charges it and shows your build, but the stick and buttons only work through the dongle. |
| Karabiner-Elements is running | In Karabiner's **Devices**, turn off **Modify events** for the Proteus. Otherwise Karabiner hides it from InputParty. |
| Byowave's configurator can't find the Proteus | Connect it with the USB cable. Browsers can't reach the dongle in HID mode. |

Still stuck? [Open an issue](https://github.com/gourneau/inputparty/issues).

## For developers

```bash
app/build.sh            # build it for this Mac
app/test.sh             # test the engine and settings (nothing clicks or types)
app/build.sh --release  # sign with a Developer ID and notarize
```

The app is plain Swift with no dependencies. The source is in [`app/Sources`](app/Sources/).

- [HOW-IT-WORKS.md](HOW-IT-WORKS.md) explains how the app reads each kind of controller, and how scrolling and the pointer lock work.
- [PROTOCOL.md](PROTOCOL.md) documents how the Proteus talks over USB, for anyone building their own tools.
- [`legacy/karabiner`](legacy/karabiner/) is where this started: a Karabiner-Elements rule. It's no longer maintained.

<details>
<summary>Other ways to use the Proteus's gamepad mode on a Mac</summary>

Apple's Xbox driver only matches Microsoft's controllers. Besides InputParty, you can:

- Build [SDL3](https://github.com/libsdl-org/SDL) 3.4.12 or later with `libusb`. It knows the Proteus and reads it directly. (Homebrew's `sdl3` isn't built this way; see [patodois/gip-pad](https://github.com/patodois/gip-pad).)
- Read it from your own app with `IOUSBHost`. [PROTOCOL.md](PROTOCOL.md) has the details.
- Use a DriverKit driver such as [leetrout/macgip](https://github.com/leetrout/macgip). It needs an Apple Developer account, and the Proteus's ID (`366c:0005`) added.
- Put a [HID Remapper](https://www.remapper.org/) in between.

An idea for later: [controlling several Macs from one Proteus](https://github.com/gourneau/inputparty/issues/2).

</details>

## Credits

Thanks to [Mac Mouse Fix](https://github.com/noah-nuebling/mac-mouse-fix) by Noah Nuebling. The way InputParty keeps the pointer still, and the ideas behind its smooth scrolling, come from studying it. The code is written from scratch; none of Mac Mouse Fix's code is included.

Gamepad mode follows the protocol as implemented in Linux's [`xpad.c`](https://github.com/torvalds/linux/blob/master/drivers/input/joystick/xpad.c) and [SDL](https://github.com/libsdl-org/SDL), with [patodois/gip-pad](https://github.com/patodois/gip-pad) and [medusalix/xone](https://github.com/medusalix/xone) as further references. None of their code is included.

I built InputParty with [Claude Code](https://claude.com/claude-code), Anthropic's AI coding agent. I use a [Proteus Builder](https://link.amazon/B0fV9rfmP) (affiliate link).

InputParty is an independent project. It isn't affiliated with or endorsed by Byowave, Microsoft, Sony or Nintendo.

## License

[Apache License 2.0](LICENSE). You can use, change and share this code, in free or paid projects. If you share the app or something built from it, include the [NOTICE](NOTICE) file, which credits Joshua Gourneau and links back here.
