# Commands

[← Back to the README](../README.md)

`/goomui` and `/gui` are the same command. Anything not listed prints the list in game.

## General

| Command | Does |
|---|---|
| `/goomui` | settings window |
| `/goomui look` | current colour preset and bar look |
| `/goomui bug` | report a bug: keeps this moment, you say what happened, Send. No GitHub account or email (also the bug in Settings' header) |
| `/goomui look next\|prev\|<preset>` | colour preset |
| `/goomui look shape soft\|flat\|glass` | bar shape |
| `/goomui look texture none\|segmented\|striped\|quarters\|scanline\|fade` | bar texture |
| `/goomui look frame [on\|off]` | bar frame (no word flips it) |
| `/goomui look panel tinted\|dark\|clear\|framed` | panel backgrounds |
| `/goomui look opacity <0.25-2>` | panel opacity |
| `/goomui look set <preset> <shape> <texture> <frame on\|off> <panel> <opacity>` | all at once (what *Apply to all* sends) |
| `/goomui scale <0.5-3>` | UI scale: text and sizes of every goomui window (small / high-DPI screens) |
| `/goomui applyall` | copy this character's settings (every page but Hotbars, positions too) over every other character folder; logged-in boxes reload via `/mss /goomui reloadcfg` (MultiSend). To copy to only some characters, or only some parts: Settings > All characters (tick them; Hotbars > All characters uses the same ticks) |
| `/goomui starter` | the starter settings in use (file, the screen it was saved on, the scale on this screen) |
| `/goomui starter save` | save this character's settings as the starter: `config/addons/goomui/starter.lua` ([details](settings.md#starter-settings)) |
| `/goomui starter apply` | put the starter on this character (old files kept in its `backup` folder) |

## Party list

| Command | Does |
|---|---|
| `/goomui setup` | drag boxes + list options; again (or *Save + close*) saves |
| `/goomui lowfi` | text-only mode for this character |
| `/goomui crew` | crew link: receive port, boxes seen |
| `/goomui bt` | (dev / alpha builds only) buff timers: learned lengths, tracked gains per member (`?` = unknown, `*` = caster seen) |
| `/goomui tdebug` | (dev / alpha builds only) target / sub-target values per party row (for a missing `>` / highlight) |
| `/goomui tinfo` | (dev / alpha builds only) what the target bar reads for your current target and sub-target (for a target it does not show) |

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
| `/goomui map edges map\|off` | grid edge: the map's own border / none |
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
| `/goomui hb lib` | bind window: actions on the left (hover for details), the picked slot on the right (lines, target, label, icon, key, layer); click a slot, then an action, or drag an action onto any slot; Spells has a Type filter (trusts hidden by default); shared macros |
| `/goomui hb keys` | keybinds of a bar: set (press the keys), none, default; red = two goomui slots on one key, amber = bound in Ashita by something else |
| `/goomui hb stop` | stop running macros (with *Interrupt* on, a new macro stops the one running) |
| `/goomui hb undo` | put back the slots and macros from before the last change (30 steps; also in the slot menu, the bind window and the Hotbars page) |
| `/goomui hb pal <bar id\|name> next\|prev\|last\|<palette>` | change palette |
| `/goomui hb import thotbar\|tcrossbar` | this character's tHotBar / tCrossBar bindings (Thorny) onto goomui's slots: all jobs, each job, each palette (made when missing); tHotBar keys onto the goomui slot with the same key, tCrossBar onto the first crossbar (same combos and buttons); replaces what was there (one undo step). Also buttons on the Hotbars page |
| `/goomui hb <bar id> <slot>` | press a slot |

Right-click a slot: bind, set key, clear, test (run it), undo. Hover a slot: cost, cast / recast, why it is greyed, its lines, key and layer. Shift-drag a slot onto another (a plain drag while /goomui is open): move / swap (Ctrl at the drop: copy); drop it away from every bar: clear. Layers, first found wins: pet out > palette > job > all jobs.
Controller: bind mode (hold both combo buttons and both palette buttons 1 s, or the checkbox in the bind window); combo + button picks that slot, dpad / confirm / cancel / tab drive the list; a prompt over the crossbar says which button does what.

Crossbar setup (as tCrossBar, Thorny):
1. `/goomui` > **Hotbars** > **Add crossbar** (a new character has only a 4 x 10 keyboard bar).
2. Open the crossbar's entry: **Controller**: *Xbox (XInput)* for most XInput pads, *DualSense / DirectInput* for most DirectInput pads, *Switch Pro* or *Stadia* for those. Only the first crossbar that is on takes the controller.
3. **Buttons**: remap any control (combo left / right, palette, the 8 slots, the bind-mode library buttons); *Defaults* puts them back.
4. Hold L2 or R2 (or both, or double tap) and press a dpad or face button. L2 + L1 / R2 + R1: previous / next palette. *When idle*: show, dim or hide the crossbar while no trigger is held.
5. Bind: hold L2 + R2 + L1 + R1 for 1 s (*Bind mode hold*), then a combo + button opens the bind window for that slot; or drag actions on with the mouse.
6. Optional: *Replace the game's macros* hides the game's Ctrl / Alt and controller macro bars (the Ctrl / Alt 1-0 keys goomui does not use then do nothing). Turn this or XIUI's macro bar hiding off, not both.

Greyed (never crossed out) while it cannot be used now: not learned, not on these jobs at this level (job point spells: points spent on the main job), its needed buff down (Addendum, Tabula Rasa, Elemental Seal, Unbridled), a status effect blocking it (silence / mute / Omerta: magic; amnesia / impairment: abilities and weapon skills; sleep, stun, petrification, terror, charm, KO: everything), or its cost unmet: MP after Light / Dark Arts, Addenda, Penury / Parsimony, Manafont / Manawell (as tHotBar), ninjutsu tools, finishing moves, runes, Angon / Tomahawk, TP. Charge abilities (Stratagems, Quick Draw, Ready) show the charges left and stay usable while one is. Bars hide during cutscenes / NPC dialogue and while the game's interface is hidden (*Hide in cutscenes*).

GoomSwap modes: the bind window's *GoomSwap* list (Yours: the modes this job has now) puts a mode command on a slot (`/mset`, `/wm`, `/def`, `/dt` ...: no word = next value / on-off). The slot shows the mode's name and its value now, lit while on or changed from its load value; read from GoomSwap's HUD file, greyed without GoomSwap. Any slot whose single line is one of those commands (e.g. `/mset acc`) shows the same.

GoomSwap's app (GoomSwap.exe, **Hotbars** on its top strip) edits these bars outside the game: drag actions onto slots there. goomui checks `hotbar.lua` every 2 s and loads a changed file again (chat says so); `/goomui hb undo` puts back the slots from before. A file that does not read whole (still being written) is left until it does. A change made in game before goomui saw the app's is merged with it (each side keeps what only it changed; a slot both changed keeps the game's).

Skillchain hints also show on spells while their boost is up: SCH elemental and helix spells with Immanence, blue magic physical spells (and helix II) with Chain Affinity or Azure Lore (tHotBar's lists); such a spell, seen from anyone, opens a chain for the hints too. Wild Flourish, Konzen-ittai and your own Weapon Bash in Ignominy Gauntlets +2 / +3 / +4 (Chainbound) ready the mob too: weapon skills show the skillchain they would close 2 s on (LandSandBoat's rules).

Out of combat (a keyboard bar's settings): show, dim or hide it while you are not engaged; its keys work either way.

Palette follows weapon (a bar's setting, Hotbars page): when your main weapon changes type, that bar takes the palette you ticked that weapon type on (the For: row under the palette name, any palette name), else the one named after it (Sword, Dagger, Great Katana or GK, Great Sword or GS, Great Axe or GA, Polearm, Scythe, Katana, Axe, Club, Staff, Hand-to-Hand or H2H, also with no weapon); with neither it stays as it is.

Burst hints (Hotbars page, on by default): after a skillchain on your target, spells of its elements that burst (elemental, dark, divine magic, elemental ninjutsu; blue magic with Burst Affinity; Cure I-VI on an undead target, from LandSandBoat's undead names in modules/undead.lua) and that you can cast now get a pulsing border in the element's colour, the 10 s burst window draining along the bottom (the window as the target panel's skillchain chip, modules/mobmarks.lua).

Badges: the tier (II, IV, G = Geo-, I = Indi-) bottom right; bottom left what tells same-picture actions apart: a stat or status (STR, ACC, SLP, PSN ...) and a dot in the element's colour (storms, carols, threnodies, helixes, spirits, maneuvers, shots, spikes, Bar- / En- spells, runes). Item pictures are drawn at a whole-number size (sharp). `/ra`, `/range`, `/shoot` lines use `misc/ra.png`.

Icons: `scripts/refine_icons.py <pack resources folder> <out folder>` (Python + Pillow + numpy) turns a tHotBar-style pack (96 px tiles with the name baked in) into square 64 px art-only icons: name strip and tier chip removed (goomui draws the tier as a badge), the whole art shown, relic / SP borders kept; old 64 px pictures with a numeral in the corner get it painted out. Put the out folder's `abilities`, `spells`, `weaponskills`, `misc`, `skillchains` in `Ashita/config/addons/goomui/icons/` (a zip holding `goomui/icons/...` extracts straight into `Ashita/config/addons/`). The Hotbars page says whether icons are found and whether they are the refined set. goomui ships its own set (icons-2, refined 64 px) in `assets/icons/`: used when `Ashita/config/addons/goomui/icons/` has none, and for any file a set there lacks.

## Einherjar

In Hazhalm Testing Grounds, near the Entry Gate (5 yalms, or target it). Every box with goomui takes a Glowing Lamp
trade from an alliance member by itself.

| Command | |
|---|---|
| `/ejenter <chamber>` | reserve it with the Smoldering Lamp (`ort`, or 1-9), hand a Glowing Lamp to every alliance member within 6 yalms, enter; your boxes: `/mso /ejenter` |
| `/ejenter` | enter the chamber on your Glowing Lamp |
| `/ejlamps` | hand lamps again, only to those this reservation has not given one; then you and your boxes enter |
| `/ejexit` | drop the Glowing Lamp, which takes you out |

## Battle log

On when Settings > Battle log > Use the battle log is ticked (unload the simplelog addon).

| Command | |
|---|---|
| `/bmod` | opens Settings > Battle log |

## RoE

On when Settings > RoE > Use RoE profiles is ticked (unload the roe addon). Progress is the game's points, read when
the game sends the list (open Records of Eminence once after login).

| Command | |
|---|---|
| `/roe` | open the RoE page |
| `/roe add <id or name>` / `/roe rem <id or name>` | set / remove one |
| `/roe addall <words>` / `/roe remall <words>` | every objective with all those words (10 at most) |
| `/roe save <profile>` / `/roe set <profile>` | save what is set / set a profile (making room as its options say) |
| `/roe setids <id> [id ...]` | set these objectives (sent to your other characters by Set on all, through MultiSend) |
| `/roe unset [profile]` | remove a profile's objectives, or those with no progress |
| `/roe list` / `/roe status` | profile names / what is set |
| `/roe settings <clear\|clearprogress\|clearall> [on\|off]` | the options for setting a profile |
| `/roe blacklist <add\|remove> <id>` | keep list: never removed by clearing |
