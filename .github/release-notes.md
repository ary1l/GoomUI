## goomui 0.98.1

A security update. Nothing changes in how goomui looks or works.

**Security**
- Hotbar files, tHotBar imports and the minimap's map indexes are read as plain data, never run.
- Importing a shared hotbar layout first lists what it holds, one item to a line: what you can't use and why, each in its own colour, and the slots that run their own command lines.
- Hivemind: a message's length is never read past its slot.
- Each release lists its files (goomsuite-manifest.txt) for the owner to sign; GoomSuite's app installs it only once signed.
- SECURITY.md now says what goes over the network (`/goomui bug` reports only).

**Fixed**
- Settings: long lines wrap at the window's edge, and the Settings and Bind windows stay inside the game screen.
- Hotbars: Share with friends fits its window.

**Docs**
- README and docs pages corrected: menu names, the Odyssey, Sortie, Pool page, the hotbars' sub job layer, and a few missing commands.
