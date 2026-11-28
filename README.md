# HawkCount

Shows how many Summon Hawks you have out as a number on your Summon Hawk action buttons. Built for WoW Forever (Hunter, Beast Mastery).

## How it counts

Hawks occupy totem slots, so the addon reads them with `GetTotemInfo` and falls back to cast timers (18 seconds, two hawks at most) when the game hides the values in combat. It finds the button on its own; it handles the default bars, Ellesmere's action bars and macros that cast Summon Hawk.

## Options

`/hawkcount config` opens the panel: font (LibSharedMedia fonts if you have it, each shown in its own face), size, which corner of the button the number sits in, and whether the button flashes when a hawk is expiring.

In the last 3 seconds of the hawk closest to expiring, an orange border pulses around the button. It is on by default.

`/hawkcount debug` prints the totem slots, tracked hawks and the buttons it found.

## Install

Copy the `HawkCount` folder into `Interface/AddOns` and restart the game.

## Tests

```
luajit tests/core_test.lua
luajit tests/smoke_test.lua
```

## License

MIT
