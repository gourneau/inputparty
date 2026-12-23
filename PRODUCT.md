# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Stack
Static HTML/CSS with a little plain JavaScript, no build step. Served by GitHub Pages from `docs/` on `main`. (Delegated: inferred, because Josh asked for GitHub Pages and the repository has no web framework.) The product itself is a native macOS app in `app/`; this file covers its website and shared product facts.

## Users
- People with an Xbox, PlayStation, Switch Pro or 8BitDo controller who want to run their Mac from it, their way.
- People for whom a mouse hurts, or doesn't work at all, and who would rather use a controller.
- People who own a Byowave Proteus and a Mac: very few, but macOS has no driver for its gamepad mode.

They use it for work and for personal things, all day, often one-handed.

## Product Purpose
InputParty turns a game controller into a mouse, scroller and keyboard for the Mac. It exists because Josh, who has slight carpal tunnel, wanted to use a Proteus instead of a mouse. Success: plug in, press a button, and the computer is comfortable to use.

## Positioning
A good controller app that you can configure all the way down: any button to a click, key, shortcut, Mac action or layer, per app, per layer and per controller, with tap or hold, drag lock and slow mode. It works with any gamepad macOS supports and supports the Proteus directly, with no driver, system extension or account.

## Operating Context
A menu bar app, used with whatever controller someone has: an Xbox, PlayStation, Switch Pro or 8BitDo pad, or a Byowave Proteus. The Proteus is a set of blocks that snap together into the shape that fits a hand, typically one thumbstick and a few buttons. Often used one-handed, alongside dictation.

## Capabilities and Constraints
- macOS 26 (Tahoe) or later, Apple silicon and Intel. Signed and notarized. Free, Apache 2.0.
- Any gamepad macOS supports, over USB or Bluetooth. The Byowave Proteus directly, in gamepad (Xbox) mode and in HID mode.
- Every controller needs one permission: Accessibility, renamed Device Control and Data Access in macOS 27 and System & App Protection Override in 27.3. Input Monitoring is only for a Proteus in HID mode.
- Setup goes: connect your controller, allow that permission, then Input Monitoring only if a Proteus in HID mode is plugged in. It opens again where you were if the app has to restart.
- Usage stats stay on the Mac. It contacts GitHub to look for updates (can be turned off).
- The app ID is `com.gourneau.InputParty`. Changing it would lose everyone's permissions, settings and updates. Never mention an earlier name in the app, on the website or in the docs.
- Undecided: whether it's the only Mac app for the Proteus. Not checked, so never claimed.

## Brand Commitments
- Name: InputParty, one word, capital I and P. Domain planned: inputparty.app.
- Josh wants it fun. Not a "dumb boring work thing": no office jokes. Never pitying about disability.
- Configurability leads. The Proteus is a highlight in one section, not the origin story (Josh, 2026-12-22). Never sell blocks that snap together or come apart: that's Byowave's feature, not the app's.
- In the app and the docs too: say "controller" whenever any controller will do. Say "Proteus" for what only the Proteus has (its dongle, modes, build and lights), and say it proudly.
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
