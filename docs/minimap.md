# Minimap (test build)

The game's own map of the zone you are in, with dots, in a small goomui window. No text: map, dots, edge. Settings window > *Minimap*.

- **Map art**: read from the zone's map DAT. With XIPivot and a map pack such as Remapster, the pack's map is used:
  goomui reads XIPivot's overlay list (its loaded settings, else `config/pivot/pivot.ini`) and opens the first overlay
  holding that DAT, as the game does. XIPivot's own redirect does not reach addon file reads. `/goomui map info` lists
  the overlays found and the file each map came from.
- **Your own images** (optional): `config/addons/goomui/maps/<zone id>_<floor>.png` (or `.jpg`) is used in place of
  the DAT. That is the naming of Remapster's `minimaps/ffxidb` PNGs.
- **Zoom**: mouse wheel over the map, x1 to x8. Kept per zone and per character
  (`config/addons/goomui/<Name>_<id>/minimap.lua`). A new zone starts at *Zoom in a new zone*.
- **Grid edge**: *Map edge* (default) pins the map's own lettered border to the view's sides (XIUI+ style). It
  stays thin when you zoom in (10 px at most): each label keeps its proportions and the plain parts of the border
  stretch. The view's corners show the map's own corner art. *None*: map only. No text is drawn over the map.
- **Dots**: you (arrow), party (job colours), alliance, pet, NPCs, monsters (yellow unclaimed, red claimed by your
  party or alliance, pink claimed by others), a ring on your target. Within 120 yalms. In zones with several maps, only
  dots on your floor.
- **Close dots fan out**: dots that would overlap spread onto a small ring round where they are, each on the side it
  really lies (a crowd of more than 8 packs into a disc). Party members standing on you ring your arrow. One dot per
  entity: your target's own dot gets the ring.
- **Zones with several maps** (towns with floors, dungeons): goomui asks the game which floor you are on, by calling
  one of its own functions (XIUI+'s method). If goomui ever reports a crash during `minimap: floor lookup`, switch
  *Ask the game which floor you are on* off: those zones then show no map.
- Unload atom0s' Minimap plugin while you use this one.

## Not yet checked in game

The client signatures (map table, floor lookup), the floor call itself, and whether the mouse wheel over the map
also turns the game camera. `/goomui map info` prints what was found for the current zone: send that line set with
any report.

## How it works

- Map table: XIUI+'s signature; 14-byte rows (zone, floor, map number, flags, scale, offsets). DAT file id
  `(flags & 1 ? 53295 : 5312) + resource`.
- Position on the map: `u = (x * |scale| / 5 - ox) / 512`, `v = (-y * |scale| / 5 - oy) / 512`.
- DAT image: the first image chunk (type 0x20): 8-bit palette or DXT1 / DXT3, decoded a few rows per frame (4 ms
  budget) so a 2048 map does not stall a frame. Checked on Remapster's 1024 and 2048 DATs.

## Credits

XIUI+ (Team-XIUI, GPL-3.0-or-later): map table and floor lookup signatures, map DAT layout, marker rules.
Remapster (CC BY-SA 4.0): the map art when you use the pack.

## Drawn maps (no client map)

Where the client has no map (Odyssey's Walk of Echoes [P1] / [P2], Sortie areas without one, ...), gooMinimap draws
the floor from the zone's collision mesh, read from your own client's zone DAT: your level bright with a dark outline,
levels up to 12 yalms away faint. Positions are world coordinates, so dots line up with no picture or calibration.
Built a slice per frame after zoning in (*Drawing map...*), redrawn when you change level by 2 yalms.

- `/goomui map drawn on|off` (default on). `/goomui map info`: the DAT read, triangles, and how far the floor under
  you is from your height (should be under 1).
- Untested in game: first build. Report `/goomui map info` if it looks wrong.
- Format: FFXI Navmesh Builder (Xenonsmurf, GPL-3.0; collision extraction after Vulture's dat.cs). Details in
  `modules/zonemesh.lua`.
