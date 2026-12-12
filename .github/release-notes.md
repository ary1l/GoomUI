## goomui 0.98.1

A security update. Nothing changes in how goomui looks or works.

**Security**
- Hotbar files, tHotBar imports and the minimap's map indexes are read as plain data, never run.
- A shared hotbar layout that runs its own command lines says so before you use it.
- Hivemind: a message's length is never read past its slot.
- Each release lists its files (goomsuite-manifest.txt) so the app can check them.
- SECURITY.md now says what goes over the network (`/goomui bug` reports only).

**Docs**
- README and docs pages corrected: menu names, the Odyssey, Sortie, Pool page, the hotbars' sub job layer, and a few missing commands.
