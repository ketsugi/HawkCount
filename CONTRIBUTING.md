# Contributing to HawkCount

## Tenets

HawkCount answers one question, "how many hawks do I have out?", on the button you already press to summon them.

1. Be minimally intrusive. Show information on the player's existing Summon Hawk buttons and leave the rest of the screen alone.
2. Add no new UI elements. No bars, timers, icons, movable frames, popups or minimap buttons.

Two things are within these tenets: text or effects drawn on an existing Summon Hawk button, and settings for them in the game's own options panel.

A feature that needs its own space on screen belongs in a different addon. For hawk duration timers, HawkTimer is a better option.

## Localization

Wrap new user-facing text in `L["..."]`, using the English text as the key, and add it to `Locales/enUS.lua`. `/hawkcount debug` output stays in English so that bug reports are readable.

To add a language, create `Locales/<locale>.lua` that returns early unless `GetLocale()` matches, and overrides entries in `ns.L`. List it in `HawkCount.toc` after `Locales\enUS.lua` and before `Core.lua`, which reads some strings as it loads. For the addon list description, add a `## Notes-<locale>:` line to `HawkCount.toc`, below `## Notes:`.

## Tests

```
luajit tests/core_test.lua
luajit tests/smoke_test.lua
```

## Changelog and releases

`CHANGELOG.md` is written by hand and uploaded to CurseForge as is. A change that players will notice adds a line to it, in player terms. The newest version goes on top.

To release, set the version heading in `CHANGELOG.md` and `## Version:` in `HawkCount.toc`, merge that, then push a `v<version>` tag on `main`.
