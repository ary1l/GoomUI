# goomui

One HUD for FFXI on **Ashita v4**: party list, target bar, treasure pool, ground rings, target cursor, GEO bubbles
and an auto-attack chart, in one look, saved per character.

![In game: target bar, AAEV strip under the chat log, party list, GEO bubble and member rings; the bar at the top is GoomSwap's (names pixelated)](docs/goomui.png)

## Features

- **Party list** ([details](docs/party.md)): party + two alliances. HP / MP / TP bars, job colours, leader star,
  quartermaster frame, distance with range dimming, buffs in game order with debuffs framed. Hover a row: that box's
  recasts (goomui on each box, localhost UDP); hover a buff: time left (exact for you and your boxes, estimated for
  others). Low-fi text-only mode.
- **Target bar** ([details](docs/bar.md)): target, sub-target and pet HP, distance, height; tint and stripe by
  target kind; the mob's debuffs with timers; Treasure Hunter (your tag, proc level) and the skillchain burst window
  on the mob; the last Absorb-TP (TP drained, time since, weapon skills on the mob since); Odyssey resistances on
  Nostos / Agon mobs (sheolhelper's table); cast, item and job ability
  bars; menu recast panel (cost, recast, Stratagem / Quick Draw / Ready charges).
- **Treasure pool:** a one-line summary by the party list, click for the window: items, time left, every lot (high
  to low), passes, who still has to act, which of your boxes can't receive it (full, Rare held); lot / pass (all).
  `/goomui pool mine`: lot on one character and your others pass (MultiSend).
- **Sortie radar** ([details](docs/bar.md#sortie-radar)): in Outer Ra'Kaznar, the sector's NM and Bitzer:
  distance, direction, position. Appears in Sortie, gone when you leave.
- **Minimap** (test build, [details](docs/minimap.md)): the zone's map (Remapster through XIPivot when you use it;
  Remapster's full colour art shipped for the older zones whose maps are 8-bit) with dots; Odyssey's Sheol A / B / C
  floors on sheolhelper's pictures, lined up with the zone; Dynamis [D] on its original city's map; wheel zoom kept per
  zone and per character; grid letters and numbers at the view's sides.
- **Rings and cursor** ([details](docs/ring.md)): ground rings under target and sub-target with facing arrow and
  range fill; a target cursor over the head; GEO bubble rings (luopan, Indi, Entrust) and the mobs or members inside.
- **AAEV** ([details](docs/aaev.md)): auto-attack chart under the chat log or docked under the target bar:
  per-round bars, last round, accuracy, crit, DA / TA / QA, weapon skills, TH; pet chart. Off by default
  (`/goomui aaev on`); the shipped starter turns it on.
- **Chat log:** SimpleLog (Byrth's Battlemod, ported to Ashita by Spike2D, MIT: `modules/chatlog/LICENSE`), sped up,
  inside goomui: battle messages condensed to one line, filters and colours. Off by default: `/gui` > Chat log
  (unload the simplelog addon first); its Messages, Filters and Colours pages are under it (`/slog` opens them). Settings per character, the first time
  brought over from SimpleLog's, and copied to others with goomui's Copy settings.
- **Einherjar** (Hazhalm Testing Grounds): `/ejenter <chamber>` reserves with the Smoldering Lamp, hands a Glowing
  Lamp to every alliance member within 6 yalms and enters (others: `/mso /ejenter`); `/ejenter`, `/ejlamps`,
  `/ejexit`. Each box takes a lamp trade from the alliance by itself. Unload a standalone einherjar addon.
- **RoE:** the roe addon (Cair, ported by Commandobill, MIT; names from Thorny) inside goomui: Records of Eminence
  profiles, a keep list, find and set by name. Off by default: `/gui` > RoE (unload the roe addon first); `/roe` as
  before. Per character; the first time, the roe addon's profiles are brought over.
- **Look** ([details](docs/settings.md)): 30 colour presets, bar shape × texture × frame, panel style and opacity,
  UI scale 0.5–3. Hides the game's own party, alliance and target frames and its spell cost box on request.
- **Settings:** per character; imported once from targethud, targetbar, targetring and AAEV. *Apply to all* copies
  them to every character (MultiSend reloads logged-in boxes). A shipped `starter.lua` (one player's settings,
  `/goomui starter save`) is what new characters start with, scaled to each screen ([details](docs/settings.md#starter-settings)).
- **Hotbars:** icon set in `assets/icons` (a set of your own in `config/addons/goomui/icons` comes first).
- **Pictures (`assets/`):** the minimap art, Sheol floors and icons are kept apart from the code, on this repository's `assets` branch, so an update is a small download. GoomSwap's app puts them in `addons/goomui/assets/` (only when they change); without the app, download the [assets branch zip](https://github.com/ary1l/goomui/archive/refs/heads/assets.zip) and put its `assets` folder in `addons/goomui/`.
- **GoomSwap** (optional, each works without the other): its bar follows goomui's colour preset; job colours are
  shared; hovering a box's party row shows its GoomSwap weapon and modes; GoomSwap's `/th` shows your TH tag.

## Install

1. Unload `targethud` (old goomui), `customtarget` (goomui draws the cursor) and any other party list addon.
2. This repository into `Ashita/addons/goomui/` (folder name `goomui`; keep `libs/gdifonts`).
3. `/addon load goomui`, then `/goomui` (or `/gui`) for the settings window. Hover (?) for what an option does.
   A new character starts with the shipped starter settings, scaled to your screen: one player's layout and options
   (AAEV on; the game's party and alliance lists, target frame, status icons and spell cost box hidden). A character
   that already has goomui settings keeps them until `/goomui starter apply`.

Updates: GoomSwap's app (GoomSwap.exe) updates goomui from its [releases](https://github.com/ary1l/goomui/releases)
(**Update** on its strip; the old files kept in `config/addons/goomui/backup/`) and reloads it in game. Without the
app: download the newest release and copy it over `addons/goomui/`. Maintainers: a release is made when `goomui.lua`'s
`addon.version` changes on main (`.github/workflows/release.yml`). goomui and GoomSwap share one version: bump both together (`check.yml` warns when they differ).

Party lists: *Move lists* on the Party list page (or `/goomui setup`), drag, again to save. Target bar: uncheck
*Lock position*, drag, lock again; a docked AAEV chart follows it.

## Commands

| Command | Does |
|---|---|
| `/goomui setup` | drag the party lists; again = save |
| `/goomui lowfi` | text-only party list (this character) |
| `/goomui look next\|prev\|<preset>` | colour preset |
| `/goomui scale <0.5-3>` | UI scale |
| `/goomui ring\|cursor\|geo on\|off` | target rings / cursor / GEO bubbles |
| `/goomui aaev on\|off\|demo` | auto-attack chart |
| `/goomui pool [demo\|open\|dock\|mine]` | treasure pool |
| `/goomui sortie [on\|off]` | Sortie radar |
| `/goomui map [on\|off\|info]` | minimap |
| `/goomui applyall` | this character's settings to every character |
| `/goomui starter [save\|apply]` | starter settings: show / save this character's / put on this character |

[All commands](docs/commands.md) · [Settings and files](docs/settings.md)

## Troubleshooting

| Problem | Check |
|---|---|
| Unloads with an error | line number off? An old file is still in `addons/goomui/` |
| Unloads with `EXCEPTION_ACCESS_VIOLATION` | `/addon load goomui` prints the step that crashed: report it |
| "... off until reload" | only that part stopped; report the lines printed with it |
| `Rings skipped a frame` | rings stay on (3 failed frames in a row turn them off); report the line |
| Two party lists / none | unload the other party list addon / `/goomui setup` (*Hide solo* hides it solo) |
| Bar or chart over other UI | move the bar; the chart follows. Tiny AAEV text: widen the bar or drop cells |

## Credits

Party: Tylas (XivParty, MIT), Tirem (Ashita port; hide-UI signatures with Velyn). Target bar: aryl (targetbar).
Rings: Broguypal (targetring). Sortie radar: Psyn (sortieradar). Minimap: XIUI+ (Team-XIUI, GPL-3.0-or-later) research; map art Remapster (AkadenTK, CC BY-SA 4.0: the full colour maps shipped in `assets/minimap`, see NOTICES.txt there); drawn maps: Xenonsmurf's FFXI Navmesh Builder (GPL-3.0, after Vulture's dat.cs); Sheol floor pictures: Marian Arlt (sheolhelper, BSD-3-Clause: `assets/sheol`, see NOTICES.txt there), placed with LandSandBoat's zone meshes (InoUno's ximeshes). Cursor placement: Jyouya (customtarget). AAEV: darkewaffle. atom0s: XiPackets,
Ashita SDK, recast / equipmon / crosshair / hideparty / status icon patterns. Status icon hiding: Heals (statustimers). Thorny: gdifonts, LuAshitacast lookups, AbsorbMonitor
(Absorb-TP row). Spell cost box slot: CowXIUI (cowrevenge), UIBegone (DragoHorse) research. Odyssey resistances:
Marian Arlt / Deridjian (sheolhelper, BSD-3-Clause; data and notice in `modules/sheol.lua`).
`modules/debuffs.lua`, `mobdebuff.lua`, `mobdebuff_data.lua`: XIUI (GPL-3.0; from mousseng's XITools).
