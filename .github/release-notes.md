## MeebUI 0.99.8

goomui is MeebUI now, with its own chat window, a clock on the minimap and a new treasure pool. Your goomui settings come over by themselves.

**New**
- New name: the addon is `meebui` (`/addon load meebui`), commands `/meebui` or `/mui`. goomui's settings carry over on first load (`/meebui carryover` repeats it), and a startup script that still loads goomui is switched to MeebUI.
- meebChat (`/mchat`): MeebUI's own chat window in place of the game's log. Up to 4 windows with tabs, a typing bar, battle log icons, auto-translate and Japanese text, colours, shrink or fade when idle. Right-click a line to copy it, reply to a tell, open a link, expand the window or save the tab's log to a file.
- Clock on the minimap (`/meebui clock`): Vana'diel time, day and weather in a strip under or over the map. Home > Game UI can hide the game's compass and clock. The minimap shows N E S W.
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
