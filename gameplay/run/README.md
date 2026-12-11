# Run

## Purpose

Run lifecycle: start, seed, the biome map, the run's tally and its end (the summary's panels are the HUD's). A run has one seed: the same seed gives the same map, rooms and rolls.

## The area

- **`run.gd`, the autoload `Run`:** on `run_begun(run_id, players)` (from Flow, after `Tick.begin_run` dealt the seed) it makes the world of run definition `run_id` (registry folder `runs`) once, with `WorldGenerator.generate` (open-world OW11a), and takes its start biome's map, from `Registry.run_content()`, `Registry.run_shapes`, the run's chance (`Sim.found`) and its players. It then sends, in order: `run_stats_ruled`, one `run_room_filled(room, enemies, scale, group, refill_at, stagger, elites, elite_staffs)` per room (each elite's rolled staffs, `EliteStaffs` in `elite_staffs.gd`, docs/milestones/run-loop.md, RL5b: one, two from depth 5, three from depth 8; each one's tier by the chests' tier weights at the room's depth, its numbers that tier's rules', its cards a build rolled onto it (the last a carrier), all under `staff_roll_elite*` purposes keyed by the room, counted by the elite staffs filled; sent as `StaffRow`s; the elite card is not on them), then `run_biome_chosen(map)` (a copy), which Flow lays and plays.
- Rooms hold layout only; what fights in a room is the map's.
- **Scaling:** `BiomeMap.room_levels` / `level_of` (by depth only; more players never sharpen aim) and `room_scales` (`RunScaling.room_scale`, by depth and players) grow the budget (`RunScaling.scaled_budget`) and, via gameplay/difficulty (`run_room_scaled`), health. A later joiner plays the map as made.
- **Pace:** `group`, `refill_at`, `stagger` come from the biome's `MapRules.spawning` (`SpawnRules`) via `RoomFill.pace`; send plain numbers in `run_room_filled`, never the Resource.
- **State:** `map` (a `BiomeMap`) is run state, hashed and snapshotted; joins the Tick with no step, renewed at each run's start (`Tick.RUN_ORDER`). In the hub there is no map. Flow keeps its own copy (`BiomeWorld.map`).
- **Unlocks:** the map is made by `RunDefinition.changed_by(sim.unlocks)`. Unlocks are the run start's (`Sim.unlocks`, from the host's save in the replay header), never this machine's save during a run. `unlocks_now` (the frames service's source, `Frames.set_unlocks_source`) gives only the save's flags some `RunDefinition.flags` names.
- **The run's end** (docs/milestones/run-loop.md, RL9): `RunTally` (`run_tally.gd`, the member `tally`: state, hashed and snapshotted, renewed at each run's start) counts by seat, in one fixed-size array added to in place: foes downed (`enemy_died`), damage dealt and taken (`damage_dealt`: on a seat's wizard it is taken, else the hitter's dealt), coins gathered (`item_picked_up` of a coin, `card_sold`) and spent (`coins_spent`), cards picked up (`item_picked_up` of a card, `reward_taken` of one), merges (`card_merged`), rooms cleared (`room_cleared`, every standing seat's) and times downed (`player_downed`); and the run's seed, definition, biome style, ticks and outcome. An actor is mapped to its seat through the actor table (the seat whose own body it is, else the seat driving it), never taken as a seat. On Flow's `run_outcome_reached(victory)` the tally ends and Run sends `run_ended(victory)`, then `run_summary_told(rows)` (`RunTally.rows`: plain values, a row a seat that took part, the party's best of each stat worked out once here), before the restart to the hub clears the run. Out of a run, and a second time, it says nothing.
- **No map:** an unknown definition or `BiomeMap.not_made` answers nothing, with a warning; Flow starts no run.

## The biome map

- **`BiomeMap`** (`biome_map.gd`): one biome as a continuous world: rooms (template id, place on the 32 px grid, mirroring, kind), bridges (walkway template, place, mirroring, `bridge_ends`), runes (`add_rune`), each room's depth (`work_out_depths`). Plain packed rows, hashed and snapshotted as is; a joining machine never makes its own.
- API: `problems(shapes)`, `room_scales`, `enemies_of`, `fill_room`, `style`, `not_made`, `is_made`, `elites_of`, `neighbours`, `joins_of`, and each room's gate (`gate_of`, `need_of`, `set_gate`, `has_gates`, `clear_gates`: rows `room_gates`, `room_needs`). Test maps: `tests/support/biome_maps.gd`.

## The world map (open-world OW11a)

docs/milestones/open-world.md, "C. The world". A run's world is the biome map one level up: its biomes the nodes, joined by **joins**, each an ordinary bridge between two biomes' border rooms. Made as data at the run's start; only the start biome is played yet (OW11b lays and walks the rest, opens joins as bosses fall, shows hidden joins and teleports across biomes).
- **`WorldGenerator.generate(definition, content, shapes, sim, players)`** (`world_generator.gd`): a pure function to a `WorldMap`. Each of the first `WorldRules.held` biomes of `RunDefinition.biomes` made by its own rules (`BiomeGenerator.made_biome`, purpose `biome_map`, keyed by its index: `BiomeGenerator.dice_attempt`, the first biome's keys as they always were, so its map is the one a run of one biome makes, and one biome's map never shifts another's); then under purpose `world_map` (`PURPOSE`, keyed by the attempt) the style (`WorldRules.STYLES`: long, branching, loop, hub) and each biome's parent; each biome set beside its parent where a walkway (`MapRules.walkways_up_to` `WorldRules.longest_join`) spans from a free socket of a border room (no dead end, not the boss's, no secret room, behind no gate) to its start room's kept socket, every room the larger `room_gap` clear: the **main join**; then `hidden_least` to `hidden_most` **hidden joins** a pair, where free border sockets line up a walkway apart (the loop style's last biome also to the start biome). A biome with no place is made afresh under keys of its own (`remade`), every biome before it kept; up to `ATTEMPTS`, then `not_made` says why.
- **A later biome's entrance** (`Growth.entrance`): every biome past the first starts at a rest room (`WorldRules.rest_kind`, its `MapRules.start_kind`), one of its sockets kept free and everything past the line through it kept clear of rooms and bridges, so the biome lies behind its entrance and the main join meets it on the biome's edge: the rest room is each main join's far border room.
- **`WorldMap`** (`world_map.gd`): `levels`, `biome_maps`, `offsets` (each biome's place in one world space; biome 0 at the origin), and the joins' rows (`join_templates`, `join_places`, `join_mirrors`, `join_ends`: biome, room and socket for each of the walkway's sockets, `join_hidden`). `problems(shapes)`, `copy`, `same_as`, `start_biome`, `joined_with_hidden`. Not kept as state yet: Run takes its start biome as `map`.
- **`GraphBuilder`** (`graph_builder.gd`) over **`MapGraph`** (`map_graph.gd`: nodes and each node's neighbours): the graph logic both levels share, depths, way distances, what is reached past blocked nodes, the cheapest way, the unreached, the goal deepest, a dead end's one join, a tree. `BiomeMap` (rooms by bridges and runes) and `WorldMap` (biomes by main joins) both answer it, and both levels' `rule_problems` read their graph through it.
- `WorldGenerator.rule_problems(world, definition, content, shapes)`: every biome by `BiomeGenerator.rule_problems`, the world sound, the main joins a tree reaching every biome and shaped by the style, each main join's far end its biome's rest room one join deeper, hidden joins between neighbours (or the loop's way home), every join a walkway of the near biome between two border rooms, rooms of two biomes `room_gap` apart.

## The biome generator

- **`BiomeGenerator.generate(definition, content, shapes, sim, players)`** (`biome_generator.gd`): a pure function to a `BiomeMap`; it reads no node. Its steps (style, kinds, the way, rooms off it, loops, extra entrances, fill and elites) and their `MapRules` / `MapStyle` numbers are in the script's class doc. `joins_left` is 0 for a made map.
- **Compact biomes** (the owner, 2026-12-08: short bridges, "have the rooms be laid out more together"): a style's `MapStyle.compact_pull` weighs a placement by the pockets it leaves (a free doorway of the new room and one of another room that a template not yet placed would join, a bridge from each) and `near_pull` by the rooms within a bridge's reach; with a compact or loop pull every template's placements off every room are weighed at once. Loops and extra entrances then close in the pockets. `tests/screenshots/biome_layout_stats.gd` prints, by style, the extra joins a map and how clustered the maps are over any number of seeds.
- Rolls only through `sim.chance(&"biome_map", ...)` via `MapDice`; secret ways under `SECRET_PURPOSE`, the rooms standing in place of another line's under `REPLACE_PURPOSE`, keyed and counted so no other roll shifts.
- **A room in another's place** (`KindRule.replaces`; the owner, 2026-12-08: the mini boss's lair is one of the secret rooms, sometimes): once the kinds are rolled, each room of the replaced line is one of the replacing line by its `chance`, up to its `max_per_run` and the templates hosting it; it adds no room, its rooms count as the replaced line's (`least`, `max_per_run`), and where it cannot be placed (no depth its content fills) a room of the replaced line stands there. Both lines keep the same rows and dead end (`MapRules.biome_problems`). A line the content cannot fill (no mini boss for the biome) is left out (`required` false), so the maps are as before. The crypt: `lair` replaces `secret` by 0.33, one a biome.
- A seed with no placement retries (`ATTEMPTS`); a map not made, or a definition with problems (`RunDefinition.biome_problems`, `MapRules.biome_problems`), says why. `rule_problems(map, rules, content, shapes)` checks a made map.
- Rules every map keeps: places on the 32 px grid; unique first, then mirrored repeats, never two neighbours alike (decision 11, docs/milestones/open-world.md: every template hosting a room's kind stands once before any repeats, the start room's not counted; a repeat only in a mirroring its template has not had in the biome, so a template with every mirroring used is out; never in a room joined by a bridge, a seam or a rune to a room of the same template; a safety net, so a biome never runs short, and a biome whose templates suffice rolls as before); slab `MapRules.room_gap` clear of other rooms (0 in the crypt: slabs may touch, never overlap); every bridge a walkway no longer than `MapRules.longest_bridge` (64 px in the crypt); a bridge over its two rooms only; every bridge's two ends meet two sockets facing each other; every socket without a bridge stays lip; boss deepest; a room of a `KindRule.before_end` line (the crypt's fountain) the one room joined to the boss's (the way's last before it); enough fights on every way to it; each kind at a depth it takes; a secret room is a dead end that no loop or extra entrance joins; locked and gated rooms keep one door; a room of a `KindRule.off_way` line (the crypt's treasure rooms, Spellmerger, shop and challenge room; open-world OW2, decision 10) stands off every shortest way from the start room to the boss, at least `off_way_least` joins from it (`BiomeMap.way_distances`), never on the way and never brought onto it by a loop or an extra entrance.
- **Side fights** (open-world OW2): a fight room off every shortest way to the boss (`BiomeGenerator.loot_scales`, worked out from the map as made, never state) is sent with the biome's `MapRules.off_way_loot` (the crypt's 1.5) as `run_room_filled`'s loot scale; every other room with 1. Rewards scales its card budget by it and rolls its cards a tier richer.
- **The crypt's size** (open-world OW2, decision 10): 20 to 28 rooms, 5 fights on the way, its styles' `way_share` low (0.28 to 0.55), so a party may go straight for the boss or explore many side rooms.
- **Rewards:** Flow tells a cleared room's chest table with `room_rewards_due`. Only the chest rooms (treasure, challenge, secret, boss, the mini boss's lair) name a table; an ordinary fight's clear is due nothing (docs/milestones/run-loop.md, RL3b).
- **The crypt:** made from its own templates; its validator names nothing. `MapRules.start_only` makes the start room alone (a test's pinned room, `bench/pinned_run.gd`).

### Gates (open-world OW4)

docs/milestones/open-world.md, "A. Come back with the right build: gates". `MapRules.gates` is a table of `GateRule`s (core/base/gate_rule.gd): which gate (`key`, a key door; `rock`, a cracked rock one element breaks), before which kinds, how often (`chance`) and against the other lines naming a kind (`weight`). After the fill the generator places them (step 7, `BiomeGenerator.place_gates`, under its own purpose `GATE_PURPOSE`, so rooms and fill roll as before): each room past the start room whose kind a line names rolls one of those lines whose gate has a need the biome's loot gives (`MapRules.gate_needs`: a key door's a key, which the run always drops; a rock's an element whose card the biome's reward tables give at least `gate_need_least` times), stands behind it by its chance, and rolls its need. A room with more than one join whose gate would leave a fight or the boss reached only through gates stands behind none.
- **Never on the way:** a gated kind's line is a dead end or off the way, never the way's end (`MapRules.biome_problems`); `rule_problems` (`gate_problems`) checks every gated room off every shortest way to the boss, the boss and every fight reached through no gate, every gate one the table puts before its kind and every need one its gate may name.
- **The crypt:** a key door before every treasure room, a rock before every secret room and lair (chance 1, as before gates were rules); a kind entering by a secret always stands behind a sure rock (its hidden way opens with it). The rock's element is the generator's now, from the crypt's loot (Flow rolled it before).
- A map made by hand (a test's) has no gate rows; Flow gates it by the default run's rules as the biome begins.

### Three ways into a secret room

A room of kind `RoomKind.DOOR_SECRET` is reached by a way rolled from `MapRules.secret_ways` / `secret_way_weights` (falling back in order to the others weighted above 0):
- **hidden bridge:** placed as any room;
- **wall to wall:** rectangles touching, never overlapping, joined by a seam (`RoomBase.seam`, 64 px; `MapRules.biome_seams`, never in `biome_walkways`), the gap waived (with `room_gap` 0 a bridge's rooms touch too: a seam differs by its look, the rooms' own flagstones behind a secret rock, and the secret room stays unseen, never dimmed);
- **rune:** joined by no piece (`BiomeMap.add_rune`; the socket stays free).
A rune counts as a join wherever joins are read. `rule_problems` names a seam or rune that leads into no secret room.

## Contract

- **Public entry script:** `gameplay/run/run.gd`, the autoload `Run`. Nothing else in the folder is public (tests may read the map scripts).
- **Dependency direction:** `core` ← `gameplay` ← `content`. Use `core/` and the registry only.
- **Events** (defined in `core/events/events.gd`; matches [gameplay/README.md](../README.md)):
  - Sends: `run_stats_ruled`, `run_room_filled`, `run_biome_chosen`, `run_ended`, `run_summary_told`; later `run_started`.
  - Listens to: `run_begun`, `run_outcome_reached`, and for the tally `enemy_died`, `damage_dealt`, `item_picked_up`, `reward_taken`, `coins_spent`, `card_sold`, `card_merged`, `room_cleared`, `player_downed`.
- Areas never call each other directly; they talk through events. Shared rules: [gameplay/README.md](../README.md).

## Allowed files

`.gd` and `.tres`, plus `.uid`, `.import` and `.license` files. Limit: 1 MB per file. Typed GDScript only; no banned APIs.

## Example to copy

`run.gd` and `tests/gameplay/run/test_run.gd`; the map's scripts `biome_generator.gd`, `biome_map.gd`, the world's `world_generator.gd`, `world_map.gd` (shared: `graph_builder.gd`, `map_graph.gd`, `map_dice.gd`, `room_fill.gd`). `tests/screenshots/shot_world_map.gd` draws a 3-biome world as data. Steps and test layout: [gameplay/README.md](../README.md).

## Tests

`tests/gameplay/run/test_run.gd`, `test_world_map.gd` (open-world OW11a: the crypt's 2- and 3-biome worlds over many seeds keep their rules at both levels, no rooms of two biomes overlapping, every join an ordinary bridge, each main join's rest room, hidden joins marked; the start biome the map of one biome; one biome's map never shifting another's; the graph builder), `test_run_tally.gd` (the tally, the end's events, the summary panel's timing), `test_biome_map.gd`, `test_biome_gates.gd` (open-world OW4: the crypt's gates over many seeds, none on a way to the boss, every need in the loot; the cellar's gates by weight and chance, a need the loot cannot give never placed; the table's problems), `test_biome_generator.gd` (on `tests/support/made_up_biome.gd`: every style over many seeds, the crypt, bridges and doorways, secret ways; open-world OW2: the crypt's big maps, 20 to 28 rooms, 5 fights on the way, every off-way kind off the way, side fights' loot scale, the validator asking only what repeats need). `tests/benchmark/biome_start.gd` times a run's start on the real game, its map's making and laying, memory and state, the crypt as it is or as it was before OW2 (`--rooms=old`).

```sh
tools/check.sh
ci/build/build.sh --quick
tools/ptest.sh 8 'test_run_rules|test_run_rule_changes|test_run_unlocks|test_runs|test_run\.gd|test_flow|test_biome'
```

## Review questions

- Is a run reproducible from its seed? Does it work for 1–4 players, and never wait for one?
- Does it keep to the dependency direction, without calling another area directly?

History and reasons: [docs/history/gameplay-run-README.md](../../docs/history/gameplay-run-README.md).
