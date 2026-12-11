# Minimap (test build)

The game's own map of the zone you are in, with dots, in a small goomui window. Settings window > *Minimap*.

- **Map art**: read from the zone's map DAT. With XIPivot and a map pack such as Remapster, the pack's map is used:
  goomui reads XIPivot's overlay list (its loaded settings, else `config/pivot/pivot.ini`) and opens the first overlay
  holding that DAT, as the game does. XIPivot's own redirect does not reach addon file reads. `/goomui map info` lists
  the overlays found and the file each map came from.
- **Full colour art** (*Full colour art for the older maps*, on by default; `/goomui map art on|off`): Remapster's
  DATs for 110 maps in 55 older zones (Bastok, Windurst, Lower and Upper Jeuno, Ru'Lude Gardens, Selbina, Mhaura, the
  Ronfaures, Gustaberg, the Sarutabarutas and the other older fields, the older dungeons) are 8-bit: 256 colours,
  dithered, icons turned grey, in the game's own map window too. goomui ships Remapster's own full colour pictures of
  those maps (its `minimaps/ffxidb` set, in `assets/minimap`) and shows them instead, with or without the pack
  installed. They are matched to a map by its DAT (`index.lua` there), and moved 4 px right (at 2048) onto the frame
  of Remapster's DATs, the frame the game's map window uses: the pictures sat 4 px left of the same art in the DATs
  (checked on all 110: after the move they line up within 0.01 px). 11 of those DATs are further floors of a map that
  ffxidb names by one floor only (Windurst Waters' floor 0, Yughott Grotto, Korroloka and Kuftal Tunnels' floor 0,
  the dungeons' floor 14): each shows the picture it was found to hold (same layout, 0.00 px apart; 5 of them drawn
  faded in the DAT). Their torn paper edges keep their transparency (`.msk` masks). Your own picture still wins:
  `config/addons/goomui/maps/<zone id>_<floor>.png` (or `.jpg`). `/goomui map info` names the art for each map (`full
  colour art:`).
- **The game's own maps**: Remapster's list of the game's map DATs has 646 maps; its 2048 pack redraws 293. The other
  353, in 87 zones (Kazham, Rabao, the Altepa deserts, Ro'Maeve, the [S] zones, Aht Urhgan's instances and sea
  routes, Fei'Yin, King Ranperre's Tomb, Ordelle's Caves, Outer Horutoto Ruins, ships and airships, ...), are the
  game's own: 323 in full colour (DXT), 30 8-bit but clean (not dithered). No Remapster picture exists for them
  (ffxidb.com's spawn maps are the game's own 512 px images, these zones included; its data is from 2015). A map under
  2048 wide is enlarged to 2048 when loaded, with a cubic filter (Catmull-Rom): zoomed in it stays sharp where the
  view's bilinear filter blurred each texel. `/goomui map info` shows `enlarged to 2048x2048 (cubic)`.
- **Dynamis [D]** (San d'Oria, Bastok, Windurst and Jeuno [D]): no client map. Each is its original city's zone
  (LandSandBoat's collision meshes for the two are one file, its navmeshes 5-8 bytes apart; Remapster's pictures of the
  two differ only in a few markers), so the original city's map is shown on the same frame: the game's, or Remapster's
  through XIPivot. Your own picture: `<zone id>_0.png` of the [D] zone (294-297; Remapster's `minimaps/ffxidb` ones
  carry its markers), else the original's (185-188). `/goomui map info` names the map shown.
- **Zoom**: mouse wheel over the map, x1 to x8. Kept per zone and per character
  (`config/addons/goomui/<Name>_<id>/minimap.lua`). A new zone starts at *Zoom in a new zone*.
- **Grid edge**: *Letters* (default): the grid's letters (columns, top and bottom) and numbers (rows, left and right)
  in goomui's font, over the map at the view's sides (the map darkens softly toward them, no black strip), each on the visible part of its square. The square you are in is
  gold, so `F-8` reads at a glance. Zoomed out, labels thin to every 2nd or 3rd square. *Map edge*: the map's own
  lettered border pinned to the view's sides (XIUI+ style), about as thick as the font's height (never thicker than the map's own border at that zoom). *None*: map only.
- **Map brightness**: 0.40 (default) is about as dark and warm as the game's own map window draws the map (fitted on
  in-game screenshots of Port and Lower Jeuno with Remapster). 1 shows the image as it is.
- **Cleaning**: Remapster's 8-bit maps are dithered, and its 2048 wide ones also carry dark specks from their
  conversion; drawn small, both showed as dirt and dotted lines. When loaded, a 2048 map loses its specks (dark clumps
  of up to 6 pixels, filled from the pixels around them; lines and text are bigger and stay) and gets a 3x3 average of
  only the neighbours of similar brightness, so edges stay sharp. A 1024 map gets a 2x2 average (lines soften by a
  pixel). Other maps are as is (those under 2048 wide enlarged: above). `/goomui map info` gives the number of speck
  pixels filled.
- **Smaller copies**: each map, DAT or PNG, also keeps half size copies down to 512 wide (a 2048 map: 1024 and
  512). The largest copy at most 1.67 times the size it is drawn at is shown, so zoomed out lines do not shimmer.
  `/goomui map info` names the copy in use.
- **Load time**: a full colour map is read in 16 strips of 128 rows (D3DX, one or two a frame), then copied and
  halved: about 20 short frames, no long one. `/goomui map info` gives the read time and frames. A 2048 DAT map is
  decoded, cleaned and copied in about 50 frames, a 512 one decoded, enlarged and copied in about 30. goomui turns on
  LuaJIT's compiler (Ashita starts addons with it off, as its own chatfix and gateway note); without it the same work
  took about a minute. `/goomui map info` shows the compiler state.
- **Position and zoom**: drag the map to move it; the spot is saved when you let go. Zoom is saved per zone a second
  after you scroll. Both live in this character's `config/addons/goomui/<Name>_<id>/minimap.lua`; `/goomui map info`
  prints the spot, whether this zone has a saved zoom, and that file's folder.
- **Dots**: you (arrow), party (job colours), alliance, pet, other players (light grey, under the rest), NPCs, monsters
  (yellow unclaimed, red claimed by your party or alliance, pink claimed by others), a ring on your target. Within 120
  yalms. In zones with several maps, only dots on your floor. Each kind has its own switch (*Dots*).
- **Stacked dots**: dots stay where the entities are. Dots on top of each other are nudged apart, each at most 0.9 of
  its radius from its own spot, so a pack reads as a tight clump. Players, mobs and NPCs are drawn smaller, your target
  larger with a ring.
- **Floors**: goomui asks the game which floor you are on, by calling one of its own functions (XIUI+'s method). Zones
  with several maps (towns with floors, dungeons) show that floor's map. A zone with one map shows it, unless the game
  names another floor: a place the map leaves out, where the game's own position reads `(?-?)` (Reisenjima's Domain
  Invasion area: floor 0, the map is floor 1). There the floor is drawn instead (*Drawn maps* below). If goomui ever
  reports a crash during `minimap: floor lookup`, switch *Ask the game which floor you are on* off: zones with
  several maps then show no map, zones with one map always show it.
- Unload atom0s' Minimap plugin while you use this one.

## Not yet checked in game

Whether the mouse wheel over the map also turns the game camera. Checked (2026-12): the map table (645 maps) and
the floor call (Reisenjima). `/goomui map info` prints what was found for the current zone, your position and the
floor the game gives there: send that line set with any report.

## How it works

- Map table: XIUI+'s signature; 14-byte rows (zone, floor, map number, flags, scale, offsets). DAT file id
  `(flags & 1 ? 53295 : 5312) + resource`.
- Position on the map: `u = (x * |scale| / 5 - ox) / 512`, `v = (-y * |scale| / 5 - oy) / 512`.
- DAT image: the first image chunk (type 0x20): 8-bit palette or DXT1 / DXT3. Decoded, cleaned and halved a few rows
  per frame (4 ms budget, timed with the high resolution counter) so a 2048 map does not stall a frame. Each texture
  is made on a frame of its own and filled 256 rows at a time; the work buffer (16 MB for a 2048 map) is kept from
  map to map. Checked on Remapster's 1024 and 2048 DATs.
- Sheol pictures: `assets/sheol/<A-1 .. C-4>.jpg` and `index.lua` (each floor's area and the map record placing its
  picture), read by `modules/sheolmap.lua`. Built by `scripts/build_sheol_maps.py` from sheolhelper and ximeshes
  clones (method in its header).
- Full colour art: `assets/minimap/<zone>_<floor>.jpgs`, JPEG strips (quality 70) in one file, each read by
  `D3DXLoadSurfaceFromFileInMemory` (exported by Ashita's addons plugin) into its rows of the map texture; `.msk`: the
  alpha of the torn paper edge. Built by `scripts/build_minimap_art.py` from a Remapster clone (format in its header).

## Credits

XIUI+ (Team-XIUI, GPL-3.0-or-later): map table and floor lookup signatures, map DAT layout, marker rules.
Remapster (AkadenTK, CC BY-SA 4.0): the full colour art shipped in `assets/minimap` (see `NOTICES.txt` and
`LICENSE.txt` there; moved 4 px and saved as JPEG strips by goomui), and the map art when you use the pack.
sheolhelper (Marian Arlt, BSD-3-Clause): the Sheol floor pictures shipped in `assets/sheol` (see `NOTICES.txt` there;
floors lightened and saved as JPEG by goomui). LandSandBoat / InoUno's ximeshes: the zone mesh the pictures were placed
on (not shipped).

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

## Sheol A / B / C (Odyssey)

On a Sheol floor, gooMinimap shows sheolhelper's picture of that floor (A-1 to A-7, B-1 to B-6, C-1 to C-4, with its
conflux and translocator labels) instead of the drawn map, lined up with the zone so you and the dots sit on it.
Elsewhere in Walk of Echoes [P1] / [P2] (the zone's two small areas off the 17 floors), the drawn map.

- *Sheol floor pictures on the minimap* (goomui page Odyssey, Sortie, Pool), on by default; `/goomui map sheol on|off`. Off: the drawn map everywhere.
- The picture follows where you stand: the 17 floors lie 92 yalms apart or more in the zone, each picture shows in
  its floor's area. No packets or menus are watched, so it is right after a reload or a disconnect too.
- Zoom is kept apart from the zone's drawn map: a picture pixel is 2 yalms, so its first zoom is twice the zone's.
- Shown as the picture is (no brightness slider, no grid edge). The floors are lightened and the parchment darkened
  a little, so the floors stand out at minimap size (sheolhelper's own floors are only slightly lighter).
- `/goomui map info`: the floor's picture, its scale and how well it fits.
- Placement: each picture was matched with the walkable floor of the zone's collision mesh (the mesh LandSandBoat
  loads; [P1] and [P2] are the same file). 17 pictures, 17 floors, each picture with the one floor it fits: overlap
  0.72-0.97 (the next best floor 0.77 at most); north up, no mirror, 1.9-2.14 yalms a pixel. Checked another way (the
  edges of the picture's floors against the mesh's): the best shift is within 1 yalm on all 17. 87-99% of walkable
  spots (2 yalms or more from a wall) fall on the picture's drawn floor; the rest are parts the picture draws
  differently.
- Untested in game. Report `/goomui map info` if a picture sits wrong.
