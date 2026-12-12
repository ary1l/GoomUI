# goomui

One HUD for FFXI on **Ashita v4**: party list, target bar, treasure pool, ground rings, target cursor, GEO bubbles
and an auto-attack chart, in one look, saved per character.

![In game: target bar, AAEV strip under the chat log, party list, GEO bubble and member rings; the bar at the top is GoomSwap's (names pixelated)](docs/goomui.png)

## Features

- **Party list** ([details](docs/party.md)): party and two alliances; HP / MP / TP, job colours, leader and
  quartermaster marks, distance, buffs with debuffs framed. Hover a row for that box's recasts, a buff for its time
  left. Text-only mode.
- **Target bar** ([details](docs/bar.md)): target, sub-target and pet HP, distance, height; the mob's debuffs with
  timers; TH tag and level; skillchain burst window; last Absorb-TP; Odyssey resistances; cast / item / ability bars;
  menu recast panel with charges.
- **Treasure pool:** summary by the party list, click for lots, passes and who still has to act; lot or pass all.
  `/goomui pool mine` lots on one character, your others pass.
- **Sortie radar** ([details](docs/bar.md#sortie-radar)): the sector's NM and Bitzer: distance, direction, position.
- **Minimap** (test, [details](docs/minimap.md)): the zone map with dots; Remapster art, Sheol floors, Dynamis [D].
- **Rings and cursor** ([details](docs/ring.md)): ground rings under target and sub-target, a cursor over its head,
  GEO bubbles and who is inside.
- **AAEV** ([details](docs/aaev.md)): auto-attack chart: per round, accuracy, crit, DA / TA / QA, WS, TH; pet chart.
- **Hotbars** ([details](docs/hotbars.md)): keyboard bars with icons, recasts and skillchain / burst hints; edited in game or in GoomSuite.exe.
- **Battle log:** SimpleLog (Battlemod) inside goomui: battle lines condensed, filters and colours (Settings > Battle log, `/bmod`).
- **RoE:** Records of Eminence profiles, keep list, find by name (Settings > RoE, `/roe`).
- **Vanish:** hide other players' models on your screen, by blacklist or whitelist (Settings > Vanish, `/vanish`).
- **Autojoin:** join or decline party invites by name, or for anyone (Settings > Autojoin, `/autojoin`).
- **Tourist:** a picture of the zone you're going to while it loads (Settings > Tourist, `/tourist`).
- **Hivemind:** tells and linkshell lines shared between your characters on this PC (Settings > Hivemind, `/hm`).
- **Job Change:** /jc war/nin at a moogle (Mog House or the outpost towns' nomad moogles), no menu (Settings > Job Change).
- **ZoneLines:** zone exits, portals, NPC warps, ship times and conquest crests in the world and on /map, set up on its own page (Settings > ZoneLines, or /zl).
- **Einherjar:** `/ejenter <chamber>` reserves, hands every alliance member a lamp and enters; each box takes lamp
  trades by itself. Also `/ejenter`, `/ejlamps`, `/ejexit`.
- **Look** ([details](docs/settings.md)): 30 colour presets, bar shape × texture × frame, panels, UI scale 0.5–3;
  can hide the game's party, alliance and target frames.
- **Settings:** per character; *Apply to all* copies them to every character. New characters start from the shipped
  `starter.lua`, scaled to the screen ([details](docs/settings.md#starter-settings)).
- **GoomSwap** (optional): shared colours and job colours; a box's weapon and modes on hover; `/th` shows your TH tag.

Battle log, RoE, Vanish, Autojoin, Tourist, Hivemind and AAEV are off until turned on in Settings. Unload simplelog, roe, vanish, autojoin, tourist, hivemind, einherjar, targethud and
customtarget if you had them: goomui does their jobs.

## Install

1. Put this repository in `Ashita/addons/goomui/` (keep `libs/gdifonts`).
2. `/addon load goomui`, then `/goomui` (or `/gui`) for Settings. Hover an option to see what it does.
3. Pictures (map art, Sheol floors, icons) come from the `assets` branch: GoomSuite.exe puts them in
   `addons/goomui/assets/`; without it, take the [assets zip](https://github.com/ary1l/goomui/archive/refs/heads/assets.zip).

Updates: GoomSuite.exe (from [GoomSwap](https://github.com/ary1l/goomswap)) installs new
[releases](https://github.com/ary1l/goomui/releases), keeps the old files in `config/addons/goomui/backup/` and
reloads goomui. Without it, copy the newest release over `addons/goomui/`.

Moving things: Party list page > *Move lists* (or `/goomui setup`); Target bar > untick *Lock position*.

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

**Report a bug:** `/goomui bug`, or the bug at the right of Settings' header. Say what happened, press **Send report to
dev**. Sent: goomui's version, zone and job, what's on, look and scale, errors since load (**What gets sent** shows it).
No character names, GitHub account or email.

## Credits

- **Party list:** Tylas (XivParty, MIT); Tirem (Ashita port; hide-UI signatures with Velyn)
- **Target bar:** aryl (targetbar). **Rings:** Broguypal (targetring). **Cursor:** Jyouya (customtarget)
- **Sortie radar:** Psyn (sortieradar). **AAEV:** darkewaffle
- **Minimap:** XIUI+ (Team-XIUI, GPL-3.0-or-later) research; map art Remapster (AkadenTK, CC BY-SA 4.0:
  `assets/minimap`, see NOTICES.txt there); drawn maps: Xenonsmurf's FFXI Navmesh Builder (GPL-3.0, after Vulture's dat.cs)
- **Sheol / Odyssey:** Marian Arlt, Deridjian (sheolhelper, BSD-3-Clause): floor pictures (`assets/sheol`, see NOTICES.txt
  there), placed with LandSandBoat's zone meshes (InoUno's ximeshes); resistances (data and notice in `modules/sheol.lua`)
- **Debuffs:** XIUI (GPL-3.0; from mousseng's XITools): `modules/debuffs.lua`, `mobdebuff.lua`, `mobdebuff_data.lua`
- **Battle log:** Byrth (Battlemod), Spike2D (SimpleLog, MIT: `modules/chatlog/LICENSE`)
- **RoE:** Cair, Commandobill (roe, MIT); Thorny (objective names)
- **Vanish:** Broguypal (vanish, BSD-3-Clause; notice in `modules/vanish.lua`)
- **Hivemind:** Broguypal (hivemind, BSD-3-Clause; notice in `modules/hivemind.lua`)
- **Job Change:** Sammeh and Akaden (Windower JobChange, BSD; notice in `modules/jobchange.lua`), ported to Ashita
- **ZoneLines:** SQLCommit (zonelines, MIT, `modules/zl/LICENSE`); its labels use Thorny's gdifonts (`modules/zl/gdifonts`)
- **Tourist:** Bryenne [Sylph] (tourist; zoning lookup by Kenshi), ported with her permission; its data files keep their own terms (`modules/tourist_zonelines.lua`, `modules/tourist_subtitles.lua`)
- **Status icons:** Heals (statustimers). **Spell cost box:** CowXIUI (cowrevenge), UIBegone (DragoHorse) research
- **Ashita:** atom0s (XiPackets, SDK; recast, equipmon, crosshair, hideparty, status icon patterns); Thorny (gdifonts,
  LuAshitacast lookups, AbsorbMonitor for the Absorb-TP row)
