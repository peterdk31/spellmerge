class_name BiomeMap
extends MapGraph
## A biome's map (connected biomes CB2, docs/milestones/connected-biomes.md, "The model"): one
## continuous world of floating rooms joined by bridges. Rooms, each a template (`RoomBase` id), its
## place in the biome's world, its mirroring (`PieceShape.MIRROR_X`, `MIRROR_Y`) and its kind
## (`RoomKind` id); bridges, each a walkway template (`RoomBase.walkway`), its place and mirroring,
## and the two room sockets its own sockets 0 and 1 meet; and each room's depth, the fewest bridges
## from room 0 (the start room); and, once filled (the generator, `BiomeGenerator`, CB5), each room's
## scale and its enemies. Made once (by hand in the tests, by the seeded generator) and
## then **kept as small hashed state** (the run area's and Flow's): a joining machine and a restored snapshot
## never make their own. Only the nodes and the grid's layers are laid again from it
## (`BiomeWorld`, `rebuild_derived`).
##
## Kept as plain packed rows, so its hash and snapshot cost a few bytes a room (CB2 measures a
## 12-room biome: `test_state_declared.gd`, `test_snapshot.gd`, `test_snapshot_game.gd`).
##
## **The rules** (`problems`, from the templates' shapes): every place on the 32 px grid
## (`PieceShape.GRID`, decision 2); every template known, a room's no walkway and a bridge's one,
## each keeping its own rules (`PieceShape.problems`) in its mirroring; a bridge's sockets meet the
## room sockets it names at the same point, facing each other; no socket joined twice; no two rooms
## overlap, nor two bridges, and a bridge joins two rooms and overlaps only those; every mirroring
## one of the four; every room reached from the start room; and its depths worked out.
##
## **Runes** (the owner, 2026-11-20: a secret room may be reached by a secret rune, no bridge at all):
## a rune joins two rooms with no piece between them, its host (end 0: the hidden rune in it, once
## found, teleports a wizard to the other room) and the room it leads to (end 1: a rune there leads
## back). A rune counts as a join wherever who joins whom is read (`neighbours`, `joins_of`: the
## depths, the reach, a dead end's one join); only Flow's runes stand on it (`SecretRunes`).
##
## **A graph** (open-world OW11, `MapGraph`): its rooms are the nodes, its bridges and runes the joins,
## so the graph logic both levels of a run's map share (`GraphBuilder`: depths, the way to the boss)
## reads it as it reads the world's biomes (`WorldMap`).
##
## **A world's map** (open-world OW11b, `WorldMap.combined`): every biome of a run's world in one map,
## the start biome's rooms and bridges first, numbered as its own map numbers them (so a world of one
## biome is its biome's map, row for row), each later biome's after them (a room's world-wide number
## is its biome's first number plus its own, `first_room`), and the joins between biomes last, each an
## ordinary bridge marked in `bridge_joins` (a main join, a hidden join). Each room's biome is in
## `room_biomes` (empty rows: one biome, every room the start biome's). A hidden join is no way at
## all to who joins whom (`neighbours`: the depths, the party map's reveal) until Flow shows it; a
## main join is the world's way, as a bridge is the biome's.

## How many numbers a bridge's `bridge_ends` row holds: room a, its socket, room b, its socket.
const END_FIELDS: int = 4
## How many numbers a rune's `rune_ends` row holds: its host room, the room it leads to.
const RUNE_FIELDS: int = 2
## A bridge's mark in a world's map (`bridge_joins`): a biome's own bridge, a main join between two
## biomes, a hidden join (open-world OW11b).
const JOIN_NONE: int = 0
const JOIN_MAIN: int = 1
const JOIN_HIDDEN: int = 2

## A saved run keeps (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"biome", &"style", &"not_made", &"room_templates", &"room_places", &"room_mirrors", &"room_kinds", &"bridge_templates", &"bridge_places", &"bridge_mirrors", &"bridge_ends", &"rune_ends", &"depths", &"room_scales", &"room_levels", &"room_enemy_ends", &"room_enemies", &"room_elites", &"room_gates", &"room_needs", &"room_biomes", &"bridge_joins", &"biome_ids", &"world_steps", &"place_harm", &"last_place", &"last_ending", &"bosses_fall", &"last_foe", &"pocket_first", &"pocket_sources", &"pocket_hosts", &"pocket_lifts"]

## The biome it is a map of (`MapRules.biome`).
var biome: StringName = &""
## The map style it was made in (`MapStyle.id`; empty for a hand-made map).
var style: StringName = &""
## Why the generator made no map (empty for a map made, or made by hand): `is_made`.
var not_made: PackedStringArray = PackedStringArray()
## Its rooms, by number (0: the start room): template ids, places (world pixels, whole and on the
## grid), mirrorings and kinds.
var room_templates: Array[StringName] = []
var room_places: PackedVector2Array = PackedVector2Array()
var room_mirrors: PackedByteArray = PackedByteArray()
var room_kinds: Array[StringName] = []
## Its bridges, by number: template ids, places, mirrorings, and END_FIELDS numbers a bridge in
## `bridge_ends` (the room and socket its socket 0 meets, then its socket 1's).
var bridge_templates: Array[StringName] = []
var bridge_places: PackedVector2Array = PackedVector2Array()
var bridge_mirrors: PackedByteArray = PackedByteArray()
var bridge_ends: PackedInt32Array = PackedInt32Array()
## Its runes, RUNE_FIELDS numbers a rune: the room its hidden rune is in, then the room it leads to.
var rune_ends: PackedInt32Array = PackedInt32Array()
## Each room's depth: the fewest bridges from room 0 (-1: not reached). Worked out by `work_out_depths`
## once the map is made, and kept with it.
var depths: PackedInt32Array = PackedInt32Array()
## Each room's fill, once filled (empty rows for a map not filled): its scale (`RunScaling`, by its
## depth and the run's players) and its enemies (ids, one per body: a fight's bought by its scaled
## budget, the boss's one boss), room by room in `room_enemies`, room `r`'s ending at
## `room_enemy_ends[r]` (`enemies_of`).
var room_scales: PackedFloat32Array = PackedFloat32Array()
## Each room's depth level, once filled: its scale with one player (`RunScaling`, by its depth only),
## which an enemy's aim sharpens by (`AimTuning`; the owner, 2026-11-19); `level_of`.
var room_levels: PackedFloat32Array = PackedFloat32Array()
var room_enemy_ends: PackedInt32Array = PackedInt32Array()
var room_enemies: Array[StringName] = []
## Each enemy's elite card (connected biomes CB11, decision 24), by the same index as `room_enemies`:
## the card an elite gets in its staff, empty for an enemy that is no elite (`elites_of`).
var room_elites: Array[StringName] = []
## Each room's gate and its need (open-world OW4; `GateRule`, placed by the generator): the gate a
## room stands behind (`GateRule.GATES`; empty: none) and what passes it (a key door's
## `GateRule.NEED_KEY`, a rock's element card id). Empty rows: no gate placed (a map made by hand:
## Flow gates it by the run's rules, `has_gates`).
var room_gates: Array[StringName] = []
var room_needs: Array[StringName] = []
## A world's map's rows (open-world OW11b; empty in a biome's own map): each room's biome (by its
## number in the world, 0 the start biome) and each bridge's mark (JOIN_*).
var room_biomes: PackedByteArray = PackedByteArray()
var bridge_joins: PackedByteArray = PackedByteArray()
## A world's map's biomes' ids, by biome number, its pockets' too (`MapRules.biome`; `biome_id_of`):
## the biome a room stands in, which a borrowed room's template does not say (`MapRules.borrows`).
## Empty in a biome's own map (`biome`).
var biome_ids: Array[StringName] = []
## A world's scaling steps (open-world OW12, decision 16; `WorldRules.depth_step` and `boss_step`, set
## by the run area as it plays the world; empty: none, every biome at 1).
var world_steps: PackedFloat32Array = PackedFloat32Array()
## How much harder the foes hit by the places entered before theirs (`RunScaling.harm_table`: three factors a
## place), set by the run area as it plays the run; empty: as their data says.
var place_harm: PackedFloat32Array = PackedFloat32Array()
## A world's last place (`WorldRules.last_level`; its biome number, -1: none) and how the run ends there
## (`WorldRules.ENDINGS`), set by the run area as `world_steps`.
var last_place: int = -1
var last_ending: StringName = &""
## Its bosses fall by themselves (a trial's, `RunDefinition.bosses_fall`).
var bosses_fall: bool = false
## Who meets the party where its last boss fell (`RunDefinition.last_foe`; empty: nobody).
var last_foe: StringName = &""
## A world's pocket worlds (open-world OW13; `WorldMap.combined`): the biome number of the first
## pocket (every biome from it on is a pocket; -1: none), and by pocket its source (a secret room's
## world-wide number, else a rift shard's: -1, -2, ...; `PocketMaker`) and the biome it opens from.
var pocket_first: int = -1
var pocket_sources: PackedInt32Array = PackedInt32Array()
var pocket_hosts: PackedInt32Array = PackedInt32Array()
## By pocket: how much its scale is lifted above the biome it opens from (its host rules'
## `MapRules.pocket_steps` times the world's depth step; `WorldMap.pocket_lifts`).
var pocket_lifts: PackedFloat32Array = PackedFloat32Array()


## The world's scaling step a main join from the start biome (`world_steps`; 0: none).
func depth_step() -> float:
	return world_steps[0] if world_steps.size() > 0 else 0.0


## The world's scaling step a boss down as a biome is first entered (`world_steps`; 0: none).
func boss_step() -> float:
	return world_steps[1] if world_steps.size() > 1 else 0.0


## How much harder the bosses, the elites and the others hit in a place entered after `before` others
## (`place_harm`: the last place's past its end; 1 each with none).
func harm_at(before: int) -> Vector3:
	if place_harm.is_empty():
		return Vector3.ONE
	@warning_ignore("integer_division")
	var at: int = clampi(before, 0, place_harm.size() / 3 - 1) * 3
	return Vector3(place_harm[at], place_harm[at + 1], place_harm[at + 2])


## How many pocket worlds it holds (open-world OW13).
func pockets() -> int:
	return pocket_sources.size()


## The pocket room `room` is in (by pocket number; -1 for a room of no pocket).
func pocket_of(room: int) -> int:
	if pocket_first < 0:
		return -1
	var at: int = biome_of(room) - pocket_first
	return at if at >= 0 and at < pockets() and room >= 0 and room < rooms() else -1


## The biome number of pocket `pocket` (its rooms' `biome_of`).
func pocket_biome(pocket: int) -> int:
	return pocket_first + pocket


## How much pocket `pocket`'s scale is lifted above its host's (`pocket_lifts`; 0: none).
func pocket_lift(pocket: int) -> float:
	return pocket_lifts[pocket] if pocket >= 0 and pocket < pocket_lifts.size() else 0.0


## True when room `room` is a pocket world's reached from its pocket's first room by its own bridges.
func _reached_in_pocket(room: int) -> bool:
	var pocket: int = pocket_of(room)
	if pocket < 0:
		return false
	var first: int = first_room(pocket_biome(pocket))
	var distances: PackedInt32Array = GraphBuilder.depths(joined(), first)
	return distances[room] >= 0


## How many biomes of the world are biomes (its pockets left out): `biome_count` without them.
func world_biomes() -> int:
	return pocket_first if pocket_first >= 0 else biome_count()


## A room of template `template` at `place`, mirrored by `mirror`, of kind `kind`: its number.
func add_room(template: StringName, place: Vector2, mirror: int = 0, kind: StringName = &"") -> int:
	room_templates.append(template)
	room_places.append(place)
	room_mirrors.append(mirror)
	room_kinds.append(kind)
	if not room_gates.is_empty():
		room_gates.append(&"")
		room_needs.append(&"")
	return room_templates.size() - 1


## True when its gates were placed (`set_gate`, or `clear_gates`: a map the generator made), even if
## no room stands behind one.
func has_gates() -> bool:
	return room_gates.size() == rooms() and rooms() > 0


## No room behind a gate, the rows laid (so `has_gates`).
func clear_gates() -> void:
	room_gates.resize(rooms())
	room_gates.fill(&"")
	room_needs.resize(rooms())
	room_needs.fill(&"")


## Room `room` stands behind gate `gate` (`GateRule.GATES`; empty: none), passed by `need`.
func set_gate(room: int, gate: StringName, need: StringName) -> void:
	if not has_gates():
		clear_gates()
	if room < 0 or room >= rooms():
		return
	room_gates[room] = gate
	room_needs[room] = need if gate != &"" else &""


## The gate room `room` stands behind (empty: none).
func gate_of(room: int) -> StringName:
	return room_gates[room] if room >= 0 and room < room_gates.size() else &""


## What passes room `room`'s gate (empty: no gate).
func need_of(room: int) -> StringName:
	return room_needs[room] if room >= 0 and room < room_needs.size() else &""


## A bridge of template `template` at `place`, mirrored by `mirror`, its socket 0 meeting room
## `room_a`'s socket `socket_a` and its socket 1 room `room_b`'s socket `socket_b`: its number.
func add_bridge(template: StringName, place: Vector2, mirror: int, room_a: int, socket_a: int, room_b: int, socket_b: int) -> int:
	bridge_templates.append(template)
	bridge_places.append(place)
	bridge_mirrors.append(mirror)
	bridge_ends.append_array(PackedInt32Array([room_a, socket_a, room_b, socket_b]))
	return bridge_templates.size() - 1


## A rune in room `host` leading to room `to` (and back): its number.
func add_rune(host: int, to: int) -> int:
	rune_ends.append_array(PackedInt32Array([host, to]))
	return runes() - 1


## How many runes it has.
func runes() -> int:
	return rune_ends.size() / RUNE_FIELDS


## The room rune `rune`'s end `end` is in: 0 its host (the hidden rune), 1 the room it leads to.
func rune_room(rune: int, end: int) -> int:
	return rune_ends[rune * RUNE_FIELDS + end]


## The rune leading to room `room` (-1: none).
func rune_to(room: int) -> int:
	for rune in runes():
		if rune_room(rune, 1) == room:
			return rune
	return -1


## The rooms joined to room `room`, by its bridges and then its runes, once for each join.
func neighbours(room: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for bridge in bridges():
		if join_of(bridge) == JOIN_HIDDEN:
			continue
		for end in 2:
			if end_room(bridge, end) == room:
				out.append(end_room(bridge, 1 - end))
	for rune in runes():
		for end in 2:
			if rune_room(rune, end) == room:
				out.append(rune_room(rune, 1 - end))
	return out


## How many biomes it is a map of (1 for a biome's own map).
func biome_count() -> int:
	var most: int = 0
	for biome_at: int in room_biomes:
		most = maxi(most, biome_at)
	return most + 1 if rooms() > 0 else 0


## The biome room `room` is in (0 in a biome's own map, and for a room not there).
func biome_of(room: int) -> int:
	return room_biomes[room] if room >= 0 and room < room_biomes.size() else 0


## The id of the biome room `room` stands in (`MapRules.biome`; a borrowed room's is the borrower's).
func biome_id_of(room: int) -> StringName:
	var at: int = biome_of(room)
	return biome_ids[at] if at < biome_ids.size() else biome


## The world-wide number of biome `of_biome`'s first room (its room `r` is this plus `r`); its room
## count past the last (`rooms()`).
func first_room(of_biome: int) -> int:
	if room_biomes.is_empty():
		return 0 if of_biome <= 0 else rooms()
	for room in rooms():
		if room_biomes[room] >= of_biome:
			return room
	return rooms()


## The room behind the door of place `place` (-1: no such place): its first, or, where that one is a doorstep (its way
## on is a walkway of its own, `RoomSocket.walkway`), the room past it. The templates' shapes are in `shapes`.
func room_behind(place: int, shapes: Dictionary) -> int:
	if place < 0 or first_room(place) >= rooms():
		return -1
	var first: int = first_room(place)
	var way_on: int = room_shape(first, shapes).way_on()
	for bridge in bridges():
		for end in 2:
			if way_on >= 0 and end_room(bridge, end) == first and end_socket(bridge, end) == way_on:
				return end_room(bridge, 1 - end)
	return first


## Whether its rows are a world's (`WorldMap.combined`): the biomes in order, each with rooms and an id,
## no biome's own bridge or rune leaving it and every join between two biomes that are no pockets, the
## pockets last and each with its row.
func is_world_shaped() -> bool:
	if room_biomes.size() != rooms() or bridge_joins.size() != bridges() or rooms() == 0 or room_biomes[0] != 0:
		return false
	for room in range(1, rooms()):
		if room_biomes[room] != room_biomes[room - 1] and room_biomes[room] != room_biomes[room - 1] + 1:
			return false
	if biome_ids.size() != biome_count() or pocket_hosts.size() != pockets() or pocket_lifts.size() != pockets():
		return false
	if (pocket_first < 0 and pockets() > 0) or (pocket_first >= 0 and (pocket_first == 0 or pocket_first + pockets() != biome_count())):
		return false
	for host: int in pocket_hosts:
		if host < 0 or host >= world_biomes():
			return false
	for source: int in pocket_sources:
		if source >= first_room(world_biomes()):
			return false
	for bridge in bridges():
		var a: int = biome_of(end_room(bridge, 0))
		var b: int = biome_of(end_room(bridge, 1))
		if (a == b) != (join_of(bridge) == JOIN_NONE) or (a != b and maxi(a, b) >= world_biomes()):
			return false
	for rune in runes():
		if biome_of(rune_room(rune, 0)) != biome_of(rune_room(rune, 1)):
			return false
	return true


## Bridge `bridge`'s mark (JOIN_*: JOIN_NONE for a biome's own bridge).
func join_of(bridge: int) -> int:
	return bridge_joins[bridge] if bridge >= 0 and bridge < bridge_joins.size() else JOIN_NONE


## How many joins (bridges and runes) reach room `room`.
func joins_of(room: int) -> int:
	return neighbours(room).size()


## True when it has rooms: a map made (else `not_made` says why).
func is_made() -> bool:
	return rooms() > 0


## Room `room`'s enemies (ids), once filled (none for a map not filled).
func enemies_of(room: int) -> Array[StringName]:
	var out: Array[StringName] = []
	if room < 0 or room >= room_enemy_ends.size():
		return out
	var from: int = room_enemy_ends[room - 1] if room > 0 else 0
	for i in range(from, room_enemy_ends[room]):
		out.append(room_enemies[i])
	return out


## Each of room `room`'s enemies' elite card (`room_elites`; empty: no elite), by the same index as
## `enemies_of`.
func elites_of(room: int) -> Array[StringName]:
	var out: Array[StringName] = []
	if room < 0 or room >= room_enemy_ends.size():
		return out
	var from: int = room_enemy_ends[room - 1] if room > 0 else 0
	for i in range(from, room_enemy_ends[room]):
		out.append(room_elites[i] if i < room_elites.size() else &"")
	return out


## Room `room`'s depth level (`room_levels`; 0: none, as a map filled before them).
func level_of(room: int) -> float:
	return room_levels[room] if room >= 0 and room < room_levels.size() else 0.0


## Room `room`'s fill: its scale, its enemies and their elite cards (`elite_cards` by the same index,
## empty or short: no elite past its end; rooms filled in order, from room 0).
func fill_room(room: int, scale: float, enemies: Array[StringName], elite_cards: Array[StringName] = [], level: float = 0.0) -> void:
	room_scales.resize(room + 1)
	room_scales[room] = scale
	room_levels.resize(room + 1)
	room_levels[room] = level
	for at in enemies.size():
		room_elites.append(elite_cards[at] if at < elite_cards.size() else &"")
	room_enemies.append_array(enemies)
	room_enemy_ends.resize(room + 1)
	room_enemy_ends[room] = room_enemies.size()


## Room `room`, filled already, filled again as `fill_room` says; no other room's fill changes.
func refill_room(room: int, scale: float, enemies: Array[StringName], elite_cards: Array[StringName] = [], level: float = 0.0) -> void:
	var from: int = room_enemy_ends[room - 1] if room > 0 else 0
	var to: int = room_enemy_ends[room]
	var cards: Array[StringName] = []
	for at in enemies.size():
		cards.append(elite_cards[at] if at < elite_cards.size() else &"")
	room_enemies.assign(room_enemies.slice(0, from) + enemies + room_enemies.slice(to))
	room_elites.assign(room_elites.slice(0, from) + cards + room_elites.slice(to))
	for after in range(room, room_enemy_ends.size()):
		room_enemy_ends[after] += enemies.size() - (to - from)
	room_scales[room] = scale
	if room < room_levels.size():
		room_levels[room] = level


## How many rooms and bridges it has.
func rooms() -> int:
	return room_templates.size()


func bridges() -> int:
	return bridge_templates.size()


## The room bridge `bridge`'s socket `end` (0 or 1) meets, and that room's socket.
func end_room(bridge: int, end: int) -> int:
	return bridge_ends[bridge * END_FIELDS + end * 2]


func end_socket(bridge: int, end: int) -> int:
	return bridge_ends[bridge * END_FIELDS + end * 2 + 1]


## Each room's depth, the fewest bridges from room 0 (`depths`), worked out again from the bridges
## (`GraphBuilder.depths`).
func work_out_depths() -> void:
	depths = GraphBuilder.depths(joined(), 0)


## Its rooms, as a graph's nodes (`MapGraph`).
func nodes() -> int:
	return rooms()


## How many joins (bridges and runes) each room stands from the way to room `goal` (open-world OW2,
## `KindRule.off_way`): 0 for a room on a shortest way from the start room to `goal` (the start room
## and `goal` too), else the fewest joins to such a room; -1 for a room no join reaches. Worked out
## from the joins alone (`GraphBuilder.way_distances`), so it is derived, never state.
func way_distances(goal: int) -> PackedInt32Array:
	return GraphBuilder.way_distances(joined(), goal)


## True when `other` is the same map, row for row.
func same_as(other: BiomeMap) -> bool:
	return other != null and biome == other.biome and style == other.style and not_made == other.not_made and room_scales == other.room_scales and room_levels == other.room_levels and room_enemy_ends == other.room_enemy_ends and room_enemies == other.room_enemies and room_elites == other.room_elites and room_templates == other.room_templates and room_places == other.room_places and room_mirrors == other.room_mirrors and room_kinds == other.room_kinds and bridge_templates == other.bridge_templates and bridge_places == other.bridge_places and bridge_mirrors == other.bridge_mirrors and bridge_ends == other.bridge_ends and rune_ends == other.rune_ends and depths == other.depths and room_gates == other.room_gates and room_needs == other.room_needs and room_biomes == other.room_biomes and bridge_joins == other.bridge_joins and biome_ids == other.biome_ids and pocket_first == other.pocket_first and pocket_sources == other.pocket_sources and pocket_hosts == other.pocket_hosts and pocket_lifts == other.pocket_lifts


## A copy, row for row.
func copy() -> BiomeMap:
	return copied_into(BiomeMap.new())


## `out` with every row of this map's, copied (`copy`; a subclass copies into one of its own).
func copied_into(out: BiomeMap) -> BiomeMap:
	out.biome = biome
	out.style = style
	out.not_made = not_made.duplicate()
	out.room_scales = room_scales.duplicate()
	out.room_levels = room_levels.duplicate()
	out.room_enemy_ends = room_enemy_ends.duplicate()
	out.room_enemies = room_enemies.duplicate()
	out.room_elites = room_elites.duplicate()
	out.room_templates = room_templates.duplicate()
	out.room_places = room_places.duplicate()
	out.room_mirrors = room_mirrors.duplicate()
	out.room_kinds = room_kinds.duplicate()
	out.bridge_templates = bridge_templates.duplicate()
	out.bridge_places = bridge_places.duplicate()
	out.bridge_mirrors = bridge_mirrors.duplicate()
	out.bridge_ends = bridge_ends.duplicate()
	out.rune_ends = rune_ends.duplicate()
	out.depths = depths.duplicate()
	out.room_gates = room_gates.duplicate()
	out.room_needs = room_needs.duplicate()
	out.room_biomes = room_biomes.duplicate()
	out.bridge_joins = bridge_joins.duplicate()
	out.biome_ids = biome_ids.duplicate()
	out.world_steps = world_steps.duplicate()
	out.place_harm = place_harm.duplicate()
	out.last_place = last_place
	out.last_ending = last_ending
	out.bosses_fall = bosses_fall
	out.last_foe = last_foe
	out.pocket_first = pocket_first
	out.pocket_sources = pocket_sources.duplicate()
	out.pocket_hosts = pocket_hosts.duplicate()
	out.pocket_lifts = pocket_lifts.duplicate()
	return out


## The shape of room `room` as it is placed (its template's, mirrored), from `shapes` (template id to
## its unmirrored `PieceShape`); null when the template is not there.
func room_shape(room: int, shapes: Dictionary) -> PieceShape:
	var shape: PieceShape = shapes.get(room_templates[room]) as PieceShape
	return shape.mirrored(room_mirrors[room]) if shape != null else null


## The shape of bridge `bridge` as it is placed, as `room_shape`.
func bridge_shape(bridge: int, shapes: Dictionary) -> PieceShape:
	var shape: PieceShape = shapes.get(bridge_templates[bridge]) as PieceShape
	return shape.mirrored(bridge_mirrors[bridge]) if shape != null else null


## What breaks the rules (the class doc), one line each; empty for a sound map. `shapes`: template id
## to its unmirrored `PieceShape` (`PieceShape.of_room`). `templates`: the templates' own rules too
## (`PieceShape.problems`, a flood of each one's floor); a run's start leaves them out, since every template
## there is keeps them in all four mirrorings by a test (tests/content/rooms/test_room_sockets.gd).
func problems(shapes: Dictionary, templates: bool = true) -> PackedStringArray:
	var found := PackedStringArray()
	if rooms() == 0:
		found.append("the map has no rooms.")
		return found
	if room_places.size() != rooms() or room_mirrors.size() != rooms() or room_kinds.size() != rooms() or bridge_places.size() != bridges() or bridge_mirrors.size() != bridges() or bridge_ends.size() != bridges() * END_FIELDS:
		found.append("the map's rows are not of one length: make it with add_room and add_bridge.")
		return found
	if (not room_biomes.is_empty() and room_biomes.size() != rooms()) or (not bridge_joins.is_empty() and bridge_joins.size() != bridges()):
		found.append("the world's rows (room_biomes, bridge_joins) are not one a room and one a bridge: make it with WorldMap.combined.")
		return found
	if (room_scales.size() != 0 or room_enemy_ends.size() != 0) and (room_scales.size() != rooms() or room_enemy_ends.size() != rooms() or room_enemy_ends[rooms() - 1] != room_enemies.size()):
		found.append("the map's fill is not one a room: fill every room with fill_room, in order.")
		return found
	var filled_to: int = 0
	for ends: int in room_enemy_ends:
		if ends < filled_to:
			found.append("the map's fill goes back: fill every room with fill_room, in order.")
			return found
		filled_to = ends
	for room in rooms():
		if room_mirrors[room] > (PieceShape.MIRROR_X | PieceShape.MIRROR_Y):
			found.append("room %d's mirroring %d is none of the four (0 to 3)." % [room, room_mirrors[room]])
			return found
	for bridge in bridges():
		if bridge_mirrors[bridge] > (PieceShape.MIRROR_X | PieceShape.MIRROR_Y):
			found.append("bridge %d's mirroring %d is none of the four (0 to 3)." % [bridge, bridge_mirrors[bridge]])
			return found
	var room_rects: Array[Rect2] = []
	var room_shapes: Array[PieceShape] = []
	# Each template's shape in each mirroring, and its own problems, worked out once (a world's map
	# lays a template many times: its shape's problems, a flood of its cells, are the same each time).
	var mirrored: Dictionary = {}
	var shape_problems: Dictionary = {}
	for room in rooms():
		var shape: PieceShape = _placed_shape(room_templates[room], room_mirrors[room], shapes, mirrored)
		room_shapes.append(shape)
		room_rects.append(shape.rect_at(room_places[room]) if shape != null else Rect2())
		var what: String = "room %d (%s)" % [room, room_templates[room]]
		if shape == null:
			found.append("%s: no such template." % what)
			continue
		if shape.walkway:
			found.append("%s is a walkway: a room's template is a room." % what)
		if not shape.mirrorings().has(room_mirrors[room]):
			found.append("%s is upright and laid mirrored up and down (RoomBase.upright)." % what)
		found.append_array(_place_problems(what, room_places[room]))
		if templates:
			found.append_array(_shape_problems(shape, shape_problems))
	for a in rooms():
		for b in range(a + 1, rooms()):
			if room_rects[a].intersects(room_rects[b]):
				found.append("rooms %d and %d overlap: move them apart." % [a, b])
	var used: Dictionary = {}
	var bridge_rects: Array[Rect2] = []
	for bridge in bridges():
		var shape: PieceShape = _placed_shape(bridge_templates[bridge], bridge_mirrors[bridge], shapes, mirrored)
		var what: String = "bridge %d (%s)" % [bridge, bridge_templates[bridge]]
		if shape == null:
			found.append("%s: no such template." % what)
			continue
		if not shape.walkway:
			found.append("%s is no walkway: a bridge's template is one (RoomBase.walkway)." % what)
		found.append_array(_place_problems(what, bridge_places[bridge]))
		if templates:
			found.append_array(_shape_problems(shape, shape_problems))
		if shape.sockets() != 2:
			found.append("%s has %d sockets: a bridge has two, one at each end." % [what, shape.sockets()])
			continue
		var rect: Rect2 = shape.rect_at(bridge_places[bridge])
		for other in bridge_rects.size():
			if bridge_rects[other].intersects(rect):
				found.append("bridges %d and %d overlap: move them apart." % [other, bridge])
		bridge_rects.append(rect)
		if end_room(bridge, 0) == end_room(bridge, 1):
			found.append("%s joins room %d to itself: a bridge joins two rooms." % [what, end_room(bridge, 0)])
		var ends: Array[int] = []
		for end in 2:
			var room: int = end_room(bridge, end)
			var socket: int = end_socket(bridge, end)
			ends.append(room)
			if room < 0 or room >= rooms() or room_shapes[room] == null or socket < 0 or socket >= room_shapes[room].sockets():
				found.append("%s's end %d names room %d's socket %d, which is not there." % [what, end, room, socket])
				continue
			var key: Vector2i = Vector2i(room, socket)
			if used.has(key):
				found.append("room %d's socket %d is joined twice (bridges %d and %d)." % [room, socket, used[key], bridge])
			used[key] = bridge
			var room_at: Vector2 = room_places[room] + room_shapes[room].socket_at[socket]
			var bridge_at: Vector2 = bridge_places[bridge] + shape.socket_at[end]
			if room_at != bridge_at:
				found.append("%s's socket %d is at %s, room %d's socket %d at %s: they meet at one point." % [what, end, bridge_at, room, socket, room_at])
			if shape.socket_facing[end] != RoomSocket.opposite(room_shapes[room].socket_facing[socket]):
				found.append("%s's socket %d faces %s, room %d's socket %d %s: they face each other." % [what, end, RoomSocket.name_of(shape.socket_facing[end]), room, socket, RoomSocket.name_of(room_shapes[room].socket_facing[socket])])
		for room in rooms():
			if not ends.has(room) and rect.intersects(room_rects[room]):
				found.append("%s overlaps room %d, which it does not join: move it." % [what, room])
	if rune_ends.size() != runes() * RUNE_FIELDS:
		found.append("the map's runes are not of one length: make them with add_rune.")
		return found
	for rune in runes():
		var host: int = rune_room(rune, 0)
		var to: int = rune_room(rune, 1)
		if host < 0 or host >= rooms() or to < 0 or to >= rooms():
			found.append("rune %d joins room %d to room %d, which are not both there." % [rune, host, to])
		elif host == to:
			found.append("rune %d joins room %d to itself: a rune joins two rooms." % [rune, host])
	var reach: BiomeMap = copy()
	reach.work_out_depths()
	for room in rooms():
		# A pocket world's room (open-world OW13) is reached by its portal: from its pocket's first room.
		if reach.depths[room] < 0 and not _reached_in_pocket(room):
			found.append("room %d cannot be reached from the start room: join it with a bridge." % room)
	if reach.depths != depths:
		found.append("its depths are not its bridges' (%s, worked out %s): call work_out_depths once it is made." % [depths, reach.depths])
	return found


## Template `template`'s shape (in `shapes`) mirrored by `mirror`, as `room_shape` gives it, made once
## into `mirrored` (a `problems` call's); null when the template has none.
static func _placed_shape(template: StringName, mirror: int, shapes: Dictionary, mirrored: Dictionary) -> PieceShape:
	var key: String = "%s:%d" % [template, mirror]
	if not mirrored.has(key):
		var shape: PieceShape = shapes.get(template) as PieceShape
		mirrored[key] = shape.mirrored(mirror) if shape != null else null
	return mirrored[key]


## `shape.problems()`, asked once a shape (`problems`' `known`, by the shape: `_placed_shape` gives one
## a template and mirroring).
static func _shape_problems(shape: PieceShape, known: Dictionary) -> PackedStringArray:
	if not known.has(shape):
		known[shape] = shape.problems()
	return known[shape]


func _place_problems(what: String, place: Vector2) -> PackedStringArray:
	var found := PackedStringArray()
	if fmod(place.x, PieceShape.GRID) != 0.0 or fmod(place.y, PieceShape.GRID) != 0.0:
		found.append("%s is placed at %s, off the %d px grid." % [what, place, int(PieceShape.GRID)])
	return found
