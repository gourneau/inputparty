---
name: InputParty website
description: A technical drawing that is alive. Every control has a line to its job.
colors:
  orange: "#ff5a1f"
  ink: "#111315"
  ink-hover: "#34393d"
  white: "#ffffff"
  fog: "#e9ecee"
  rule: "#aeb4b9"
  quiet: "#4b5157"
  night: "#131517"
  night-hover: "#2b2f33"
typography:
  display:
    fontFamily: '"Atkinson Next", "Helvetica Neue", Arial, sans-serif'
    fontSize: "clamp(3rem, 6.2vw, 5.4rem)"
    fontWeight: 700
    lineHeight: 1
    letterSpacing: "-0.035em"
  headline:
    fontFamily: '"Atkinson Next", "Helvetica Neue", Arial, sans-serif'
    fontSize: "clamp(2.25rem, 4.5vw, 3.9rem)"
    fontWeight: 700
    lineHeight: 1
    letterSpacing: "-0.035em"
  title:
    fontFamily: '"Atkinson Next", "Helvetica Neue", Arial, sans-serif'
    fontSize: "1.25rem"
    fontWeight: 700
    lineHeight: 1.25
    letterSpacing: "-0.01em"
  button:
    fontFamily: '"Atkinson Next", "Helvetica Neue", Arial, sans-serif'
    fontSize: "1.2rem"
    fontWeight: 700
    letterSpacing: "-0.01em"
  intro:
    fontFamily: '"Atkinson Next", "Helvetica Neue", Arial, sans-serif'
    fontSize: "1.1875rem"
    fontWeight: 400
    lineHeight: 1.5
  body:
    fontFamily: '"Atkinson Next", "Helvetica Neue", Arial, sans-serif'
    fontSize: "1.125rem"
    fontWeight: 400
    lineHeight: 1.5
rounded:
  control: "6px"
  dialog: "10px"
  chip: "16px"
spacing:
  page-side: "clamp(20px, 4.4vw, 64px)"
  section: "clamp(68px, 7.8vw, 112px)"
  head-gap: "clamp(32px, 4vw, 56px)"
  column-gap: "clamp(40px, 6vw, 96px)"
components:
  button-primary:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.white}"
    typography: "{typography.button}"
    rounded: "{rounded.control}"
    padding: "10px 26px"
    height: "56px"
  button-primary-hover:
    backgroundColor: "{colors.ink-hover}"
  label:
    textColor: "{colors.ink}"
    padding: "4px 8px"
    height: "51px"
  label-current:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.white}"
  chip:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.white}"
    rounded: "{rounded.chip}"
    height: "32px"
  segment:
    textColor: "{colors.ink}"
    rounded: "{rounded.control}"
    padding: "6px 15px"
    height: "48px"
  segment-selected:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.white}"
  layer-option:
    textColor: "{colors.ink}"
    padding: "4px 14px"
    height: "48px"
  layer-option-selected:
    backgroundColor: "{colors.orange}"
    textColor: "{colors.ink}"
---

# Design System: InputParty website

## Overview

**Creative North Star: "A technical drawing that is alive"**

A white controller, drawn in ink on an orange sheet, with a line running from every control to its job. Change the job and the line pulls back, then runs out again. Change the controller and the outline reshapes while the jobs stay put. The drawing is the product's promise: you decide what every button does.

The rest of the page uses the same few parts: thin ink lines, dots where a line meets a control, bold words at the other end. Drawings carry the fun and the text stays plain. Josh ruled out anything toyish and 1980s arcade imagery.

This system covers the website and its share card. The macOS app uses standard system controls.

**Key Characteristics:**
- Ink lines on flat, full-width fields of orange, white, pale gray and near-black.
- One typeface, in bold and regular.
- Lines show state: solid, dashed or thick.
- Demonstrations people can operate with one hand, a keyboard or a switch.

## Colors

One loud orange, ink, and a few cool neutrals.

### Primary
- **Sheet Orange** (`orange`): the drawing sheet behind the header and hero, the install section and the share card. Elsewhere it marks the one thing in effect: the lit control, the layer in use, the rule that runs, the Mac's trace, the curve. It also fills slider thumbs.

### Neutral
- **Ink** (`ink`): text, drawn lines, black controller parts, main buttons and selected segments. It lightens to `ink-hover` under the pointer.
- **White** (`white`): the default page, the controller's body, and text on ink or black.
- **Fog** (`fog`): the per-app and app-screenshot sections, hover fills, the lens and the dead zone.
- **Rule** (`rule`): thin dividers inside a list. Too faint to be a control's only edge.
- **Quiet** (`quiet`): text for rules that don't apply and directions with no job.
- **Night** (`night`): the timing section only. Its controls use `night-hover` under the pointer.

Drawings also use fine cool grays for contours, centerlines and shading. They never carry text or state.

### Named Rules
**The One Thing Orange Rule.** Off the orange sheets, orange marks what is in effect now. On an orange sheet, solid ink does that job for labels and segments.

**The Ink on Orange Rule.** Text on orange is ink (6:1), never white (3.1:1). Orange is never text on white or fog. On night it is fine as a line (5.9:1).

**The Words Too Rule.** Color never carries state alone. Pair it with weight, a line style or words, such as "This one runs".

## Typography

**Font:** Atkinson Hyperlegible Next, declared as "Atkinson Next" (with Helvetica Neue, Arial, sans-serif)

**Character:** Made by the Braille Institute to be easy to read. It is served from the site itself.

### Hierarchy
- **Display** (700): the page headline, once.
- **Headline** (700): section headings, written as plain statements.
- **Title** (700): item headings and questions. Install steps use 1.4rem.
- **Button** (700): the main action. It is 1.4rem in the install section.
- **Intro** (400): the paragraph beside or under a section heading, at most 36em wide. The hero's is 1.25rem.
- **Body** (400): everything else. Supporting text goes down to 1rem, and short hints to 0.9375rem.

### Named Rules
**The Bold Means Job Rule.** Beside a control, the job is bold and the hint is regular. "Not set" and rules that don't apply are regular too.

Headings are in sentence case, with nothing small above them.

## Layout

Fields run edge to edge, with content held to 1440px. Text is left-aligned. Section openings put the heading in the wide column and its paragraph in the narrow one, lined up at the bottom. Other sections pair text with a drawing in uneven columns.

In the hero, jobs sit in a column on each side of the controller. Lines leave the controller level, turn at 45 degrees and end on the rule under a label.

The fields run orange, white, fog, night, white, fog, white, orange, white.

- **1080px and below:** labels tighten, the layer and scrolling demos stack, and controllers go two across.
- **860px and below:** other two-column sections stack.
- **780px and below:** labels move into two columns under the controller, and only the current control's line shows. The header keeps the brand and GitHub.
- **620px and below:** the layer directions become plain buttons under the lens, and the job picker becomes a bottom sheet.
- **480px and below:** controllers list one per row, drawing beside text.

## Elevation & Depth

Flat. Sections, labels, buttons and lists have no shadow. Drawings get depth from ink outlines, inner contours and one soft white-to-gray shade on the controller's body.

### Shadow Vocabulary
- **Job picker** (`box-shadow: 0 18px 50px rgb(17 19 21 / .35)`): the dialog, over a light dimming of the page.
- **App picture** (`filter: drop-shadow(0 18px 26px rgb(17 19 21 / .28))`): the real screenshot, following its outline.

### Named Rules
**The Flat Sheet Rule.** Only something in front of the page gets a shadow: the job picker and the app window.

## Shapes

Ruled lines and true circles. Lines are 1.5px ink for structure and 1px `rule` inside lists. Controls have small 6px corners. Labels and rows have square ends and a line below, not a box. Chips and round keys are fully round, like the buttons they name. The picker's corners are 10px.

Controllers are drawn front-on in SVG, all with the same parts: white body, 2px ink outline, inner contour, black buttons with white letters, knurled sticks, and dash-dot centerlines through the sticks and D-pad. The five controllers differ in outline and arrangement, not in style.

### Named Rules
**The Line Has Meaning Rule.** Solid means a job. Dashed means no job, or a rule that doesn't apply. Thick means this one, now. Every connecting line ends at something named.

## Components

### Buttons
Solid ink with white text, at least 56px tall, or 68px in the install section.
- **Hover:** lightens. **Pressed:** shrinks to 97%.
- **Outlined:** 1.5px gray edge on night, for the secondary "Hold it for me".
- **Other actions** are underlined links. The 1.5px underline thickens to 3px on hover.

### Live drawing
The signature. Each control has an anchor dot, a line and a label.
- **Label:** a chip with the control's name, the job in bold and a short hint. The whole row is a button, at least 51px tall.
- **Current:** the label turns solid ink, the line thickens to 4.5px and the control turns orange.
- **Input:** choosing a label or a control opens the job picker. A connected controller lights the same parts, and a dot travels along the line.

### Job picker
A native dialog beside the label. Jobs are grouped in two columns of buttons at least 48px tall, with a 1px gray edge. The current job is solid ink. Cancel stays in view, and focus returns to the label.

### Choices
Native radio buttons, at least 48px tall.
- **Segments:** a row of plain words. The selected one is solid ink with bold white text, or white with ink text on night.
- **Layer list:** ruled rows. The selected one is orange with bold ink text.

### Layer lens
The left stick, magnified in a circle with a line to each direction. The direction in use has an orange button. One with no job is disabled.

### Rule board
Lines run from one large key to a ruled list of conditions. The winner's row is orange. Each row says in words whether it runs, is outranked or doesn't apply.

### Timing chart
On night: a large round button beside two traces, "Button" in white and "Mac" in thicker orange. It starts with an example and draws the visitor's own presses. "Hold it for me" does the holding for anyone who can't.

### Sliders
A 3px line with a 30px round orange thumb edged in ink, in a 48px-tall target. The value sits beside the name in bold.

### Navigation
Brand on the left, plain links on the right, each 48px tall and underlined on hover. A skip link comes first in the tab order.

### Focus
A 3px ink outline, 3px away, with a white band inside it. On night the outline is white.

### Motion
Motion explains a change; sections don't animate in. Easing is `cubic-bezier(.16, 1, .3, 1)`.
- **First view:** the lines draw themselves once, .9s each, slightly staggered.
- **New job:** the line pulls back in .17s and runs out in .42s.
- **New controller:** the outline, parts and lines move together over .62s.
- **Reduced motion:** respected in CSS and scripts. The drawing changes at once, with no pulses or automatic stick movement.

## Do's and Don'ts

### Do:
- **Do** connect a control to its job with a line when explaining what something does.
- **Do** build new drawings from the same controller parts and line weights.
- **Do** make main controls at least 48px tall.
- **Do** make everything work by keyboard and switch, with one hand. Any hold or drag needs a press that does the same job.
- **Do** meet WCAG 2.2 AA contrast, and check each field color separately.

### Don't:
- **Don't** add a second accent color. The app icon and screenshot keep their own colors.
- **Don't** put white text on orange.
- **Don't** put text in raised cards. Use a field, a column or a ruled line.
- **Don't** draw connecting lines as decoration.
- **Don't** use toyish shapes or 1980s arcade imagery.
- **Don't** use pitying words or pictures about disability.
