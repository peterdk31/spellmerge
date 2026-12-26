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

const DERIVED: Array[StringName] = [&"look", &"crossings", &"seam_crossings", &"_own_crossings", &"whole_spans", &"reach", &"pockets", &"pocket_reach", &"pocket_keys_by_far", &"leads_to", &"lines_by_kind", &"mirrored", &"_rows", &"_shapes"]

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
