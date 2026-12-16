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

## Reading the pattern (correction 14:30Z: the 4 uint16 are most likely the window's position, not S/R/%)
`this` = ESI (thiscall).

| Offset | Bytes | Meaning |
|---|---|---|
| +0x07 | `8D 44 24 08` | buffer of 4 int16 on the stack, zeroed at +0x11..+0x25 |
| +0x0B | `8B 4E 08` | ECX = `[this+0x08]` |
| +0x25 | `E8 ????????` | call on `[this+0x08]` with the buffer: fills the 4 int16 |
| +0x2A | `8B 46 14` | mode = `[this+0x14]` |
| +0x2F | `74 1B` | mode 0: jump to +0x4C, call the object at `this+0x1C` with buffer[0], buffer[1] |
| +0x32 | `75 2A` | mode 1 falls through: call the object at `this+0x44` with buffer[0], buffer[1]; other modes return |

Why the 4 values are a position, not the network numbers:
- Ashita SDK `ffxi/target.h` `targetwindow_t` (a game window class, "PS2: CTkMenuPrimitive"): +0x00 vtable,
  +0x04 `m_BaseObj`, +0x08 `m_pParentMCD` (the window's menu frame).
- XIUI+ uses the same layout: `owner + 8` = the window's primitive, and `primitive + 0x0C` = owner
  (`native_hud_controller.cpp` FishingStaminaPercent, `native_menu_controller.cpp:215,263`).
- So the call asks the window's own frame for 4 int16, and only the first two (x, y) are passed on. Each of the
  two pushes is a 32-bit load whose low half is buffer[0] and buffer[1]. That is "draw this part at the window's
  x, y", with two layouts (mode 0 / mode 1).

So the 4 uint16 at +0x25 are not S, R or %. Splitting probe values into uint16 is still fine, but match them
against the box, not this lead.

## Where S, R, % more likely live
1. The netstat window object itself. XIUI+ `FindMenu` (`native_hud_controller.cpp:121-135`) finds any window's
   static slot: search FFXiMain.dll for the 16-byte name `menu    netstat ` followed by 16 zero bytes; the slot is
   the dword at match + 0x20; the window object = `[slot]` (0 while the box doesn't exist). In Lua:

```lua
local pat = '6D656E7520202020' .. '6E65747374617420' .. string.rep('00', 16);
local m = ashita.memory.find('FFXiMain.dll', 0, pat, 0, 0);
local slot = (m ~= nil and m ~= 0) and ashita.memory.read_uint32(m + 0x20) or 0;
local win = (slot ~= 0) and ashita.memory.read_uint32(slot) or 0;
```

   Check it is the right object: one entry of its vtable (`[win]`, dwords from +0x00) should equal the draw
   function found by the pattern above (the same check XIUI+ does for the party window: vtable + 0x28). Then
   `[win+0x14]` is the mode. Dump `win+0x18 .. win+0x80` as uint16 / uint8 next to the game box: the % (0-100)
   and the arrow color step may sit there (a guess: the box draws from its own object).
2. The object netbar already reads (pattern `8935????????81C6????????56E8`). Neither source calls the value R:
   FancyChat (`lib/lifecycle.lua:248-251`, `lib/render.lua:436-470`) names it NetStatBase / NetStatOffset, calls
   the object "the zone struct", and only checks the uint32 for 0 (R0 warning after 5 s). CatsAndBoats/cexi-addons
   frenslist (`frenslist.lua:701-717`) calls it "the now-zone field" and also only tests `== 0`. So "0 means R0"
   is backed by two addons; "this is the R number" is not. Compare it with the box's R before showing it as R.
   The pattern itself is `mov [global], esi; add esi, imm32; push esi; call`, so the offset is the start of a
   member object inside the zone struct, and the uint32 read is that member's first field. S, if it is there,
   is a guess until the probe shows it.

Unverified in game; nothing here was run.

## Status opening the native Profile (other helper's bug)
XIUI+ does not show a fix. It treats `menuwind`, `statcom ` and `statcom2` as menus where the game owns input
(`native_menu_controller.cpp:94-99`, NativeInputOwner), and lists `persona `, `joblevel`, `profile `,
`btlskill`, `mgcskill`, `trdskill`, `masterle` as Status windows (`native_menu_windows.hpp:108-114`). So in
XIUI+ the game's own Status submenus open as normal; it does not block them.
