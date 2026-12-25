# Changelog: ForeverManaRegenAlert

## [0.0.4]
- Sklib theme editor integration

## [0.0.3]
- Timer hotfix

## [0.0.2]
- Test 5s timer improvements:
  - Same button/slash/minimap-right-click now toggles: pressing again while the test is running stops it.
  - Spending real mana while the test is running exits the test and hands over to the real 5SR flow.
  - The test preview auto-expires after the 5s countdown plus one regen tick (7s) so it never runs forever.
  - Test preview no longer gets cancelled by the 100% mana check or the capped-mana detection while it is running.
  - Settings footer button label switches between "Test 5s Timer" and "Stop Test Timer"; tooltip marks the state as a preview.
- Regen rate is now taken from the client (`GetManaRegen`) first instead of the Spirit-estimate formula, so the displayed value matches the game (e.g. +21 mp5 instead of +35 mp5 on a level 10 paladin):
  - `GetManaRegen` (the client's own figure, including gear/buffs/level) is the primary source.
  - The Spirit + Intellect formula is only a fallback when the client API is missing or unreadable.
  - The last readable client value is kept so combat-restricted reads never blank the display.
  - The Spirit formula no longer guesses a fallback level (e.g. 80 on a max-60 server uses the wrong base value); without a readable level it is skipped in favour of the measured fallback.
- Fixed the mana bar always displaying `0` regen per second:
  - Added a Spirit and Intellect estimation formula (`0.001 + SPI * base[level] * sqrt(INT)`) when `GetManaRegen` is unavailable, returns zero, or is unreliable.
  - Prevented caching a literal `0` value, which is truthy in Lua and broke `or` fallback chains.
  - Added a measured regeneration fallback based on actual mana gained over a 2-second window as a last resort.
- Scoped `unpack` locally inside each SKLib module (`local unpack = unpack or table.unpack` in Support, UI/Base, and UI/Widgets) instead of mutating `_G.unpack`.
- Stopped ticking and kept the bar at 100% once mana is full:
  - Checked `UnitPowerPercent` as a fallback when raw mana values are unavailable.
  - Detected mana spending via power updates when the spell cost API is missing.
  - Ended REGEN tracking when mana stops rising over a full tick window at cap.
  - Avoided starting a false FSR countdown when spell costs are unknown.

## [0.0.1]
- Initial release.
- Added mana regeneration tracking and visual feedback.
- Added customizable UI settings.
- Added mana-pool checks so non-mana classes (such as Warrior, Rogue, and Hunter) remain idle and never run the update loop or show the bar.
- Reorganized the addon into an addon-style layout with a main file, `Init.xml`, and modules under `core/Shared`, `core/Core`, and `core/Features/{Bar,Settings,Minimap,Events}`.
- Created the addon namespace via AceAddon in the main file and retrieved it in modules using `LibStub:GetAddon`.
- Modularized the single-file code into Core (logic and state), Bar (UI), Settings, Minimap, Events/slash commands, and bootstrap.
- Rebuilt the settings window and bar frame using SKLib for consistent theming, fonts, toggles, and sliders.
- Added an optional minimap button powered by LibDataBroker and LibDBIcon from SKLib, complete with a settings toggle.
- Made SKLib a required dependency and removed bundled Ace3 and LibStub copies.
- Dropped retail support to target WoW: Forever (Interface `16001`) and legacy clients.
- Added support for WoW: Forever (`16001`) alongside existing client interfaces.