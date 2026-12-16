## MeebUI 0.99.9

A self bar, a focus target, meeb menus and a Commands page. meebChat and the meeb menus are experimental: both are off until you turn them on.

**New**
- Self bar: your HP / MP / TP, job and buffs in a bar of your own. Click Meeble to open the set editor. Gear and Bags buttons (opt-in). "Hide me in party list" beside it.
- Focus target (opt-in, `/mui focus`): a second target on its own panel with its HP, buffs and debuffs. Party members' HP reads zone-wide. Dropped when you zone.
- Target bar settings in 4 tabs: Layout, Target, Debuffs, You & focus. Your buffs, debuffs and recasts can each be off, in their own box, or on the target bar.
- Party list: the TP bar flashes red right after a weapon skill. Hide your own row (off by default).
- Odyssey: the mob's resistances sit right under its bar.
- Settings: Game UI is its own page. A Commands button at the top lists every command, with a Find box.
- Reset all window spots (`/meebui resetspots`): every MeebUI window back where a new install puts it. Defaults fit 1440p, 4K and ultrawide.
- Home: Gear editor and App buttons. Welcome window: pick hotbar, crossbar or both, and a list of the new commands.
- Hotbars: a custom icon folder with 66 command pictures (icons by @hulnivar).
- **Experimental:** meeb menus (Settings > Game UI > meeb menus): Commands, Equipment, Status, Bags, Items, Key items and more drawn in place of the game's own. Some may not match the game yet; untick one to get the game's back.
- **Experimental:** meebChat (`/mchat on`): Ctrl+V pastes, and "Enter to continue" shows while NPC text waits.

**Fixed**
- Hiding your own party row keeps the others in place.
- Target bar spots can no longer be saved off the screen.

## MeebUI 0.99.8

goomui is MeebUI now, with its own chat window, a clock on the minimap and a new treasure pool. Your goomui settings come over by themselves.

**New**
- New name: the addon is `meebui` (`/addon load meebui`), commands `/meebui` or `/mui`. goomui's settings carry over on first load (`/meebui carryover` repeats it), and a startup script that still loads goomui is switched to MeebUI.
- meebChat (`/mchat`): MeebUI's own chat window in place of the game's log. Up to 4 windows with tabs, a typing bar, battle log icons, auto-translate and Japanese text, colours, shrink or fade when idle. Right-click a line to copy it, reply to a tell, open a link, expand the window or save the tab's log to a file.
- Clock on the minimap (`/meebui clock`): Vana'diel time, day and weather in a strip under or over the map. Game UI page can hide the game's compass and clock. The minimap shows N E S W.
- Treasure pool: item icons, time left as a bar, Lot / Pass / Mine on each item and Lot all / Pass all / Mine all.
- AAEV strip: over or under the target bar (default under), or on its own.
- Share settings: copy all of MeebUI's settings, or one module's, as text to paste on another character.
- Settings Home: each tile shows its main command and lists the rest on hover; Game UI switches sit under the tiles; a Gear grid tile opens MeebSwap's grid settings.
- Hotbars: a smaller hover card.

**Fixed**
- Hiding the game's party list, compass and clock works again.
- Party list text no longer stays blank after a reload.
- RoE settings no longer crash when an objective is removed while open.
- Battle log: one line for a spell that hits many targets for different amounts.
