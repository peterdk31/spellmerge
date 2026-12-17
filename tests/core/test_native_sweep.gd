extends "res://tests/support/suite.gd"
## `sweep` in C++ (`ShotKernel.sweep`, native/src/sweep.cpp: the search behind every melee carrier's
## and ring's hits) against its GDScript (`ProjectileRays._gd_sweep`), byte for byte: on one
## manager's grid in a room with walls, the bodies found and their order, where the sweep meets each
## and its way there, for random wedges either way round and whole circles, rings (`inner`), every
## reach from a pixel to the whole room, walls hiding or not, a caster that crosses the void, casters
## that pass through bodies (spared actors and owned souls), an excluded body, circles and boxes,
## bodies drawn over a wall, and bodies freed after the grid was filled. Without the native module it
## only says so (SPELLMERGE_NATIVE=required fails it, as in ci/build/build.sh).

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const NativeScript := preload("res://core/native/native.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

const ROOM: Rect2 = Rect2(0.0, 0.0, 960.0, 540.0)
const BODIES: int = 160
const ASKS: int = 1500


func _native_loaded() -> bool:
	if NativeScript.loaded():
		return true
	check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded (ci/build/native.sh)")
	print("NOTE: the native module is not built; nothing to compare")
	return false


class Scene:
	var mgr: ManagerScript
	var nodes: Array[Node2D] = []
	var ids: PackedInt32Array = PackedInt32Array()


## A manager with BODIES targets in a room with walls, the same for every `seed`: circles and boxes,
## enemies, wizards and the world's, some under a wall drawn up over it, a few freed after the grid
## was filled; caster 1 passes through its own seat's wizards' bodies, caster 2 spares caster 3,
## caster 4 spares its souls and caster 5 crosses the void.
func _scene(seed: int) -> Scene:
	var scene := Scene.new()
	var actors: ActorsScript = own(ActorsScript.new()) as ActorsScript
	var mgr: ManagerScript = own(ManagerScript.new()) as ManagerScript
	mgr.actors = actors
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.set_bounds(ROOM)
	var walls: Array[Rect2] = [Rect2(0, 0, 960, 48), Rect2(300, 200, 120, 40), Rect2(640, 380, 40, 160), Rect2(100, 300, 16, 16)]
	mgr.set_walls(walls)
	var holder := Node2D.new()
	own(holder)
	root.add_child(holder)
	var dice := RandomNumberGenerator.new()
	dice.seed = seed
	for i in 8:
		scene.ids.append(actors.open(ActorsScript.TEAM_WIZARDS if i < 4 else ActorsScript.TEAM_ENEMIES, 0))
	var freed: Array[Node2D] = []
	for i in BODIES:
		var node := Node2D.new()
		node.name = "body%d" % i
		holder.add_child(node)
		var at := Vector2(dice.randf_range(0.0, ROOM.size.x), dice.randf_range(0.0, ROOM.size.y)) if i % 6 != 0 else Vector2(dice.randf_range(20.0, 940.0), 52.0)
		if i % 5 == 1:
			# Bunched, as a crowd is.
			at = Vector2(480.0, 300.0) + Vector2(dice.randf_range(-60.0, 60.0), dice.randf_range(-40.0, 40.0))
		node.global_position = at
		var team: int = [ActorsScript.TEAM_ENEMIES, ActorsScript.TEAM_WIZARDS, ActorsScript.TEAM_WORLD, ActorsScript.TEAM_ENEMIES][i % 4]
		var layer: int = ManagerScript.LAYER_PLAYER if team == ActorsScript.TEAM_WIZARDS else ManagerScript.LAYER_ENEMY
		var id: int = actors.open(team, 0)
		actors.set_node(id, node)
		actors.write_row(id, at, Vector2.ZERO, 8.0, 0)
		var offset := Vector2(0.0, -dice.randf_range(0.0, 20.0)) if i % 3 == 0 else Vector2.ZERO
		var half: Vector2 = Vector2.ZERO if i % 4 != 0 else Vector2(dice.randf_range(2.0, 20.0), dice.randf_range(2.0, 14.0))
		# Some belong to caster 4 (its souls), one is caster 3's own body.
		var owner_id: int = scene.ids[4] if i % 9 == 4 else id
		var key: int = actors.key_of(scene.ids[3]) if i == 10 else actors.key_of(id)
		mgr.add_target(node, dice.randf_range(0.0, 20.0), layer, owner_id, offset, key, half)
		scene.nodes.append(node)
		if i % 23 == 7:
			freed.append(node)
	mgr.set_pass_through(scene.ids[1], true, false)
	mgr.set_pass_actor(scene.ids[2], scene.ids[3])
	mgr.set_pass_owned(scene.ids[4], true)
	mgr.set_void_caster(scene.ids[5], true)
	mgr._refresh_targets()
	for node in freed:
		node.free()
	scene.mgr = mgr
	return scene


## What the manager's last sweep left for `found` bodies, as bytes.
func _result(mgr: ManagerScript, found: int) -> String:
	var names := PackedStringArray()
	for i in found:
		names.append((mgr.sweep_nodes[i] as Node).name)
	return "%d|%s|%s|%s" % [found, ",".join(names), var_to_bytes(mgr.sweep_points.slice(0, found)).hex_encode(), var_to_bytes(mgr.sweep_heads.slice(0, found)).hex_encode()]


func test_the_kernel_sweeps_what_the_gdscript_sweeps() -> void:
	if not _native_loaded():
		return
	var scene: Scene = _scene(7)
	var mgr: ManagerScript = scene.mgr
	check(mgr._kernel != null and mgr._kernel_sweep, "the manager has the kernel's sweep")
	var dice := RandomNumberGenerator.new()
	dice.seed = 21
	var found_some: int = 0
	var found_none: int = 0
	var most: int = 0
	var hidden: int = 0
	for n in ASKS:
		var origin := Vector2(dice.randf_range(-40.0, ROOM.size.x + 40.0), dice.randf_range(-40.0, ROOM.size.y + 40.0))
		if n % 7 == 0:
			origin = Vector2(480.0, 300.0) + Vector2(dice.randf_range(-30.0, 30.0), dice.randf_range(-30.0, 30.0))
		var direction := Vector2.from_angle(dice.randf_range(-PI, PI)) * dice.randf_range(0.2, 3.0)
		var side: int = [1, -1, 0][n % 3]
		var from_angle: float = dice.randf_range(-PI, PI)
		var to_angle: float = from_angle + dice.randf_range(0.0, 2.5)
		if n % 4 == 0:
			from_angle = -PI
			to_angle = PI
		var reach: float = [dice.randf_range(1.0, 30.0), dice.randf_range(20.0, 120.0), dice.randf_range(100.0, 400.0), 2000.0][n % 4]
		var inner: float = 0.0 if n % 5 < 3 else dice.randf_range(0.0, reach)
		var caster: int = scene.ids[n % 8]
		var layers: int = [ManagerScript.LAYER_ENEMY, ManagerScript.LAYER_PLAYER, ManagerScript.ACTOR_LAYERS][(n / 3) % 3]
		var exclude: Node = null
		if n % 2 == 0 and is_instance_valid(scene.nodes[(n * 7) % BODIES]):
			exclude = scene.nodes[(n * 7) % BODIES]
		var walls: bool = n % 6 != 5
		mgr._kernel_sweep = true
		var got: String = _result(mgr, mgr.sweep(caster, origin, direction, side, from_angle, to_angle, reach, layers, exclude, walls, inner))
		mgr._kernel_sweep = false
		var expected_found: int = mgr.sweep(caster, origin, direction, side, from_angle, to_angle, reach, layers, exclude, walls, inner)
		var expected: String = _result(mgr, expected_found)
		if got != expected:
			check(false, "ask %d at %s way %s side %d, %f to %f, %f px (inner %f), caster %d, layers %d, walls %s: the kernel found %s, the GDScript %s" % [n, origin, direction, side, from_angle, to_angle, reach, inner, caster, layers, walls, got, expected])
			return
		if walls and expected_found > 0:
			hidden += mgr.sweep(caster, origin, direction, side, from_angle, to_angle, reach, layers, exclude, false, inner) - expected_found
		found_some += 1 if expected_found > 0 else 0
		found_none += 1 if expected_found == 0 else 0
		most = maxi(most, expected_found)
	check(found_some > 400 and found_none > 100 and most > 60 and hidden > 0, "the asks found bodies (%d), none (%d), many at once (%d), and walls hid some (%d)" % [found_some, found_none, most, hidden])


## The kernel's arrays are made room for every target before it fills them: a sweep that finds every
## body at once grows them as the GDScript does, and a sweep in a handler of a hit reads its own.
func test_a_sweep_of_everything_fits() -> void:
	if not _native_loaded():
		return
	var scene: Scene = _scene(3)
	var mgr: ManagerScript = scene.mgr
	var answers: Array[String] = []
	for native in [true, false]:
		mgr._kernel_sweep = native
		var found: int = mgr.sweep(scene.ids[7], ROOM.get_center(), Vector2.RIGHT, 1, -PI, PI, 4000.0, ManagerScript.ACTOR_LAYERS, null, false)
		check(found > BODIES - 20 and mgr.sweep_nodes.size() >= found and mgr.sweep_points.size() >= found, "every body found (%d), the arrays as big (%d)" % [found, mgr.sweep_points.size()])
		answers.append(_result(mgr, found))
	check(answers[0] == answers[1], "native and GDScript sweeps of the whole room alike")
