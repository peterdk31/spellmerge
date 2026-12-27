class_name GrowthTables
extends RefCounted
## What a biome's growth (`BiomeGenerator.Growth`) reads of its rules, the content and the shapes,
## worked out once and shared by every attempt at the biome's map: a world's making
## (`WorldGenerator.generate`) tries a biome's map many times (its attempts, `grown_toward`'s
## candidates, each pocket), and each try built these tables afresh (the pockets' table most of all).
## They hold no roll and nothing a growth changes, so a map made with them is the map made without.
## A generator's scratch, never state.
##
## Kept by rules (`of`) in a book a caller holds for one making (`WorldGenerator.generate`): the
## rules, content and shapes never change while it runs, and nothing outlives it, so rules a test
## changes between two makings are read afresh.

const DERIVED: Array[StringName] = [&"look", &"crossings", &"seam_crossings", &"_own_crossings", &"whole_spans", &"reach", &"pockets", &"pocket_reach", &"pocket_keys_by_far", &"leads_to", &"lines_by_kind", &"mirrored", &"_rows", &"_shapes", &"_hangs", &"largest", &"pocket_spots", &"pocket_spot_keys", &"pocket_hops", &"cores"]

## For each facing of a room's socket (`RoomSocket.Facing`), the bridges that cross from it
## (`BiomeGenerator.Crossing`), one for each walkway and placement of its ends.
var crossings: Array = [[], [], [], []]
## As `crossings`, the seams' (`MapRules.biome_seams`): a wall-to-wall join's crossings.
var seam_crossings: Array = [[], [], [], []]
## By walkway of one doorway's own (`RoomSocket.walkway`): its crossings, as `crossings` (`crossings_from`).
var _own_crossings: Dictionary[StringName, Array] = {}
## Every crossing spans whole pixels (`Growth._closable_at` and the pockets' spots look a socket up
## exactly).
var whole_spans: bool = true
## The longest a bridge reaches across the void, in pixels.
var reach: float = 0.0
## The compact pull's table: templates by how two of their sockets stand apart (`_add_pockets`).
var pockets: Dictionary = {}
var pocket_reach: float = 0.0
## The pockets' keys by the facing of their second socket (`Growth._index_pocket_spots`).
var pocket_keys_by_far: Array = [[], [], [], []]
## For each facing of a room's socket, how far from it (x, y), and facing which way (z), a socket of
## another room stands that leads to it by one room between: a bridge to one socket of a template the
## biome may hold, its other socket this one (`JoinSpots.leads`).
var leads_to: Array = [[], [], [], []]
## The biome's lines by kind.
var lines_by_kind: Dictionary = {}
## Mirrored shapes by "id:mirroring" (`BiomeGenerator.mirrored_shape`).
var mirrored: Dictionary = {}
## What the rules read of the content, each asked once (`MapLookups`).
var look: MapLookups = null
## Each template's mirrored shapes, by id, indexed by mirroring (`shapes_of`).
var _rows: Dictionary = {}
var _shapes: Dictionary = {}
## Each template's ways to hang by a socket of a facing (`hangs`), by id.
var _hangs: Dictionary = {}
## For each facing of a free socket, the spots (from it: x, y, and the facing there) a pocket's first socket
## stands at with its second a bridge from the free one, and beside each its pocket's key (`pockets`).
var pocket_spots: Array[Array] = [[], [], [], []]
var pocket_spot_keys: Array[Array] = [[], [], [], []]
## For each facing of a socket, from it to where each bridge's far end meets another's (`pocket_spots`' form).
var pocket_hops: Array[Array] = [[], [], [], []]
## For each facing of a socket, from it: what every room hung by one covers, whatever its template and
## mirroring. Where that does not stand clear, none does.
var cores: Array[Rect2] = [Rect2(), Rect2(), Rect2(), Rect2()]
## The size no room of the biome is larger than, each way.
var largest: Vector2 = Vector2.ZERO


func _init(rules: MapRules, content: RunContent, shapes: Dictionary) -> void:
	look = MapLookups.new(rules, content, shapes)
	_shapes = shapes
	for walkway: RoomBase in rules.biome_walkways(content, shapes):
		BiomeGenerator.add_crossings(walkway.id, shapes, mirrored, crossings)
	for seam: RoomBase in rules.biome_seams(content, shapes):
		BiomeGenerator.add_crossings(seam.id, shapes, mirrored, seam_crossings)
	for facing: Array in crossings:
		for crossing: BiomeGenerator.Crossing in facing:
			if crossing.span != crossing.span.round():
				whole_spans = false
			reach = maxf(reach, maxf(absf(crossing.span.x), absf(crossing.span.y)))
	_add_pockets(rules, content, shapes)
	_measure_rooms(rules, content)
	for facing in crossings.size():
		for crossing: BiomeGenerator.Crossing in crossings[facing]:
			var way := Vector3i(roundi(crossing.span.x), roundi(crossing.span.y), RoomSocket.opposite(crossing.far_facing))
			(pocket_hops[facing] as Array).append(way)
			for pocket: Vector4i in pocket_keys_by_far[way.z]:
				(pocket_spots[facing] as Array).append(Vector3i(way.x - pocket.x, way.y - pocket.y, pocket.z))
				(pocket_spot_keys[facing] as Array).append(pocket)
	for facing in leads_to.size():
		var seen: Dictionary = {}
		for apart: Vector4i in pocket_keys_by_far[facing]:
			for back: BiomeGenerator.Crossing in crossings[apart.z]:
				seen[Vector3i(roundi(back.span.x) - apart.x, roundi(back.span.y) - apart.y, RoomSocket.opposite(back.far_facing))] = true
		leads_to[facing] = seen.keys()


## The tables of `rules` (with `content` and `shapes`) from `book`, made there the first time.
static func of(book: Dictionary, rules: MapRules, content: RunContent, shapes: Dictionary) -> GrowthTables:
	if not book.has(rules):
		book[rules] = GrowthTables.new(rules, content, shapes)
	return book[rules]


## Template `id`'s shape in each mirroring (`PieceShape.MIRRORINGS`), indexed by the mirroring: the
## shapes of `mirrored`, looked up once.
func shapes_of(id: StringName) -> Array[PieceShape]:
	if not _rows.has(id):
		var row: Array[PieceShape] = []
		row.resize((PieceShape.MIRROR_X | PieceShape.MIRROR_Y) + 1)
		for mirror: int in PieceShape.MIRRORINGS:
			row[mirror] = BiomeGenerator.mirrored_shape(id, mirror, _shapes, mirrored)
		_rows[id] = row
	return _rows[id]


## `largest` and `cores`, of every room template the biome may hold (`MapRules.may_hold`): the others are never laid here.
func _measure_rooms(rules: MapRules, content: RunContent) -> void:
	var met := PackedByteArray([0, 0, 0, 0])
	for room: RoomBase in content.rooms:
		if room.walkway or not _shapes.has(room.id) or not rules.may_hold(content, room):
			continue
		largest = largest.max((_shapes[room.id] as PieceShape).size)
		for facing in cores.size():
			for hang: Hang in hangs(room.id, facing):
				var rect := Rect2(-hang.at, hang.size)
				cores[facing] = cores[facing].intersection(rect) if met[facing] != 0 else rect
				met[facing] = 1


## Every way template `id` hangs by a socket facing `facing` that any walkway may meet (`Hang`): by its
## mirrorings, then by its sockets, in order.
func hangs(id: StringName, facing: int) -> Array:
	if not _hangs.has(id):
		var row: Array = [[], [], [], []]
		var of_shape: Array[PieceShape] = shapes_of(id)
		for mirror: int in of_shape[0].mirrorings():
			var shape: PieceShape = of_shape[mirror]
			for its in shape.sockets():
				if shape.is_open_to_any(its):
					(row[shape.socket_facing[its]] as Array).append(Hang.new(shape, mirror, its))
		_hangs[id] = row
	return _hangs[id][facing]


## The bridges that cross from socket `socket` of `shape`: its own walkway's, or the biome's.
func crossings_from(shape: PieceShape, socket: int) -> Array:
	if shape.is_open_to_any(socket):
		return crossings[shape.socket_facing[socket]]
	var walkway: StringName = shape.socket_walkway[socket]
	if not _own_crossings.has(walkway):
		var own: Array = [[], [], [], []]
		if _shapes.has(walkway):
			BiomeGenerator.add_crossings(walkway, _shapes, mirrored, own)
		_own_crossings[walkway] = own
	return _own_crossings[walkway][shape.socket_facing[socket]]


## Every room template of the biome a pocket may take (two sockets or more, hosting a kind that is
## no dead end, one it stands for in this biome: `MapRules.rooms_from`), by how two of its sockets stand apart in each mirroring: `pockets`, keyed by (the
## second's place less the first's, the first's facing, the second's), each [its id, the first
## socket's place in it, its size]; `pocket_reach`, the farthest two sockets stand apart.
func _add_pockets(rules: MapRules, content: RunContent, shapes: Dictionary) -> void:
	for rule: KindRule in look.lines():
		lines_by_kind[rule.kind] = rule
	for room: RoomBase in content.rooms:
		if room.walkway or not shapes.has(room.id):
			continue
		var opens: bool = false
		for kind: StringName in room.kinds:
			var line: KindRule = lines_by_kind.get(kind) as KindRule
			if line != null and not (line.dead_end or line.stands_deepest()) and kind != rules.start_kind and look.templates(kind, 2).has(room):
				opens = true
		if not opens:
			continue
		for mirror: int in (shapes[room.id] as PieceShape).mirrorings():
			var shape: PieceShape = BiomeGenerator.mirrored_shape(room.id, mirror, shapes, mirrored)
			if shape.way_on() >= 0:
				continue
			for a in shape.sockets():
				for b in shape.sockets():
					if a == b:
						continue
					var apart: Vector2 = shape.socket_at[b] - shape.socket_at[a]
					pocket_reach = maxf(pocket_reach, maxf(absf(apart.x), absf(apart.y)) + 2.0 * reach)
					var key := Vector4i(roundi(apart.x), roundi(apart.y), shape.socket_facing[a], shape.socket_facing[b])
					if not pockets.has(key):
						(pocket_keys_by_far[key.w] as Array).append(key)
					var fits: Array = pockets.get_or_add(key, [])
					fits.append([room.id, shape.socket_at[a], shape.size])


## A template in mirroring `mirror`, hung by its socket `its`: where that socket stands in it, and its other
## sockets, the ones it goes on by.
class Hang:
	extends RefCounted
	var mirror: int = 0
	var its: int = 0
	var at: Vector2 = Vector2.ZERO
	var size: Vector2 = Vector2.ZERO
	var others_at: Array[Vector2] = []
	var others_facing: PackedInt32Array = PackedInt32Array()
	## The others from its corner, as `BiomeGenerator.Growth.free_at` keys a socket; right where `whole`: every
	## socket at whole pixels.
	var others_key: Array[Vector3i] = []
	var whole: bool = true

	func _init(shape: PieceShape, of_mirror: int, of_its: int) -> void:
		mirror = of_mirror
		its = of_its
		at = shape.socket_at[its]
		size = shape.size
		whole = at == at.round()
		for other in shape.sockets():
			if other != its:
				others_at.append(shape.socket_at[other])
				others_facing.append(shape.socket_facing[other])
				others_key.append(Vector3i(roundi(shape.socket_at[other].x), roundi(shape.socket_at[other].y), shape.socket_facing[other]))
				whole = whole and shape.socket_at[other] == shape.socket_at[other].round()
