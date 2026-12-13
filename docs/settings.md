# Settings

[← Back to the README](../README.md)

`/goomui` opens Settings; changes save per character as you make them. Hover a page's name to outline its part on
screen, and hover an option to see what it does. Numbers: type one or use - and +; right-click the box for the default.

The first time on a PC, a short *Welcome* window helps with colours, text size and moving the party list. Delete
`config/addons/goomui/welcome.txt` to see it again.

## Files

Per character, `Ashita/config/addons/goomui/<Name>_<id>/` (before login: `.../goomui/defaults/`):

| File | Module |
|---|---|
| `settings.lua` | party list |
| `bar.lua` | target bar, look, and which parts are on |
| `ring.lua` | rings and GEO |
| `aaev.lua` | AAEV |
| `minimap.lua` | minimap |
| `hotbar.lua` | hotbars |
| `roe.lua` | RoE profiles |
| `vanish.lua` | Vanish |
| `autojoin.lua` | Autojoin |
| `tourist.lua` | Tourist |
| `hivemind.lua` | Hivemind |
| `zonelines.lua` | ZoneLines |
| `chatlog\` | battle log (SimpleLog's files) |

## Starter settings

A new character's files start from goomui's defaults with the **starter** laid over them: one player's own settings,
scaled to your screen. A character that already has its files keeps them.

- **Where:** `Ashita/config/addons/goomui/starter.lua` when there is one, else `starter.lua` in the addon folder
  (shipped with goomui).
- **Make one:** `/goomui starter save` on the character whose settings you want to share. It writes
  `config/addons/goomui/starter.lua`: the screen size, the settings that differ from goomui's defaults, every window
  position and the UI scale. Left out (each character keeps its own): map zooms per zone, the import flags, Sortie
  index fixes, *pool mine*, low-fi mode and the crew port. New characters on that PC start with it at once; to share
  it, put the file in the other player's `addons/goomui` folder.
- **Scaled to your screen:** goomui takes the same share of your screen's height as on the saved screen, and
  windows keep to the side they were on.
- **Use it on a character that has files:** `/goomui starter apply`. Its old files are copied to
  `<Name>_<id>/backup/` first.
- `/goomui starter`: the starter in use, the screen it was saved on and its scale on this screen.

## Imports

Once per character, the first time each file is created:

| Into | Read from (first found) |
|---|---|
| `bar.lua` | `config/addons/targethud/<char>/bar.lua`, else `config/addons/targetbar/<char>/settings.lua` |
| `ring.lua` | `config/addons/targethud/<char>/ring.lua`, else `config/addons/targetring/<char>/settings.lua` |
| `aaev.lua` | `config/addons/targethud/<char>/aaev.lua`, else `addons/aaev/aaev_settings.lua`, `aaev_saved.lua`, `aaev_positions.lua` (also turns AAEV on) |

Only keys that exist in goomui with the same type are copied. The old files are not changed.

## Colour presets

Look page, one button each with a swatch strip:

| Preset | Feel |
|---|---|
| **Vivid** (default) | saturated green HP, blue MP, purple TP, blue rounds |
| **Ember** | amber HP, teal MP, orange rounds |
| **Ocean** | aqua HP, blue MP, teal rounds |
| **Synth** | neon green HP, cyan MP, magenta TP, violet-to-pink rounds |
| **Aurora** | mint HP, blue MP, violet TP, green-cyan-violet rounds |
| **Abyss** | deep: teal HP, indigo MP, magenta TP, blue-to-pink rounds |
| **Moss** | earthy: olive HP, sage MP, tan TP, green rounds |
| **Frost** | ice: white-blue HP, light blue MP, pale blue-to-white rounds |
| **Royal** | gold HP, purple TP, purple-to-gold rounds |
| **Sakura** | pink HP, sky MP, lilac TP, pink rounds |
| **Dusk** | soft: sand HP, sky MP, lavender TP, muted rounds |
| **Citrus** | lime HP, cyan MP, pink TP, lime-to-orange rounds |
| **Nord** | arctic pastels: sage HP, frost blue MP, purple TP |
| **Dracula** | green HP, cyan MP, purple / pink TP |
| **Candy** | pastels: cyan HP, mint MP, pink TP |
| **Toxic** | acid lime HP, deep purple MP, hot pink TP |
| **Retro** | amber CRT: everything amber, low HP red |
| **Matrix** | terminal green: everything green, low HP red |
| **Sunset** | golden HP, purple MP, pink-orange TP, purple-to-gold rounds |
| **Mocha** | coffee browns: latte HP, cream MP, roast TP |
| **Duality** | ice and fire: cyan HP and MP, red-orange TP, blue-to-red rounds |
| **Galaxy** | deep space: lilac HP, violet MP, starlight TP |
| **Vaporwave** | pink HP, cyan MP, violet TP, cyan / mint / violet / pink rounds |
| **Desert** | sand HP, turquoise MP, terracotta TP |
| **Gems** | emerald HP, sapphire MP, ruby TP, gem rounds |
| **Gameboy** | four-shade olive handheld, low HP red |
| **Blood Moon** | silver HP, dusk-blue MP, blood-red TP and rounds |
| **Crystal** | crystal-blue HP; rounds in the elemental crystal colours (ice, wind, earth, lightning, fire) |
| **Mono** | greys; colour only for low HP, TP 3000, crits |
| **Classic** | the old targetbar / goomUI / AAEV colours |

Try them in game without the window: `/goomui look next`, `/goomui look prev`, `/goomui look <preset>`.

Applies to the target, cast and menu bars, the party list and the AAEV chart (AAEV > Layout > *goomui colours* off
keeps AAEV's own).

![The Look page in game: presets with their colours, bar look, panels](look_tab.png)

## Bar look

Look page, *Bar look*: three choices, with any colour preset.

![Texture (rows) x shape (columns), and Soft with a frame](styles.png)

| Choice | Options |
|---|---|
| **Shape** | Soft (default): rounded, light upper band, top highlight, dark bottom edge · Flat: square, plain · Glass: rounded, strong shine on the top half, darker bottom half |
| **Texture** | None · Segmented: 10 blocks · Striped: thin dark ribs · Quarters: marks at 25 / 50 / 75% · Scanline: dark line every 2px · Fade: darkest at the start of the bar, clearing toward the end |
| **Frame** | on: hollow 1px outline in the fill colour, fill inset 2px |

Applies to the target, cast, menu and party bars; the AAEV chart keeps its own bars.

## Panels

Look page, *Panels*: the plates behind the target, cast, JA and menu panels and the AAEV chart.

![Tinted, Dark, Clear, Framed](panels.png)

| Style | Plate |
|---|---|
| **Tinted** (default) | dark plate tinted by target kind |
| **Dark** | one dark plate for every kind |
| **Clear** | faint neutral plate (no kind tint); the kind stripe stays |
| **Framed** | tinted, with a 1px frame in the kind colour |

*Opacity* (0.25 - 2) scales the plate. *Kind stripe* turns the coloured stripe on or off.

### UI scale

*Scale* (0.5 - 3, Look page, or `/goomui scale`) sizes every goomui window and its text. Party lists keep their own
scale on top of it. *1x* resets.

## Shorthand

*Settings > Shorthand* edits the settings file of Thorny's Shorthand plugin. Shorthand stays its own plugin
(`/load shorthand`); this page only edits its file.

- **File:** the one Shorthand loads: `config/Shorthand/<Character>.xml` when there is one, else
  `config/Shorthand/default.xml`. goomui never makes either.
- **Settings:** Shorthand's switches (packet weaponskills, gear check, Impact, Honor March, Aria of Passion, Dispelga,
  debug).
- **Shortcuts:** search by name, command or id; add, change or remove names and commands; add an item, ability, spell
  or weaponskill that is not in the file yet. A *name* is an extra name (`//heal`); a *command* replaces the whole
  typed command (`/castcure Name`).
- **Warnings:** a name or command used for two actions, ids Shorthand turns down, empty values.
- **Save:** the old file goes to `config/addons/goomui/shorthand_backups/` (newest 20 kept), then the file is saved
  and `/shh reload` is sent. Comments, spacing and tags Shorthand doesn't read stay as they are.
