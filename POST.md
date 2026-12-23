# Turning a modular game controller into a one-handed mouse

The [Byowave Proteus](https://link.amazon/B0fV9rfmP) is a game controller built for accessibility: a set of blocks you snap together into whatever shape fits your hand, then customize the hell out of. I've never played a game with mine. It's my mouse. With one hand and my voice, I use it to write, code, and drive my AI coding agents on my Mac.

To make it work the way I wanted, I used Claude Code to build [InputParty](https://gourneau.github.io/inputparty/), a free, open-source Mac app. Here's [the source code](https://github.com/gourneau/inputparty), here's what it looks like, and the rest of this post has the details. This is personal computing now: hardware you can reshape, and software built for an audience of one.

![Proteus Builder cubes, one with the thumbstick and one with the ABXY buttons](docs/builder-hands.jpg)

![InputParty's Overview page](docs/settings-overview.png)

## Meet the Proteus

The first thing you do with a Proteus is take it apart.

The Proteus is made by Byowave, a small startup in Galway, Ireland. At the center is the power cube, which holds the battery and wireless radio. Everything else attaches to it: a thumbstick block, connector cubes that add more faces, and button pads (ABXY, a d-pad, menu buttons) that snap onto whichever face you choose. The blocks lock together at different angles, so there's no single right way to hold it. You build something that fits your hand, live with it for a day, then pull it apart and build a better one.

It feels like Lego for your hands. Byowave named it after [Proteus](https://en.wikipedia.org/wiki/Proteus), the shape-shifting Greek sea god, and the name fits. By all accounts it's a good gaming controller, too.

## Why a thumbstick

I've used a mouse for as long as I could hold one. I have a callus on my right hand from a lifetime of pivoting on the same spot, plus slight carpal tunnel. I own more ergonomic keyboards and mice than I'd like to admit, custom mechanical keyboards included. Typing has never been the problem: I'm well over 120 words per minute. The mouse is.

What really sold me on a thumbstick is scrolling. Rolling a mouse wheel is the same small motion repeated thousands of times a day, for reading, watching, and getting around. A thumbstick gets the same result with far less movement: push, hold, and let go when you're there.

The other half is my voice. More and more, I dictate instead of typing, including when I program. Speech-to-text is genuinely great now, and some of the best models are open-weight and run locally. I use [Dandy](https://dandy.run), another app I made. He's a raccoon in a bow tie who sits at the top of my screen. I press a button and talk, press it again, and he types what I said wherever my cursor is. Then he claps. Nothing I say goes to the cloud. (If you're not a raccoon person, he has a boring mode.)

The best keyboard is no keyboard. That's a bit of an exaggeration, but not a big one: I just don't need to type much anymore. What's left for my hands is pointing where the words should go, clicking, scrolling through what comes back, and nudging a coding agent in the right direction.

That's a job for one hand and a thumbstick. I first tried it with an [8BitDo Lite SE](https://link.amazon/B05qzuTQQ), a small Bluetooth controller (about $25) designed for gamers with limited mobility, paired with [Recontrol](https://recontrol.danneu.com/), a free Mac app that turns any gamepad into a mouse and keyboard. It's a great, inexpensive combo. If you already have a controller in a drawer, it's an easy way to try this. (InputParty works with regular controllers now, too.) The Proteus took the idea further because I could shape the controller itself around my hand.

## Built to be taken apart

Mine is the [Proteus Builder](https://link.amazon/B0fV9rfmP), the compact one-handed kit. You can rearrange the blocks while the controller is switched on, shifting the stick until it lands under your thumb and placing each button right where your fingers fall.

Byowave sells a few kits. The full [Proteus Controller Kit](https://www.amazon.com/dp/B09F9CHH5J) comes with more blocks for bigger builds, but the Builder covers everything I need. Price matters too. The Builder launched on Amazon at [$150](https://byowave.com/blogs/community/byowave-brings-limited-edition-proteus-controllers-to-amazon-with-lithos-and-neonpixel-collections-1), which is a lot to spend on a curiosity. When I wrote this, in December 2026, it was $33.73. At that price, it's an easy decision. Prices move around, so check the current one.

![The Builder's cubes with the d-pad and ABXY buttons, next to its 3D-printed hand rest](docs/builder-blocks.jpg)

Even the small details say "change me." Mine came with the [Neonpixels](https://link.amazon/B0fV9rfmP) set of snap-on pixel-art caps for the unused faces. It's a modest touch, and it tells you how to treat the device: make it yours.

The Builder also ships with a 3D-printed hand rest. Some people criticize it for not being molded plastic, but to me that's part of the charm. Byowave prototyped the whole controller on 3D printers and [publishes 3D models](https://byowave.com/collections/3d-printed-parts) so you can print your own shells and stick caps, like the [Builder Shell](https://byowave.com/products/builder-shell-universal) that works in either hand. The community makes its own too, including this [pilot stick base](https://www.printables.com/model/1129428-pilot-stick-base-for-byowave-proteus-controller) that turns the controller into a flight stick. The hand rest in the box is a starting point, not the final word. I don't use mine at all. As for the controller itself, the cubes, stick, and buttons all feel solid and precise.

That philosophy goes back to [the beginning](https://byowave.com/). Co-founder Eibhlin O'Riordan has [Ehlers-Danlos syndrome](https://en.wikipedia.org/wiki/Ehlers%E2%80%93Danlos_syndromes), a connective tissue disorder. When she was 14 she injured her hand, and it never properly healed. As she [told Geek Ireland](https://geekireland.com/meet-the-irish-inventors-of-byowave-a-game-controller-suitable-for-disabilities/), the nerve damage meant she couldn't use that hand for more than 30 minutes without immense pain, which ruled out standard controllers. When her friend Brandon Blacoe began 3D-printing prototypes in 2020, every tester they met wanted a different layout. So they stopped trying to design one perfect shape and built a controller you can remix into your own.

## Software crafted with the same care

Small hardware companies usually pour their energy into the object and ship whatever bare-minimum software they have to. Byowave is an exception. You can tell they cared a lot about both the hardware and the software, which have a polish you rarely see from a small team.

The [configurator](https://proteusapp.byowave.com/proteus) lives in the browser. Open it in [Chrome](https://www.google.com/chrome/), plug the controller in with its charging cable, and your exact physical layout appears as a lit, animated 3D model that updates as you rebuild it. From there you can remap every button and stick, tell a sideways-mounted stick which way is up, add a second layer of inputs, record macros, pick an LED color, switch modes, and update the firmware. It runs the same on Mac, Windows, and Linux, and it's a pleasure to use.

![The configurator's welcome screen](docs/configurator-start.png)

![Setting which way is up for the stick, in the configurator](docs/configurator-stick.jpg)

The Proteus ships in Xbox-style gamepad mode. Because it's [officially licensed for Xbox](https://byowave.com/products/proteus-builder-aurora-series), it shows up on Windows, Xbox consoles, and the Steam Deck as a standard Xbox controller with nothing to install.

Linux gets rare first-class treatment too. The Proteus has official support inside the Linux kernel, listed by name in the [Xbox controller driver](https://github.com/torvalds/linux/blob/master/drivers/input/joystick/xpad.c#L418), so gamepad mode works natively on Linux 6.16 and later.

What first unlocked the Proteus for me was **HID mode** ([Byowave's guides](https://byowave.com/pages/proteus-controller-guides) cover it). Switch it on and the controller acts like a plain keyboard and mouse, with your mappings stored on the device itself. Plug the dongle into any machine and you get your one-handed mouse and keyboard with zero software installed. It works the same on Windows, Linux, and Mac, so you don't need a Mac to use the Proteus as a mouse. InputParty, below, is my extra layer on top for macOS.

Byowave keeps sharpening the firmware, too. A recent update made input response [up to 7× faster](https://byowave.com/blogs/community/proteus-controller-firmware-update-up-to-7x-faster-input-response), averaging around 10 ms. On a pointer, you feel that right away: the cursor stops trailing your thumb and sticks to it.

![Remapping the Builder in the configurator](docs/configurator-remap.jpg)

![Byowave's configurator in Chrome on my Mac, showing my build in 3D](docs/configurator-mac-chrome.png)

*Product photos and earlier configurator images: Byowave. For a closer look at the configurator, see [Jacek Fedoryński's write-up](https://blog.jfedor.org/2026/02/byowave-proteus-controller.html).*

## What mine does

Here's my personal layout (from my HID-mode setup, where the buttons send keys):

| Button | Does |
|---|---|
| Stick | moves the pointer, or scrolls |
| Stick click | switches between pointer and scroll |
| X / Y | left click / right click |
| Space | starts dictation, with [Dandy](https://dandy.run) |
| Down | Enter |

Here's a normal minute at my Mac. I point at a text box, click, press the button for Dandy, say what I want to say, and tap Down to send it. Then I click the stick to switch into scroll mode and read the reply. An entire back-and-forth with one hand and my voice, without ever reaching for the keyboard.

## Remixing the software: my Mac app

**[InputParty](https://gourneau.github.io/inputparty/)** is a menu bar app (signed and notarized for macOS 26+) that adds thumbstick scrolling, custom layers, and full button remapping. It started with the Proteus, and now it works with my other controllers too. I built it with Anthropic's [Claude Code](https://claude.com/claude-code), and I'm proud of how it turned out. There are no drivers to install, just one standard macOS permission that the app walks you through (two, if you use a Proteus in HID mode).

It works with the Proteus straight out of the box. It reads the default gamepad mode directly: plug in the dongle, give the app its one permission, done. No Byowave account, no configurator, and no settings to change. HID mode works too, and the app shows which mode the controller is in.

- **Layers.** One button cycles through layers (or holds the next one), and each layer decides what the stick does: move the pointer, scroll, adjust volume, switch apps and windows, or move between Spaces. Layers can also sit outside the cycle on their own hold or press button, and each one can carry its own button mappings.
- **Scrolling that matches your thumb.** Nudge the stick and the page creeps. Push it to the edge and it flies, picking up speed the longer you hold it. It runs in step with your display's refresh rate, with Smooth wheel, Trackpad, or Classic wheel styles, optional glide, and a small Liquid Glass scroll badge. Pointer lock hands right back to your regular mouse or trackpad. Several of these scrolling ideas are borrowed (and credited) from [Mac Mouse Fix](https://github.com/noah-nuebling/mac-mouse-fix).
- **Remap anything.** Turn any button into a click, a key or recorded shortcut, a macOS action like Mission Control or switching Spaces, a jump to another layer, or one of mouse buttons 6 to 32. Because no ordinary mouse has those buttons, they make clean shortcut triggers. Unmapped Proteus keys are blocked by default so you don't get stray letters or beeps.
- **Easier on your hands.** A few options are there for when holding, dragging, or aiming is the hard part. A button can do one thing when you tap it and another when you hold it. Drag lock picks something up with one press and drops it with the next. Slow mode slows everything down for small targets. They're all off until you want them.
- **Point and press.** Click Add Remap (or Detect), press any button on your controller, and the app learns it automatically. You never have to guess what key code it sends.
- **Fun stats and shareable setups.** It keeps a private, on-Mac tally of time spent scrolling, layer switches, and how far you've scrolled. Using your display size, it converts scroll distance into metric or US units alongside fun comparisons from bananas to marathons. You can export your setup as JSON to share, and the app checks GitHub for updates and installs them in-app.

![Layers in InputParty](docs/settings-layers.png)

The Proteus gets extra care on the **Controller** page. It shows the battery: a rough level wirelessly in gamepad mode, or a percentage when plugged in over USB. While plugged in, it also reads your build straight from the controller, block by block, and lets you change the light color. The light can't be changed over the dongle, and the power cube's ring stays blue to show it's connected.

![The Controller page in InputParty, showing the build read from the controller](docs/settings-controller.png)

You don't need a Proteus to use it. Xbox, PlayStation, and Switch Pro controllers work too, along with other standard gamepads macOS supports over USB or Bluetooth. I didn't set out to make a general controller app, but once the Proteus's Xbox mode worked, the rest were a small step. Connect one, click Use It, and it works. Each controller keeps its own layer, so you can scroll with one while you point with another.

![Stats in InputParty](docs/settings-stats.png)

**Want to build your own tools?** [PROTOCOL.md](https://github.com/gourneau/inputparty/blob/main/PROTOCOL.md) in the repo documents how the Proteus talks over USB, covering gamepad mode, the configurator protocol, and reading the build layout.

**Where it started.** Before I built the app, I did all of this with [Karabiner-Elements](https://karabiner-elements.pqrs.org/). I don't use or update that setup anymore, but I've kept the [configuration](https://github.com/gourneau/inputparty/blob/main/legacy/karabiner/proteus-scroll-toggle.json) in [my repo](https://github.com/gourneau/inputparty/tree/main/legacy/karabiner) for anyone who'd rather not run a custom app: one button toggles the stick between pointer and scroll wheel, and X, Y, Space, and Down become clicks and Enter. If you go that route, have Karabiner ignore your regular keyboards so your macOS modifier-key settings keep working ([my config](https://github.com/gourneau/inputparty/blob/main/legacy/karabiner/devices.json) already does), and use it or InputParty, not both.

## A few things I learned

- **Plug in the charging cable to use the configurator.** If you connect over the dongle in HID mode, Chrome reports "No compatible devices found," because [WebHID](https://developer.mozilla.org/en-US/docs/Web/API/WebHID_API) blocks websites from accessing keyboards and mice. Over the cable, the configurator connects immediately.
- **Want to use it for games on a Mac?** On its own, macOS ignores the Proteus in Xbox-style gamepad mode (InputParty talks to the dongle directly instead). For games, there are a few routes, though I haven't tested them and they'll likely need small tweaks (the kind an AI agent handles well): [SDL3](https://github.com/libsdl-org/SDL) built with libusb already knows the Proteus ([gip-pad](https://github.com/patodois/gip-pad) shows how), [macgip](https://github.com/leetrout/macgip) is a macOS driver for Xbox-protocol controllers that would need the Proteus's device ID added, and [HID Remapper](https://www.remapper.org/) handles the translation in hardware. The repo also has an [Xbox/GIP mode thread](https://github.com/gourneau/inputparty/issues/1) and notes on [controlling other Macs from one Proteus](https://github.com/gourneau/inputparty/issues/2).

## Computers are personal again

There's a bigger reason I'm so taken with this little controller.

I've been building software since I was a kid, for more than 20 years. With Claude Code, the speed at which I can turn an idea into something real is staggering, and honestly beautiful. It isn't effortless. You still have to test and steer. Yes, it has changed my profession, and it's not going back. For me personally, it's a huge win.

What excites me most is what it does to the economics of making things. Building something used to make sense only if enough people wanted it. Now the cost of creation has dropped so far that an audience of one is big enough. You can build exactly the tool you need, tune it to your habits, and keep adjusting until it fits you perfectly. Computers get to be personal again.

The idea isn't new. In 2020, Robin Sloan wrote [An app can be a home-cooked meal](https://www.robinsloan.com/notes/home-cooked-app/), about a messaging app he built for exactly four people: his family. He's an experienced programmer, but it took him about a week, half of that spent fighting Xcode. Six years later, they still use it every day. In 2025, New York Times tech columnist Kevin Roose, who doesn't code, [built small apps he called "software for one"](https://www.nytimes.com/2025/02/27/technology/personaltech/vibecoding-ai-software-programming.html), including one that looks at a photo of his fridge and suggests what to pack for lunch. His apps are much simpler than Sloan's, but that's the point: you no longer have to be a programmer to cook at home.

The Proteus is the physical version of that idea: a controller with no fixed shape, built around one hand at a time. InputParty is the software version. I'm happy to share it as open source, my small celebration of the era we're in.

## Why it stays on my desk

Every other mouse and keyboard I own was finished the day I opened the box. The Proteus never quite is, in hardware or in software, and that's the best thing about it.

Byowave is a small company, so I bought a spare, just in case. Since then they've restocked: they're still making the Proteus and people are still ordering it, which eases most of that worry. And even if the worst happens, mine keeps working: the mappings live on the controller, HID mode needs no software, and InputParty and the USB protocol docs are open source. But I'd much rather they thrive, and the best way to help is to try one.

**[Get the Proteus Builder on Amazon](https://link.amazon/B0fV9rfmP)** · **[Download InputParty](https://gourneau.github.io/inputparty/)**

More reading: [Byowave](https://byowave.com/) · [3D-printable parts](https://byowave.com/collections/3d-printed-parts) · [How InputParty works](https://github.com/gourneau/inputparty/blob/main/HOW-IT-WORKS.md) · [USB protocol docs](https://github.com/gourneau/inputparty/blob/main/PROTOCOL.md) · [Jacek Fedoryński's hardware deep dive](https://blog.jfedor.org/2026/02/byowave-proteus-controller.html) · Can I Play That? reviews of the [Builder](https://caniplaythat.com/2026/03/31/byowave-proteus-builder-accessibility-review/) and the [Controller Kit](https://caniplaythat.com/2026/03/30/byowave-proteus-controller-kit-v2-accessibility-review/)

---

*As an Amazon Associate I earn from qualifying purchases.*
