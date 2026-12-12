# Minimap (test build)

[← Back to the README](../README.md) · [Commands](commands.md#minimap-test-build)

The zone's map with dots, in a small window. Settings > *Minimap*. Unload atom0s' Minimap plugin while you use it.

## Maps

- **The game's map**, read from the zone's map DAT. With XIPivot and a pack such as Remapster, the pack's map is used.
- **Full colour art** (on by default, `/goomui map art`): for 110 older 8-bit maps (Bastok, Windurst, Jeuno, the
  older fields and dungeons), goomui shows Remapster's own full colour pictures instead, pack or not.
- **Dynamis [D]:** no client map, so the original city's map is shown.
- **Drawn maps** (on by default, `/goomui map drawn`): where the client has no map (Walk of Echoes, some Sortie areas),
  the floor is drawn from the zone's collision mesh: your level bright, levels within 12 yalms faint.
- **Sheol A / B / C** (on by default, `/goomui map sheol`): sheolhelper's floor pictures with their conflux and
  translocator labels, lined up so you and the dots sit on them. Untested in game.
- **Your own picture** wins: `config/addons/goomui/maps/<zone id>_<floor>.png` (or `.jpg`).
- **Floors:** goomui asks the game which floor you're on and shows that floor's map. If goomui ever reports a crash in
  `minimap: floor lookup`, untick *Ask the game which floor you are on*.

## Using it

- **Zoom:** mouse wheel over the map, x1 to x8, kept per zone. A new zone starts at *Zoom in a new zone*.
- **Move:** drag the map; `/goomui map lock` locks it.
- **Map edge:** the map's lettered border pinned to the sides, or *None*.
- **Map brightness:** 0.40 is about as dark as the game's own map window; 1 shows the picture as it is.
- **Dots** (each kind has a switch): you, party (job colours), alliance, pet, other players, NPCs and monsters
  (yellow unclaimed, red yours, pink others'), with a ring on your target. Within 120 yalms, on your floor only.
- A big map loads over about a second of short frames, so nothing stalls.

`/goomui map info` prints what was found for this zone (map files, floor, art, your position). Send it with any report
about a map that looks wrong.

Not yet checked in game: whether the mouse wheel over the map also turns the camera.

## For developers

Map table and position maths: `modules/minimap.lua` and `modules/mapdat.lua`. Drawn maps: `modules/zonemesh.lua`.
Art and Sheol builds: the headers of `scripts/build_minimap_art.py` and `scripts/build_sheol_maps.py`.

## Credits

XIUI+ (Team-XIUI, GPL-3.0-or-later): map table and floor lookup, map DAT layout, marker rules. Remapster (AkadenTK,
CC BY-SA 4.0): the full colour art in `assets/minimap` (see `NOTICES.txt` there) and the pack's maps. sheolhelper
(Marian Arlt, BSD-3-Clause): the Sheol pictures in `assets/sheol` (see `NOTICES.txt` there). FFXI Navmesh Builder
(Xenonsmurf, GPL-3.0, after Vulture's dat.cs): drawn maps. LandSandBoat / InoUno's ximeshes: the meshes the Sheol
pictures were placed on (not shipped).
