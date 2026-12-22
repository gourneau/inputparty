# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Stack
Static HTML/CSS with a little plain JavaScript, no build step. Served by GitHub Pages from `docs/` on `main`. (Delegated: inferred, because Josh asked for GitHub Pages and the repository has no web framework.) The product itself is a native macOS app in `app/`; this file covers its website and shared product facts.

## Users
- People who own a Byowave Proteus and a Mac. macOS has no driver for the Proteus's gamepad mode.
- People for whom a mouse hurts, or doesn't work at all, and who would rather use a controller.
- People with a spare Xbox, PlayStation or Switch Pro controller who want to scroll and click from it.

They use it for work and for personal things, all day, often one-handed.

## Product Purpose
InputParty turns a game controller into a mouse, scroller and keyboard for the Mac. It exists because Josh, who has slight carpal tunnel, wanted to use a Proteus instead of a mouse. Success: plug in, press a button, and the computer is comfortable to use.

## Positioning
It reads the Proteus's wireless dongle directly over USB, in the mode the controller ships in, with no driver, no system extension, no account and no configurator. Layers let one stick be a pointer, a scroller, a volume knob or an app switcher.

## Operating Context
A menu bar app. The Proteus is a set of blocks that snap together into the shape that fits a hand. A typical build is one thumbstick and a few buttons, held in one hand, often alongside dictation.

## Capabilities and Constraints
- macOS 26 (Tahoe) or later, Apple silicon and Intel. Signed and notarized. Free, Apache 2.0.
- Proteus in gamepad (Xbox) mode and in HID mode. Other gamepads macOS supports, over USB or Bluetooth.
- Needs Accessibility permission; Input Monitoring only for HID mode.
- Usage stats stay on the Mac. It contacts GitHub to look for updates (can be turned off).
- The app ID is `com.gourneau.InputParty`. Changing it would lose everyone's permissions, settings and updates. Never mention an earlier name in the app, on the website or in the docs.
- Undecided: whether it's the only Mac app for the Proteus. Not checked, so never claimed.

## Brand Commitments
- Name: InputParty, one word, capital I and P. Domain planned: inputparty.app.
- Josh wants it fun. Not a "dumb boring work thing": no office jokes. Never pitying about disability.
- The Proteus support is what it was started for, and leads.
- Josh's first name and slight carpal tunnel may be mentioned. No other personal details.

## Evidence on Hand
- Real app screenshots in `docs/settings-*.png`.
- Josh's write-up in `POST.md`; protocol notes in `PROTOCOL.md`; how it works in `HOW-IT-WORKS.md`.
- `docs/builder-*.jpg` and `docs/configurator-*.jpg` are Byowave's product photos. No permission on record for marketing use, so the website doesn't use them.
- None of these exist, and must not be invented: testimonials, user counts, press, ratings, an endorsement by Byowave.

## Product Principles
1. Show the controller doing the job; don't describe it.
2. Every claim is something the app does today.
3. One hand is enough, on the website too.
4. Playful in the drawing, plain in the words.

## Accessibility & Inclusion
Visitors include people who use a keyboard only, a switch, voice control, a screen reader, or a controller acting as a mouse. Large targets, full keyboard use, reduced motion respected, WCAG 2.2 AA contrast, nothing that needs a drag or two hands.
