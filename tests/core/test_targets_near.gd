extends "res://tests/support/suite.gd"
## `targets_near` round a point in C++ (`ShotKernel.targets_near`, native/src/targets_near.cpp: a
## zap's look) against its GDScript (`ProjectileTargets._gd_targets_near`), byte for byte: on one
## manager's grid, the bodies found and their order, their centres and sizes, for circles and
## boxes, every layer, teams and none, the world's, freed bodies, small reaches and the whole room,
## a point outside the room; and the kernel hands a search back when the arrays would have to grow,
## so the GDScript grows them as it always has. Without the native module it only says so
## (SPELLMERGE_NATIVE=required fails it, as in ci/build/build.sh).

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const NativeScript := preload("res://core/native/native.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")

const ROOM: Rect2 = Rect2(0.0, 0.0, 960.0, 540.0)
const BODIES: int = 160
const ASKS: int = 600


func _native_loaded() -> bool:
	if NativeScript.loaded():
		return true
	check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded (ci/build/native.sh)")
	print("NOTE: the native module is not built; nothing to compare")
	return false


## A manager with BODIES targets: circles and boxes, enemies, players (owned by seats) and the
## world's, a few freed after the grid was filled.
func _scene(seed: int) -> ManagerScript:
	var actors: ActorSeats.ActorsScript = own(ActorSeats.ActorsScript.new()) as ActorSeats.ActorsScript
	var seats: PackedInt32Array = ActorSeats.seat_wizards(actors, 2)
	var mgr: ManagerScript = own(ManagerScript.new()) as ManagerScript
	mgr.actors = actors
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.set_bounds(ROOM)
	var holder := Node2D.new()
	own(holder)
	root.add_child(holder)
	var dice := RandomNumberGenerator.new()
	dice.seed = seed
	var freed: Array[Node2D] = []
	for i in BODIES:
		var node := Node2D.new()
		node.name = "body%d" % i
		holder.add_child(node)
		# Bunched round a few places, as a crowd is, and some anywhere.
		var middle: Vector2 = [Vector2(200, 150), Vector2(600, 300), Vector2(800, 100)][i % 3]
		node.global_position = middle + Vector2(dice.randf_range(-90.0, 90.0), dice.randf_range(-70.0, 70.0)) if i % 5 != 0 else Vector2(dice.randf_range(0.0, ROOM.size.x), dice.randf_range(0.0, ROOM.size.y))
		var half: Vector2 = Vector2.ZERO if i % 4 != 0 else Vector2(dice.randf_range(2.0, 20.0), dice.randf_range(2.0, 14.0))
		var layer: int = [ManagerScript.LAYER_ENEMY, ManagerScript.LAYER_PLAYER, ManagerScript.LAYER_ENEMY, ManagerScript.LAYER_ENEMY | ManagerScript.LAYER_PLAYER][i % 4]
		var owner_id: int = seats[i % 2] if layer == ManagerScript.LAYER_PLAYER else -1
		mgr.add_target(node, dice.randf_range(3.0, 30.0), layer, owner_id, Vector2.ZERO, 0, half)
		if i % 23 == 7:
			freed.append(node)
	mgr._refresh_targets()
	for node in freed:
		node.free()
	return mgr


func test_the_kernel_finds_what_the_gdscript_finds() -> void:
	if not _native_loaded():
		return
	var mgr: ManagerScript = _scene(5)
	check(mgr._kernel != null and mgr._kernel_near, "the manager has the kernel's search")
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var out: Array[Node2D] = []
	var centres := PackedVector2Array()
	var radii := PackedFloat32Array()
	var gd_out: Array[Node2D] = []
	var gd_centres := PackedVector2Array()
	var gd_radii := PackedFloat32Array()
	var found_some: int = 0
	var found_none: int = 0
	var most: int = 0
	for n in ASKS:
		var point := Vector2(dice.randf_range(-40.0, ROOM.size.x + 40.0), dice.randf_range(-40.0, ROOM.size.y + 40.0))
		var radius: float = [dice.randf_range(0.0, 20.0), 60.0, dice.randf_range(20.0, 200.0), 2000.0, -5.0][n % 5]
		var layers: int = [ManagerScript.LAYER_ENEMY, ManagerScript.LAYER_PLAYER, ManagerScript.LAYER_ENEMY | ManagerScript.LAYER_PLAYER, ManagerScript.ACTOR_LAYERS][n % 4]
		var team: int = [-1, 0, 1, 2][(n / 4) % 4]
		# Grown first by the GDScript, so the kernel's arrays are as big (it never grows them).
		gd_out.clear()
		var expected: int = mgr._job_targets._gd_targets_near(point, point, radius, layers, team, gd_out, gd_centres, gd_radii, false)
		if centres.size() < gd_centres.size():
			centres.resize(gd_centres.size())
			radii.resize(gd_radii.size())
		var got: int = mgr._kernel.call(&"targets_near", mgr, point, radius, layers, team, out, centres, radii)
		if got != expected or out != gd_out or var_to_bytes(centres.slice(0, got)) != var_to_bytes(gd_centres.slice(0, expected)) or var_to_bytes(radii.slice(0, got)) != var_to_bytes(gd_radii.slice(0, expected)):
			check(false, "ask %d at %s, %s px, layers %d, team %d: the kernel found %d (%s), the GDScript %d (%s)" % [n, point, radius, layers, team, got, out, expected, gd_out])
			return
		found_some += 1 if got > 0 else 0
		found_none += 1 if got == 0 else 0
		most = maxi(most, got)
	check(found_some > 200 and found_none > 50 and most > 30, "the asks found bodies (%d), none (%d), and many at once (%d)" % [found_some, found_none, most])


func test_arrays_too_small_are_handed_back() -> void:
	if not _native_loaded():
		return
	var mgr: ManagerScript = _scene(9)
	var out: Array[Node2D] = []
	var centres := PackedVector2Array()
	var radii := PackedFloat32Array()
	centres.resize(2)
	radii.resize(2)
	var whole: float = 2000.0
	check_equal(mgr._kernel.call(&"targets_near", mgr, ROOM.get_center(), whole, ManagerScript.ACTOR_LAYERS, -1, out, centres, radii), -1, "a search that needs more room is handed back")
	# Through the manager the GDScript grows them, as it always has: the same as its own search.
	var found: int = mgr.targets_near(ROOM.get_center(), whole, ManagerScript.ACTOR_LAYERS, -1, out, centres, radii)
	var gd_out: Array[Node2D] = []
	var gd_centres := PackedVector2Array()
	var gd_radii := PackedFloat32Array()
	gd_centres.resize(2)
	gd_radii.resize(2)
	var expected: int = mgr._job_targets._gd_targets_near(ROOM.get_center(), ROOM.get_center(), whole, ManagerScript.ACTOR_LAYERS, -1, gd_out, gd_centres, gd_radii, false)
	check(found > 2 and found == expected and out == gd_out, "the manager found every body (%d of %d)" % [found, expected])
	check(var_to_bytes(centres) == var_to_bytes(gd_centres) and var_to_bytes(radii) == var_to_bytes(gd_radii), "and grew the arrays as the GDScript does (%d, %d)" % [centres.size(), gd_centres.size()])
	# Arrays exactly as big as what is found are enough: the GDScript grows them only past that.
	var exact_centres := PackedVector2Array()
	var exact_radii := PackedFloat32Array()
	exact_centres.resize(expected)
	exact_radii.resize(expected)
	check_equal(mgr._kernel.call(&"targets_near", mgr, ROOM.get_center(), whole, ManagerScript.ACTOR_LAYERS, -1, out, exact_centres, exact_radii), expected, "arrays just big enough are filled, not handed back")
	check(var_to_bytes(exact_centres) == var_to_bytes(gd_centres.slice(0, expected)), "with the same centres")


func test_the_manager_answers_the_same_native_or_not() -> void:
	if not _native_loaded():
		return
	var answers: Array[String] = []
	for native in [true, false]:
		var mgr: ManagerScript = _scene(13)
		mgr.native = native
		var dice := RandomNumberGenerator.new()
		dice.seed = 3
		var out: Array[Node2D] = []
		var centres := PackedVector2Array()
		var radii := PackedFloat32Array()
		var lines := PackedStringArray()
		for n in 200:
			var point := Vector2(dice.randf_range(0.0, ROOM.size.x), dice.randf_range(0.0, ROOM.size.y))
			var count: int = mgr.targets_near(point, dice.randf_range(10.0, 120.0), ManagerScript.ACTOR_LAYERS, [-1, 0, 1][n % 3], out, centres, radii)
			var names := PackedStringArray()
			for node in out:
				names.append(node.name)
			lines.append("%d %s %s %s" % [count, ",".join(names), var_to_bytes(centres).hex_encode(), var_to_bytes(radii).hex_encode()])
		answers.append("\n".join(lines))
	check(answers[0] == answers[1], "native and GDScript managers answer alike, their arrays grown alike")
