---
name: InputParty website
description: Precise white, black and orange blocks on a pale gray tile, taken from the app icon.
colors:
  orange: "#ff5415"
  ink: "#131517"
  black: "#0d0e0f"
  white: "#ffffff"
  paper: "#f7f7f6"
  tile: "#e4e6e7"
  line: "#c6c9cc"
  quiet: "#55595e"
  pale: "#b9bdc1"
  ring: "#45b4ff"
  brass: "#c9a877"
typography:
  display:
    fontFamily: 'Rubik, "Helvetica Neue", sans-serif'
    fontSize: "clamp(2.7rem, 5.6vw, 5.2rem)"
    fontWeight: 600
    lineHeight: 0.98
    letterSpacing: "-0.036em"
  headline:
    fontFamily: 'Rubik, "Helvetica Neue", sans-serif'
    fontSize: "clamp(2.1rem, 4.1vw, 3.6rem)"
    fontWeight: 600
    lineHeight: 1.02
    letterSpacing: "-0.032em"
  title:
    fontFamily: 'Rubik, "Helvetica Neue", sans-serif'
    fontSize: "1.25rem"
    fontWeight: 600
    lineHeight: 1.25
    letterSpacing: "-0.012em"
  button:
    fontFamily: 'Rubik, "Helvetica Neue", sans-serif'
    fontSize: "1.25rem"
    fontWeight: 600
    lineHeight: 1.15
    letterSpacing: "-0.012em"
  intro:
    fontFamily: '"Atkinson Hyperlegible Next", system-ui, sans-serif'
    fontSize: "1.22rem"
    fontWeight: 400
    lineHeight: 1.55
  body:
    fontFamily: '"Atkinson Hyperlegible Next", system-ui, sans-serif'
    fontSize: "1.125rem"
    fontWeight: 400
    lineHeight: 1.55
rounded:
  bar: "7px"
  chip: "9px"
  button: "15px"
  panel: "16px"
  button-big: "18px"
  key: "22px"
spacing:
  page-side: "clamp(20px, 5vw, 76px)"
  section: "clamp(64px, 8.6vw, 124px)"
  intro-gap: "18px"
  column-gap: "clamp(28px, 5vw, 80px)"
components:
  button-primary:
    backgroundColor: "{colors.orange}"
    textColor: "{colors.ink}"
    typography: "{typography.button}"
    rounded: "{rounded.button}"
    padding: "19px 28px 20px"
  button-primary-big:
    backgroundColor: "{colors.orange}"
    textColor: "{colors.ink}"
    rounded: "{rounded.button-big}"
    padding: "25px 36px 26px"
  choice:
    backgroundColor: "rgb(255 255 255 / .75)"
    textColor: "{colors.ink}"
    rounded: "{rounded.chip}"
    padding: "7px 14px"
  choice-selected:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.white}"
    rounded: "{rounded.chip}"
    padding: "7px 14px"
  layer-key:
    backgroundColor: "{colors.white}"
    textColor: "{colors.ink}"
    rounded: "{rounded.key}"
    height: "clamp(104px, 11vw, 148px)"
  step-number:
    backgroundColor: "{colors.white}"
    textColor: "{colors.ink}"
    rounded: "{rounded.chip}"
    size: "36px"
---

# Design System: InputParty website

## Overview

**Creative North Star: "Blocks that snap together"**

The app icon sets the look: a satin white block, a matte black block with a knurled thumbstick, and one strong orange block, lit softly from above on a pale gray tile. The website uses the same materials. It should feel precise and tactile, like good hardware.

The fun comes from what the page does, such as the working controller, and from a few party words. The drawing is playful; the text is plain. Josh rejected an earlier soft, fat, pastel version as "toyish", and ruled out 1980s arcade imagery.

This system covers the website only. The macOS app uses standard system controls and is not part of it.

**Key Characteristics:**
- White, black, gray and one orange.
- Whole sections change color; content is not boxed into cards.
- Objects have thickness and light. Text areas are flat.
- Drawings are code (SVG and CSS). The app is shown with real screenshots.
- Everything works with one hand, a keyboard or a switch.

## Colors

Neutral hardware colors with a single strong accent.

### Primary
- **Block Orange** (`orange`): the download button, the A button, the first layer key, "on" marks and the active bars in timing strips. It also fills one whole section, the one about other controllers. Buttons and blocks use a slight top-to-bottom gradient around it.

### Neutral
- **Ink** (`ink`): text on light and orange, selected choices, controller silhouettes and focus outlines on light.
- **Stage Black** (`black`): full dark sections and the footer.
- **White** (`white`): main text on black, white blocks and step numbers.
- **Paper** (`paper`): the default page background.
- **Tile Gray** (`tile`): the personal note section and empty timing tracks. The hero uses a gradient of the same family (`linear-gradient(168deg, #f6f6f4 0, #e9eaea 48%, #cbcfd2 100%)`).
- **Line** (`line`): decorative dividers on light. Too faint to mark a control's edge.
- **Quiet** (`quiet`): secondary text on light.
- **Pale** (`pale`): secondary text on black.

### Drawing only
- **Ring Blue** (`ring`): the light ring in the Proteus drawing.
- **Brass** (`brass`): the three small contacts on the front of a block.

### Named Rules
**The One Orange Rule.** Orange is the only accent. Blue appears only where it is real: the Proteus's light ring and app screenshots.

**The Ink on Orange Rule.** Text and symbols on orange are ink (5.7:1), never white (3.2:1). Orange is not used for text on light backgrounds (3:1). The white pointer in the app icon stays inside the icon.

**The Words Too Rule.** Color never carries state alone. Add a word, a check mark or a shape.

## Typography

**Display Font:** Rubik (with Helvetica Neue, sans-serif)
**Body Font:** Atkinson Hyperlegible Next (with system-ui, sans-serif)

**Character:** Rubik's rounded corners match the blocks. Atkinson Hyperlegible Next, from the Braille Institute, is made to be easy to read. Both are served from the site itself.

### Hierarchy
- **Display** (600): the page headline, once.
- **Headline** (600): section headings. The Proteus section's is larger, `clamp(2.4rem, 5vw, 4.6rem)`.
- **Title** (600): item headings. Controller names and timing strips use 1.45rem; questions use 1.18rem.
- **Button** (600): the download button. The large one is `clamp(1.35rem, 2vw, 1.7rem)`.
- **Intro** (400): the paragraph under a section heading.
- **Body** (400): everything else, at most 62 characters wide. It drops to 1.075rem at 680px and below. Supporting text goes down to 1rem; only the pretend Mac's interface is smaller.

### Named Rules
**The Two Jobs Rule.** Rubik is for headings, buttons, questions, step numbers and letters on controller buttons. Atkinson is for everything people read.

Headings are in sentence case, balanced across lines, with nothing small above them.

## Layout

Sections run edge to edge, one color each, with content held to 1320px. Side and vertical padding scale with the window. Most sections are an uneven two-column grid or a heading above a row; alignment is left. Only the controls and hints under the working controller are centered.

The order of backgrounds is gray gradient, black, paper, orange, paper, tile gray, black, paper, black. Neighbors always differ.

- **1020px and below:** the hero and other two-column sections stack. The five keys become rows with text beside them. Other controllers go to two columns.
- **680px and below:** one column. Three blocks fill the width. The header keeps only the brand and GitHub link.

## Elevation & Depth

Depth means "this is an object". Light comes from above: a bright top edge, a darker front, and a soft shadow below. Sections, text, lists and dividers are flat.

### Shadow Vocabulary
- **Button** (`box-shadow: inset 0 1px 0 rgb(255 255 255 / .5), inset 0 -1px 0 rgb(120 26 0 / .35), 0 14px 22px -10px rgb(150 38 4 / .6), 0 2px 4px rgb(80 20 0 / .22)`): the orange button at rest. On black, the drop shadow is black too, because a tinted one glows.
- **Button pressed** (`box-shadow: inset 0 2px 6px rgb(120 26 0 / .5), 0 4px 8px -4px rgb(150 38 4 / .6)`): the same button while pressed.
- **Small control** (`box-shadow: 0 5px 6px -1px rgb(20 26 32 / .55), inset 0 1px 1px rgb(255 255 255 / .28)`): round buttons on a block.
- **Screen** (`box-shadow: 0 34px 44px -22px rgb(20 26 32 / .55), 0 1px 0 1px rgb(255 255 255 / .5)`): the pretend Mac.

### Named Rules
**The Real Object Rule.** Only things that stand for a physical object, a button or a window get a shadow. A block's visible front is part of its drawing, not a shadow style to put on panels.

## Shapes

Rounded squares, with the corner about a sixth of a block's width. Corners are firm, not pill-shaped. Small parts have small corners: timing bars 7px, choices and step numbers 9px, buttons 15px or 18px, screens and screenshots 16px, layer keys 22px. Circles are for sticks, round buttons and light rings.

Blocks touch edge to edge, as if snapped together. Black blocks in the Proteus drawing are joined by visible pale connectors. Other controllers are flat ink silhouettes with the background showing as their buttons. Icons are drawn with heavy round strokes or solid fills.

## Components

### Buttons
One main action, the download.
- **Shape:** firm rounded rectangle, 15px or 18px.
- **Color:** ink on an orange gradient, from `#ff6d2c` through `orange` to `#f84c0f`.
- **Hover:** lifts 2px and brightens slightly, over .25s.
- **Pressed:** drops 1px and the shadow moves inside.
- **Focus:** 3px outline, 4px away.

There is no secondary button. Other actions are underlined links.

### Links
Text color, with a 1.5px underline that thickens to 3px and turns orange on hover. On the orange section it turns ink.

### Focus
Every control shows a 3px solid outline. It is ink on light and orange sections, orange on the Proteus section and footer, and white on the download section, where the button is orange. Controls on a block add a white band behind the outline, so it shows on black, white and orange.

### Choices
Native radio buttons shown as small labels. Unselected is translucent white with a thin dark edge; selected is solid ink with white text. Arrow keys work as usual.

### Navigation
Brand on the left, plain 600-weight links on the right, over the hero. Underlined in orange on hover. A skip link comes first in the tab order.

### Timing strips
Two tracks, "You" above "Mac", on tile gray. Ink bars show what the hand does. Orange bars show the result and gray bars the ordinary state, with words inside. The text beside each strip says the same thing.

### Layer keys
Five touching keys, in orange, white, black, white, black, each with one icon. A name and a sentence sit below. They are pictures, not buttons.

### Questions
Native disclosure rows divided by lines. The whole row opens. A plus turns into a minus.

### Working controller
Three blocks: stick, four buttons, D-pad. They slide into another arrangement over .6s. The stick works by drag, arrow keys or a real controller, and by click or Return to change layers. Every button works with a plain press. A line of text reports each result.

### Motion
Movement copies a physical part: a press, a spring back, a snap into place. The easing is `cubic-bezier(.16, 1, .3, 1)`. Sections don't animate in. With reduced motion on, transitions are effectively instant, and the opening demo, stick spring and confetti don't run. The pointer still moves when someone pushes the stick.

## Do's and Don'ts

### Do:
- **Do** start from the app icon when drawing something new: same three materials, same light from above.
- **Do** make targets large. Many visitors have limited hand use. Aim for at least 44px on new controls; some current ones are smaller.
- **Do** make everything work by keyboard and switch, with one hand. Any drag needs a press or key that does the same job.
- **Do** meet WCAG 2.2 AA contrast, and check text on gradients at their weakest point.
- **Do** respect reduced motion in both CSS and scripts.
- **Do** say what changed in words as well as showing it.

### Don't:
- **Don't** use soft, fat or pastel shapes. That look was rejected as toyish.
- **Don't** use 1980s arcade imagery: arcade joysticks, retro stripes, pixel art or neon. The Proteus's thumbstick and its light ring are real parts and are fine.
- **Don't** add a second accent color.
- **Don't** put white text on orange.
- **Don't** put text in raised cards. Use a section color, a column or a divider.
- **Don't** use pitying words or pictures about disability.
