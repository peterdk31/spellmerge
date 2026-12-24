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
			_check_same("%s %s: its pits" % [room.id, mirror], kernel.call(&"draw_pits", native, spec), PitsScript.draw(plain, spec))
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
