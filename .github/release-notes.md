## goomui 0.99.0

A new Settings window, Timers you can shape box by box, your debuffs on the target bar, and Move windows to place every goomui window at once.

**New**
- Settings: a Home page with a tile per page; Undo and Redo buttons (hover says what they change); "Saved ... ago" by them, as every change saves at once.
- Move windows (Settings > Home, `/goomui move`): unlocks every goomui window; a dragged window snaps to the others and the screen's edges, and let go on an edge (green line) it stays attached. A hotbar attached under the target bar stays put while the bar grows and shrinks above it. GoomSwap's gear grid snaps too.
- Timers: Buffs, Debuffs and Recasts tabs; each box as a List or a Row of icons, Fixed size, Grow upward / leftward, Rows per column, its own Colour and Background (0: no card); Test mode fills them with samples.
- Target bar: your debuffs on their own row (Your row: Auto / Above / Below); the mob's debuff row in its panel's colour, drawn as one box with it; each icon's time under it; Test mode on the Debuffs tab.
- Recast list: charges as dots (Stratagems and the like).
- Party list: click a member to target them; Buffs > Yours to show only debuffs on your own row; TP flash at 1000 / 2000 / 3000; Party A / B / C titles.
- Battle log: heal number colours.
- Colour presets: the same 16 as GoomSwap's app (Onyx, Meeble, Daifuku added).

**Fixed**
- The bug report window no longer errors on Ashita 4.3 when it shows what gets sent.
- Recast icons no longer stop the timers with an error; the minimap no longer turns off after being moved next to another window.
- Narrow timer columns keep their icons full size and the time readable.
- The party list's low-fi rows are as tall as the full list's, so a list in a screen corner stays put when you switch.
- Shorthand page: Add new, search and warnings tidied.
