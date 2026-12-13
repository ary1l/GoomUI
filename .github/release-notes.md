## goomui 0.99.1

Target and GEO rings now sit under the game's windows and goomui's, people and mobs hide the part of a ring behind them, and many windows get their own text sizes and colours.

**New**
- Rings under the UI (`/goomui ring under`, on by default): target and GEO ground rings draw before the game's menus, chat log and party list, so those and every goomui and GoomSwap window cover them. The cursor stays on top.
- Rings are depth-tested: people and mobs in front of a ring hide that part of it.
- The game's chat log keeps rings out at its live size as it grows, shrinks or hides (`/goomui ring hide log`). `/goomui ring hide` adds your own boxes over other game windows; `/goomui ring hide clear` removes them.
- GEO: Disable in towns (was Hide) turns GEO tracking off there entirely.
- Timers: Text size per box (Buffs, Debuffs, Recasts), the Time bar under the icon or under the name, and Text, Warning and Flash colours per box. The three tabs share one layout.
- Target bar: the mob's debuffs next to its name (on by default), your debuffs Below by default with a frame in the debuff colour, and Text size, Text colour and Warning colour.
- Own text colours (Theme or Own, unset keeps today's look) for Hotbars, Party list, Target bar and Treasure pool.
- Skillchain panel: the MB countdown keeps its room on a narrow panel; step names, then element names, shorten first.

**Fixed**
- Lock all on Settings Home now shows each window's own Lock position box ticked and greyed, and keeps that window's own setting for when Lock all is off.
