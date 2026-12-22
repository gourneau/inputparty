# Legacy: Karabiner-Elements rule

> **Historical reference only. Not maintained.** This is how the project started, before [InputParty](../../README.md). It's kept so you can see how it worked; it won't be updated. Use it *or* InputParty, not both: Karabiner grabs the Proteus exclusively, so the app can't see it.

Before InputParty existed, this was a [Karabiner-Elements](https://karabiner-elements.pqrs.org/) rule. It does less (a pointer/scroll toggle and four button remaps, no layers or analog scrolling), but if you already use Karabiner and would rather not run custom software, it works well. ([Aurora Glass](https://auroraglass.app) is optional.)

## Install

```bash
legacy/karabiner/install.sh   # backs up karabiner.json, then merges the rules and device settings
```

In the [Proteus web app](https://proteusapp.byowave.com/proteus) (connected by the **charger cable**), switch to **HID** mode, set the stick to **mouse**, and map these buttons:

| Proteus sends | Becomes |
|---|---|
| Backspace | Toggle pointer / scroll |
| X | Left click (hold to drag) |
| Y | Right click |
| Space | Mouse button 5 (starts my speech-to-text app) |
| Down arrow | Enter |

## Tuning

In `proteus-scroll-toggle.json`, the `mouse_motion_to_scroll` manipulator's `options` block accepts:

- `"speed_multiplier": 2.0` (or `0.5`) — scales scroll speed for the Proteus only.
- `"momentum_scroll_enabled": true` — adds scroll glide (disabled by default).

The stick's own response curve carries over, while macOS pointer acceleration doesn't; scrolling uses macOS scroll acceleration instead.

## Undo

Restore one of the timestamped `~/.config/karabiner/karabiner.json.bak-*` backups created by `install.sh`, or remove the `Proteus: ...` rules and device entries in Karabiner-Elements settings.

## Files

| File | What it is |
|---|---|
| `proteus-scroll-toggle.json` | Two Karabiner rules scoped to the Proteus (vendor `13932`, product `6`). Backspace flips `proteus_scroll_mode`, enabling `mouse_motion_to_scroll` and running `aurora say ... --visor --for 1`. The second rule maps X, Y, Space, and Down arrow to clicks and Enter. |
| `devices.json` | Tells Karabiner to modify the Proteus and **ignore** the built-in keyboard, three external keyboards, and the Touch Bar's virtual keyboard so macOS keeps applying their Modifier Keys settings (Karabiner overrides those for any keyboard it grabs). Find your keyboard IDs with `defaults -currentHost read -g \| grep modifiermapping`. |
| `install.sh` | Backs up `karabiner.json` and merges the Karabiner rules and device settings into the selected profile. |

## How it worked

```mermaid
flowchart LR
    C["Proteus controller"] -->|"radio"| D["USB dongle<br/>HID mode (366c:0006)"]
    D -->|"keyboard + mouse events"| K["Karabiner-Elements<br/>(Proteus only)"]
    K -->|"pointer, scroll, clicks, Enter"| A["Your apps"]
    K -->|"aurora say --visor"| G["Aurora Glass"]
    CH["Charger cable<br/>(366c:0002)"] -.->|"configure only"| W["Proteus web app"]
    W -.->|"mapping saved on controller"| C
```

1. **The dongle acts as a keyboard and mouse.** In HID mode, the stick sends mouse movement and the buttons send the keys mapped in the Proteus web app.
2. **Karabiner grabs only the Proteus.** `proteus-scroll-toggle.json` filters rules with `device_if` (`vendor_id: 13932`, `product_id: 6`), and `devices.json` ignores your other keyboards so macOS keeps applying their Modifier Keys settings. Karabiner reads the dongle's events, rewrites them, and replays them through its virtual keyboard and mouse.
3. **Backspace toggles scroll mode.** `delete_or_backspace` is swallowed (nothing gets deleted) and flips the `proteus_scroll_mode` variable. While it's `true`, `mouse_motion_to_scroll` (`momentum_scroll_enabled: false` by default) converts stick movement into scroll-wheel events; while it's `false`, movement passes through as pointer motion.
4. **Buttons become clicks and keys.** A second rule maps `x` to left click (`pointing_button: "button1"`, so holding X drags), `y` to right click (`button2`), `spacebar` to mouse button 5 (`button5`), and `down_arrow` to Enter (`return_or_enter`).
5. **Each toggle flashes the new mode.** Switching modes runs `"$HOME/.local/bin/aurora" say '↕ SCROLL' --visor --for 1` or `MOUSE`. It takes about 10 ms, so even quick toggles arrive in order.

```mermaid
sequenceDiagram
    actor You
    participant K as Karabiner-Elements
    participant A as Aurora Glass
    participant App as Your app
    You->>K: Backspace (from Proteus)
    Note over K: proteus_scroll_mode = true
    K->>A: aurora say '↕ SCROLL' --visor --for 1
    You->>K: Move stick
    K->>App: Scroll wheel events
    You->>K: Backspace (from Proteus)
    Note over K: proteus_scroll_mode = false
    K->>A: aurora say MOUSE --visor --for 1
    You->>K: Move stick
    K->>App: Pointer movement
```
