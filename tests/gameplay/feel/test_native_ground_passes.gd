extends "res://tests/support/suite.gd"
## The native module's passes over a drawn ground (`GroundKernel.draw_marks`, native/src/ground_marks.cpp;
## `GroundKernel.draw_pits`, native/src/ground_pits.cpp) against the GDScript they stand for
## (`GroundMarks`, `GroundPits`), byte for byte: every room once, the mirrorings in turn, and every room
## with pits in all four. The ground under them is test_ground_drawing.gd's.

const RegistryScript := preload("res://core/registry/registry.gd")
const ShapeScript := preload("res://gameplay/feel/ground/ground_shape.gd")
const MarksScript := preload("res://gameplay/feel/ground/ground_marks.gd")
const PitsScript := preload("res://gameplay/feel/ground/ground_pits.gd")
const NativeScript := preload("res://core/native/native.gd")

const MIRRORINGS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i.ZERO]


func _registry() -> RegistryScript:
	return root.get_node("/root/Registry") as RegistryScript


## The native drawing, or null without the module: said, and a failure where it is required.
func _kernel_or_say() -> Object:
	if NativeScript.loaded():
		return NativeScript.ground_kernel()
	print("GROUND PASSES: skipped, no native module on this machine")
	check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "the native module is there (SPELLMERGE_NATIVE=required)")
	return null


func test_the_native_marks_and_pits_are_the_gdscripts_in_every_room() -> void:
	var kernel: Object = _kernel_or_say()
	if kernel == null:
		return
	var marked: int = 0
	var pitted: int = 0
	var index: int = 0
	for item: Resource in _registry().get_all(&"rooms"):
		var room := item as RoomBase
		if room == null or room.ground_shape == null:
			continue
		var shape: Dictionary = room.ground_shape.data
		if not shape.has("marks") and not shape.has("pits"):
			continue
		marked += int(shape.has("marks"))
		pitted += int(shape.has("pits"))
		index += 1
		var ways: Array[Vector2i] = [MIRRORINGS[index % 4]]
		if shape.has("pits"):
			ways = MIRRORINGS
		for mirror: Vector2i in ways:
			var spec: Dictionary = ShapeScript.spec(shape, room.scene, _registry(), mirror)
			var ground: Dictionary = kernel.call(&"draw", spec)
			var plain: Dictionary = MarksScript.draw(ground.duplicate(true), spec)
			var native: Dictionary = kernel.call(&"draw_marks", ground.duplicate(true), spec)
			_check_same("%s %s: its marks" % [room.id, mirror], native, plain)
			check(not shape.has("marks") or native["fine_floor"] != ground["fine_floor"], "%s %s: its marks are drawn" % [room.id, mirror])
			var under: int = hash(plain["fine_under"])
			plain = PitsScript.draw(plain, spec)
			check(not shape.has("pits") or hash(plain["fine_under"]) != under, "%s %s: its pits are drawn" % [room.id, mirror])
			_check_same("%s %s: its pits" % [room.id, mirror], kernel.call(&"draw_pits", native, spec), plain)
	check(marked >= 30 and pitted >= 14, "the rooms have marks and pits: %d, %d" % [marked, pitted])


func _check_same(what: String, native: Dictionary, plain: Dictionary) -> void:
	check_equal(native.size(), plain.size(), "%s: the same art" % what)
	for key: String in plain:
		check(native[key] == plain[key], "%s: the native %s is the GDScript's" % [what, key])


func test_an_image_held_elsewhere_too_is_not_written() -> void:
	var kernel: Object = _kernel_or_say()
	if kernel == null:
		return
	# A copied dictionary's images share their bytes with the first's until one is written.
	var room := _registry().get_resource(&"rooms", &"arena_07") as RoomBase
	var spec: Dictionary = ShapeScript.spec(room.ground_shape.data, room.scene, _registry())
	var ground: Dictionary = kernel.call(&"draw", spec)
	var sums: Array[int] = []
	for key: String in ["floor", "fine_floor", "fine_under"]:
		sums.append(hash(ground[key]))
	var drawn: Dictionary = kernel.call(&"draw_pits", kernel.call(&"draw_marks", ground.duplicate(true), spec), spec)
	var i: int = 0
	for key: String in ["floor", "fine_floor", "fine_under"]:
		check_equal(hash(ground[key]), sums[i], "the first drawing's %s is as it was" % key)
		check(drawn[key] != ground[key], "and the %s handed back is drawn on" % key)
		i += 1


## Marks and pits on the very border of rooms of every small size, some half void, in every mirroring: made
## up, the same each time, for no room of the game has them there.
func test_they_are_the_same_at_the_borders_of_the_smallest_rooms() -> void:
	var kernel: Object = _kernel_or_say()
	if kernel == null:
		return
	var room := _registry().get_resource(&"rooms", &"arena_07") as RoomBase
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for i in 160:
		var size := Vector2i([16, 32, 72, 128][dice.randi() % 4], [16, 32, 72, 128][dice.randi() % 4])
		var shape: Dictionary = (room.ground_shape.data as Dictionary).duplicate()
		shape.merge({"size": [size.x, size.y], "seed": i, "marks": [], "pits": []}, true)
		for k in 3 if i % 2 == 0 else i % 3:
			if i % 2 == 0:
				shape["marks"].append({
					"kind": ["path", "stain", "sunk", "lifted", "gone", "inlay", "roots"][dice.randi() % 7], "at": [_border(size, dice), _border(size, dice), _border(size, dice)],
					"width": dice.randi_range(8, 40), "radii": [dice.randi_range(6, 60), dice.randi_range(6, 60)], "of": "moss",
					"radius": dice.randi_range(12, 60), "pattern": ["star", "moon", "squares", "cross", "sun", "rosette"][dice.randi() % 6]})
			else:
				var at: Array = _border(size, dice)
				shape["pits"].append({
					"centre": [mini(at[0], size.x - 1), mini(at[1], size.y - 1)], "radii": [dice.randi_range(8, 40), dice.randi_range(8, 40)], "seed": i,
					"shaft": [{"kind": ["beam", "stair", "roots", "pillar"][dice.randi() % 4], "at": dice.randi_range(1, 99)}]})
		var spec: Dictionary = ShapeScript.spec(room.ground_shape.data, room.scene, _registry(), MIRRORINGS[i / 2 % 4])
		spec["shape"] = shape
		var ground: Dictionary = _plain_ground(size, i % 5 == 0)
		var plain: Dictionary = PitsScript.draw(MarksScript.draw(ground.duplicate(true), spec), spec)
		_check_same("%d, %s" % [i, size], kernel.call(&"draw_pits", kernel.call(&"draw_marks", ground, spec), spec), plain)


## A place on the picture's border, one past it, or anywhere, each way.
func _border(size: Vector2i, dice: RandomNumberGenerator) -> Array:
	return [[0, size.x - 1, size.x, dice.randi_range(0, size.x)][dice.randi() % 4], [0, size.y - 1, size.y, dice.randi_range(0, size.y)][dice.randi() % 4]]


## Flagstones with joints between them, all over or (`half`) void on the left.
func _plain_ground(size: Vector2i, half: bool) -> Dictionary:
	var floor_1x := PackedByteArray()
	floor_1x.resize(size.x * size.y * 4)
	var fine := PackedByteArray()
	fine.resize(size.x * size.y * 16)
	var under: PackedByteArray = fine.duplicate()
	for y in size.y * 2:
		for x in range(size.x if half else 0, size.x * 2):
			var word: int = 0xFF503C3C if x % 37 != 0 and y % 29 != 0 else 0xFF281E1E
			fine.encode_u32((y * size.x * 2 + x) * 4, word)
			if (x | y) & 1 == 0:
				floor_1x.encode_u32((y / 2 * size.x + x / 2) * 4, word)
	return {"width": size.x, "height": size.y, "floor": floor_1x, "fine_floor": fine, "fine_under": under}
