# ForeverManaRegenAlert

## Overview

**ForeverManaRegenAlert** is a clean, customizable Five-Second Rule (5SR) mana regeneration tracker built for **WoW: Forever**. Designed for mana-using classes in both PvE and PvP, it tracks when you last spend mana, counts down the 5-second window before regeneration kicks in, shows estimated mana regeneration (`mp5`) along with a 2-second inner tick cycle, and stays completely static as a full green bar at 100% mana.

Built to avoid legacy addon clutter and hidden/secret combat value errors, it keeps your regeneration timing clear without getting in the way of your rotation.

---

## Core Features

### Smart 5-Second Rule (5SR) Countdown
- Automatically detects mana-consuming casts (`PowerType 0`) and starts or resets a **5.0-second** countdown window.
- Clearly separates your post-cast wait (`5SR`) from active mana regeneration so you always know when regen resumesâ€”even during movement, positioning, and mid-fight downtime.

### Regen Rate & 2-Second Inner Tick
- Displays your estimated mana regeneration rate (`+mp5`) alongside a **2.0-second inner tick** timer once the 5-second window finishes.
- Safely handles restricted or hidden values in combat by falling back to cached regeneration rates and estimating mana recovery without throwing Lua errors.

### Static Green Bar at 100% Mana
- When at **100% mana** (or when mana is full/idle), ticks stop completely and the bar stays **100% filled in green** with zero ticking or distractionâ€”plus an option to hide it when locked at full mana.

### Flexible UI & `/fmr` Settings Window
- **Movable status bar** with drag-and-drop positioning (when unlocked) and a hover tooltip showing your current state, estimated regen, next tick, and `/fmr` shortcut.
- **Horizontal & Vertical orientation** with synchronized **Bar Width** and **Bar Height** sliders so your layout stays consistent when switching directions.
- **Settings window (`/fmr` or `/fmra`)** with options to hide the bar, lock position, hide when full mana, adjust width/height, switch orientation, reset position, or test the 5-second timerâ€”all saved automatically in `SavedVariables`.

---

## Why Use It in Combat

- **Cleaner Rotation Timing:** See exact 5SR countdowns and regen ticks without guessing when your mana starts recovering.
- **Less Mana Panic:** Plan casts, cooldowns, and bursts around real regeneration windows instead of running dry mid-fight.
- **PvP & PvE Ready:** Stay aware of your mana recovery during fast movement, pressure, and extended encounters while keeping the UI minimal.
