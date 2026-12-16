# Network box: where the game's numbers come from

For whoever builds on `modules/netbar.lua` (that file is not touched here). Research notes, untested in game.

## What the box shows (bg-wiki Draft:Network)
Two arrows, a percent, S (send) and R (receive). Green flowing arrows and 100% when healthy. When packets drop
or the server stops answering ("R0"), the percent falls and the arrows tint toward red; at 0% the client treats
you as disconnected. The page does not say how often it updates or how to toggle it.

## XIUI+ (Team-XIUI/XIUIplus aeab31e, GPL-3.0)
XIUI+ reads none of the numbers. It only hides the box:

- `src/shared/native_hud_options.hpp:40` option "connection": "Network frame, S/R, and arrows.", window `netstat `.
- `src/host/native_hud_controller.cpp:193-200` finds the box's draw function by this pattern in FFXiMain.dll:

```
83EC08568BF1578D4424088B4E0833FF5066897C240C66897C240E
66897C241066897C2412E8????????8B46142BC7741B48752A
8B4C240A8B54240851528D4E44E8????????5F5E83C408C3
8B44240A8B4C240850518D4E1CE8????????5F5E83C408C3
```

  It checks the byte at +0x32 is `75` (jne) and writes `EB` (jmp) to hide the box.
- `native_menu_controller.cpp:150` keeps `netstat ` out of its menu handling.

## Reading the pattern (my read of the bytes, unverified in a debugger)
`this` = ESI (thiscall).

| Offset | Bytes | Meaning |
|---|---|---|
| +0x07 | `8D 44 24 08` | buffer of 4 uint16 on the stack, zeroed at +0x11..+0x25 |
| +0x0B | `8B 4E 08` | ECX = `[this+0x08]` (an object) |
| +0x25 | `E8 ????????` | call on `[this+0x08]` with the buffer: fills the 4 uint16 |
| +0x2A | `8B 46 14` | mode = `[this+0x14]` |
| +0x2F | `74 1B` | mode 0: jump to +0x4C, pass the buffer to the object at `this+0x1C` |
| +0x32 | `75 2A` | mode 1 falls through: pass the buffer to the object at `this+0x44`; other modes return |

So XIUI+'s `EB` makes mode 1 skip its draw. The 4 uint16 filled at +0x25 are the best lead for S, R, % and the
arrow state: they are read fresh from `[this+0x08]` each draw and handed straight to the box. Which uint16 is
which is not known.

## Suggested next step for netbar
1. `ashita.memory.find('FFXiMain.dll', 0, <pattern above>, 0, 0)` to get the draw function.
2. The call target is at `fn + 0x26` (rel32, target = `fn + 0x2A + rel`). `this` is not stored globally in the
   pattern, so either find the global that holds the `netstat ` window object, or compare the uint16 values the
   probe already prints near R (FancyChat object) with the box. If R's offset matches one of the four, the other
   three are likely next to it.
3. Keep the hide patch in `poolhide.lua` as is; reading and hiding are separate.

No Ashita v4 SDK header or atom0s source found that exposes these numbers (searched Ashita-v4beta plugins/sdk
and addons for netstat, latency, packet loss). PacketFlow (Byrth, Thorny, atom0s; ffxiah topic 56713) changes
packet timing and does not read the box.

## Status opening the native Profile (other helper's bug)
XIUI+ does not show a fix. It treats `menuwind`, `statcom ` and `statcom2` as menus where the game owns input
(`native_menu_controller.cpp:94-99`, NativeInputOwner), and lists `persona `, `joblevel`, `profile `,
`btlskill`, `mgcskill`, `trdskill`, `masterle` as Status windows (`native_menu_windows.hpp:108-114`). So in
XIUI+ the game's own Status submenus open as normal; it does not block them.
