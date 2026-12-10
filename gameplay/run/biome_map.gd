class_name BiomeMap
extends RefCounted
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

## How many numbers a bridge's `bridge_ends` row holds: room a, its socket, room b, its socket.
const END_FIELDS: int = 4
## How many numbers a rune's `rune_ends` row holds: its host room, the room it leads to.
const RUNE_FIELDS: int = 2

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
		for end in 2:
			if end_room(bridge, end) == room:
				out.append(end_room(bridge, 1 - end))
	for rune in runes():
		for end in 2:
			if rune_room(rune, end) == room:
				out.append(rune_room(rune, 1 - end))
	return out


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


## Each room's depth, the fewest bridges from room 0 (`depths`), worked out again from the bridges.
func work_out_depths() -> void:
	depths.resize(rooms())
	depths.fill(-1)
	if rooms() == 0:
		return
	depths[0] = 0
	var queue := PackedInt32Array([0])
	var head: int = 0
	while head < queue.size():
		var room: int = queue[head]
		head += 1
		for other: int in neighbours(room):
			if other >= 0 and other < rooms() and depths[other] < 0:
				depths[other] = depths[room] + 1
				queue.append(other)


## How many joins (bridges and runes) each room stands from the way to room `goal` (open-world OW2,
## `KindRule.off_way`): 0 for a room on a shortest way from the start room to `goal` (the start room
## and `goal` too), else the fewest joins to such a room; -1 for a room no join reaches. Worked out
## from the joins alone, so it is derived, never state.
func way_distances(goal: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(rooms())
	out.fill(-1)
	if goal < 0 or goal >= rooms():
		return out
	var joined: Array[PackedInt32Array] = []
	for room in rooms():
		joined.append(neighbours(room))
	var from_start: PackedInt32Array = _spread(joined, PackedInt32Array([0]))
	var from_goal: PackedInt32Array = _spread(joined, PackedInt32Array([goal]))
	var way := PackedInt32Array()
	for room in rooms():
		if from_start[room] >= 0 and from_goal[room] >= 0 and from_start[room] + from_goal[room] == from_start[goal]:
			way.append(room)
	return _spread(joined, way)


## The fewest joins from any room of `sources` to each room over `joined` (each room's neighbours),
## -1 where none reaches.
func _spread(joined: Array[PackedInt32Array], sources: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(joined.size())
	out.fill(-1)
	var queue := PackedInt32Array()
	for room: int in sources:
		out[room] = 0
		queue.append(room)
	var head: int = 0
	while head < queue.size():
		var room: int = queue[head]
		head += 1
		for other: int in joined[room]:
			if other >= 0 and other < joined.size() and out[other] < 0:
				out[other] = out[room] + 1
				queue.append(other)
	return out


## True when `other` is the same map, row for row.
func same_as(other: BiomeMap) -> bool:
	return other != null and biome == other.biome and style == other.style and not_made == other.not_made and room_scales == other.room_scales and room_levels == other.room_levels and room_enemy_ends == other.room_enemy_ends and room_enemies == other.room_enemies and room_elites == other.room_elites and room_templates == other.room_templates and room_places == other.room_places and room_mirrors == other.room_mirrors and room_kinds == other.room_kinds and bridge_templates == other.bridge_templates and bridge_places == other.bridge_places and bridge_mirrors == other.bridge_mirrors and bridge_ends == other.bridge_ends and rune_ends == other.rune_ends and depths == other.depths and room_gates == other.room_gates and room_needs == other.room_needs


## A copy, row for row.
func copy() -> BiomeMap:
	var out := BiomeMap.new()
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
## to its unmirrored `PieceShape` (`PieceShape.of_room`).
func problems(shapes: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	if rooms() == 0:
		found.append("the map has no rooms.")
		return found
	if room_places.size() != rooms() or room_mirrors.size() != rooms() or room_kinds.size() != rooms() or bridge_places.size() != bridges() or bridge_mirrors.size() != bridges() or bridge_ends.size() != bridges() * END_FIELDS:
		found.append("the map's rows are not of one length: make it with add_room and add_bridge.")
		return found
	if (room_scales.size() != 0 or room_enemy_ends.size() != 0) and (room_scales.size() != rooms() or room_enemy_ends.size() != rooms() or room_enemy_ends[rooms() - 1] != room_enemies.size()):
		found.append("the map's fill is not one a room: fill every room with fill_room, in order.")
		return found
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
	for room in rooms():
		var shape: PieceShape = room_shape(room, shapes)
		room_shapes.append(shape)
		room_rects.append(shape.rect_at(room_places[room]) if shape != null else Rect2())
		var what: String = "room %d (%s)" % [room, room_templates[room]]
		if shape == null:
			found.append("%s: no such template." % what)
			continue
		if shape.walkway:
			found.append("%s is a walkway: a room's template is a room." % what)
		found.append_array(_place_problems(what, room_places[room]))
		found.append_array(shape.problems())
	for a in rooms():
		for b in range(a + 1, rooms()):
			if room_rects[a].intersects(room_rects[b]):
				found.append("rooms %d and %d overlap: move them apart." % [a, b])
	var used: Dictionary = {}
	var bridge_rects: Array[Rect2] = []
	for bridge in bridges():
		var shape: PieceShape = bridge_shape(bridge, shapes)
		var what: String = "bridge %d (%s)" % [bridge, bridge_templates[bridge]]
		if shape == null:
			found.append("%s: no such template." % what)
			continue
		if not shape.walkway:
			found.append("%s is no walkway: a bridge's template is one (RoomBase.walkway)." % what)
		found.append_array(_place_problems(what, bridge_places[bridge]))
		found.append_array(shape.problems())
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
		if reach.depths[room] < 0:
			found.append("room %d cannot be reached from the start room: join it with a bridge." % room)
	if reach.depths != depths:
		found.append("its depths are not its bridges' (%s, worked out %s): call work_out_depths once it is made." % [depths, reach.depths])
	return found


func _place_problems(what: String, place: Vector2) -> PackedStringArray:
	var found := PackedStringArray()
	if fmod(place.x, PieceShape.GRID) != 0.0 or fmod(place.y, PieceShape.GRID) != 0.0:
		found.append("%s is placed at %s, off the %d px grid." % [what, place, int(PieceShape.GRID)])
	return found
