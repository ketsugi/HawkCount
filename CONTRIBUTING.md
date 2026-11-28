# Contributing to HawkCount

## Tenets

HawkCount answers one question, "how many hawks do I have out?", on the button you already press to summon them.

1. Be minimally intrusive. Show information on the player's existing Summon Hawk buttons and leave the rest of the screen alone.
2. Add no new UI elements. No bars, timers, icons, movable frames, popups or minimap buttons.

Two things are within these tenets: text or effects drawn on an existing Summon Hawk button, and settings for them in the game's own options panel.

A feature that needs its own space on screen belongs in a different addon. For hawk duration timers, HawkTimer is a better option.

## Tests

```
luajit tests/core_test.lua
luajit tests/smoke_test.lua
```
