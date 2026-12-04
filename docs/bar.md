# Target bar

[← Back to the README](../README.md)

Panels stack upward from the bar position: target at the bottom, then the mob's debuffs, the Absorb-TP row, the
Odyssey resistance row, pet,
sub-target (with its own debuff row above it), cast, job ability and menu recast above it. The AAEV chart can dock under the target panel (AAEV > Layout; default is under the chat log).

Target bar page > Mob debuffs > *Below the HP bar* puts each mob's debuff row under its target panel instead (everything else
still stacks upward). A docked AAEV chart then sits under the main target's row.

Target bar page > *Extra panels stack*: **Auto** (default) stacks them upward, or downward when they would not all fit above the
bar (a bar near the top of the screen). **Down** always puts them under the target panel: its debuff row, a docked AAEV
chart, then the Absorb-TP and Odyssey resistance rows, pet, sub-target (debuffs under it), cast, job ability and menu recast. **Up** always
stacks them above. *Single bar* shows the target panel only (no pet, sub-target, cast, JA or menu panel; the debuff,
Absorb-TP and Odyssey resistance rows stay).

- **Move:** Target bar page, uncheck *Lock position*, drag the handle, check it again. Or type X / Y.
- **Size:** Target bar page, Width / Height.
- **Shows:** distance (coloured by range, hitboxes counted when *Range colors account for hitbox size* is on),
  height offset (optional), HP %, name coloured by relation / claim.
- **Menu recast:** hovering a spell, ability or mount in the game menus shows its cost and recast. An ability's bar
  fills from the moment goomui saw its recast start (the client holds no full ability recast length); charges for
  Stratagems, Quick Draw and Ready; mounts 1:00 from the summon.

## Target kinds

Each target panel is tinted and has a 5px stripe on its left edge. In game:

![Monster: red stripe, distance, HP %, name, HP bar](target.png)

![NPC: green stripe, no HP %, empty bar](target_npc.png)

![Player: blue stripe (name pixelated)](target_player.png)

![Your pet (a GEO luopan): teal stripe, stacked above the target panel](target_pet.png)

![Dead target: DEAD in place of HP %, empty bar](target_dead.png)

![Cast bar above a target panel (names pixelated)](cast.png)

| Kind | Stripe |
|---|---|
| Monster | red `#c4544a` |
| NPC | green `#7fb07a` (no HP %, bar left empty) |
| Player (others and you) | blue `#5d8fc2` |
| Your pet | teal `#64b4b4` |
| Sub-target selection active, or a menu hint showing | steel `#7fa3c4` |

Kind comes from the entity spawn flags (`0x01` player, `0x02` NPC, `0x10` monster).

## Mob debuffs

Own panel right above a monster's target panel, growing upward (the other panels sit above it): each debuff tracked
on it, icon and seconds left (`m` / `h` past a minute), in the order they landed (a refresh keeps its place). Hover an icon: its name, time left (m:ss) and the mob, above the cursor. While sub-targeting, the
sub-target's debuffs get their own row above its panel. Each row takes its panel's tint and stripe, with a
gap above it, so a mob's row and panel read as one block. Target bar page:
*Show debuffs on the targeted mob*, *Debuff icon size*.

![Debuff panel above a monster's target panel](target_debuffs.png)

![Hovered: name, time left, mob](target_debuff_tip.png)

![Several debuffs; hovered one inferred from a hit](target_debuff_inferred.png)

- The game never sends a mob's debuffs. They are read off packets (XIUI's tracker): **on** from 0x028 (a status-on
  message, or the spell / ability / weapon skill's known duration), **off** from 0x029 (wears off, the mob dies),
  all cleared on zoning (0x00A). Your enfeebling merits and job points (0x08C / 0x08D, sent at login and zoning) lengthen your own.
- Timers are estimates. **`?`** = inferred from a hit (BLU added effect, Weapon Bash, stun WS): the second resist
  roll is not sent.
- Only what happens within packet range is seen; reloading goomui forgets what was on.

## Mob marks

Two marks on a monster's target panel (Target bar page > *Mob marks*). Both are read from 0x028 alone: no GoomSwap
needed. Cleared on zoning and when the mob dies.

- **Treasure Hunter**, right end of the name line. `TH 9` (filled, TP 3000 colour): the level from the last TH proc
  seen on that mob, anyone's ("Treasure Hunter effectiveness ... increases to 9", proc message 603). Outlined `TH`:
  you tagged it (your melee, ranged, weapon skill or ability on it, or your spell, step or Effusion landed: GoomSwap's
  TH tag rule), shown while GoomSwap's `/th` is on or you are THF; no proc seen yet, so no number. Hover: level,
  tagged or not, time since the proc. BG-Wiki: a mob's starting TH caps at 8; procs raise it to 12, 14 with THF job
  point gifts.
- **Skillchain**, its own panel right above the target panel (first panel under it when there is no room above),
  tinted by the first burst element: the property in that colour, its level (`Lv2`; gold from Lv3: BG-Wiki
  Skillchain), the step (`step 2`), its burst elements as chips (GEO bubble colours), `MB 7.4s` and a countdown in
  the current bar look, orange for the last 3 s. Main target only. Opens on a skillchain result (288-301,
  385-398, 767-770); 10 s from the closing weapon skill, ended early by another weapon skill on the mob (BG-Wiki
  Magic Burst). When the next weapon skill can continue the chain is not shown: sources disagree on that timing.

## Absorb-TP

Thorny's AbsorbMonitor, per mob, as a row right above your target's debuff row (Target bar page > *Mob marks* >
*Absorb-TP row*): `Absorb-TP  812 TP  WS 2` and the time since at the right end, in the target panel's colours. Shown
while your target is a mob with an Absorb-TP on it (target something else: gone; back on it: back). The next
Absorb-TP on that mob replaces it.

- **Absorb:** anyone's Absorb-TP (spell 275) that drained TP: 0x028 magic finish (cmd_no 4), first result message
  454 (`<actor> casts Absorb-TP. <n> TP drained from <mob>.`). The number is the TP drained.
- **WS:** weapon skills (0x028 cmd_no 3) with that mob among their targets since that absorb, anyone's. Gold above 0.
- Resent action packets count once. A mob is forgotten on its death (0x00E HP 0 / dead status, or its entity at 0 HP);
  all on zone.

## Odyssey resistances

sheolhelper's resistance table (Marian Arlt / Deridjian) as a row after the Absorb-TP row (Target bar page > *Mob
marks* > *Odyssey resistances*), in the target panel's colours:

```
Bird  Slash 100  Pierce 100  Blunt 50               [CJ]
Fi 100  Ic 125  Wi 125  Ea 88  Th 100  Wa 100  Li 100  Da 100
```

- **Shown:** your target is a mob named `Nostos <family>` or `Agon <family>` (any zone), or a bare family name in
  Walk of Echoes [P1] / [P2] (zones 298 / 279), and sheolhelper has both its resistance line and its type. Names with
  `Halo` are skipped. No line or no type: no row.
- **Values:** damage taken in % (no sign). The type's Odyssey bonus is applied as sheolhelper does: 0.5 off that
  weapon type (*Magic* types: off every element). Green: weak (weapons above 100; the best element when above 100).
  Red: resists (below 100). Dim: exactly 100. White: an element above 100 that is not the best.
- **CJ** pill, right end: filled green = Cruel Joke can land; red outline = it cannot (value 0).
- Eight elements to a line when they fit the bar width, else two lines of four. Weapon labels shorten to Sl / Pi / Bl
  when the line is too narrow.
- *Cleric* is both a Quadav and a Mamool: shown as Mamool (sheolhelper's `types.lua` note: its line is Mamool's).
- The data is sheolhelper's, unchanged: user observations, not game data (its own notes). Colours differ from
  sheolhelper's only in the dimmed 100 and the best element needing to be above 100. No segment counter or floor maps.

## Sortie radar

In Outer Ra'Kaznar [U1] / [U2] / [U3] (zones 275 / 133 / 189) a small window shows the current sector's NM and, in
E-H, its Bitzer: distance, direction (N up), position, or *Searching...* / *Lost / despawned*. Gone outside those
zones and in boss arenas (upper and basement). The sector follows you through the warps (within 3.5 of a warp's
arrival spot); a new run starts at A. Walking through a door doesn't change it: `/goomui sortie <A-H>`. Drag to move. Target bar page: *Sortie radar*.

Once a second it asks the server to track the NM (wide scan tracking, XiPackets 0x0F5 / 0x0F6) and, in E-H, for the
Bitzer's position (0x016 -> 0x00E); an all-zero NM position reads as despawned. It sends nothing outside Sortie or with the radar off. The NM / Bitzer indices
come from sortieradar (Psyn) and are not re-verified: `/goomui sortie index <A-H> <nm|bitzer> <n>` fixes one.

## Treasure pool

Shown while the pool has items (Target bar page: *Treasure pool window*; `/goomui pool demo` for sample items).

- **Summary** (default): one line between the party list and alliance 1, `Pool  8 items  3 to lot  4:31 left  [+]`
  (items, how many you have not acted on, soonest time left, `[+]` / `[-]` = window hidden / shown), framed for a few
  seconds when something drops. It sits in the gap under
  the alliance's last member (full or low-fi lists); with a full alliance (no gap), above the alliance lists. Click it to show or
  hide the window. Off (Target bar page, or `/goomui pool dock`): the window alone, as before.
- **Window:** drag it anywhere off the buttons; the spot is saved. Per item: name, time left, then each member's lot
  high to low (current leader gold, yours green), `pass:` names, and `waiting N` for members in your zone who have
  not acted (names on hover; trusts are not counted, they never lot).
- **Can't receive** (your boxes, goomui on each): `can't: Dee (full)` for a box with no free inventory slot,
  `can't: Bex (has one)` for a Rare item it already holds in any bag; neither can lot it. With two or more boxes
  reporting, the window ends with each box's free slots, and the summary names a full box (`Dee full`). Each box
  sends these with its crew data (party list: crew recasts); boxes without goomui show as before.

- Buttons: **Lot** (until you act on the item), **Pass** (until you pass), **Lot all** (every item you have not acted
  on), **Pass all** (click twice within 3 s). They send what the game's treasure menu sends (0x041 / 0x042,
  XiPackets `GP_CLI_COMMAND_TROPHY_ENTRY` / `TROPHY_ABSENCE`); the server still decides (full inventory, rare item).
- **Lot here, others pass** (multibox): `/goomui pool mine [item]` once, or *Lotting here makes my other characters
  pass* (Target bar page, `/goomui pool mine on`) for every lot on this character, game menu included. When the
  server confirms the lot (0x0D3 with this character's id) goomui sends `/mso /goomui pool passfor <name> <slot>:<item>`.
  Each other character passes that slot if the lotter is in its party / alliance and zone (one shared pool, same
  slot numbers) and the slot holds the same item it has not acted on. A lot the server refuses (full inventory, rare
  item owned) sends nothing. Needs MultiSend and goomui on every character. Title reads `Pool - others pass` while on.
- Items and the current leader are read from memory (Ashita `GetTreasurePoolItem`). Lots and passes come from
  0x0D3 (XiPackets `GP_SERV_COMMAND_TROPHY_SOLUTION`): lot vs pass is read from the roll (negative = pass).
- Time left counts 5 minutes (FFXIclopedia "Treasure Pool") from the 0x0D2 drop goomui saw. Items already in the
  pool when goomui loaded or you zoned in have no timer, and lots made before that are not known (the leader is).

## Cast and item bar

A spell or item you send (0x01A / 0x037) is only *pending*. It becomes a bar when the server echoes the start
(0x028 category 8 for magic, 9 for items) **of the same kind and the same id**: XiPackets 0x0028 gives the spell id
(category 8) or item id (category 9) in the first result's value.

- Driven by the game's cast bar when it moves; otherwise timed from the spell / item cast time.
- **Finished:** when the server sends the finish (0x028 category 4 magic / 5 item, `cmd_arg` = spell / item id) the
  bar fills, reads `done` in green and stays *Hold finished cast / JA* seconds (Target bar page, default 2.5 s). A cast too
  fast to get a bar still shows, as done.
- **Interrupted** (`sp..`, same kind only): the bar stops where it was, turns red, reads `interrupted`, and stays
  the same time.
- A new cast replaces a held one at once.
- Bar full but no matching finish: dropped after 1.5 s.
- Nothing echoed within 2 s of sending: the attempt is dropped, no bar.
- Job abilities show when the server confirms them (0x028 category 6 / 14 / 15), for the same hold time.
