# AAEV (auto-attack chart)

[← Back to the README](../README.md)

Off by default: `/goomui aaev on`. Settings: /goomui, AAEV (pages Display, Layout, Stats (with Weaponskills and Additional effects), Pet).

## Position

AAEV > Layout, *Position*:

| Position | Where |
|---|---|
| **Under chat log** (default) | one line in the gap under the chat log: bars on the left, then every stat cell and the last weaponskill |
| **Under target bar** | flush under the target bar, same x and width, two-row stat grid (move the bar to move both) |
| **Free** | anywhere: `/goomui aaev unlock`, drag, `/goomui aaev lock` |

![The strip under the chat log, in game](aaev_strip.png)

Under chat log: goomui can't read where the chat log is, so place the strip with X, Width, Height and *Gap to screen
bottom* (AAEV > Layout; X and Width -1 = auto, made for the default log at 2560x1080).

Strip cells, packed left with 12px between them: `LAST <dmg> <landed>/<swings>`, `AVG`, `ACC/CRIT` (zone-wide
accuracy / crit rate, e.g. `94/29%`), `MULTI` (DA/TA/QA), `WS <last weaponskill> <dmg>`, then MAX / TH / rounds if turned on.
Text shrinks a little to fit the width (not below 85%); if it still does not fit, cells are dropped in this order:
MAX, rounds, TH, AVG, WS. LAST, ACC/CRIT and MULTI always stay. The pet chart (BST, DRG, SMN, PUP) keeps its own window.

## Bars

*One bar per attack round* (default): height = round damage, colour = swings in the round.

| Colour (Vivid) | Round |
|---|---|
| dark blue | 1 swing |
| blue | 2 |
| light blue | 3 |
| lavender | 4 |
| violet | 5+ |
| grey | nothing landed |
| gold cap | the round had a crit |

Other presets use their own colours, darker to lighter with more swings ([presets](settings.md#colour-presets)).

Off: one bar per swing (hit blue, crit gold, miss grey, counter red).

## Stat grid

Two rows under the bars, cells spread across the width:

```
LAST 412!(96) 3/4     MAX 1412     AVG 640     TH 5
ACC 96% (97%)      CRIT 26%      MULTI 24/11/5%
```

| Cell | Meaning |
|---|---|
| `LAST <dmg>[!][(<ae>)] <landed>/<swings>` | last round: melee damage, `!` if the round had a crit, additional-effect damage (enspell, added effect) in brackets, e.g. `412!(96) 3/4`; landed/swings green when all landed, red when none |
| `MAX` / `AVG` | biggest / average round (per swing with one bar per swing) |
| `TH` | Treasure Hunter level seen on this target |
| `ACC <target> (<zone>)` | accuracy on this target; zone accuracy in brackets |
| `CRIT` | crit rate |
| `MULTI` | DA / TA / QA: share of rounds where the main hand swung 2 / 3 / 4+ times |

- **MULTI** counts main-hand swings only (no off hand or kicks). Weapons that sometimes attack 2-4 times show here
  too.
- Cells on / off: AAEV > Stats; MULTI: Layout (*DA / TA / QA columns*).
- A row too wide shrinks its text (down to *MinFontScale*); cells never overlap.
- *Stat grid* off: the older label lines.
