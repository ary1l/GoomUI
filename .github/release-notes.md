## goomui 0.98.0.8

**New modules** (each off until you turn it on in Settings)
- **Battle log** (SimpleLog inside, sped up): filters, colour schemes to save and share, `/bmod`.
- **RoE:** profiles, a searchable objectives list, set on every character at once (`/roe`).
- **Einherjar:** lamp hand-out on every box (`/ejenter`, `/ejlamps`, `/ejexit`), no 10 s wait per player.
- **Vanish:** hide other players by blacklist or whitelist (Broguypal's addon).
- **Autojoin:** join or decline party invites by name or for anyone.
- **Hivemind:** share tells and linkshell lines between your characters (Broguypal's addon).
- **Tourist:** the next zone's picture while it loads (Bryenne's addon; pictures from the app).
- **ZoneLines:** built in, with its own Settings page (SQLCommit's addon).
- **Job Change:** `/jc` at a moogle, and a Job Change page (Sammeh and Akaden's).

**Settings**
- Search box, hover a page to outline its part on screen, Undo / Redo, a short Welcome window on first run.
- Number boxes with - and + (type an exact value, right-click for default) instead of sliders.
- Copy settings or hotbar layouts to the characters you tick.
- Odyssey, Sortie, Pool page; buffs and debuffs picked by name, not ID.
- Report a bug: `/goomui bug` or the bug in Settings' header, no GitHub account. Crashes are saved for a report.

**Hotbars**
- Burst hints (nukes after a skillchain, Cure on undead) and skillchain hints for Immanence, Chain Affinity, Azure Lore, Wild Flourish, Konzen-ittai, Weapon Bash.
- Palette follows weapon; a keyboard bar can dim or hide out of combat.
- Import tHotBar / tCrossBar; share a layout as text or a file; save and load job layouts.

**Fixed**
- Crashes since build .104 (target ring), AAEV not loading, status icons after a crash.
- GEO rings and AAEV hidden in towns; Sortie radar knows a boss room after a warp or reload.
- Treasure pool: lots from an item that already left no longer show on the next drop.
- Less memory churn and fewer hitches in combat across rings, party list, timers, minimap and hotbars.

**Changed**
- Pictures download separately through GoomSwap's app, so a goomui update is small.
- Licence: GPL-3.0.
