extends "res://tests/support/suite.gd"
## The Lost Shore's special rooms (content/rooms/README.md, "The shore's special rooms"): each stands wherever the
## graveyard's of its kind does, every run that goes to the shore uses them in place of borrowed ones, and nothing
## that stands there hides or blocks what the room is for, however it is laid. Each template's own rules are
## test_room_sockets.gd's, test_template_layout.gd's and test_template_art.gd's.

const RegistryScript := preload("res://core/registry/registry.gd")
const PoolScript := preload("res://gameplay/feel/fountain_pool.gd")
const BIOME: StringName = &"shore"
## The kinds the shore has rooms of its own for, and how many.
const KINDS: Dictionary[StringName, int] = {&"shop": 1, &"spellmerger": 1, &"fountain": 1, &"challenge": 1, &"treasure": 3, &"pocket_chest": 3, &"secret": 2}
## What the players must see and get to in a room.
const SEEN: Array[StringName] = [&"shelf", &"fountain", &"reward", &"portal", &"rune"]
## Where the chests of a reward stand from its middle (four players), as a rectangle.
const CHESTS := Rect2(-78.0, 26.0, 156.0, 40.0)
## Where the Spellmerger's stone stands from its room's middle.
const STONE := Rect2(-32.0, -24.0, 64.0, 48.0)
## A cell of the walk through a room, and half a wizard's footprint.
const CELL: float = 8.0
const HALF_BODY: float = 8.0

var _registry: RegistryScript = null


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


func _rooms(kind: StringName, biome: StringName = BIOME) -> Array[RoomBase]:
	var found: Array[RoomBase] = []
	for item: Resource in _registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room != null and room.biome == biome and room.hosts(kind):
			found.append(room)
	return found


func _special() -> Array[RoomBase]:
	var found: Array[RoomBase] = []
	for kind in KINDS:
		for room in _rooms(kind):
			if not found.has(room):
				found.append(room)
	return found


func test_it_has_nine_of_its_own() -> void:
	for kind in KINDS:
		check_equal(_rooms(kind).size(), KINDS[kind], "the '%s' rooms" % kind)
	check_equal(_special().size(), 9, "nine rooms")


## Each fits wherever the graveyard's of its kind does: its size and its doorways.
func test_its_rooms_fit_where_the_graveyards_do() -> void:
	for kind in KINDS:
		check_equal(_doorways(BIOME, kind), _doorways(&"graveyard", kind), "the '%s' rooms" % kind)


func _doorways(biome: StringName, kind: StringName) -> Array[String]:
	var out: Array[String] = []
	for room in _rooms(kind, biome):
		var sockets: Array = Array(room.places().socket_at)
		sockets.sort()
		out.append("%s %s" % [PieceShape.of_room(room).size, sockets])
	out.sort()
	return out


## A kind it has rooms of its own for is no longer borrowed, in any run that goes there, in the pocket worlds that open
## off it as in the place itself; what it has none of still is.
func test_no_run_borrows_what_the_shore_has() -> void:
	var content: RunContent = _registry.run_content()
	var seen: Array[StringName] = []
	var pockets: int = 0
	for item: Resource in _registry.get_all(&"runs"):
		var run := item as RunDefinition
		for rules: MapRules in run.every_rules():
			if rules.biome != BIOME or rules.borrows.is_empty():
				continue
			if not seen.has(run.id):
				seen.append(run.id)
			pockets += 1 if not run.level_rules().has(rules) else 0
			for kind in KINDS:
				check_equal(rules.rooms_from(content, kind), [BIOME] as Array[StringName], "%s, %s: whose '%s' rooms" % [run.id, rules.level_id(), kind])
			check_equal(rules.rooms_from(content, &"magician"), rules.borrows, "%s, %s: the Magician's room is borrowed yet" % [run.id, rules.level_id()])
			for room: RoomBase in content.rooms:
				if room.biome != BIOME and not room.walkway and rules.may_hold(content, room):
					check(room.kinds.any(func(kind: StringName) -> bool: return not KINDS.has(kind)), "%s holds %s for a kind the shore has none of" % [run.id, room.id])
	for id: StringName in [&"crypt", &"chambers", &"chambers_long", &"shore_chambers"]:
		check(seen.has(id), "%s goes to the shore" % id)
	check(pockets > 0, "pocket worlds are looked at too")


## Neither a prop's picture nor what stands on the north lip lies over the goods, the pool, the chests, the portal, the
## rune or the Spellmerger's stone (`STONE`, in its room's middle), in any mirroring.
func test_nothing_stands_before_what_a_room_is_for() -> void:
	for room in _special():
		var shape: PieceShape = PieceShape.of_room(room)
		var size: Vector2 = shape.size
		var north: Node = (own(room.build()) as Node).get_node_or_null(^"NorthWall")
		for mirror in PieceShape.MIRRORINGS:
			var places: RoomPlaces = room.places().placed_in(Vector2.ZERO, mirror, size)
			var kept: Array[Rect2] = []
			if room.hosts(&"spellmerger"):
				kept.append(Rect2(size * 0.5 + STONE.position, STONE.size))
			for i in places.zone_names.size():
				if SEEN.has(places.zone_names[i]):
					kept.append(places.zone_rects[i])
				if places.zone_names[i] == &"reward":
					kept.append(Rect2(places.zone_rects[i].get_center() + CHESTS.position, CHESTS.size))
			check(not kept.is_empty() or room.hosts(&"challenge"), "%s has something to see" % room.id)
			# `north_side`: mirrored across alone.
			for thing: Node in north.get_children() if north != null else []:
				var picture := thing as Sprite2D
				var over: Rect2 = shape.flip_rect(picture.transform * picture.get_rect(), mirror & PieceShape.MIRROR_X)
				for rect in kept:
					check(not over.intersects(rect), "%s, mirrored %d: %s is clear of %s" % [room.id, mirror, thing.name, rect])
			for i in places.placed.size():
				var prop := places.placed[i] as PropBase
				if prop == null:
					continue
				var ground: Rect2 = prop.ground_rect()
				var stands := Rect2(places.placed_at[i] - Vector2(prop.size.x * 0.5, prop.size.y), prop.size)
				if ground.has_area():
					stands = stands.merge(Rect2(places.placed_at[i] + ground.position, ground.size))
				for rect in kept:
					check(not stands.intersects(rect), "%s, mirrored %d: the %s at %s is clear of %s" % [room.id, mirror, prop.id, places.placed_at[i], rect])


## Each doorway's landing, each foe's place and each player's is reached on foot, however the room is laid.
func test_every_room_is_walked_through() -> void:
	for room in _special():
		var shape: PieceShape = PieceShape.of_room(room)
		for mirror in PieceShape.MIRRORINGS:
			var places: RoomPlaces = room.places().placed_in(Vector2.ZERO, mirror, shape.size)
			var laid: PieceShape = shape.mirrored(mirror)
			var solid: Array[Rect2] = laid.walls + laid.holes
			for i in places.placed.size():
				var prop := places.placed[i] as PropBase
				if prop != null and prop.ground_rect().has_area():
					solid.append(Rect2(places.placed_at[i] + prop.ground_rect().position, prop.ground_rect().size))
			var reached: Dictionary[Vector2i, bool] = _walked(solid, places.player_spawns[0], shape.size)
			var wanted: PackedVector2Array = places.enemy_spawns + places.player_spawns
			for socket in laid.sockets():
				wanted.append(laid.socket_at[socket] - laid.way_of(socket) * PieceShape.LANDING)
			for i in places.zone_names.size():
				if [&"rune", &"reward", &"portal"].has(places.zone_names[i]):
					wanted.append(places.zone_rects[i].get_center())
			for at: Vector2 in wanted:
				check(reached.has(Vector2i(at / CELL)), "%s, mirrored %d: %s is walked to" % [room.id, mirror, at])


## The cells of `size` a body gets to from `from` past the `solid` rectangles.
func _walked(solid: Array[Rect2], from: Vector2, size: Vector2) -> Dictionary[Vector2i, bool]:
	var shut: Dictionary[Vector2i, bool] = {}
	for rect: Rect2 in solid:
		var grown: Rect2 = rect.grow(HALF_BODY)
		for x in range(floori(grown.position.x / CELL), ceili(grown.end.x / CELL)):
			for y in range(floori(grown.position.y / CELL), ceili(grown.end.y / CELL)):
				shut[Vector2i(x, y)] = true
	var reached: Dictionary[Vector2i, bool] = {}
	var open: Array[Vector2i] = [Vector2i(from / CELL)]
	while not open.is_empty():
		var cell: Vector2i = open.pop_back()
		if shut.has(cell) or reached.has(cell) or not Rect2(Vector2.ZERO, size).has_point(Vector2(cell) * CELL):
			continue
		reached[cell] = true
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			open.append(cell + step)
	return reached


## Each tells of the place by a picture of its own that no other room of the shore has.
func test_every_room_has_a_big_picture_of_its_own() -> void:
	var held: Dictionary[String, StringName] = {}
	for item: Resource in _registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room == null or room.biome != BIOME or room.scene == null:
			continue
		for thing: Node in (own(room.build()) as Node).find_children("*", "Sprite2D", true, false):
			var texture: Texture2D = (thing as Sprite2D).texture
			var path: String = texture.resource_path if texture != null else ""
			if path.contains("/shore/wrecks/") or path.contains("/shore/places/"):
				check(held.get(path, room.id) == room.id, "%s stands in %s and %s" % [path.get_file(), held.get(path, &""), room.id])
				held[path] = room.id
	for room in _special():
		check(held.values().has(room.id), "%s has one" % room.id)


## The fountain's rock pool holds the liquid all over the place where one drinks but under its rim, and its one way out
## lies on the room's stream, however the room is laid (the stream is ground, mirrored whole; the pool is drawn turned).
func test_the_rock_pool_runs_out_into_the_stream() -> void:
	var room: RoomBase = _registry.get_resource(&"rooms", &"shore_fountain") as RoomBase
	var shape: Dictionary = room.ground_shape.data
	var extent := Vector2(shape["size"][0], shape["size"][1])
	var stream := PackedVector2Array()
	for point: Array in shape["areas"][0]["points"]:
		stream.append(Vector2(point[0], point[1]))
	var bed: Image = room.basin.bed.get_image()
	var frame: Vector2 = room.basin.size()
	for mirror in PieceShape.MIRRORINGS:
		var places: RoomPlaces = room.places().placed_in(Vector2.ZERO, mirror, extent)
		var pool: Rect2 = places.zone_rects[places.zone_names.find(&"fountain")]
		var corner: Vector2 = pool.get_center() - frame * 0.5
		check(pool.grow(PoolScript.SIDE).encloses(Rect2(corner, frame)), "mirrored %d: all of its picture is drawn" % mirror)
		var held: int = 0
		var inside: int = 0
		var out: int = 0
		var beside: int = 0
		for y in range(0, int(frame.y) * 2, 2):
			for x in range(0, int(frame.x) * 2, 2):
				var at: Vector2 = corner + Vector2(x, y) * 0.5
				var wet: bool = bed.get_pixel(x + mirror * int(frame.x) * 2, y).r > 0.0
				if pool.has_point(at):
					inside += 1
					held += 1 if wet else 0
				elif wet:
					var laid := Vector2(extent.x - at.x if mirror & PieceShape.MIRROR_X else at.x, extent.y - at.y if mirror & PieceShape.MIRROR_Y else at.y)
					out += 1
					beside += 0 if Geometry2D.is_point_in_polygon(laid, stream) else 1
		check(float(held) / float(inside) > 0.7, "mirrored %d: the liquid fills its place (%d of %d)" % [mirror, held, inside])
		check(out > 60, "mirrored %d: it has a way out (%d)" % [mirror, out])
		check(float(beside) / float(out) < 0.35, "mirrored %d: which lies on the stream (%d of %d beside it)" % [mirror, beside, out])
