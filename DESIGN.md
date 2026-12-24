---
name: InputParty website
description: A controller, a Mac, and what happens when you press things.
colors:
  orange: "#ff5a1f"
  ink: "#111315"
  ink-hover: "#34393d"
  white: "#ffffff"
  peach: "#fff0e8"
  rule: "#c4b5ab"
  quiet: "#574c46"
typography:
  display:
    fontFamily: '"Atkinson Next", "Helvetica Neue", Arial, sans-serif'
    fontSize: "clamp(min(3rem, 14vw), 6.4vw, 5.6rem)"
    fontWeight: 700
    lineHeight: 1.02
    letterSpacing: "-0.03em"
  headline:
    fontFamily: '"Atkinson Next", "Helvetica Neue", Arial, sans-serif'
    fontSize: "clamp(min(2.25rem, 11vw), 4.5vw, 3.9rem)"
    fontWeight: 700
    lineHeight: 1.02
    letterSpacing: "-0.03em"
  title:
    fontFamily: '"Atkinson Next", "Helvetica Neue", Arial, sans-serif'
    fontSize: "1.25rem"
    fontWeight: 700
    lineHeight: 1.25
    letterSpacing: "-0.01em"
  body:
    fontFamily: '"Atkinson Next", "Helvetica Neue", Arial, sans-serif'
    fontSize: "1.125rem"
    fontWeight: 400
    lineHeight: 1.5
rounded:
  control: "8px"
spacing:
  page-side: "clamp(20px, 4.4vw, 64px)"
  section: "clamp(64px, 7.8vw, 112px)"
components:
  button-primary:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.white}"
    rounded: "{rounded.control}"
    padding: "10px 26px"
    height: "56px"
  button-primary-hover:
    backgroundColor: "{colors.ink-hover}"
  label:
    textColor: "{colors.ink}"
    padding: "5px 6px"
    height: "58px"
  label-current:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.white}"
  choice:
    textColor: "{colors.ink}"
    rounded: "{rounded.control}"
    padding: "6px 15px"
    height: "48px"
---

# Design System: InputParty website

## Overview

**Press something, and a Mac does something.** A white controller sits in front of a small drawn Mac, on an orange sheet. A line runs from each control to its job. Press a control and the Mac shows what that job does, and the page says so in one short sentence.

On 2026-12-24 a council of 100 reviewers, each with a different expertise or a different visitor in mind, scored the previous page 5.0 out of 10 for approachability. It showed 15 labels and no result. This version teaches one thing at a time.

This covers the website and its share card. The macOS app uses standard system controls.

### Named Rules
**One Next Thing.** The page always suggests exactly one thing to press, and that control is the orange one. A short lesson goes: point, click, press the stick in, scroll, then give a button a job of your own.

**Show the Result.** Never name a job without letting people see it happen on the drawn Mac.

**What You Really Get.** The page opens on what the app does the first time it runs. Other setups are called ideas, and say you'd set them up yourself.

**Plain First.** Everyday words lead ("Ignore small wobbles"). The app's own term follows, smaller. Depth such as timing, clashes and the speed curve is folded away until asked for.

## Colors

- **Orange:** the sheet behind the hero and the install steps, and the one thing in effect anywhere else. Text on it is ink (6:1), never white (3.1:1). Orange is never text.
- **Ink:** text, lines, controller parts, main buttons, and the row that's up next.
- **White and peach:** the other fields. Peach is also the hover fill.
- **Rule:** faint dividers only, never a control's only edge. **Quiet:** secondary text on white and peach.
- Color never carries state alone. Pair it with words, weight or a line style.

## Typography

Atkinson Hyperlegible Next, made by the Braille Institute, served from the site itself. Bold and regular only. Beside a control, the job is bold and "Nothing yet" is regular. Sentence case, and no small labels above headings.

## Layout

Fields run edge to edge; content is held to 1440px. Order: play with it, why Josh made it, will mine work, the real app, install, extras, questions.

From 67.5em up, the hero has three columns: what to do on the left, the Mac and controller in the middle, setups on the right, and jobs either side of the controller. Below that everything stacks as instruction, Mac, controller, jobs, and the connecting lines go away. Test at 320px with text at 200%.

## Shapes and depth

Ruled lines, true circles, 8px corners. Solid line: a job. Dashed: nothing yet. Thick: up next. Flat, except for things in front of the page: the job picker and the real app picture.

Controllers are front-on SVG made from one set of parts. The five differ in outline and arrangement, not style. The Mac is a drawing too, in `mac.js`; its cuttlefish changes color when clicked.

## Components

- **Job row:** the row presses the control. A separate "Change" button opens the picker.
- **Job picker:** a native dialog, kept clear of the button being changed. Six common jobs, then "More jobs". Focus goes back to "Change", and there's an Undo.
- **Choices:** native radio buttons at least 48px tall that look pressable.
- **Sliders:** minus and plus buttons on each side, so nothing needs a drag.
- **Round key:** anything that needs holding also has "Hold it for me".
- **Download:** the steps appear under the button once it's clicked. On a phone the button sends the page to your Mac instead.
- **Real controllers:** a connected one plays the hero, and whichever demo is in the middle of the window.
- **Focus:** a 3px ink outline, 3px away, with a white band inside it.

## Motion

Motion shows a result or a change, never decoration, and nothing animates in on scroll. With reduced motion, everything changes at once.

If a script fails, the page falls back to a plain drawing with its jobs listed. Keep that working.

## Don't

- Don't add a second accent color, raised cards, or lines that connect nothing.
- Don't use toyish shapes or 1980s arcade imagery.
- Don't use pitying words or pictures about disability.
- Don't promise what the app doesn't do on its own: no ready-made setups, and no "works right away" before Setup and permission.
