# MeebUI

One HUD for FFXI on **Ashita v4**: party list, target bar, treasure pool, ground rings, target cursor, GEO bubbles
and an auto-attack chart, in one look, saved per character.

![In game: target bar, AAEV strip under the chat log, party list, GEO bubble and member rings; the bar at the top is MeebSwap's (names pixelated)](docs/meebui.png)

## Features

- **Party list** ([details](docs/party.md)): party and two alliances; HP / MP / TP, job colours, distance, buffs with
  debuffs framed. Hover a row for its recasts. Text-only mode.
- **Target bar** ([details](docs/bar.md)): target, sub-target and pet; the mob's debuffs with timers; TH; skillchain
  burst window; Odyssey resistances; cast and recast bars.
- **Treasure pool:** summary by the party list, click for lots; `/meebui pool mine` lots here, your others pass.
- **Sortie radar** ([details](docs/bar.md#sortie-radar)), **Minimap** ([details](docs/minimap.md)).
- **Rings, cursor, GEO bubbles** ([details](docs/ring.md)) and **AAEV**, an auto-attack chart ([details](docs/aaev.md)).
- **Hotbars** ([details](docs/hotbars.md)): keyboard and controller bars with recasts and skillchain / burst hints;
  edit in game or in the MeebSuite app.
- **Look** ([details](docs/settings.md)): 30 colour presets, bar shapes and textures, UI scale; can hide the game's
  own frames. Settings are per character; copy them to the characters you pick.

Built in (off until ticked in Settings; Einherjar and Job Change are always on). Unload the old addon if you had it:

| Part | Does | Command | Replaces |
|---|---|---|---|
| Battle log | condensed battle lines, filters, colours | `/bmod` | simplelog |
| RoE | profiles, keep list, find by name | `/roe` | roe |
| Einherjar | lamps handed out, every box enters | `/ejenter`, `/ejlamps`, `/ejexit` | einherjar |
| Vanish | hide other players (blacklist or whitelist) | `/vanish` | vanish |
| Autojoin | join or decline invites | `/autojoin` | autojoin |
| Hivemind | tells and linkshell lines shared between your boxes | `/hm` | hivemind |
| Tourist | the next zone's picture while it loads | `/tourist` | tourist |
| ZoneLines | zone exits, warps, ship times in the world and on /map | `/zl` | zonelines |
| Job Change | change jobs at a moogle, no menu | `/jc war/nin` | jobchange |

Also replaces targethud and customtarget. With MeebSwap: shared job colours, a box's weapon and modes on hover, `/th`.

## Install

1. Put this repository in `Ashita/addons/meebui/` (keep `libs/gdifonts`).
2. `/addon load meebui`, then `/meebui` (or `/mui`) for Settings. Hover an option to see what it does.
3. Pictures (map art, Sheol floors, icons) come from the `assets` branch: GoomSuite.exe puts them in
   `addons/meebui/assets/`; without it, take the [assets zip](https://github.com/ary1l/goomui/archive/refs/heads/assets.zip).

Updates: the MeebSuite app (from [MeebSwap](https://github.com/ary1l/goomswap)) installs new
[releases](https://github.com/ary1l/goomui/releases), keeps the old files in `config/addons/meebui/backup/`, and
reloads MeebUI when you press Reload in game. Tourist's pictures: tick them on the app's Home. Without the app,
copy the newest release over `addons/meebui/`.

Coming from goomui (MeebUI's old name): MeebUI copies your goomui settings (`config/addons/goomui/`) over as it first
loads; the old folders stay. If a startup script or an old app still loads goomui, `goomui.lua` puts MeebUI in
`addons/meebui/`, changes the script's `/addon load goomui` to `/addon load meebui`, and loads MeebUI in its place.
`/meebui carryover` copies the goomui settings over again.

Moving things: Party list page > *Move lists* (or `/meebui setup`); Target bar > untick *Lock position*.

## Commands

| Command | Does |
|---|---|
| `/meebui setup` | drag the party lists; again = save |
| `/meebui lowfi` | text-only party list (this character) |
| `/meebui look next\|prev\|<preset>` | colour preset |
| `/meebui scale <0.5-3>` | UI scale |
| `/meebui ring\|cursor\|geo on\|off` | target rings / cursor / GEO bubbles |
| `/meebui aaev on\|off\|demo` | auto-attack chart |
| `/meebui pool [demo\|open\|dock\|mine]` | treasure pool |
| `/meebui sortie [on\|off]` | Sortie radar |
| `/meebui map [on\|off\|info]` | minimap |
| `/meebui applyall` | this character's settings to every character (or pick some: Look > Copy settings) |
| `/meebui starter [save\|apply]` | starter settings: show / save this character's / put on this character |

[All commands](docs/commands.md) · [Settings and files](docs/settings.md)

## Troubleshooting

| Problem | Check |
|---|---|
| Unloads with an error | line number off? An old file is still in `addons/meebui/` |
| Unloads with `EXCEPTION_ACCESS_VIOLATION` | `/addon load meebui` prints the step that crashed: report it |
| "... off until reload" | only that part stopped; report the lines printed with it |
| `Rings skipped a frame` | rings stay on (3 failed frames in a row turn them off); report the line |
| Two party lists / none | unload the other party list addon / `/meebui setup` (*Hide solo* hides it solo) |
| Bar or chart over other UI | move the bar; the chart follows. Tiny AAEV text: widen the bar or drop cells |

**Report a bug:** `/meebui bug`, or the bug at the right of Settings' header. Say what happened, press **Send report to
dev**. Sent: MeebUI's version, zone and job, what's on, look and scale, errors since load (**What gets sent** shows it).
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
