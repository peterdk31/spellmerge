# The open world: bigger biomes, gates, open ground, a world of biomes and pocket worlds

**Status (2026-12-02): planned with the owner on 2026-12-02; to be planned again after the run loop's playtest.** It was part of [run-loop.md](run-loop.md) until the owner split that plan the same day ("Split: core now, world later": the run loop's core first, nothing playtested yet, and DESIGN.md's "Small and excellent beats big and mediocre"). Part C was rewritten with the owner on 2026-12-09 (decision 14: the world as the biome map one level up, walked, laid around the players; and a run's length is no longer a rule). Every owner decision below stands as written, with its date, as the starting point; the design and the draft steps are a first version, not final. It builds on the run loop (its loot, tiers, chests, the Spellmerger, the run's end and the dimmed rooms) and starts only after the run loop's checkpoint.

## What the owner asked (2026-12-02)

> "Could we add even more rooms to a biome? So players can choose a direct route to the boss or explore a lot of rooms?"
>
> "How can we make the game more open world? Like ... where a player can come back later. The biomes feel a bit restricted. Any ideas?"

## Owner decisions (2026-12-02)

Numbered as in the run loop's plan, where they were first written ([run-loop.md](run-loop.md), "Owner decisions"; decision 12, the dimmed rooms, stays there):

10. **Bigger biomes, a direct way or a long one** (the owner, 2026-12-02: "Could we add even more rooms to a biome? So players can choose a direct route to the boss or explore a lot of rooms?"): 20 to 28 rooms a biome (the crypt is 12 to 16 today), a direct way of about 5 fights to the boss, many side branches. Exploring pays: treasure rooms, the Spellmerger, shops and richer loot lie off the main way, so the long way trades time and risk for a stronger build. Biome build time at a run's start and memory are measured before it ships.
11. **Layouts: both new ones and repeats** (the owner, 2026-12-02): new crypt fight layouts are drawn, and a layout may repeat in another mirroring once the unique ones run out, so a biome never runs short; never two neighbours alike.

13. **A more open world** (the owner's addition of 2026-12-02, folded into this milestone rather than a plan of its own: "How can we make the game more open world? Like ... where a player can come back later. The biomes feel a bit restricted. Any ideas?"). The owner chose all four parts:
    - **A. Come back with the right build:** places in a biome a player can see (the dimmed rooms, decision 12) but not reach until their build can: the secret rock one element breaks, key doors, holes (crossed by teleport and portal cards) and new gates such as water a frost card freezes to walk on. The rewarding rooms (treasure, secret chests) sit behind them; the way to the boss never needs one, and every gate's need is something the run's loot can give. The map's teleport to cleared rooms makes coming back quick.
    - **B. Open ground:** some areas are not sealed fights: wide open spaces with roaming foes and wandering elites a party may fight or avoid, and small landmarks with loot. Sealed fights stay for the rooms that matter.
    - **C. Biomes joined into one world, with a way back:** after a biome's boss the run goes on into the next biome instead of the portal home; the way back stays open, and a biome left keeps its state (cleared rooms stay cleared, loot left on the floor stays: a reason to come back with merge duplicates). A rest room between biomes (shop, Spellmerger, campfire). A second biome is M6 content, so the plan starts with the crypt in two levels, its cost in state, snapshots and memory measured. *Replaced by decision 14 (2026-12-09): the biomes are joined like rooms in a world graph, every one visited, the way back always open.*
    - **D. Pocket worlds:** a rare portal (in a secret room, or a top-tier drop) to a small, harder side area with its own loot and a quick way out.

14. **The world is the biome map one level up** (the owner, 2026-12-09: "I sort of have an idea where each biome is 'a room' and are also connected like rooms in a biome. Sorta like a recursive map."). Answered the same day with the question selector: the biomes are **walked** between, as rooms are ("Could 1 work without sacrificing memory and performance? Like a dynamic load of things in a radius around the players and unload of things further away?": yes, laid around the players by the simulation, C below); a run visits **all of the world**; the world is **rolled fresh each run**; this **replaces** part C's first version (biomes in a fixed order).
15. **A run's length is no longer a rule** (the owner, 2026-12-09: "A run can be longer than 20-30 minutes. The max run length is NO LONGER a rule."). DESIGN.md's "Short loops" loses its 20–30 minutes; the 3 seconds from death to a new run stay.

## The owner's answers (2026-12-02)

From the run loop's rounds of questions, all on 2026-12-02:

10. **Off the way:** as proposed: treasure, the Spellmerger, the shop and the challenge room off the way; a side fight 1.5× the cards and one tier step.
11. **New crypt layouts:** 4 more (20 in all), so mirrored repeats (never neighbours) come in sooner in a biome of 20 to 28 rooms.
- **F. More gates, and puzzle gates:** more build gates, and "puzzle gates should also be a thing": puzzles any build can solve, with co-op in mind and never a wait for another player; deterministic, state, snapshotted. Every treasure room and secret chest stays behind a gate, and never a gate on the way to the boss. (The list as written: the owner's third answer F.)
- **G. Open rooms:** 3 to 5 a biome, and the direct way crosses one.
- **H. Lightning arcs along water now,** in the water step.
- **I. Run length:** kept: the direct way about 30 minutes, full exploring longer by the player's choice. *Overtaken by decision 15 (2026-12-09): a run's length is no longer a rule.*
- **K. Layouts:** enough unique layouts; rare repeats are fine, the repeat rule only a safety net so a biome never runs short.
- **L. The direct way and the economy:** the rest room carries it: all spending stays off the direct way; rushing trades build for speed.
- **M. The boss gate in a joined world:** it brings every standing wizard from anywhere (another biome, the rest room, a pocket), and the last boss's portal home ends the run, as now.
- **J. Pocket worlds:** as proposed: a portal in about one secret room in four, a fabled rift shard, two scaling steps harder.
- **F (third round):** the list of gates below ("A. Come back with the right build: gates") as written.

## What changes for existing features

The world part's rows of the run loop's table (the rest are in [run-loop.md](run-loop.md)):

| Feature | Today | After the plan | Step | Open question |
| --- | --- | --- | --- | --- |
| Treasure rooms and keys (up to 3, generic keys in random rooms) | behind a key door | **changed:** off the way to the boss, and behind a gate (a key door is one) | OW2, OW4 | — |
| The portal home after the boss | ends the run | **changed:** a biome's boss opens its passages onward; the last gate, open once every biome's boss is down, leads to the run's end | OW11, OW12 | — |
| One-way seals (connected-biomes decision 10) | every fight room | **kept** for fight rooms; open rooms never seal | OW7 | — |
| A template once a biome | a rule of every map | **changed:** unique first, then mirrored repeats (a rare safety net, the owner's answer K), never two neighbours alike | OW1 | — |
| 12 to 16 rooms, 4 fights on the way | the crypt's `MapRules` | **changed:** 20 to 28, 5 | OW2 | — |
| The map's teleport (`MapTeleport`) | to a cleared room of the biome | **kept;** across biomes too, its target laid as it begins | OW10, OW11 | — |
| A biome laid whole (`BiomeWorld`, one `RoomGrid` over the biome) | every piece laid from the start | **changed:** only the pieces within `LAY_JOINS` of a body are laid; the rest are summaries; the grid in chunks | OW10 | — |
| Run length (DESIGN.md "Short loops", 20–30 minutes) | a rule | **gone** (decision 15); the 3 seconds from death to a new run stay | — | — |
| The Spellmerger's and the shop's places | the run loop places them by its kind table (one Spellmerger a biome, a middle depth) | **changed:** off the way to the boss (`KindRule.off_way`) | OW2 | — |
| The boss's gate (connected-biomes decision 25) | waits for sealed fights, brings everyone in the biome | **changed:** brings every standing wizard from anywhere (another biome, the rest room, a pocket) | OW10, OW11 | — |
| Secret rooms | behind cracked rock, a chest (the run loop) | **changed:** the rock is one of the gates; sometimes a pocket world's portal | OW4, OW12 | — |
| Elites (from 3 bridges deep, about 1 fight in 4) | in fights and the challenge room | **changed:** wandering elites in open rooms too | OW7 | — |
| Loot tiers (`LootTier`, the run loop's RL1) | cards, staffs, sigils, relics | **changed:** a usable item (the rift shard) takes its content's own tier, fabled | OW12 | — |


## The design (first version)

### Bigger biomes (decision 10)

- **The crypt's numbers** (`content/runs/crypt.tres`, `MapRules`): `rooms_min` 20, `rooms_max` 28 (from 12 and 16), `fights_on_way` 5 (from 4), more branching in its map style. The boss gate already waits only for wizards in sealed fights (connected-biomes decision 25), so the direct way's rule does not change: a party may go for the boss after five fights while every side room stays unvisited.
- **Off the way:** a new `KindRule.off_way` (generator engine work, `gameplay/run/biome_generator.gd`): a kind with it is placed only in rooms off the way to the boss, at least `off_way_least` bridges from it (1 by default). The crypt sets it on treasure, the Spellmerger, the shop and the challenge room. Fights off the way are richer: a map number, `MapRules.off_way_loot` (1.5), multiplies a side fight's card budget and shifts its tier weights a step (`run_room_filled` carries the room's loot scale as a plain number; Rewards reads it for the budget).
- **More rooms, same rules:** depth, scaling, elites (from 3 bridges deep), the treasure keys and secret ways all work from the map as made; `rule_problems` checks the off-way rule over many seeds.
- **Measured before it ships:** biome build time at a run's start (`BiomeGenerator.generate` and the world's laying, with `ATTEMPTS` retries) and memory (the rooms' layers, cover and mist state) at 12–16 and at 20–28 rooms, on desktop and the web build, numbers in the PR; a run's start must stay within the death-to-new-run budget (under 3 s, DESIGN.md "Short loops"). Snapshot size is measured too, since every room's state is in it.

### Layouts that repeat (decision 11)

- **The rule changes** from "a template once per biome" (gameplay/run/README.md, "Rules every map keeps") to "**unique first, then mirrored repeats, never two neighbours alike**": the generator places every template it can once; when the room count wants more, it reuses a template in a mirroring that template has not yet had in this biome (`BiomeMap` already keeps each room's mirroring), and never in a room joined by a bridge, a seam or a rune to a room of the same template. A template with every mirroring used is out. `rule_problems` names a repeat placed while a unique template was free, a repeat in a mirroring already used, and two neighbours alike.
- **New crypt fight layouts** (16 arenas today): **4 more, 20 in all** (the owner's answer 11), drawn as rooms are (content/rooms/crypt, the room editor's stand-ins, docs/STYLE.md), one or a few a PR, as the crypt rework drew them. A biome of 20 to 28 rooms has about 12 to 19 fight rooms, so the 20 fight layouts seldom repeat; mirrored repeats (never neighbours) are a safety net so a biome never runs short (the owner's answer K).

### A more open world (decision 13)

#### A. Come back with the right build: gates

- **A gate** is what stands between a way and a room until it is passed. Two families (the owner's second and third answers F):
  - **Build gates,** passed by what a build holds. The existing ones become gates by rule: a **secret rock** (`RoomKind.DOOR_SECRET`, broken by one element), a **key door** (`door = key`), a **hole** across a bridge or a room's mouth (crossed by a move card that passes holes: teleport, portal; walked round otherwise). New ones: **still water** a frost card freezes (below, OW5); **thorn vines** fire burns away (they stay burnt); a **heavy block** a pushing card moves (any hit with knockback: blast, recoil, pull, slam), sliding a cell a push along the room grid; a **dark way** a light reveals (a fire or lightning shot passing through lights its lamps, which stay lit), dark meaning the way is shown only lit, never a wall.
  - **Puzzle gates** (OW6), solvable by **any** build and by one player alone, so nobody ever waits for another; others may help. **Rune order:** runes on the floor stepped on in the order a clue on the wall shows (the order rolled with the room, purpose `puzzle`, keyed by room). **Braziers:** every brazier in the room lit (any shot lights one) within `BRAZIER_SECONDS` of the first, each burning down in stepped frames. **Pressure plates:** each held down by a weight: a body, a decoy, a familiar or a stone that lies in the room for it (pushed by walking into it), so one player alone can always hold them all. A puzzle's state (runes stepped, braziers' timers, plates held, the stones' cells) is room state on the tick, hashed, snapshotted and kept in a biome's rest data; a wrong step resets it in stepped frames, never a punishment.
- **Placed by the generator** (`MapRules.gates`, a `GateRule` list: which gate, how often, on which kinds), only on side ways: a gate is never on a room's way to the boss (`rule_problems` checks every gate against the way, over many seeds). Behind gates sit the rewarding kinds: every treasure room and every secret room's chest (a secret room is behind its rock already), sometimes a Spellmerger's way (the owner's second answer F); a fight never stands behind one alone. A biome mixes build and puzzle gates (`GateRule` weights), so a run whose build passes few gates still opens some by puzzles.
- **A build gate's need is in the run's loot** (a puzzle gate needs none): each gate names its need (an element, a card, a card trait such as "crosses holes"); the generator only places a gate whose need is in the biome's drop and altar pools (`RewardCards` and the tables, at least `gate_need_least` cards that meet it), so a run can always find the answer. The need is shown on the gate (its symbol, the element's colour) and on the Y map, dimmed until a seat holds a card that meets it (Feel and the HUD read the seat's inventory, as the builder does).
- **Coming back is quick:** the map's teleport (`MapTeleport`: to any cleared room, alone, out of a fight) already exists; a gate passed once is marked passed (its state in the room, hashed and snapshotted: its need mark on the Y map goes, and a rock or key door stays open for the others).
- **Seen before reached:** the dimmed rooms (decision 12) show what lies behind a gate (a treasure room's shape and symbol), never its foes or loot; a secret room stays hidden until found, as now.

#### Still water (OW5)

- **A new cell kind, water,** on the room grid (as holes are a kind of cell, docs/milestones/hub-rework.md): not walked on, not fallen into (a body stops at its edge, as at a wall's foot); shots fly over it.
- **Frost freezes it:** a frost hit (a status `frost` applied to the cell, as fire burns cover) turns the water cells within its reach to ice for `ICE_SECONDS` (20), freezing in at least 3 stepped frames from the hit outward, walked on and slid on; ice melts back in stepped frames too (Smooth), and a body still on it when it melts is pushed to the nearest dry cell (never drowned: a fair rule). **The water comes back:** a water gate counts as passed once frozen (its Y map mark goes), but the water returns, so a player on the far side freezes it again (whoever crossed with frost still holds it) or leaves by the map's teleport. The freeze is state on the grid (a per-cell timer, like cover's), hashed and snapshotted; **Lightning arcs along water** (the owner's second answer H, built in OW5): a lightning hit on water runs through every water cell joined to it (a flood over the grid, bounded by `ARC_CELLS_MOST`) and strikes each body standing within one cell of that water or on ice joined to it, once (a step's hits of one spell on one body are one hit); the arc is drawn along the cells in stepped frames.
- Water lies only where a room's template has it (the room editor's stand-in), and as a gate across a side way's bridge.

#### B. Open ground

- **A new room kind, `open`** (`content/room_kinds/open.tres`), fill `roaming` (one more of `RoomKind.FILLS`), **no seal** (`ends` none; connected-biomes decision 10, "fight mouths seal one way", keeps for every fight room and only those): a wide room, larger than a fight's, from new open templates (OW9).
- **Its foes are spawned at its first wake** from its budget (as a fight's, by depth and players), in small groups at its template's spawn zones, and **roam**: each group walks a patrol among the room's zones (rolled at fill, purpose `roam`, keyed by room and counted) and fights whoever comes within its sight. Nothing ends the room: it is "quiet" when its foes are down, and shows the done look then.
- **Wandering elites:** an elite in an open room has a longer patrol, across the open rooms joined to its own by bridges (its route of room ids rolled at fill under `roam`). A foe crossing a mouth stands in that room for room life, as bodies already move across mouths (connected-biomes CB3), but keeps its **home room** (state) for its loot budget and its leash. **A leash:** a roaming foe never enters a room that is not open (a fight, a special room); chasing a wizard, it stops at such a room's mouth and turns back to its patrol, so nothing roams into a sealed fight or a shop.
- **Room life and sleeping:** an open room wakes and sleeps as any (CB3: awake while a wizard is near, asleep and frozen otherwise); a wandering elite asleep in a sleeping room waits there until a wizard wakes that room, so the whole biome never steps at once. Everything is in the tick, state, and the same on every machine.
- **The camera** is the Voronoi camera as now: an open room is only a large room.
- **Loot:** an open room's card budget is set at its first wake (the wizards present then, as a fight's at its seal), drawn without replacement over the foes whose home it is; a wandering elite drops its staff as any. **Spawning** at first wake uses the dice rooms already spawn by (RoomSpawning's purpose, keyed by room and counted). **Landmarks:** small places in an open room's template (a ruined shrine, a fallen statue) with a cache (a lying item of common to rare, rolled at the room's first wake under `landmark`, keyed by room), shown on the Y map as a small symbol once seen.
- **How many:** 3 to 5 open rooms a biome by the kind table, and the direct way crosses one (the owner's second answer G). An open room on the way does not count toward `fights_on_way` (5), since it never seals; its card budget counts as a fight's.

#### C. The world: biomes joined like rooms, laid around the players

Replaced on 2026-12-09 by the owner's decision 14 (the first version, biomes in a fixed order with a rest room between, is gone). The world is the biome map one level up: **a biome is a room of the world**, and the world's biomes are joined the way a biome's rooms are, by walkways the party walks across. Everything a run will cross is made at its start; only what stands near the players is laid.

- **The world map** (`WorldMap`, a new class beside `BiomeMap`): the run's biomes as nodes and **passages** as the joins between them, made at the run's start from the run's seed (purpose `world_map`, then each biome's own map under purpose `biome_map`, keyed by the biome's index, so one biome's map never shifts another's; made then, not when reached, so no machine generates mid-run). Its shape comes from **`WorldRules`** (on `RunDefinition`, beside its `biomes` list): a world style (long, branching, loop, hub and spokes), as a biome's `MapStyle` gives a biome its shape.
- **The recursion is in the generator, not copied:** the graph part of `BiomeGenerator` (nodes, joins, depth, style weights, `rule_problems`) is split out into a graph builder both levels use; a biome's level places room templates at the nodes, the world's level places whole biomes. One set of rules about depth and branching, tested once.
- **Every biome is visited in a run, and fresh every run** (the owner, 2026-12-09): the world holds the run's biomes and nothing more, in a graph rolled anew each run.
- **A biome is a room of the world:** entering it is free, as walking into a room is; **going on past it needs its boss down**, as leaving a fight needs it cleared. A biome's passages onward open as its boss falls (they show sealed before, on the Y map and in the world); the passage it was entered by always stays open, so the way back is never shut. **A biome left keeps its state** (cleared rooms stay cleared, gates stay passed, loot left on the floor stays: a reason to come back with merge duplicates), kept in its pieces' summaries (below), and the map's teleport reaches any cleared room of any biome reached. The start biome is the world's start room; the party chooses which open passage to take next.
- **Passages:** a passage joins a socket on a **border room** of one biome (a room the world's generator marks; its template has a socket free for it) to a border room of the next. It is a walkway template of its own, longer than a bridge, built from pieces as bridges are (straights, turns), and on the 32 px grid like every piece. Each passage holds a **rest room** at its middle (the kind `rest`: a campfire that heals, a small shop and a Spellmerger, no foes): the direct way's economy (the owner's answer L) holds, since every other shop, Spellmerger and chest room stays off the way. All in **one world space**: each biome at its own offset (`WorldMap` keeps them), far enough apart that no room of one overlaps a room of another; the passages span the dark between.
- **The run's end:** when every biome's boss is down, a **last gate** opens in the start biome (a gather door, connected-biomes decision 25, bringing every standing wizard from anywhere, the owner's answer M) to the last fight; its portal home ends the run. Until a real last boss exists (M6), the last gate is the start biome's portal home.
- **Nobody waits:** each player walks where they like; players may stand in different biomes at once (the Voronoi camera splits by distance, as now). Every boss gate counts and brings every standing wizard wherever they are (the owner's answer M).
- **Starting without a second biome's content** (new biomes are M6 content): the crypt in three levels as stand-ins, **the Vaults**, **the Deep Vaults** and **the Lower Vaults**: the same templates and enemies, each with its own `MapRules` (map style, light, more elites). A real biome slots in later as one more `MapRules` in the list.

##### Laid around the players (room streaming)

The owner asked on 2026-12-09 whether walking between biomes can work "without sacrificing memory and performance … a dynamic load of things in a radius around the players and unload of things further away". It can, on one rule: **what is laid is decided by the simulation, from the state, never by the camera, the window or real time**, so every machine lays and frees the same rooms on the same tick, and snapshots and online play hold.

- **Three levels a piece** (a room, a bridge or a passage): **unlaid** (only its summary, below, as data), **laid** (its nodes and its part of the grid exist; it may sleep), and **awake** (laid, and stepping: room life's `wake`, CB3, unchanged). Today every piece of a biome is laid from the start; after this step only the pieces near a body are.
- **The radius is counted in joins, not pixels:** a piece is laid while a wizard (standing or downed) or a body that may move between rooms (a possessed foe, a wandering elite, a decoy) is in it or within `LAY_JOINS` joins of it (2: the room a wizard is in, its bridges and the rooms beyond them, so a bridge never ends in nothing); a laid piece is freed when nothing has kept it laid for `UNLAY_TICKS` (a few seconds, so walking back and forth over a mouth never lays and frees it each tick). A map teleport's target, a portal's far end and a pocket's rooms are laid as the teleport or the portal begins, so they are ready on arrival (`MapTeleport`'s arrival already takes time). The counts are numbers in `WorldRules`, to be set from what OW10 measures.
- **A piece's summary** (state, hashed, in every snapshot): what of its own state it needs to be laid again exactly, as its room life's flags, its fight's queue and what still stands in it, gates passed, ice, puzzles, cover burnt, lamps, its shop's shelf and fountain's pool, landmark caches. What lies on its floor stays the Items area's, keyed by room, as now. **Bodies in a piece being freed:** a sleeping foe is kept as a row of the summary (its kind, health, place, home room) and stood again as the piece is laid; nothing awake is ever in a piece being freed, since an awake piece has a body in it, which keeps it laid.
- **Laying is laying a restored world:** a piece is laid from its template, its mirroring and its summary, the same path `BiomeWorld.rebuild_derived` lays a world by after a snapshot, so there is one way to lay a room, not two. The step that adds any room state adds it to the summary, and the test that sleeps and wakes every kind of room (below) names what is missed.
- **The grid in pieces:** today one `RoomGrid` spans the whole biome. It becomes a grid of chunks, a chunk a laid piece, so its memory follows the laid pieces, not the world. The native kernels that walk it (`BodyKernel`, `ShotKernel`'s rays) walk chunks, mirrored to the bit in C++ and checked byte for byte by the existing kernel tests (`test_native_kernel.gd`, `test_wall_slide.gd`, `test_body_walk.gd`, `test_body_move.gd`, `test_grid_rays.gd`, `test_ray_walks.gd`), with pieces laid and freed between steps.
- **At the edge of what is laid:** a foe never walks into a piece that is not laid (its leash, B, already stops it at rooms it may not enter); a shot reaching an unlaid piece's mouth stops there, as shots already stop at doorways; a move spell's way (decision 11 of connected biomes) is checked only across laid pieces, which every reachable way is, since a wizard's own piece and its joins are laid.
- **No hitch:** laying a piece's game part (its placements, its grid chunk, its bodies) happens on the tick it is wanted, the same on every machine; its drawing (the ground drawn from the mirrored shape, CB4; cover, mist and light) is view only and may be spread over the next frames, since a piece is laid a join before any wizard can reach it. The ground's drawing is cached per template and mirroring, so laying a template a second time draws nothing.
- **Snapshots and joiners:** the world map, every summary and the laid set's timers are state; the laid nodes are not. A restore, or a machine joining online, lays the pieces the restored state says are laid, as a restore lays a biome now.
- **Measured before it ships** (OW10, on desktop and the web build, numbers in the PR): memory and node count against the number of rooms laid, the time to lay and free a piece (the walk across a bridge at most one frame over the budget), snapshot size with a whole world of summaries, and the run's start with every map made (within the death-to-new-run budget, DESIGN.md "Short loops").

- **The run's length is no longer a rule** (the owner, 2026-12-09: "A run can be longer than 20-30 minutes. The max run length is NO LONGER a rule."): a run lasts as long as its world takes. OW11 still times the direct way and a full exploring run with bot runs and writes the times in its PR, for balance and the save's needs, not against a cap.

#### D. Pocket worlds

- **A rare portal** to a pocket world (the owner's second answer J): in about one secret room in four (`MapRules.pocket_chance` 0.25, rolled with the map) or from a **rift shard**, a top-tier usable item (fabled) that opens a portal where it is used.
- **A pocket world** is a small biome (2 to 4 rooms) from its own `MapRules` (`pocket_*`), made as its portal first opens (purpose `pocket`, keyed by the portal's source and counted), laid in its own place in the world space like any biome (C's machinery), harder than its depth (two scaling steps up, more elites), ending in a chest room of rarer things (one tier richer).
- **A quick way out:** a portal back to where it was entered stands in every pocket room. Once its last room is cleared, the pocket closes when no wizard is in it, standing or down (a downed one is not left behind: it closes only after the last body is out); its state and any loot left in it are dropped, nothing to come back to (unlike a biome, 13C). The portal's opening and closing play in at least 3 stepped frames. Nobody waits: each player goes in and out on their own.

### Events (first version)

| Event | Sender | Heard by |
| --- | --- | --- |
| `gate_passed(room, gate)` | flow | feel, hud (the Y map) |
| `piece_laid(piece)`, `piece_unlaid(piece)` | flow | feel (draws and frees its look) |
| `biome_reached(index)`, `biome_boss_down(index)` (its passages onward open), `last_gate_opened()` | flow | run, feel, hud |
| `pocket_opened(source, place)`, `pocket_closed(source)` | flow | feel, hud |
| `pocket_open_requested(actor, place)` (a rift shard's use) | player (the inventory's use) | flow |
| the existing `run_room_filled` gains the room's loot scale (OW2) | run | flow, rewards |

### Determinism, snapshots, 1–4 players

- **New rolls,** each keyed and counted under its own purpose: `roam`, `landmark` and `puzzle` (by room), an open room's spawning under the rooms' existing spawning purpose (by room), `world_map` (once a run), `biome_map` (by biome index), `pocket` (by source). What is laid is decided from the state alone (bodies' rooms and the laid timers), never from the camera. The gate-needs check is a pure function of the map and the content.
- **New state:** gates passed, the ice timers, puzzles' runes, braziers, plates and stones, blocks' cells, vines burnt, lamps lit, open rooms' woken flags, patrols and route places, each foe's home room, landmark caches; the world map, each biome's offset, which passages are open, each piece's summary and laid timer, the lying loot by room; a pocket's map and its rooms while it is open. **A piece freed** keeps all of its state in its summary: each step that adds room state adds it there, and OW10's test lays, frees and lays again every kind of room and compares its state's hash.
- **1 to 4 players:** nobody waits: gates and puzzles are passed by one player alone; players may stand in different biomes; the boss gate brings everyone (the owner's answer M).

## DESIGN.md

"Short loops" changed on 2026-12-09 (decision 15): runs of 20–30 minutes are no longer a rule; about 3 seconds from death to a new run stays. To read again when this is planned: pillar 2's no-waiting rules with players in different biomes (the owner's answer M).

## Draft steps

Renumbered from the run loop's first draft (OW1 to OW12 there). Not final: to be planned again after the run loop's playtest. Every step comes after the run loop's checkpoint, all its RL steps merged; each runs in order (each touches the generator or `content/runs/crypt.tres`); RL steps named in "After" are the run loop's.

| Step | What | Main files | After | In parallel with |
| --- | --- | --- | --- | --- |
| OW1 | **Layouts repeat:** unique first, then mirrored repeats, never two neighbours alike; `rule_problems` and the generator's tests | gameplay/run/biome_generator.gd, gameplay/run/README.md, tests/gameplay/run/test_biome_generator.gd | — | OW3 |
| OW2 | **Bigger biomes:** the crypt to 20–28 rooms and 5 fights on the way, `KindRule.off_way`, richer side fights (the loot scale in `run_room_filled`), build time, memory and snapshot size measured with OW3's layouts in | content/runs/crypt.tres, core/base/kind_rule.gd, core/base/map_rules.gd, gameplay/run (`biome_generator.gd`, `run.gd`), gameplay/rewards/loot.gd, events.gd | OW1, OW3, RL6b (crypt.tres, the merger to place), RL5b (run.gd) | — |
| OW3 | **New crypt fight layouts:** 4 more (20 in all), one or a few a PR | content/rooms/crypt/ (new rooms only) | — (any time) | OW1 |
| OW4 | **Gates:** `GateRule`, gates placed only off the way, their needs checked against the biome's loot, gates passed, their looks and Y map need marks | core/base/gate_rule.gd, core/base/map_rules.gd, gameplay/run/biome_generator.gd, content/runs/crypt.tres, gameplay/flow (a new `gates.gd`), gameplay/feel, hud (the Y map), events.gd | OW2, RL10 (the dimmed rooms), RL9 (hud and flow lane done) | — |
| OW5 | **Still water and the build gates:** the water cell, frost freezing it, ice melting, a body put on a dry cell, lightning arcing along water, its look; water gates; thorn vines, the heavy block, the dark way; the walk and ray kernels mirrored in C++ and `native/bin/` rebuilt | core (the room grid's cells), native/ (`BodyKernel`, `ShotKernel`), gameplay/combat (frost on cells), gameplay/feel, gameplay/run/biome_generator.gd (water gates), content/rooms/crypt (water in a few templates) | OW4 | — |
| OW6 | **Puzzle gates:** rune order, braziers, pressure plates and their stones, a wrong step's reset, their looks; their state in the room | gameplay/flow (a new `puzzles.gd`), core/base/gate_rule.gd, gameplay/run/biome_generator.gd (puzzle gates placed), gameplay/feel, content/rooms/crypt (puzzle zones in a few templates) | OW5 | — |
| OW7 | **Open ground's engine:** the `open` kind and fill `roaming`, no seal, groups that roam, wandering elites across open rooms, the leash, home rooms, the card budget at first wake, open rooms in the kind table; open spawn and landmark zone names | core/base/room_kind.gd, content/room_kinds/open.tres, content/runs/crypt.tres, gameplay/flow (`room_life.gd`, `room_spawning.gd`), gameplay/ai (patrols, leash), gameplay/rewards/loot.gd | OW6 | — |
| OW8 | **Landmarks:** caches, their symbols on the Y map | gameplay/rewards (a new `landmarks.gd`), gameplay/feel, hud (the Y map) | OW7 | OW9 |
| OW9 | **Open templates:** wide crypt rooms with open spawn and landmark zones, a few with water | content/rooms/crypt/ (new rooms only) | OW7 (zone names), OW5 (water) | OW8 |
| OW10 | **Laid around the players** (on one biome): the three levels a piece, the radius in joins and the freeing delay, pieces' summaries (every room state so far: gates, ice, puzzles, open rooms, landmarks, sleeping foes), laying through the restore's path, the grid in chunks with the walk and ray kernels mirrored in C++ and `native/bin/` rebuilt, the drawing spread and cached; memory, lay times and snapshot size measured | gameplay/flow (`biome_world.gd`, `room_life.gd`, `map_teleport.gd`), core (the room grid's chunks), native/ (`BodyKernel`, `ShotKernel`), gameplay/feel (the ground's cache), events.gd | OW8, OW9 | — |
| OW11 | **The world map:** the graph builder split out of `BiomeGenerator` and used at both levels, `WorldMap` and `WorldRules`, border rooms, passages and their rest rooms, biomes at offsets in one world space, passages onward opened by a biome's boss, the teleport across biomes; three crypt levels as stand-ins; the direct way and a full run timed by bot runs | core/base (`world_rules.gd`, `run_definition.gd`), gameplay/run (`biome_generator.gd`, a new `graph_builder.gd`, `world_map.gd`, `run.gd`), gameplay/flow, content/runs/crypt.tres, content/room_kinds/rest.tres, content/rooms/crypt (passage pieces), events.gd | OW10, RL9 | — |
| OW12 | **The run's end:** the last gate in the start biome once every biome's boss is down, bringing everyone (the owner's answer M), its portal home; scaling across a world the party crosses in its own order (open question 1) | gameplay/flow (`gather_doors.gd`, `departure.gd`), gameplay/run (scaling), events.gd | OW11 | — |
| OW13 | **Pocket worlds:** the portal in secret rooms, the rift shard and its use, pocket maps, the way out and the close | core/base/map_rules.gd, gameplay/run, gameplay/flow, gameplay/items (the shard's portal), content/items (the rift shard), content/rewards, events.gd | OW12, RL1 (fabled) | — |

## Tests (first version)

- **OW1:** over many seeds of a made-up biome with few templates: every template used once before any repeat, no repeat in a used mirroring, no two neighbours alike, never "not made" for want of templates.
- **OW2:** over many seeds, 20–28 rooms, 5 fights on the way, every off-way kind off the way; a side fight's card budget scaled; build time, memory and snapshot size in the PR.
- **OW3:** each new room's own validation (its sockets, zones, kinds) as the crypt rework's rooms; `test_snapshot_game.gd` plays a wave in it.
- **OW4:** over many seeds, no gate on any way to the boss, every gate's need met by the biome's pools; a gate passed stays passed through a snapshot.
- **OW6:** each puzzle solved by one player alone with the starter builds; a wrong step resets; a puzzle's state through a snapshot and a biome's rest; determinism.
- **OW5:** lightning on water strikes each body by the water once; thorn vines burn, the heavy block slides a cell a push, the dark way lights; `test_body_walk.gd`, `test_wall_slide.gd`, `test_body_move.gd`, `test_grid_rays.gd` and `test_native_kernel.gd` byte for byte with water and ice; a frost hit freezes water within its reach, ice is walked on and melts in frames, a body on melting ice is put on a dry cell; the grid's state through a snapshot; determinism.
- **OW7 and OW8:** an open room never seals; groups roam and fight; a wandering elite crosses only open rooms and sleeps with a sleeping room; the card budget drawn exactly; `test_snapshot_game.gd` in an open room; determinism with roaming foes.
- **OW10:** every kind of room laid, freed and laid again comes back with the same state hash (its summary misses nothing); what is laid is the same on every machine and through a snapshot (`test_determinism.gd`, `test_snapshot_game.gd` with pieces laid and freed); a teleport's target is laid before arrival; nothing walks or shoots into an unlaid piece; the kernel tests byte for byte across chunks; memory, lay times and snapshot size in the PR.
- **OW11:** over many seeds, every world's rules kept (`rule_problems` at both levels from the one graph builder), every biome reachable, no rooms of two biomes overlapping, each passage's rest room; one biome's map never shifts another's rolls; a left biome's cleared rooms and ground come back the same; the bot runs' times in the PR.
- **OW12:** the last gate opens only with every biome's boss down and brings every standing wizard from anywhere; its portal ends the run.
- **OW13:** a pocket from a secret room and from a shard, its way out, its close; its rolls keyed apart.

## Open questions for the owner

Raised by the rewrite of part C (2026-12-09); the rest come when this is planned again after the run loop's playtest.

1. **Scaling when the party chooses the order:** a biome's difficulty by its depth in the world graph (set as the world is made: a far biome is hard whenever it is reached), or by how many biomes' bosses are already down (it grows with the run, whatever the order)?
2. **The boss gates in a world of many biomes:** the owner's answer M brings every standing wizard from anywhere to a boss gate. With players spread over several biomes, does every biome's boss gate still pull everyone, or only the last gate, a biome's boss gate gathering only who is in that biome?
3. **How big a world:** how many biomes once M6's content is in (three with stand-ins until then), and does a world ever hold a biome twice?
