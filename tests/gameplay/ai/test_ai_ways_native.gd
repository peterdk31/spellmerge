extends "res://tests/support/suite.gd"
## Way-finding's search in the native module (`BodyKernel.way_search`, native/src/way_search.cpp)
## gives the bits of its GDScript twin (`AIWays._search`, gameplay/ai/ways.gd): the same point to walk
## at, the same way cell for cell, the same count of cells looked at, and "no way" where the twin
## finds none (a goal walled off, or past `MOST_CELLS`). Played on every room template in every
## mirroring (its walls, holes and props' ground), the moat and the pocket of test_ai_ways.gd, and a
## seeded spread of rooms of walls, holes and props' ground (one past `MOST_WINDOW`, so its window is
## cut), between their spawns and a seeded spread of points, on the ground and off it.
##
## Without the native module the GDScript is still asked (SPELLMERGE_NATIVE=required fails the
## comparison instead).
##
## The fallback's test tells the kernel numbers not its own on purpose, and the kernel refuses its next
## search with an engine error (`way_search`, logged): the file says so to the runner, so that line
## fails nothing (tests/README.md); a comparison that went wrong still fails its checks.
# unit-test-logs-engine-errors
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const RoomScan := preload("res://tests/content/rooms/room_scan.gd")
const Ways := preload("res://tests/gameplay/ai/test_ai_ways.gd")

## A body's radius as the brain asks with (a crypt mite's).
const RADIUS: float = 7.0
## Seeded points asked between, a room.
const POINTS: int = 14
## How many goals each point is asked to.
const GOALS: int = 5
## The mirrorings (`PieceShape.MIRROR_X`, `MIRROR_Y`, both).
const MIRRORS: Array[int] = [0, 1, 2, 3]

## What the asks reached, over the file: ways found, no way, a search cut at MOST_CELLS.
var _found: int = 0
var _none: int = 0
var _cut: int = 0


func after_each() -> void:
	AIWays.use_native(true)
	super.after_each()


## Whether the kernel is on (a failure when the module is required but not loaded).
func _native() -> bool:
	AIWays.use_native(true)
	if not AIWays.native_on() and OS.get_environment("SPELLMERGE_NATIVE") == "required":
		check(false, "SPELLMERGE_NATIVE=required, but the native module is not loaded (ci/build/native.sh)")
	return AIWays.native_on()


func test_the_kernel_refuses_numbers_not_its_own() -> void:
	if not _native():
		return
	var kernel: Object = AIWays._kernel
	var numbers: Dictionary = {"GRID_CELLS": AIWays.GRID_CELLS, "STRAIGHT": AIWays.STRAIGHT, "DIAGONAL": AIWays.DIAGONAL, "COST_WEIGHT": AIWays.COST_WEIGHT, "GUESS_WEIGHT": AIWays.GUESS_WEIGHT, "MOST_CELLS": AIWays.MOST_CELLS, "KEY_BITS": AIWays.KEY_BITS, "STEP_X": AIWays.STEP_X, "STEP_Y": AIWays.STEP_Y, "DIAGONAL_SIDES": AIWays.DIAGONAL_SIDES}
	check(kernel.call(&"way_configure", numbers), "AIWays' numbers are the kernel's")
	for key: String in numbers:
		var other: Dictionary = numbers.duplicate(true)
		if other[key] is Array:
			var changed: Array[int] = (other[key] as Array[int]).duplicate()
			changed[changed.size() - 1] += 1
			other[key] = changed
		else:
			other[key] = int(other[key]) + 1
		check(not kernel.call(&"way_configure", other), "a %s not the kernel's is refused" % key)
	check(kernel.call(&"way_configure", numbers), "and taken again")


func test_every_room_template_in_every_mirroring() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var rooms: Array[RoomBase] = RoomScan.templates(registry)
	check(rooms.size() >= 4, "it finds the rooms (%d)" % rooms.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 1233
	for room in rooms:
		var layout: Node = room.scene.instantiate()
		var walls: Array[Rect2] = RoomPlaces.wall_rects(layout)
		var holes: Array[Rect2] = RoomPlaces.hole_rects(layout)
		layout.free()
		var places: RoomPlaces = room.places()
		var feet: Array[Rect2] = []
		for i in places.of_kind(PropBase):
			var prop: PropBase = places.placed[i] as PropBase
			if prop.footprint_size.x > 0.0:
				feet.append(Rect2(places.placed_at[i] + prop.footprint_offset - prop.footprint_size * 0.5, prop.footprint_size))
		var spawns: PackedVector2Array = places.enemy_spawns + places.player_spawns
		for mirror in MIRRORS:
			var mgr: ProjectileManagerScript = _manager(places.size, _flipped(walls, mirror, places.size), _flipped(holes, mirror, places.size), _flipped(feet, mirror, places.size))
			var points: PackedVector2Array = PackedVector2Array()
			for spawn in spawns:
				points.append(_flip(spawn, mirror, places.size))
			_compare(mgr, rng, points, places.size, "%s mirrored %d" % [room.id, mirror])


func test_the_moat_and_the_pocket() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var none: Array[Rect2] = []
	var moat_points: PackedVector2Array = PackedVector2Array(Ways.OUTSIDE) + PackedVector2Array(Ways.ON_ISLAND)
	_compare(_manager(Ways.ROOM, none, Ways.moat(), none), rng, moat_points, Ways.ROOM, "the moat")
	# No crossing: every way onto the island is none.
	var shut: Array[Rect2] = Ways.moat()
	shut.append(Ways.CROSSING)
	_compare(_manager(Ways.ROOM, none, shut, none), rng, moat_points, Ways.ROOM, "the moat with no crossing")
	_compare(_manager(Ways.ROOM, none, Ways.POCKET_HOLES, none), rng, PackedVector2Array([Ways.IN_POCKET, Ways.BELOW_POCKET]), Ways.ROOM, "the pocket")


func test_a_seeded_spread_of_rooms() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1235
	for n in 24:
		# Most the size of a room; every sixth one past MOST_WINDOW cells, so its window is cut, and a
		# few with a walled-off box, so a search runs out at MOST_CELLS.
		var size: Vector2 = Vector2(2560.0, 1920.0) if n % 6 == 5 else Vector2(rng.randi_range(20, 90), rng.randi_range(14, 70)) * 16.0
		var walls: Array[Rect2] = []
		var holes: Array[Rect2] = []
		var feet: Array[Rect2] = []
		for block in rng.randi_range(0, 14):
			walls.append(Rect2(Vector2(rng.randf_range(0.0, size.x), rng.randf_range(0.0, size.y)), Vector2(rng.randf_range(8.0, 160.0), rng.randf_range(8.0, 160.0))))
		for hole in rng.randi_range(0, 10):
			holes.append(Rect2(Vector2(rng.randf_range(0.0, size.x), rng.randf_range(0.0, size.y)), Vector2(rng.randf_range(4.0, 200.0), rng.randf_range(4.0, 200.0))))
		for prop in rng.randi_range(0, 6):
			feet.append(Rect2(Vector2(rng.randf_range(0.0, size.x), rng.randf_range(0.0, size.y)), Vector2(rng.randf_range(8.0, 40.0), rng.randf_range(8.0, 40.0))))
		var points: PackedVector2Array = PackedVector2Array()
		if n % 4 == 3:
			# A box walled all round, a point inside it: no way in, after looking at all there is.
			var box: Rect2 = Rect2(size * 0.5 - Vector2(64.0, 64.0), Vector2(128.0, 128.0))
			walls.append_array([Rect2(box.position, Vector2(box.size.x, 16.0)), Rect2(box.position + Vector2(0.0, box.size.y - 16.0), Vector2(box.size.x, 16.0)), Rect2(box.position, Vector2(16.0, box.size.y)), Rect2(box.position + Vector2(box.size.x - 16.0, 0.0), Vector2(16.0, box.size.y))])
			points.append(box.get_center())
		_compare(_manager(size, walls, holes, feet), rng, points, size, "seeded room %d" % n)
		# A hovering body's ways (graveyard GY13): over the props' ground, round the walls and holes.
		_compare(_manager(size, walls, holes, feet), rng, points, size, "seeded room %d, hovering" % n, true)
	if _native():
		check(_found > 0 and _none > 0 and _cut > 0, "ways found (%d), none (%d) and searches cut at MOST_CELLS (%d) are all compared" % [_found, _none, _cut])


func test_a_kernel_that_refuses_falls_back_to_the_gdscript() -> void:
	if not _native():
		return
	var mgr: ProjectileManagerScript = _manager(Ways.ROOM, [] as Array[Rect2], Ways.moat(), [] as Array[Rect2])
	var from: Vector2 = Vector2(800.0, 320.0)
	var goal: Vector2 = Vector2(540.0, 320.0)
	AIWays.use_native(false)
	var twin: Array = _ask(mgr, from, goal)
	AIWays.use_native(true)
	# Numbers not its own: the kernel refuses every search (logged), and the GDScript answers.
	check(not AIWays._kernel.call(&"way_configure", {}), "the kernel is told numbers not its own")
	check_equal(var_to_bytes(_ask(mgr, from, goal)), var_to_bytes(twin), "a refused search is the GDScript's, whatever the kernel wrote")
	AIWays.use_native(true)
	check_equal(var_to_bytes(_ask(mgr, from, goal)), var_to_bytes(twin), "and the kernel's again after")


## A world of `size` with `walls`, `holes` and props' ground `feet` (each a prop's box), its outside
## the void, as test_ai_ways.gd lays its room.
func _manager(size: Vector2, walls: Array[Rect2], holes: Array[Rect2], feet: Array[Rect2]) -> ProjectileManagerScript:
	var mgr := own(ProjectileManagerScript.new()) as ProjectileManagerScript
	mgr.set_bounds(Rect2(Vector2(-64.0, -64.0), size + Vector2(128.0, 128.0)))
	mgr.set_walls(walls)
	mgr.set_holes(holes)
	mgr.set_holes_outside(Rect2(Vector2.ZERO, size))
	for i in feet.size():
		mgr.grid().set_footprint(i + 1, feet[i].get_center(), feet[i].size, 0.0)
	return mgr


## Asks from each of `points` and POINTS seeded ones to GOALS others among them in `size` (some off the ground), the
## GDScript then the kernel, and checks their answers are the same to the bit.
func _compare(mgr: ProjectileManagerScript, rng: RandomNumberGenerator, points: PackedVector2Array, size: Vector2, what: String, hovers: bool = false) -> void:
	var asked: PackedVector2Array = points.duplicate()
	for p in POINTS:
		asked.append(Vector2(rng.randf_range(-48.0, size.x + 48.0), rng.randf_range(-48.0, size.y + 48.0)))
	var native: bool = _native()
	var differ: PackedStringArray = PackedStringArray()
	for a in asked.size():
		for k in range(1, mini(GOALS, asked.size() - 1) + 1):
			# Each point to the next GOALS along, spread through the list.
			var b: int = (a + k * maxi(asked.size() / (GOALS + 1), 1)) % asked.size()
			if a == b:
				continue
			AIWays.use_native(false)
			var twin: Array = _ask(mgr, asked[a], asked[b], hovers)
			if not native:
				continue
			AIWays.use_native(true)
			var kernel: Array = _ask(mgr, asked[a], asked[b], hovers)
			if var_to_bytes(kernel) != var_to_bytes(twin):
				differ.append("%s to %s: kernel %s, GDScript %s" % [asked[a], asked[b], kernel, twin])
			elif (twin[0] as Vector2) != Vector2.INF:
				_found += 1
			else:
				_none += 1
				if int(twin[1]) >= AIWays.MOST_CELLS:
					_cut += 1
	check(differ.is_empty(), "%s: every way the kernel finds is the GDScript's; not: %s" % [what, "; ".join(differ.slice(0, 4))])


## One ask's answer: the point, the cells looked at, and the way found (empty for none).
func _ask(mgr: ProjectileManagerScript, from: Vector2, goal: Vector2, hovers: bool = false) -> Array:
	var point: Vector2 = AIWays.toward(mgr, from, goal, RADIUS, PackedInt32Array(), 0, 0.0, Vector2.ZERO, hovers)
	var way: PackedInt32Array = PackedInt32Array()
	if point != Vector2.INF and AIWays._shared != null:
		way = AIWays._shared._path.slice(0, AIWays._shared._path_count)
	return [point, AIWays.looked, way]


func _flipped(rects: Array[Rect2], mirror: int, size: Vector2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for rect in rects:
		var x: float = size.x - rect.end.x if (mirror & PieceShape.MIRROR_X) != 0 else rect.position.x
		var y: float = size.y - rect.end.y if (mirror & PieceShape.MIRROR_Y) != 0 else rect.position.y
		out.append(Rect2(Vector2(x, y), rect.size))
	return out


func _flip(point: Vector2, mirror: int, size: Vector2) -> Vector2:
	return Vector2(size.x - point.x if (mirror & PieceShape.MIRROR_X) != 0 else point.x, size.y - point.y if (mirror & PieceShape.MIRROR_Y) != 0 else point.y)
