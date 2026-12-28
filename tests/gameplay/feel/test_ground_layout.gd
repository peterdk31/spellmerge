extends "res://tests/support/suite.gd"
## The ground drawn when a room is laid out (connected biomes CB4, gameplay/feel/ground/ground_layout.gd):
## Feel's part hears `room_built` and draws a mirrored room's ground again from its shape onto the
## layout's `Floor` before it is shown (its floor, glow and rock face as drawn textures, its rims made
## again); an unmirrored room, and the hub, which names no shape, keep their baked art, which is what
## the drawing would show (test_ground_drawing.gd), so a biome's unmirrored pieces cost nothing at a
## run's start (#972); and it is quick: it says how long each crypt room took mirrored (`GROUND LAYOUT`
## lines), and, with the native module, a room is drawn within `MOST_REFERENCES` (no load stall), and
## every room drawn on one thread (the web's) within `ONE_THREAD_USUAL` times `ONE_THREAD_SLACK`, so
## the kernel's own 2x slowdown fails. Both are in units of
## a reference workload measured beside the drawing (tests/support/wall_clock.gd), so a loaded or slow
## machine slows both alike (the owner, 2026-11-20: 155 ms against a budget of 150 under the
## parallel suite, when the budget was in milliseconds).
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
# unit-test-alone
const LayoutScript := preload("res://gameplay/feel/ground/ground_layout.gd")
const ShapeScript := preload("res://gameplay/feel/ground/ground_shape.gd")
const EventsScript := preload("res://core/events/events.gd")
const NativeScript := preload("res://core/native/native.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const WallClock := preload("res://tests/support/wall_clock.gd")

const ROOMS: StringName = &"rooms"
## The most a crypt room's ground may take to draw at layout with the native module, in native
## references (`WallClock.native_reference`, the engine's C++ on one thread; about 6 ms on a quiet
## 4-core container, 2026-11-20): a few frames at most (the largest room, `castle_trial`, takes about
## 12 there, and 16 with everything on one core, so a busy machine stays within it too).
const MOST_REFERENCES: float = 24.0
## What the crypt rooms' grounds drawn on one thread cost, in native references a megapixel of
## ground, on that machine (each room's fastest of ONE_THREAD_RUNS in references, summed over every
## room and divided by their pixels: a sum, so one room's noise is small in it, and by area, so a new room
## changes it little: 22.9 for the 54 rooms of 2026-11-20, 8.8 megapixels in 1.2 s; 51 for the 56
## rooms of 2026-11-27, ART3, which draws each floor, rock face and wall again at 2x, four times the
## pixels, its slab cells and grit noise worked out once a material: 8.8 megapixels of world in
## 3.9 s; 27.6 for the same rooms of 2026-11-27 after #972's kernel work, each slab row's and noise's
## sums worked out once a row or column, the slivers found as runs, the images written in place:
## 2.1 s; 18.0 for the 72 rooms of 2026-12-24, 18.1 megapixels in 2.7 s, a slab's middle filled at once,
## the sands' patches read from a lattice, the 2x masks copied only where read all over: 25.4 to 27.4
## before); the limit is ONE_THREAD_SLACK times that.
const ONE_THREAD_USUAL: float = 18.0
const ONE_THREAD_SLACK: float = 1.5
const ONE_THREAD_RUNS: int = 2
## A room laid out again this many times (fresh layouts), in turn with the reference, for
## MOST_REFERENCES. The test takes about twice as long as one lay and draw a room would (about 12 s
## quiet), for the reference run beside each.
const LAY_RUNS: int = 2


func _registry() -> RegistryScript:
	return root.get_node("/root/Registry") as RegistryScript


func _part() -> LayoutScript:
	var part: LayoutScript = LayoutScript.new()
	part.registry = _registry()
	return own(part) as LayoutScript


func _crypt_rooms() -> Array[RoomBase]:
	var found: Array[RoomBase] = []
	for item: Resource in _registry().get_all(ROOMS):
		var room := item as RoomBase
		if room != null and room.ground_shape != null:
			found.append(room)
	return found


func _native_or_say() -> bool:
	if NativeScript.loaded():
		# A module built before GroundKernel would draw by the GDScript and compare it with itself.
		var has_kernel: bool = NativeScript.ground_kernel() != null
		check(has_kernel, "the native module is loaded but has no GroundKernel (build it again: ci/build/native.sh)")
		return has_kernel
	check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded")
	return false


func test_a_laid_room_gets_its_ground_drawn_quickly() -> void:
	if not _native_or_say():
		return
	var part: LayoutScript = _part()
	var rooms: Array[RoomBase] = _crypt_rooms()
	check(not rooms.is_empty(), "the crypt's rooms name their shapes")
	# Every room's one-thread drawing summed, in references and in µs, and the rooms' pixels.
	var one_thread_references: float = 0.0
	var one_thread_usec: int = 0
	var pixels: int = 0
	for room: RoomBase in rooms:
		var layout: Node = _mirrored(room.build())
		var ground := layout.get_node("Floor") as Sprite2D
		var baked: Texture2D = ground.texture
		var lines_before: int = _lines(ground)
		check(part.lay(room, layout), "%s: its ground is drawn as it is laid" % room.id)
		check(ground.texture is ImageTexture and ground.texture != baked, "%s: its floor is the drawn one" % room.id)
		check(ground.texture.get_size() == baked.get_size(), "%s: drawn at the baked art's size" % room.id)
		check((ground.get_node("Glow") as Sprite2D).texture is ImageTexture, "%s: its glow is drawn" % room.id)
		var under := ground.find_child("Underside", true, false) as Sprite2D
		check(under != null and under.texture is ImageTexture, "%s: its rock face is drawn" % room.id)
		check_equal(_lines(ground), lines_before, "%s: its rims and drips are made again, as many" % room.id)
		var first_usec: int = part.last_usec
		# Laid out again LAY_RUNS times, each the first lay of a fresh layout (the one a player waits
		# for), in turn with the reference, the fastest of each (tests/support/wall_clock.gd).
		var fresh: Array[Node] = []
		for run in LAY_RUNS:
			fresh.append(_mirrored(room.build()))
		var next: Array[int] = [0]
		var timed: WallClock.Timed = WallClock.against(func() -> void:
			# Each a first drawing: the one kept from the last lay let go (ground_layout.gd, `_drawn`).
			part.forget_drawn()
			part.lay(room, fresh[next[0]])
			next[0] += 1, WallClock.native_reference, LAY_RUNS)
		for made: Node in fresh:
			made.free()
		check(timed.multiple <= MOST_REFERENCES, "%s: drawn in %.1f native references, within %.0f (no load stall; %.1f ms, a reference %.1f ms)" % [room.id, timed.multiple, MOST_REFERENCES, timed.work_usec / 1000.0, timed.reference_usec / 1000.0])
		# On one thread, as the web build draws (it has no threads): the drawing alone, in turn with the
		# reference, the fastest of each.
		var spec: Dictionary = ShapeScript.spec(room.ground_shape.data, room.scene, _registry())
		spec["threads"] = 1
		var one: WallClock.Timed = WallClock.against(func() -> void: ShapeScript.draw(spec, true), WallClock.native_reference, ONE_THREAD_RUNS)
		one_thread_references += one.multiple
		one_thread_usec += one.work_usec
		pixels += int(baked.get_width()) * int(baked.get_height())
		print("GROUND LAYOUT %s %dx%d: %.1f ms, laid out again %.1f ms at best (%.1f references); on one thread %.1f ms at best (%.1f references)" % [room.id, int(baked.get_width()), int(baked.get_height()),
			first_usec / 1000.0, timed.work_usec / 1000.0, timed.multiple, one.work_usec / 1000.0, one.multiple])
		layout.free()
	var one_thread: float = one_thread_references / (float(maxi(pixels, 1)) / 1000000.0)
	print("GROUND LAYOUT every room on one thread: %.1f native references a megapixel (%d rooms, %.1f megapixels, %.1f ms)" % [one_thread, rooms.size(), pixels / 1000000.0, one_thread_usec / 1000.0])
	check(one_thread <= ONE_THREAD_USUAL * ONE_THREAD_SLACK, "the rooms drawn on one thread in %.1f native references a megapixel, within %.1f" % [one_thread, ONE_THREAD_USUAL * ONE_THREAD_SLACK])


func test_it_is_heard_on_room_built() -> void:
	if not _native_or_say():
		return
	var events: EventsScript = own(EventsScript.new()) as EventsScript
	var part: LayoutScript = _part()
	part.events = events
	part._ready()
	var room: RoomBase = _crypt_rooms()[0]
	var layout: Node = _mirrored(room.build())
	events.room_built.emit(room.id, 0, layout)
	check(part.drawn == 1, "a mirrored room laid out is drawn")
	check((layout.get_node("Floor") as Sprite2D).texture is ImageTexture, "its floor is the drawn one")
	layout.free()


func test_the_hub_keeps_its_baked_art() -> void:
	var hub: RoomBase = _registry().get_resource(ROOMS, &"hub")
	var layout: Node = hub.build()
	var baked: Texture2D = (layout.get_node("Floor") as Sprite2D).texture
	check(not _part().lay(hub, layout), "the hub names no shape, so nothing is drawn")
	check((layout.get_node("Floor") as Sprite2D).texture == baked, "its floor is the baked art")
	layout.free()


func test_a_mirrored_layout_is_drawn_mirrored() -> void:
	if not _native_or_say():
		return
	var room: RoomBase = _crypt_rooms()[0]
	var part: LayoutScript = _part()
	var plain: Node = room.build()
	part.lay(room, plain)
	var mirrored: Node = _mirrored(room.build())
	check(part.lay(room, mirrored), "the mirrored room is drawn")
	var a: Image = (load(NearPicture.file_of((plain.get_node("Floor") as Sprite2D).texture)) as Texture2D).get_image()
	var b: Image = ((mirrored.get_node("Floor") as Sprite2D).texture as ImageTexture).get_image()
	var same_alpha: bool = true
	for y in range(0, a.get_height(), 3):
		for x in range(0, a.get_width(), 3):
			same_alpha = same_alpha and a.get_pixel(x, y).a8 == b.get_pixel(a.get_width() - 1 - x, y).a8
	check(same_alpha, "the floor of a room mirrored left to right stands where the plain one's mirror does")
	plain.free()
	mirrored.free()


func test_an_unmirrored_room_keeps_its_baked_art() -> void:
	# The baked art is what the drawing would show (test_ground_drawing.gd), so no room laid unmirrored
	# is drawn, with the native module or without (#972: 1.95 s of a biome's ground became 1.20 s at a run's start on the web).
	var events: EventsScript = own(EventsScript.new()) as EventsScript
	for native: bool in [true, false]:
		var part: LayoutScript = _part()
		part.native = native
		part.events = events
		part._ready()
		for room: RoomBase in _crypt_rooms():
			var layout: Node = room.build()
			var ground := layout.get_node("Floor") as Sprite2D
			# The 1x floor its own; the glow's art named by path, put on as the piece is laid (ground_art.gd).
			var baked: Array = [ground.texture, String((ground.get_node("Glow") as Sprite2D).get_meta(&"ground_art", ""))]
			var lines: Array[Node] = _line_nodes(ground)
			events.room_built.emit(room.id, 1, layout)
			check(not part.lay(room, layout), "%s: nothing is drawn" % room.id)
			var glow: Texture2D = (ground.get_node("Glow") as Sprite2D).texture
			check(ground.texture == baked[0] and glow != null and glow.resource_path == baked[1], "%s: its floor and glow are the baked art" % room.id)
			check(_line_nodes(ground) == lines, "%s: its rims and drips are the baked scene's own" % room.id)
			layout.free()
		check_equal(part.drawn, 0, "no unmirrored room was drawn (native %s)" % native)
		ViewLater.unhear(events.room_built, part._on_room_built)


## `layout` placed mirrored left to right, as a biome lays a piece (`GroundShape.MIRROR_META`).
func _mirrored(layout: Node) -> Node:
	layout.set_meta(ShapeScript.MIRROR_META, Vector2i(1, 0))
	return layout


func _line_nodes(ground: Node) -> Array[Node]:
	var found: Array[Node] = []
	for child: Node in ground.get_children():
		if child is Line2D and child.is_in_group(MoteSource.GROUP):
			found.append(child)
	return found


func _lines(ground: Node) -> int:
	var count: int = 0
	for child: Node in ground.get_children():
		if child is Line2D and child.is_in_group(MoteSource.GROUP):
			count += 1
	return count


## A piece's bake goes by how far its floor is, not by a picture that hangs past it (2026-12-28); and one let go is not
## brought back until the picture has come well nearer, however far what it shows reaches.
func test_a_bake_goes_by_its_floor_s_distance() -> void:
	var picture := Rect2(0.0, 0.0, 640.0, 360.0)
	var edge: float = picture.end.x + LayoutScript.RELEASE_MARGIN
	var floor_box := Rect2(edge + 10.0, 0.0, 400.0, 300.0)
	check(LayoutScript.is_far(floor_box, floor_box.grow(120.0), picture), "the floor past the margin, a picture of its wall within it")
	check(not LayoutScript.is_far(Rect2(edge - 10.0, 0.0, 400.0, 300.0), floor_box, picture), "the floor within it")
	for reach: float in [0.0, 120.0, 240.0, 500.0]:
		var let_go: float = -1.0
		var back: float = -1.0
		for step in 1200:
			var at := Rect2(picture.end.x + 1200.0 - step, 0.0, 400.0, 300.0)
			if LayoutScript.is_far(at, at.grow(reach), picture):
				let_go = at.position.x
			if back < 0.0 and LayoutScript.is_near(at, at.grow(reach), picture):
				back = at.position.x
		check(let_go - back >= 100.0, "reaching %d px past its floor: let go at %d px, back at %d" % [reach, let_go, back])
