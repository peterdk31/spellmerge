extends "res://tests/support/suite.gd"
## What time and hands left on the crypt's floors (gameplay/feel/ground/ground_marks.gd, the twin of
## tools/ground_marks.py; the owner, 2026-12-23): every room's marks are sound and lie on its floor
## however it is mirrored, they never open or close the floor, they stay quieter than what is fought
## over, and no two rooms are alike. That an unmirrored room's marks are the baked art's, pixel for
## pixel, is test_ground_drawing.gd's; that they are drawn quickly is test_ground_layout.gd's.

const RegistryScript := preload("res://core/registry/registry.gd")
const ShapeScript := preload("res://gameplay/feel/ground/ground_shape.gd")
const MarksScript := preload("res://gameplay/feel/ground/ground_marks.gd")
const NativeScript := preload("res://core/native/native.gd")

const KINDS: Array[String] = ["path", "stain", "sunk", "lifted", "gone", "inlay", "roots"]
const PATTERNS: Array[String] = ["star", "moon", "squares", "cross", "sun", "rosette"]
## The furthest a mark may take a floor pixel's channel from the floor's own (0 to 255).
const LOUDEST: int = 72
## The brightest a marked pixel's channel may be: a shot's are near 255, the plain floor's own to 126.
const BRIGHTEST: int = 176
## Rooms whose marks are drawn in every mirroring (each kind of mark is in one of them).
const DRAWN: Array[StringName] = [&"arena_01", &"arena_06", &"crypt_lair"]

const MIRRORS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]

var _shared: RegistryScript = null


func _marked_rooms() -> Array[RoomBase]:
	if _shared == null:
		_shared = own(RegistryScript.new()) as RegistryScript
		_shared.scan()
	var found: Array[RoomBase] = []
	for item: Resource in _shared.get_all(&"rooms"):
		var room := item as RoomBase
		if room != null and room.ground_shape != null and (room.ground_shape.data as Dictionary).has("marks"):
			found.append(room)
	return found


## The native drawing, or null without the module: said, and a failure where it is required.
func _kernel_or_say() -> Object:
	if NativeScript.loaded():
		return NativeScript.ground_kernel()
	print("MARKS: skipped, no native module on this machine")
	check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "the native module is there (SPELLMERGE_NATIVE=required)")
	return null


## A drawn ground with floors of its own: the marks are drawn into them.
func _own(art: Dictionary) -> Dictionary:
	return art.duplicate(true)


func test_every_rooms_marks_are_sound_and_no_two_rooms_are_alike() -> void:
	var rooms: Array[RoomBase] = _marked_rooms()
	check(rooms.size() >= 30, "the crypt's rooms have marks: %d" % rooms.size())
	var seen: Dictionary = {}
	for room: RoomBase in rooms:
		var shape: Dictionary = room.ground_shape.data
		var looks: Dictionary = _shared.get_data(&"grounds", StringName(shape["ground"]), "ground.json")["marks"]
		var size := Rect2(0.0, 0.0, shape["size"][0], shape["size"][1])
		for mark: Dictionary in shape["marks"]:
			check(String(mark["kind"]) in KINDS, "%s: %s is a kind of mark" % [room.id, mark["kind"]])
			check(mark["kind"] != "inlay" or String(mark["pattern"]) in PATTERNS, "%s: its inlay is a pattern" % room.id)
			check(mark["kind"] != "stain" or looks.has(mark["of"]), "%s: its stain is of something" % room.id)
			for at: Array in mark["at"]:
				check(size.has_point(Vector2(at[0], at[1])), "%s: its %s at %s is in the room" % [room.id, mark["kind"], at])
		var named: String = str([shape["marks"], shape.get("areas", [])])
		check(not seen.has(named), "%s: no other room has its floor" % room.id)
		seen[named] = true


func test_marks_are_quiet_and_leave_the_floor_where_it_is_in_every_mirroring() -> void:
	var kernel: Object = _kernel_or_say()
	if kernel == null:
		return
	for room: RoomBase in _marked_rooms():
		if room.id not in DRAWN:
			continue
		for mirror: Vector2i in MIRRORS:
			var spec: Dictionary = ShapeScript.spec(room.ground_shape.data, room.scene, _shared, mirror)
			var plain: Dictionary = kernel.call(&"draw", spec)
			var marked: Dictionary = MarksScript.draw(_own(plain), spec)
			var was: PackedByteArray = plain["fine_floor"]
			var now: PackedByteArray = marked["fine_floor"]
			var loudest: int = 0
			var brightest: int = 0
			var changed: int = 0
			var opened: int = 0
			for p in range(0, was.size(), 4):
				if was.decode_u32(p) == now.decode_u32(p):
					continue
				changed += 1
				opened += int(was[p + 3] != now[p + 3])
				for k in 3:
					loudest = maxi(loudest, absi(was[p + k] - now[p + k]))
					brightest = maxi(brightest, now[p + k])
			var what: String = "%s %s" % [room.id, mirror]
			check(changed * 50 > was.size() / 4, "%s: a fair part of its floor is marked (%d)" % [what, changed])
			check_equal(opened, 0, "%s: no floor opened, none laid" % what)
			check(loudest <= LOUDEST, "%s: quieter than the fight (%d)" % [what, loudest])
			check(brightest <= BRIGHTEST, "%s: darker than any shot (%d)" % [what, brightest])
			check(marked["solid"] == plain["solid"] and marked["fine_under"] == plain["fine_under"], "%s: the rest of the ground is as it was" % what)


func test_every_odd_flagstone_is_one_in_every_mirroring() -> void:
	# A point on a joint takes a stone near it: a mirrored room's stones lie elsewhere.
	var kernel: Object = _kernel_or_say()
	if kernel == null:
		return
	for room: RoomBase in _marked_rooms():
		for mirror: Vector2i in MIRRORS:
			var spec: Dictionary = ShapeScript.spec(room.ground_shape.data, room.scene, _shared, mirror)
			var plain: Dictionary = kernel.call(&"draw", spec)
			for mark: Dictionary in room.ground_shape.data["marks"]:
				if not String(mark["kind"]) in ["sunk", "lifted", "gone"]:
					continue
				for at: Array in mark["at"]:
					var alone: Dictionary = spec.duplicate()
					alone["shape"] = (spec["shape"] as Dictionary).duplicate()
					alone["shape"]["marks"] = [{"kind": mark["kind"], "at": [at]}]
					check(MarksScript.draw(_own(plain), alone)["fine_floor"] != plain["fine_floor"], "%s %s: a flagstone at %s is %s" % [room.id, mirror, at, mark["kind"]])


func test_a_floor_with_no_marks_is_left_as_drawn() -> void:
	var art: Dictionary = {"width": 64, "height": 64}
	check(is_same(MarksScript.draw(art, {"shape": {"size": [64, 64]}, "grounds": [{}]}), art), "no marks")
