class_name WorldMap
extends MapGraph
## A run's world (open-world OW11, docs/milestones/open-world.md, "C. The world"): the biome map one
## level up. Its biomes are the nodes, each a `BiomeMap` as its own rules made it, set in one world
## space at its own offset (`offsets`: a room of biome `b` stands at `offsets[b]` plus its place in
## its map); biome 0 is the start biome, at (0, 0). Its **joins** are ordinary bridges (a walkway of
## the biome, as between any two rooms of a biome) from a socket of a border room of one biome to a
## socket of a border room of another: each its walkway, its place in world space, its mirroring, and
## the (biome, room, socket) its own sockets 0 and 1 meet (`join_ends`). A **main join** is seen from
## the start; a **hidden join** (`join_hidden`) is hidden until both of its biomes' bosses are down
## (OW11b shows it). The main joins make a tree from the start biome (`MapGraph`: `neighbours` reads
## them alone), and each main join's far end is its far biome's start room, its rest room.
##
## Made at the run's start from the run's seed (`WorldGenerator`), before anything is laid, so no
## machine generates mid-run. Plain packed rows beside its biomes' own rows.

## How many numbers a join's `join_ends` row holds: for its socket 0, then its socket 1, the biome,
## the room and the room's socket it meets.
const END_FIELDS: int = 6

## The world style it was made in (`WorldRules.STYLES`; empty: a world of one biome).
var style: StringName = &""
## Why no world was made (empty for a world made): `is_made`.
var not_made: PackedStringArray = PackedStringArray()
## Its biomes, by number (0: the start biome): each one's level (`MapRules.level_id`), its map, and its
## offset in the world (whole pixels, on the 32 px grid).
var levels: Array[StringName] = []
var biome_maps: Array[BiomeMap] = []
var offsets: PackedVector2Array = PackedVector2Array()
## Its joins, by number: walkway template ids, places (world pixels), mirrorings, END_FIELDS numbers a
## join in `join_ends`, and 1 for a hidden join in `join_hidden`.
var join_templates: Array[StringName] = []
var join_places: PackedVector2Array = PackedVector2Array()
var join_mirrors: PackedByteArray = PackedByteArray()
var join_ends: PackedInt32Array = PackedInt32Array()
var join_hidden: PackedByteArray = PackedByteArray()
## Its pocket worlds (open-world OW13, `PocketMaker`), by number: each one's map (made by its host
## biome's `MapRules.pocket_rules`), its offset in the world (out past every biome), its source (a
## secret room's world-wide number, else a rift shard's: -1, -2, ...) and its host biome.
var pocket_maps: Array[BiomeMap] = []
var pocket_offsets: PackedVector2Array = PackedVector2Array()
var pocket_sources: PackedInt32Array = PackedInt32Array()
var pocket_hosts: PackedInt32Array = PackedInt32Array()
## By pocket: how much its scale is lifted above the biome it opens from (`MapRules.pocket_steps` of
## the world's depth step).
var pocket_lifts: PackedFloat32Array = PackedFloat32Array()
## How many times its biomes were set side by side before they fit (`WorldGenerator.ATTEMPTS` at most;
## 0 for a world of one biome or one not made): a measure of the making (tests/benchmark/world_make.gd),
## the same on every machine (the pinned hashes read it), never compared by `same_as`.
var tries: int = 0


## Biome `map` of level `level` at `offset` in the world: its number.
func add_biome(level: StringName, map: BiomeMap, offset: Vector2) -> int:
	levels.append(level)
	biome_maps.append(map)
	offsets.append(offset)
	return biome_maps.size() - 1


## Pocket world `map` of `source`, opened from biome `host`, at `offset` in the world, its scale
## lifted `lift` above its host's: its number.
func add_pocket(map: BiomeMap, offset: Vector2, source: int, host: int, lift: float = 0.0) -> int:
	pocket_lifts.append(lift)
	pocket_maps.append(map)
	pocket_offsets.append(offset)
	pocket_sources.append(source)
	pocket_hosts.append(host)
	return pocket_maps.size() - 1


## How many pocket worlds it has.
func pockets() -> int:
	return pocket_maps.size()


## A join of walkway `template` at `place` (world pixels), mirrored by `mirror`, its socket 0 meeting
## biome `biome_a`'s room `room_a`'s socket `socket_a` and its socket 1 biome `biome_b`'s room
## `room_b`'s socket `socket_b`; hidden when `hidden`: its number.
func add_join(template: StringName, place: Vector2, mirror: int, biome_a: int, room_a: int, socket_a: int, biome_b: int, room_b: int, socket_b: int, hidden: bool) -> int:
	join_templates.append(template)
	join_places.append(place)
	join_mirrors.append(mirror)
	join_ends.append_array(PackedInt32Array([biome_a, room_a, socket_a, biome_b, room_b, socket_b]))
	join_hidden.append(1 if hidden else 0)
	return join_templates.size() - 1


## How many biomes and joins it has.
func biomes() -> int:
	return biome_maps.size()


func joins() -> int:
	return join_templates.size()


## True when it has its biomes: a world made (else `not_made` says why).
func is_made() -> bool:
	return biomes() > 0 and not_made.is_empty()


## By biome: the place of the run it is counted as before anybody walked there, from 1 for the start biome: one
## more a main join from it, and the world's last place `last` (-1: none) the last, since every other comes first.
## The order the party truly takes them in is Flow's (`WorldScaling.place_of`), known only as it goes.
func places_ahead(last: int) -> PackedInt32Array:
	var places: PackedInt32Array = GraphBuilder.depths(joined(), 0)
	for biome in places.size():
		places[biome] = biomes() if biome == last else maxi(places[biome], 0) + 1
	return places


## The start biome's map (null for a world not made).
func start_biome() -> BiomeMap:
	return biome_maps[0] if biomes() > 0 else null


## The biome, room and socket join `join`'s end `end` (0 or 1, its own sockets) meets.
func end_biome(join: int, end: int) -> int:
	return join_ends[join * END_FIELDS + end * 3]


func end_room(join: int, end: int) -> int:
	return join_ends[join * END_FIELDS + end * 3 + 1]


func end_socket(join: int, end: int) -> int:
	return join_ends[join * END_FIELDS + end * 3 + 2]


## True when join `join` is hidden.
func is_hidden(join: int) -> bool:
	return join_hidden[join] != 0


## The end of join `join` in biome `biome` (-1: neither).
func end_in(join: int, biome: int) -> int:
	for end in 2:
		if end_biome(join, end) == biome:
			return end
	return -1


## Its biomes, as a graph's nodes (`MapGraph`).
func nodes() -> int:
	return biomes()


## The biomes joined to biome `biome` by main joins, once for each (`MapGraph`: the world's way).
func neighbours(biome: int) -> PackedInt32Array:
	return _neighbours_of(biome, false)


## Every biome's neighbours by every join, the hidden ones too.
func joined_with_hidden() -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	for biome in biomes():
		out.append(_neighbours_of(biome, true))
	return out


func _neighbours_of(biome: int, with_hidden: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	for join in joins():
		if is_hidden(join) and not with_hidden:
			continue
		for end in 2:
			if end_biome(join, end) == biome:
				out.append(end_biome(join, 1 - end))
	return out


## Where room `room` of biome `biome` stands in the world.
func room_place(biome: int, room: int) -> Vector2:
	return offsets[biome] + biome_maps[biome].room_places[room]


## The whole world as one map (open-world OW11b, `BiomeMap`'s "A world's map"): every biome's rooms
## at their place in the world, biome by biome (room `r` of biome `b` is the world's room
## `first_rooms()[b] + r`), each biome's bridges, then the joins as bridges marked main or hidden; the
## biomes' fills, gates and runes carried over, renumbered; its depths worked out over its bridges and
## main joins. A world of one biome is that biome's map, row for row (its numbers, its rolls and its
## hash unchanged). Null for a world not made.
func combined() -> BiomeMap:
	if biomes() == 0:
		return null
	if biomes() == 1 and pockets() == 0:
		return biome_maps[0].copy()
	var out := BiomeMap.new()
	out.biome = biome_maps[0].biome
	out.style = biome_maps[0].style
	# The pockets (open-world OW13) are biomes past the world's, their rooms after every biome's and
	# their bridges after the joins, so a world's own numbers are the same with them or without.
	var maps: Array[BiomeMap] = biome_maps.duplicate()
	maps.append_array(pocket_maps)
	var places: PackedVector2Array = offsets.duplicate()
	places.append_array(pocket_offsets)
	var firsts: PackedInt32Array = first_rooms()
	var filled: bool = true
	var gated: bool = true
	for map: BiomeMap in maps:
		filled = filled and map.room_scales.size() == map.rooms() and map.room_enemy_ends.size() == map.rooms()
		gated = gated and map.has_gates()
	for biome in maps.size():
		var map: BiomeMap = maps[biome]
		out.biome_ids.append(map.biome)
		for room in map.rooms():
			out.add_room(map.room_templates[room], places[biome] + map.room_places[room], map.room_mirrors[room], map.room_kinds[room])
			out.room_biomes.append(biome)
			if filled:
				out.room_scales.append(map.room_scales[room])
				out.room_levels.append(map.level_of(room))
				var enemies: Array[StringName] = map.enemies_of(room)
				var elites: Array[StringName] = map.elites_of(room)
				out.room_enemies.append_array(enemies)
				out.room_elites.append_array(elites)
				out.room_enemy_ends.append(out.room_enemies.size())
		for rune in map.runes():
			out.add_rune(firsts[biome] + map.rune_room(rune, 0), firsts[biome] + map.rune_room(rune, 1))
	if gated:
		for map: BiomeMap in maps:
			out.room_gates.append_array(map.room_gates)
			out.room_needs.append_array(map.room_needs)
	for biome in biomes():
		_add_bridges(out, biome_maps[biome], offsets[biome], firsts[biome])
	for join in joins():
		out.add_bridge(join_templates[join], join_places[join], join_mirrors[join], firsts[end_biome(join, 0)] + end_room(join, 0), end_socket(join, 0), firsts[end_biome(join, 1)] + end_room(join, 1), end_socket(join, 1))
		out.bridge_joins.append(BiomeMap.JOIN_HIDDEN if is_hidden(join) else BiomeMap.JOIN_MAIN)
	for pocket in pockets():
		_add_bridges(out, pocket_maps[pocket], pocket_offsets[pocket], firsts[biomes() + pocket])
	if pockets() > 0:
		out.pocket_first = biomes()
		out.pocket_sources = pocket_sources.duplicate()
		out.pocket_hosts = pocket_hosts.duplicate()
		out.pocket_lifts = pocket_lifts.duplicate()
	out.work_out_depths()
	return out


## The world `map` is the combined map of (`combined` turned back): each biome's and pocket's own map, its
## rooms numbered from 0 and standing where they stand in the world, their depths their own again, and the
## joins between them. For a saved run, whose map alone is kept. Null when the rows are no world's.
static func apart(map: BiomeMap) -> WorldMap:
	var out := WorldMap.new()
	out.style = map.style
	if map.room_biomes.is_empty():
		out.add_biome(map.biome, map.copy(), Vector2.ZERO)
		return out
	var count: int = map.biome_count()
	if not map.is_world_shaped():
		return null
	var maps: Array[BiomeMap] = []
	var firsts := PackedInt32Array()
	for biome in count:
		var own := BiomeMap.new()
		own.biome = map.biome_ids[biome]
		own.style = map.style
		firsts.append(map.first_room(biome))
		maps.append(own)
	for room in map.rooms():
		var own: BiomeMap = maps[map.biome_of(room)]
		var local: int = own.add_room(map.room_templates[room], map.room_places[room], map.room_mirrors[room], map.room_kinds[room])
		if not map.room_scales.is_empty():
			own.fill_room(local, map.room_scales[room], map.enemies_of(room), map.elites_of(room), map.level_of(room))
	if map.has_gates():
		for room in map.rooms():
			var own: BiomeMap = maps[map.biome_of(room)]
			own.set_gate(room - firsts[map.biome_of(room)], map.gate_of(room), map.need_of(room))
	for rune in map.runes():
		var biome: int = map.biome_of(map.rune_room(rune, 0))
		maps[biome].add_rune(map.rune_room(rune, 0) - firsts[biome], map.rune_room(rune, 1) - firsts[biome])
	for bridge in map.bridges():
		var a: int = map.biome_of(map.end_room(bridge, 0))
		var b: int = map.biome_of(map.end_room(bridge, 1))
		if map.join_of(bridge) == BiomeMap.JOIN_NONE:
			maps[a].add_bridge(map.bridge_templates[bridge], map.bridge_places[bridge], map.bridge_mirrors[bridge], map.end_room(bridge, 0) - firsts[a], map.end_socket(bridge, 0), map.end_room(bridge, 1) - firsts[a], map.end_socket(bridge, 1))
		else:
			out.add_join(map.bridge_templates[bridge], map.bridge_places[bridge], map.bridge_mirrors[bridge], a, map.end_room(bridge, 0) - firsts[a], map.end_socket(bridge, 0), b, map.end_room(bridge, 1) - firsts[b], map.end_socket(bridge, 1), map.join_of(bridge) == BiomeMap.JOIN_HIDDEN)
	for biome in count:
		maps[biome].work_out_depths()
		if biome < map.world_biomes():
			out.add_biome(maps[biome].biome, maps[biome], Vector2.ZERO)
		else:
			var pocket: int = biome - map.world_biomes()
			out.add_pocket(maps[biome], Vector2.ZERO, map.pocket_sources[pocket], map.pocket_hosts[pocket], map.pocket_lift(pocket))
	return out


## `map`'s own bridges added to `out`, at `offset`, its rooms numbered from `first`.
static func _add_bridges(out: BiomeMap, map: BiomeMap, offset: Vector2, first: int) -> void:
	for bridge in map.bridges():
		out.add_bridge(map.bridge_templates[bridge], offset + map.bridge_places[bridge], map.bridge_mirrors[bridge], first + map.end_room(bridge, 0), map.end_socket(bridge, 0), first + map.end_room(bridge, 1), map.end_socket(bridge, 1))
		out.bridge_joins.append(BiomeMap.JOIN_NONE)


## Each biome's first room's world-wide number (`combined`): the rooms of the biomes before it; then
## each pocket's (open-world OW13), after every biome's.
func first_rooms() -> PackedInt32Array:
	var out := PackedInt32Array()
	var count: int = 0
	for map: BiomeMap in biome_maps:
		out.append(count)
		count += map.rooms()
	for map: BiomeMap in pocket_maps:
		out.append(count)
		count += map.rooms()
	return out


## A copy, its biomes' maps too.
func copy() -> WorldMap:
	var out := WorldMap.new()
	out.style = style
	out.not_made = not_made.duplicate()
	out.levels = levels.duplicate()
	for map: BiomeMap in biome_maps:
		out.biome_maps.append(map.copy())
	out.offsets = offsets.duplicate()
	out.join_templates = join_templates.duplicate()
	out.join_places = join_places.duplicate()
	out.join_mirrors = join_mirrors.duplicate()
	out.join_ends = join_ends.duplicate()
	out.join_hidden = join_hidden.duplicate()
	for map: BiomeMap in pocket_maps:
		out.pocket_maps.append(map.copy())
	out.pocket_offsets = pocket_offsets.duplicate()
	out.pocket_sources = pocket_sources.duplicate()
	out.pocket_hosts = pocket_hosts.duplicate()
	out.pocket_lifts = pocket_lifts.duplicate()
	out.tries = tries
	return out


## True when `other` is the same world, row for row, its biomes' maps too.
func same_as(other: WorldMap) -> bool:
	if other == null or style != other.style or not_made != other.not_made or levels != other.levels or offsets != other.offsets or join_templates != other.join_templates or join_places != other.join_places or join_mirrors != other.join_mirrors or join_ends != other.join_ends or join_hidden != other.join_hidden or biomes() != other.biomes():
		return false
	for biome in biomes():
		if not biome_maps[biome].same_as(other.biome_maps[biome]):
			return false
	if pocket_offsets != other.pocket_offsets or pocket_sources != other.pocket_sources or pocket_hosts != other.pocket_hosts or pocket_lifts != other.pocket_lifts or pockets() != other.pockets():
		return false
	for pocket in pockets():
		if not pocket_maps[pocket].same_as(other.pocket_maps[pocket]):
			return false
	return true


## What breaks a sound world, one line each (empty for a sound one), from `shapes` (template id to its
## unmirrored `PieceShape`): its rows not of one length; each biome's map's own (`BiomeMap.problems`);
## an offset off the 32 px grid; two rooms of two biomes overlapping, or a room over another biome's
## bridge; each join's walkway known and a walkway with two sockets, placed on the grid, its sockets
## meeting the room sockets it names at one point and facing them, in two biomes, never a socket a
## bridge of its biome or another join takes; a join over a room it does not join, or over a bridge
## or another join.
func problems(shapes: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	if biomes() == 0:
		found.append("the world has no biomes.")
		return found
	if levels.size() != biomes() or offsets.size() != biomes() or join_places.size() != joins() or join_mirrors.size() != joins() or join_hidden.size() != joins() or join_ends.size() != joins() * END_FIELDS:
		found.append("the world's rows are not of one length: make it with add_biome and add_join.")
		return found
	var rooms: Array[Rect2] = []
	var owners: Array[Vector2i] = []
	var bridges: Array[Rect2] = []
	var used: Dictionary = {}
	for biome in biomes():
		var map: BiomeMap = biome_maps[biome]
		for line: String in map.problems(shapes):
			found.append("biome %d (%s): %s" % [biome, levels[biome], line])
		if fmod(offsets[biome].x, PieceShape.GRID) != 0.0 or fmod(offsets[biome].y, PieceShape.GRID) != 0.0:
			found.append("biome %d is set at %s, off the %d px grid." % [biome, offsets[biome], int(PieceShape.GRID)])
		for room in map.rooms():
			var shape: PieceShape = map.room_shape(room, shapes)
			rooms.append(shape.rect_at(room_place(biome, room)) if shape != null else Rect2())
			owners.append(Vector2i(biome, room))
		for bridge in map.bridges():
			var shape: PieceShape = map.bridge_shape(bridge, shapes)
			bridges.append(shape.rect_at(offsets[biome] + map.bridge_places[bridge]) if shape != null else Rect2())
			for end in 2:
				used[Vector3i(biome, map.end_room(bridge, end), map.end_socket(bridge, end))] = true
	if not found.is_empty():
		return found
	for a in rooms.size():
		for b in range(a + 1, rooms.size()):
			if owners[a].x != owners[b].x and rooms[a].intersects(rooms[b]):
				found.append("room %d of biome %d and room %d of biome %d overlap." % [owners[a].y, owners[a].x, owners[b].y, owners[b].x])
		for bridge in bridges.size():
			if rooms[a].intersects(bridges[bridge]) and not _bridge_of(owners[a], bridge):
				found.append("room %d of biome %d lies over another biome's bridge." % [owners[a].y, owners[a].x])
	var join_rects: Array[Rect2] = []
	for join in joins():
		var what: String = "join %d (%s)" % [join, join_templates[join]]
		var shape: PieceShape = shapes.get(join_templates[join]) as PieceShape
		if shape == null:
			found.append("%s: no such template." % what)
			continue
		shape = shape.mirrored(join_mirrors[join])
		if not shape.walkway or shape.seam or shape.sockets() != 2:
			found.append("%s is no ordinary bridge: a walkway with two sockets, no seam." % what)
			continue
		if fmod(join_places[join].x, PieceShape.GRID) != 0.0 or fmod(join_places[join].y, PieceShape.GRID) != 0.0:
			found.append("%s is placed at %s, off the %d px grid." % [what, join_places[join], int(PieceShape.GRID)])
		if end_biome(join, 0) == end_biome(join, 1):
			found.append("%s joins biome %d to itself: a join is between two biomes." % [what, end_biome(join, 0)])
		var rect: Rect2 = shape.rect_at(join_places[join])
		var ends: Array[Vector2i] = []
		for end in 2:
			var biome: int = end_biome(join, end)
			var room: int = end_room(join, end)
			var socket: int = end_socket(join, end)
			ends.append(Vector2i(biome, room))
			var room_shape: PieceShape = biome_maps[biome].room_shape(room, shapes) if biome >= 0 and biome < biomes() and room >= 0 and room < biome_maps[biome].rooms() else null
			if room_shape == null or socket < 0 or socket >= room_shape.sockets():
				found.append("%s's end %d names biome %d's room %d's socket %d, which is not there." % [what, end, biome, room, socket])
				continue
			var key := Vector3i(biome, room, socket)
			if used.has(key):
				found.append("%s's end %d takes biome %d's room %d's socket %d, which a bridge or another join takes." % [what, end, biome, room, socket])
			used[key] = true
			var room_at: Vector2 = room_place(biome, room) + room_shape.socket_at[socket]
			if room_at != join_places[join] + shape.socket_at[end]:
				found.append("%s's socket %d is at %s, biome %d's room %d's socket %d at %s: they meet at one point." % [what, end, join_places[join] + shape.socket_at[end], biome, room, socket, room_at])
			if shape.socket_facing[end] != RoomSocket.opposite(room_shape.socket_facing[socket]):
				found.append("%s's socket %d does not face biome %d's room %d's socket %d." % [what, end, biome, room, socket])
		for at in rooms.size():
			if not ends.has(owners[at]) and rect.intersects(rooms[at]):
				found.append("%s lies over room %d of biome %d, which it does not join." % [what, owners[at].y, owners[at].x])
		for bridge: Rect2 in bridges + join_rects:
			if rect.intersects(bridge):
				found.append("%s lies over a bridge or another join." % what)
		join_rects.append(rect)
	return found


## True when the bridge numbered `at` across every biome's bridges in order is one of `owner`'s biome
## (biome, room).
func _bridge_of(owner: Vector2i, at: int) -> bool:
	var from: int = 0
	for biome in biomes():
		var count: int = biome_maps[biome].bridges()
		if at < from + count:
			return biome == owner.x
		from += count
	return false
