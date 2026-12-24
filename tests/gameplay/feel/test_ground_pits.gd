extends "res://tests/support/suite.gd"
## The pits drawn over a room's ground (gameplay/feel/ground/ground_pits.gd, the twin of
## tools/ground_pits.py; the owner, 2026-12-23): in every room with a pit, however it is mirrored, the
## opening drawn is the cells a body falls through (`RoomPlaces.hole_rects`) to within a broken corner,
## every pixel is floor or shaft, and the light still comes from the upper left. That an unmirrored
## room's pits are the baked art's, pixel for pixel, is test_ground_drawing.gd's; that they are drawn quickly
## is test_ground_layout.gd's.

const RegistryScript := preload("res://core/registry/registry.gd")
const ShapeScript := preload("res://gameplay/feel/ground/ground_shape.gd")
const PitsScript := preload("res://gameplay/feel/ground/ground_pits.gd")
const NativeScript := preload("res://core/native/native.gd")

const MIRRORINGS: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
## The most the opening may stray from its cells' sides, in art pixels (`GroundPits.CORNER`).
const STRAY: int = 8

var _shared: RegistryScript = null


func _pit_rooms() -> Array[RoomBase]:
	if _shared == null:
		_shared = own(RegistryScript.new()) as RegistryScript
		_shared.scan()
	var found: Array[RoomBase] = []
	for item: Resource in _shared.get_all(&"rooms"):
		var room := item as RoomBase
		if room != null and room.ground_shape != null and (room.ground_shape.data as Dictionary).has("pits"):
			found.append(room)
	return found


func test_the_drawn_edge_is_the_edge_one_falls_from_in_every_mirroring() -> void:
	var rooms: Array[RoomBase] = _pit_rooms()
	check(rooms.size() >= 9, "the crypt has rooms with pits: %d" % rooms.size())
	for room: RoomBase in rooms:
		var layout: Node = room.scene.instantiate()
		var holes: Array[Rect2] = RoomPlaces.hole_rects(layout)
		layout.free()
		for mirror: Vector2i in MIRRORINGS:
			_check_opening("%s %s" % [room.id, mirror], room, holes, mirror)


func _check_opening(what: String, room: RoomBase, holes: Array[Rect2], mirror: Vector2i) -> void:
	var shape: Dictionary = room.ground_shape.data
	var size := Vector2i(int(shape["size"][0]), int(shape["size"][1]))
	var cells: Dictionary = {}
	for hole: Rect2 in holes:
		for y in range(int(hole.position.y) / 8, int(hole.end.y) / 8):
			for x in range(int(hole.position.x) / 8, int(hole.end.x) / 8):
				cells[Vector2i(size.x / 8 - 1 - x if mirror.x != 0 else x, size.y / 8 - 1 - y if mirror.y != 0 else y)] = true
	var spec: Dictionary = ShapeScript.spec(shape, room.scene, _shared, mirror)
	var pit: PackedByteArray = PitsScript.pit_mask(shape, mirror.x != 0, mirror.y != 0)
	var found: Dictionary = {}
	for cell: Vector2i in PitsScript.cells_of(pit, size.x, size.y, mirror.x != 0, mirror.y != 0):
		found[cell] = true
	check(found.size() == cells.size() and found.has_all(cells.keys()), "%s: drawn from the cells a body falls through" % what)
	var art: Dictionary = PitsScript.draw(_plain_floor(size, pit), spec)
	var fine: PackedByteArray = art["fine_floor"]
	var under: PackedByteArray = art["fine_under"]
	var wide: int = size.x * 2
	var astray: int = 0
	var neither: int = 0
	for cell: Vector2i in cells:
		for y in range(cell.y * 16 - 16, cell.y * 16 + 32):
			for x in range(cell.x * 16 - 16, cell.x * 16 + 32):
				var p: int = (y * wide + x) * 4 + 3
				if (fine[p] == 0) == (under[p] == 0):
					neither += 1
				var at := Vector2i(x / 16, y / 16)
				if (fine[p] == 0) != cells.has(at) and _deep_in(x, y, cells):
					astray += 1
	check_equal(neither, 0, "%s: every pixel round it is floor or shaft, one of the two" % what)
	check_equal(astray, 0, "%s: its opening keeps to its cells" % what)


## Whether every cell within `STRAY` of the art pixel (x, y) is as its own: all hole or all floor.
func _deep_in(x: int, y: int, cells: Dictionary) -> bool:
	var own_cell: bool = cells.has(Vector2i(x / 16, y / 16))
	for dy: int in [-STRAY, 0, STRAY]:
		for dx: int in [-STRAY, 0, STRAY]:
			if cells.has(Vector2i((x + dx) / 16, (y + dy) / 16)) != own_cell:
				return false
	return true


## A drawing with one plain floor, open at `pit`: what the pits are drawn over, cheaply (the ground's own
## drawing is test_ground_drawing.gd's).
func _plain_floor(size: Vector2i, pit: PackedByteArray) -> Dictionary:
	var floor_image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	floor_image.fill(Color("4a4663"))
	var at: int = pit.find(1)
	while at >= 0:
		floor_image.set_pixel(at % size.x, at / size.x, Color.TRANSPARENT)
		at = pit.find(1, at + 1)
	var fine: Image = floor_image.duplicate()
	fine.resize(size.x * 2, size.y * 2, Image.INTERPOLATE_NEAREST)
	var under := Image.create(size.x * 2, size.y * 2, false, Image.FORMAT_RGBA8)
	return {"width": size.x, "height": size.y, "floor": floor_image.get_data(), "fine_floor": fine.get_data(), "fine_under": under.get_data()}


func test_a_mirrored_pits_light_still_comes_from_the_upper_left() -> void:
	var room: RoomBase = _shared_room(&"arena_13")
	for mirror: Vector2i in MIRRORINGS:
		var shape: Dictionary = room.ground_shape.data
		var size := Vector2i(int(shape["size"][0]), int(shape["size"][1]))
		var pit: PackedByteArray = PitsScript.pit_mask(shape, mirror.x != 0, mirror.y != 0)
		var art: Dictionary = PitsScript.draw(_plain_floor(size, pit), ShapeScript.spec(shape, room.scene, _shared, mirror))
		var middle := Vector2i(size.x - 384 if mirror.x != 0 else 384, size.y - 176 if mirror.y != 0 else 176) * 2
		var fine := Image.create_from_data(size.x * 2, size.y * 2, false, Image.FORMAT_RGBA8, art["fine_floor"])
		var under := Image.create_from_data(size.x * 2, size.y * 2, false, Image.FORMAT_RGBA8, art["fine_under"])
		var top: Vector2i = middle
		while fine.get_pixelv(top + Vector2i.UP).a == 0.0:
			top += Vector2i.UP
		var foot: Vector2i = middle
		while fine.get_pixelv(foot).a == 0.0:
			foot += Vector2i.DOWN
		var wall: float = under.get_pixelv(top + Vector2i(0, 12)).get_luminance()
		check(wall > under.get_pixelv(foot + Vector2i(0, -4)).get_luminance() + 0.05, "%s: the far wall is lit under the north lip, the dark lies at the south one" % mirror)
		check(fine.get_pixelv(foot).get_luminance() > fine.get_pixelv(top + Vector2i.UP).get_luminance() + 0.1, "%s: the south lip catches the light" % mirror)


func _shared_room(id: StringName) -> RoomBase:
	for room: RoomBase in _pit_rooms():
		if room.id == id:
			return room
	return null


func test_a_ground_with_no_pit_is_left_as_drawn() -> void:
	var art: Dictionary = {"width": 64, "height": 64, "floor": PackedByteArray(), "fine_floor": PackedByteArray(), "fine_under": PackedByteArray()}
	check(is_same(PitsScript.draw(art, {"shape": {"size": [64, 64]}, "styles": [{}, {"shaft": {}}]}), art), "no pit")
	check(is_same(PitsScript.draw(art, {"shape": {"size": [64, 64], "pits": [{}]}, "styles": [{}, {}]}), art), "a style with no shaft")


## A pit drawn as an outline has no `centre` of its own: one naming nothing in its shaft needs none.
func test_an_outlined_pit_with_nothing_in_its_shaft_is_drawn() -> void:
	var shape: Dictionary = {"size": [64, 64], "pits": [{"points": [[8, 8], [40, 8], [40, 40]]}]}
	check_equal(PitsScript._things_of(shape, 64, 64, false, false), [] as Array[Array], "nothing in it, and no error")


func test_no_two_holes_are_alike() -> void:
	# Each names what sticks out of its shaft.
	var kinds: Array[String] = ["beam", "stair", "roots", "pillar"]
	var seen: Dictionary = {}
	for room: RoomBase in _pit_rooms():
		var here: Dictionary = {}
		for pit: Dictionary in (room.ground_shape.data as Dictionary)["pits"]:
			var things: Array = pit.get("shaft", [])
			check(not things.is_empty(), "%s: its pit at %s has something of its own" % [room.id, pit.get("centre", [])])
			for thing: Dictionary in things:
				check(String(thing["kind"]) in kinds, "%s: %s is a thing a shaft can have" % [room.id, thing["kind"]])
				check(int(thing["at"]) > 0 and int(thing["at"]) < 100, "%s: its %s stands inside its pit" % [room.id, thing["kind"]])
			check(not here.has(things), "%s: its holes differ from each other" % room.id)
			here[things] = true
			var named: String = "%s %s %s" % [things, pit.get("radii", pit.get("points")), pit.get("seed", 0)]
			check(not seen.has(named), "%s: no other room's hole is this one" % room.id)
			seen[named] = true


func test_what_sticks_out_of_a_shaft_is_drawn_in_its_own_pit_in_every_mirroring() -> void:
	for room: RoomBase in _pit_rooms():
		var shape: Dictionary = room.ground_shape.data
		var size := Vector2i(int(shape["size"][0]), int(shape["size"][1]))
		for mirror: Vector2i in MIRRORINGS:
			var pit: PackedByteArray = PitsScript.pit_mask(shape, mirror.x != 0, mirror.y != 0)
			var cells: Array[Vector2i] = PitsScript.cells_of(pit, size.x, size.y, mirror.x != 0, mirror.y != 0)
			for thing: Array in PitsScript._things_of(shape, size.x, size.y, mirror.x != 0, mirror.y != 0):
				check(thing[0] in cells, "%s %s: its %s has a pit to stand in" % [room.id, mirror, thing[1]])
			var bare: Dictionary = shape.duplicate(true)
			for one: Dictionary in bare["pits"]:
				one.erase("shaft")
			var with_them: Dictionary = PitsScript.draw(_plain_floor(size, pit), ShapeScript.spec(shape, room.scene, _shared, mirror))
			var without: Dictionary = PitsScript.draw(_plain_floor(size, pit), ShapeScript.spec(bare, room.scene, _shared, mirror))
			check(with_them["fine_floor"] == without["fine_floor"], "%s %s: the floor is as it was" % [room.id, mirror])
			check(with_them["fine_under"] != without["fine_under"], "%s %s: they are seen in the shaft" % [room.id, mirror])
			_check_each_thing_drawn(room, bare, mirror)


## Each thing alone, on the room's own ground with the void round it, where one with no floor over it is
## left out without a word.
func _check_each_thing_drawn(room: RoomBase, bare: Dictionary, mirror: Vector2i) -> void:
	if not NativeScript.loaded():
		return
	var spec: Dictionary = ShapeScript.spec(bare, room.scene, _shared, mirror)
	var ground: Dictionary = NativeScript.ground_kernel().call(&"draw", spec)
	var none: Dictionary = PitsScript.draw(ground.duplicate(true), spec)
	var pits: Array = (room.ground_shape.data as Dictionary)["pits"]
	for i in pits.size():
		for thing: Dictionary in (pits[i] as Dictionary).get("shaft", []):
			var one: Dictionary = spec.duplicate()
			one["shape"] = bare.duplicate(true)
			one["shape"]["pits"][i]["shaft"] = [thing]
			check(PitsScript.draw(ground.duplicate(true), one)["fine_under"] != none["fine_under"], "%s %s: its %s at %s is drawn" % [room.id, mirror, thing["kind"], thing["at"]])


## The floor laid where a pit runs past its hole cells (the twin of `LayTest`, tools/test_ground_shape.py):
## `.` void, `#` floor, `o` pit; the two left cells are the hole.
func test_floor_is_laid_only_against_the_rooms_own() -> void:
	var rows: Array[String] = [
		# Beside a hole: a seam of nothing before the floor.         A crumb of floor by the void: left.
		"ooooooooooo.####", "oooooooooooo####", "ooooooooo.######", "ooooooooooo#####", "ooooooooooo#####", "ooooooooooo#####", "ooooooooooo#####", "ooooooooooo#####",
		"oooooooo.o......", "oooooooo.o......", "oooooooo.o......", "oooooooo.o......", "oooooooo.oo##...", "oooooooo.oo##...", "oooooooo..###...", "oooooooo........",
	]
	var pits := PitsScript.new()
	pits._w = 32
	pits._h = 32
	pits._tones = PackedInt64Array([0xFF102030])
	pits._floor = PackedByteArray()
	pits._floor.resize(16 * 16 * 4)
	pits._fine = PackedByteArray()
	pits._fine.resize(32 * 32 * 4)
	pits._under = pits._fine.duplicate()
	var pit := PackedByteArray()
	pit.resize(16 * 16)
	for y in 16:
		for x in 16:
			pit[y * 16 + x] = int(rows[y][x] == "o")
			if rows[y][x] == "#":
				pits._floor.encode_u32((y * 16 + x) * 4, 0xFF000001)
	pits._lay(pit, {Vector2i(0, 0): true, Vector2i(0, 1): true})
	for y in 16:
		for x in 16:
			var laid: bool = y < 8 and x >= 8 and rows[y][x] != "#"
			check_equal(pits._floor.decode_u32((y * 16 + x) * 4), 0xFF102030 if laid else (0xFF000001 if rows[y][x] == "#" else 0), "%d, %d" % [x, y])
