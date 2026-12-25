extends "res://tests/support/suite.gd"
## The targets' grid filled in C++ (`ShotKernel.refresh_targets`, native/src/targets_refresh.cpp: the
## pass of `ProjectileTargets._refresh_targets` at every projectile step) against its GDScript, byte
## for byte: two managers alike, one native and one not, refreshed step after step while their bodies
## move, and every array the pass writes compared (the targets' order, teams, centres and chains, the
## grid's heads, the world's and the over-wall rows) and the node places read. The targets mix what
## the kernel takes (the body table's bodies: enemies, wizards, the world's, bodies drawn over a wall)
## with what it hands back to the GDScript (a target with no body row, one whose row is stale, one
## freed, one taken out of the targets mid-step, one out of the tree). Without the native module it
## only says so (SPELLMERGE_NATIVE=required fails it, as in ci/build/build.sh).

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const NativeScript := preload("res://core/native/native.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

const ROOM: Rect2 = Rect2(0.0, 0.0, 960.0, 540.0)
const BODIES: int = 120
const STEPS: int = 30


func _native_loaded() -> bool:
	if NativeScript.loaded():
		return true
	check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded (ci/build/native.sh)")
	print("NOTE: the native module is not built; nothing to compare")
	return false


class Scene:
	var mgr: ManagerScript
	var actors: ActorsScript
	var nodes: Array[Node2D] = []
	var ids: PackedInt32Array = PackedInt32Array()


## A manager with BODIES targets in a room with walls, the same for every `seed`, its kernel on or off.
func _scene(seed: int, native: bool) -> Scene:
	var scene := Scene.new()
	var actors: ActorsScript = own(ActorsScript.new()) as ActorsScript
	var mgr: ManagerScript = own(ManagerScript.new()) as ManagerScript
	mgr.native = native
	mgr.actors = actors
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.set_bounds(ROOM)
	var walls: Array[Rect2] = [Rect2(0, 0, 960, 48), Rect2(300, 200, 120, 40), Rect2(640, 380, 40, 160)]
	mgr.set_walls(walls)
	var holder := Node2D.new()
	own(holder)
	root.add_child(holder)
	var dice := RandomNumberGenerator.new()
	dice.seed = seed
	for i in BODIES:
		var node := Node2D.new()
		node.name = "body%d" % i
		holder.add_child(node)
		# Some stand just under a wall, their shapes drawn up over it.
		var at := Vector2(dice.randf_range(0.0, ROOM.size.x), dice.randf_range(0.0, ROOM.size.y)) if i % 6 != 0 else Vector2(dice.randf_range(20.0, 940.0), 52.0)
		node.global_position = at
		var team: int = [ActorsScript.TEAM_ENEMIES, ActorsScript.TEAM_WIZARDS, ActorsScript.TEAM_WORLD, ActorsScript.TEAM_ENEMIES][i % 4]
		var layer: int = ManagerScript.LAYER_PLAYER if team == ActorsScript.TEAM_WIZARDS else ManagerScript.LAYER_ENEMY
		var key: int = 0
		var id: int = -1
		if i % 11 != 5:
			# A body of the table; every 13th's row is left unwritten (stale: the GDScript reads its node).
			id = actors.open(team, 0)
			actors.set_node(id, node)
			if i % 13 != 4:
				actors.write_row(id, at, Vector2.ZERO, 8.0, 0)
			key = actors.key_of(id)
			if i % 9 == 3:
				# One lying in wait: aimed at as the world's.
				actors.set_passed_over(id, true)
		var offset := Vector2(0.0, -dice.randf_range(0.0, 20.0)) if i % 3 == 0 else Vector2.ZERO
		# A body whose team the table says nothing of (owner none) takes its layer's.
		var owner_id: int = id if i % 7 != 2 else -1
		mgr.add_target(node, dice.randf_range(3.0, 20.0), layer, owner_id, offset, key, Vector2.ZERO)
		scene.nodes.append(node)
		scene.ids.append(id)
	scene.mgr = mgr
	scene.actors = actors
	return scene


## Every array the pass writes, and the node places read since `reads_at`, as bytes.
func _state(scene: Scene, reads_at: int) -> String:
	var t: ProjectileTargets = scene.mgr._job_targets
	var names := PackedStringArray()
	for held: Variant in t._targets:
		names.append((held as Node2D).name if is_instance_valid(held) else "<freed>")
	return "%s|%s|%s|%s|%s|%s|%s|%d" % [",".join(names), var_to_bytes(t._target_team).hex_encode(), var_to_bytes(t._target_pos).hex_encode(),
			var_to_bytes(t._target_next).hex_encode(), var_to_bytes(t._cell_head).hex_encode(), var_to_bytes(t._world_rows).hex_encode(),
			var_to_bytes(t._over_rows).hex_encode(), ActorsScript.node_places_read - reads_at]


## Step `step` of the bodies' walk: each moves (its row and its node), and now and then one is freed,
## one taken out of the targets mid-step (its layer 0) or one out of the tree and back.
func _move(scene: Scene, step: int, dice: RandomNumberGenerator) -> void:
	for i in scene.nodes.size():
		var node: Node2D = scene.nodes[i]
		if not is_instance_valid(node):
			continue
		var at: Vector2 = node.global_position + Vector2(dice.randf_range(-9.0, 9.0), dice.randf_range(-9.0, 9.0))
		node.global_position = at
		var id: int = scene.ids[i]
		if id >= 0 and i % 13 != 4:
			scene.actors.write_row(id, at, Vector2.ZERO, 8.0, 0)
	var pick: int = (step * 7) % scene.nodes.size()
	var node_picked: Node2D = scene.nodes[pick]
	if not is_instance_valid(node_picked):
		return
	match step % 4:
		0:
			node_picked.free()
		1:
			scene.mgr._stepping = true
			scene.mgr.remove_target(node_picked)
			scene.mgr._stepping = false
		2:
			var parent: Node = node_picked.get_parent()
			if parent != null:
				parent.remove_child(node_picked)
				own(node_picked)


func test_the_kernel_fills_the_grid_as_the_gdscript_does() -> void:
	if not _native_loaded():
		return
	var native: Scene = _scene(7, true)
	var plain: Scene = _scene(7, false)
	check(native.mgr._kernel != null and native.mgr._kernel_refresh, "the native manager has the kernel's refresh")
	check(plain.mgr._kernel == null, "the other runs the GDScript")
	var native_dice := RandomNumberGenerator.new()
	var plain_dice := RandomNumberGenerator.new()
	native_dice.seed = 3
	plain_dice.seed = 3
	var world_seen: int = 0
	var over_seen: int = 0
	var reads_seen: int = 0
	for step in STEPS:
		var reads_at: int = ActorsScript.node_places_read
		native.mgr._refresh_targets()
		var native_state: String = _state(native, reads_at)
		reads_seen += ActorsScript.node_places_read - reads_at
		reads_at = ActorsScript.node_places_read
		plain.mgr._refresh_targets()
		var plain_state: String = _state(plain, reads_at)
		if native_state != plain_state:
			check(false, "step %d: the kernel's grid differs from the GDScript's" % step)
			return
		world_seen += native.mgr._job_targets._world_rows.size()
		over_seen += native.mgr._job_targets._over_rows.size()
		_move(native, step, native_dice)
		_move(plain, step, plain_dice)
	check(world_seen > 0 and over_seen > 0 and reads_seen > 0, "the steps had the world's rows (%d), bodies over a wall (%d) and targets handed back (%d node reads)" % [world_seen, over_seen, reads_seen])


func test_a_target_handed_back_is_taken_and_the_kernel_goes_on() -> void:
	if not _native_loaded():
		return
	var scene: Scene = _scene(11, true)
	scene.mgr._refresh_targets()
	var t: ProjectileTargets = scene.mgr._job_targets
	var counts := PackedInt32Array([0, 0])
	t._world_rows.resize(t._targets.size())
	t._over_rows.resize(t._targets.size())
	var teams: PackedInt32Array = scene.actors.teams()
	# Target 4's row was never written (`_scene`: i % 13 == 4) and target 5 has none (i % 11 == 5): the
	# kernel takes 0 to 3 and stops at 4, then from 6 on takes all up to 16 (i % 11 == 5 again).
	check_equal(scene.mgr._kernel.call(&"refresh_targets", scene.mgr, 0, teams, scene.actors.places, scene.actors.body_flags, scene.actors.nodes(), counts), 4, "the kernel hands back a target whose row is stale")
	check_equal(scene.mgr._kernel.call(&"refresh_targets", scene.mgr, 5, teams, scene.actors.places, scene.actors.body_flags, scene.actors.nodes(), counts), 5, "and one with no body row")
	check_equal(scene.mgr._kernel.call(&"refresh_targets", scene.mgr, 6, teams, scene.actors.places, scene.actors.body_flags, scene.actors.nodes(), counts), 16, "and goes on after it")
