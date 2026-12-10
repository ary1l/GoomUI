# Commands

[← Back to the README](../README.md)

`/goomui` and `/gui` are the same command. Anything not listed prints the list in game.

## General

| Command | Does |
|---|---|
| `/goomui` | settings window |
| `/goomui look` | current colour preset and bar look |
| `/goomui look next\|prev\|<preset>` | colour preset |
| `/goomui look shape soft\|flat\|glass` | bar shape |
| `/goomui look texture none\|segmented\|striped\|quarters\|scanline\|fade` | bar texture |
| `/goomui look frame [on\|off]` | bar frame (no word flips it) |
| `/goomui look panel tinted\|dark\|clear\|framed` | panel backgrounds |
| `/goomui look opacity <0.25-2>` | panel opacity |
| `/goomui look set <preset> <shape> <texture> <frame on\|off> <panel> <opacity>` | all at once (what *Apply to all* sends) |
| `/goomui scale <0.5-3>` | UI scale: text and sizes of every goomui window (small / high-DPI screens) |
| `/goomui applyall` | copy **all** this character's settings (every page + positions) over every other character folder; logged-in boxes reload via `/mss /goomui reloadcfg` (MultiSend) |
| `/goomui starter` | the starter settings in use (file, the screen it was saved on, the scale on this screen) |
| `/goomui starter save` | save this character's settings as the starter: `config/addons/goomui/starter.lua` ([details](settings.md#starter-settings)) |
| `/goomui starter apply` | put the starter on this character (old files kept in its `backup` folder) |

## Party list

| Command | Does |
|---|---|
| `/goomui setup` | drag boxes + list options; again (or *Save + close*) saves |
| `/goomui lowfi` | text-only mode for this character |
| `/goomui crew` | crew link: receive port, boxes seen |
| `/goomui bt` | buff timers: learned lengths, tracked gains per member (`?` = unknown, `*` = caster seen) |
| `/goomui perf [seconds]` | times every goomui piece for 10 s (2-60): goomui's whole frame, each draw piece and the party list's update and sprites (average and longest), packets handled; then Lua memory allocated per second (1 s, collector stopped). Send the lines with a slowness report |
| `/goomui tdebug` | target / sub-target values per party row (for a missing `>` / highlight) |
| `/goomui tinfo` | what the target bar reads for your current target and sub-target (for a target it does not show) |

## Sortie radar

| Command | Does |
|---|---|
| `/goomui sortie` | Sortie radar on / off (also Target bar page) |
| `/goomui sortie on\|off` | the same, explicit |
| `/goomui sortie <A-H\|boss>` | set the sector by hand (the warps set it on their own) |
| `/goomui sortie index <A-H> <nm\|bitzer> <n>` | this character's index for that NM / Bitzer (Bitzer: E-H) |
| `/goomui sortie index <A-H> <nm\|bitzer> reset` | back to the built-in index |

## Minimap (test build)

| Command | Does |
|---|---|
| `/goomui map` | minimap on / off (also Settings > Minimap) |
| `/goomui map on\|off` | the same, explicit |
| `/goomui map zoom <1-8>` | zoom for this zone (the mouse wheel over the map does the same) |
| `/goomui map size <120-600>` | view size, px |
| `/goomui map edges labels\|map\|off` | grid edge: letters and numbers at the sides / the map's own border / none |
| `/goomui map floors on\|off` | ask the game which floor you are on (zones with several maps) |
| `/goomui map drawn on\|off` | draw the floor from the zone's mesh where the client has no map |
| `/goomui map art on\|off` | Remapster's full colour art for the older 8-bit maps |
| `/goomui map sheol on\|off` | Odyssey's Sheol A / B / C: sheolhelper's floor pictures |
| `/goomui map lock` | lock / unlock dragging |
| `/goomui map reload` | load the map images again (after changing a pack or your own images) |
| `/goomui map info` | what was found for this zone: maps, floor, files |

## Treasure pool

| Command | Does |
|---|---|
| `/goomui pool` | treasure pool on / off (also Target bar page) |
| `/goomui pool open` | show / hide the window (same as clicking the summary) |
| `/goomui pool dock` | summary by the party list on / off (off: the window alone) |
| `/goomui pool demo` | sample items, to place it (drag the window; buttons send nothing in the demo) |
| `/goomui pool mine` | lot every item this character has not passed; your other characters pass them once the lot lands (MultiSend) |
| `/goomui pool mine <item>` | the same, for items whose name contains `<item>` |
| `/goomui pool mine on\|off` | every lot on this character (game menu or pool window) does that (also Target bar page) |
| `/goomui pool passfor ...` | internal: what the lotting character's `/mso` runs on the others |

## Rings and GEO

| Command | Does |
|---|---|
| `/goomui ring` | ring status |
| `/goomui ring on\|off\|arrow\|runes\|fade\|flip` | toggles |
| `/goomui ring scale <n>` \| `slices <n>` | size / smoothness |
| `/goomui ring range on\|off\|geo\|hitbox` | range fill toggles |
| `/goomui ring range base <n>` \| `fill <n>` | range in yalms / fill strength |
| `/goomui geo [on\|off\|buffs\|cure\|bubble\|clear]` | GEO bubble rings |
| `/goomui geo radius\|cap\|scan\|slices <n>` | bubble radius, max rings, scan radius, slices |

## Target cursor

| Command | Does |
|---|---|
| `/goomui cursor [on\|off]` | target cursor (no word: toggle) |
| `/goomui cursor style gem\|flat\|hollow\|crystal` | style |
| `/goomui cursor color\|sub <colour>` | cursor / sub-target colour (`white`, `kind`, `mp`, `tp`, ...; a wrong name lists them) |
| `/goomui cursor size <n>` | 0.5-3 |
| `/goomui cursor lift <px>` | how much higher over players, 0-40 (clears their master level stars) |
| `/goomui cursor float\|spin [on\|off]` | drift up and down / turn the crystal (no word: toggle) |
| `/goomui cursor set <on\|off> <style> <colour> <sub> <size> <float> <spin> [lift]` | all at once (what *Apply to all* sends) |

## AAEV

| Command | Does |
|---|---|
| `/goomui aaev on\|off` | enable / disable (off = no packet parsing) |
| `/goomui aaev` | show / hide the chart |
| `/goomui aaev show\|hide` | force shown / hidden |
| `/goomui aaev demo` | sample data |
| `/goomui aaev lock\|unlock` | drag charts (Free position; under chat / under bar follow their spot) |
| `/goomui aaev simple\|full` | uniform squares / damage-scaled bars |
| `/goomui aaev bars <n>` | bars kept |
| `/goomui aaev delay <n>` \| `autohide` \| `always` | hiding after disengage |
| `/goomui aaev zone` \| `zonereset` | zone accuracy / reset it |
| `/goomui aaev config` \| `reload` \| `help` | settings page / reload settings / help |

## Hotbars

| Command | Does |
|---|---|
| `/goomui hb lib` | bind window: actions on the left (hover for details), the picked slot on the right (lines, target, label, icon, key, layer); click a slot, then an action, or drag an action onto any slot; shared macros |
| `/goomui hb keys` | keybinds of a bar: set (press the keys), none, default; red = two goomui slots on one key, amber = bound in Ashita by something else |
| `/goomui hb stop` | stop running macros (with *Interrupt* on, a new macro stops the one running) |
| `/goomui hb pal <bar id\|name> next\|prev\|last\|<palette>` | change palette |
| `/goomui hb <bar id> <slot>` | press a slot |

Right-click a slot: bind, set key, clear. Shift-drag a slot onto another: move / swap (Ctrl at the drop: copy); drop it away from every bar: clear. Layers, first found wins: pet out > palette > job > all jobs.
Controller: bind mode (hold both combo buttons and both palette buttons 1 s, or the checkbox in the bind window); combo + button picks that slot, dpad / confirm / cancel / tab drive the list; a prompt over the crossbar says which button does what.

Icons: `scripts/refine_icons.py <pack resources folder> <out folder>` (Python + Pillow) turns a tHotBar-style pack (96 px tiles with the name baked in) into square 64 px art-only icons: name strip and tier chip removed (goomui draws the tier, e.g. II / G, as a badge), the whole art shown, relic / SP borders kept. Copy the out folder's `abilities`, `spells`, `weaponskills`, `misc`, `skillchains` into `Ashita/config/addons/goomui/icons/`.
