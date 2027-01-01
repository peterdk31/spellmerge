extends "res://tests/support/suite.gd"
## The native births, ends and asks of the shots (native/README.md, `ShotKernel.spawn_rows`, `end_row`,
## `shots_in_wedge`) against their GDScript: two projectile managers, one with the kernel and one
## without, are given the same launches, the same ends and the same wedges, and after every round each
## of their packed arrays and numbers must be the same to the bit, as must the wedges' answers.
## The floor's ways (`trail_ways`) are tests/core/test_native_trail_ways.gd's.
##
## Without the native module every test only says so (SPELLMERGE_NATIVE=required fails them).

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const DT: float = 1.0 / 60.0
const ROOM: Rect2 = Rect2(0.0, 0.0, 640.0, 360.0)
const ROUNDS: int = 90
## Only what each side counts of its own work.
const NOT_COMPARED: Array[StringName] = [&"_target_id", &"native_threads", &"step_profile", &"merged_turns", &"merged_opens", &"_cand_target",
		&"_cand_along", &"_cand_point", &"_cand_found", &"_draw_out", &"_one", &"_tail_wanted", &"_tail_thin", &"_refresh_counts", &"_buffers"]

## The GDScript's manager, then the kernel's.
var _pair: Array[ManagerScript] = []
## The actor who asks for the wizards' shots: an enemy.
var _guard: int = -1


func before_each() -> void:
	_pair = []
	for side in 2:
		var mgr := own(ManagerScript.new()) as ManagerScript
		mgr.native = side == 1
		var table := own(ActorSeats.table(4)) as ActorSeats.ActorsScript
		_guard = ActorSeats.enemy(table)
		mgr.actors = table
		root.add_child(mgr)
		mgr.set_cap(256)
		mgr.set_bounds(ROOM)
		_pair.append(mgr)


func _native_here() -> bool:
	if _pair[1]._kernel_births and _pair[1]._kernel_asks:
		return true
	check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the kernel does not answer")
	print("NOTE: the native module is not built; nothing to compare")
	return false


func _compare(round_at: int) -> bool:
	var same: bool = true
	for member: Dictionary in _pair[0].get_property_list():
		var name: StringName = member["name"]
		var type: int = member["type"]
		if (int(member["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0 or NOT_COMPARED.has(name):
			continue
		if type != TYPE_INT and type != TYPE_FLOAT and type != TYPE_VECTOR2 and type < TYPE_PACKED_BYTE_ARRAY:
			continue
		if var_to_bytes(_pair[0].get(name)) != var_to_bytes(_pair[1].get(name)):
			check(false, "round %d: %s differs" % [round_at, name])
			same = false
	# The drawing's rows that wait; the room past them is each log's own (`ShotDrawLog.make_room`).
	var waiting: int = _pair[0].draw_log.rows
	check_equal(_pair[1].draw_log.rows, waiting, "round %d: as many rows for the drawing" % round_at)
	for row in waiting:
		if _pair[0].draw_log.kind[row] == ShotDrawLog.BORN and _pair[0].draw_log.seq[row] != _pair[1].draw_log.seq[row]:
			check(false, "round %d: the draw log's birth %d is another shot's" % [round_at, row])
			same = false
	for column: StringName in [&"kind", &"slot", &"at"]:
		if var_to_bytes(_pair[0].draw_log.get(column).slice(0, waiting)) != var_to_bytes(_pair[1].draw_log.get(column).slice(0, waiting)):
			check(false, "round %d: the draw log's %s differs" % [round_at, column])
			same = false
	check_equal(_pair[0]._carrier_card_ids, _pair[1]._carrier_card_ids, "round %d: the cards" % round_at)
	return same


func test_launches_ends_and_wedges_are_the_gdscripts_to_the_bit() -> void:
	if not _native_here():
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	# Bodies the piercing shots remember: a memory to give back at each end.
	for body in 12:
		var at := Vector2(40.0 + 50.0 * float(body), 90.0 + 60.0 * float(body % 4))
		for mgr in _pair:
			var node := own(Node2D.new()) as Node2D
			root.add_child(node)
			node.global_position = at
			mgr.add_target(node, 14.0, ManagerScript.LAYER_ENEMY, ActorSeats.ActorsScript.TEAM_ENEMIES, Vector2.ZERO, body + 1)
	var remembered: int = 0
	var moved: int = 0
	var refused: int = 0
	var dropped: int = 0
	var met: int = 0
	for n in ROUNDS:
		var velocities := PackedVector2Array()
		for shot in dice.randi_range(1, 24):
			velocities.append(Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(0.0, 400.0))
		if n % 7 == 3:
			velocities[dice.randi_range(0, velocities.size() - 1)] = Vector2(INF, 0.0)
			refused += 1
		var caster: int = dice.randi_range(0, 3)
		var origin := Vector2(dice.randf_range(40.0, 600.0), dice.randf_range(40.0, 320.0))
		var lifetime: float = dice.randf_range(0.05, 1.2)
		var radius: float = dice.randf_range(-1.0, 9.0)
		var pierce: int = dice.randi_range(-1, 3)
		var tag: int = dice.randi_range(0, 5)
		var curve: bool = dice.randf() < 0.5
		var from := Vector2(dice.randf_range(0.0, 640.0), dice.randf_range(0.0, 360.0))
		var way := Vector2.from_angle(dice.randf() * TAU)
		var span: float = dice.randf_range(0.2, 3.0)
		var reach: float = dice.randf_range(20.0, 300.0)
		var ahead: float = 0.0 if n % 3 == 0 else DT
		var side: int = 1 if n % 2 == 0 else -1
		var drops: float = dice.randf()
		var answers: Array = [[], []]
		for at in 2:
			var mgr: ManagerScript = _pair[at]
			var slots := PackedInt32Array()
			slots.resize(velocities.size())
			answers[at].append(mgr.spawn_batch(caster, origin, velocities, lifetime, radius, ManagerScript.LAYER_ENEMY | ManagerScript.LAYER_PLAYER, pierce, tag, slots))
			answers[at].append(slots)
			mgr.set_trails(slots, slots.size())
			if curve and answers[at][0] > 0:
				mgr.set_speed_curves(slots, slots.size(), Vector3(1.4, 0.6, 2.0))
			# A mover's lists, and moves under way, to give back at the end.
			for slot: int in slots:
				if slot >= 0 and slot % 4 == 1:
					for push in 2:
						if mgr.move_shot(slot, Vector2(20.0, 5.0 * float(push)), 0.5):
							moved += 1
				if slot >= 0 and slot % 3 == 0:
					mgr.set_homing(slot, 2.0, 120.0)
			mgr.step(DT)
			for slot in mgr._high:
				if mgr._alive[slot] != 0 and mgr._mem_head[slot] >= 0:
					remembered += 1
			answers[at].append(mgr.shots_in_wedge(_guard, from, way, side, -span, span, reach, ahead))
			answers[at].append(mgr.guard_slots.slice(0, answers[at][2]))
			if drops < 0.3:
				answers[at].append(mgr.remove_by_tag(tag))
		check_equal(answers[1], answers[0], "round %d: the same answers" % n)
		met += answers[0][2]
		dropped += answers[0][4] if answers[0].size() > 4 else 0
		if not _compare(n):
			return
	check(remembered > 50 and moved > 50, "shots that remember and shots under a push ended (%d, %d)" % [remembered, moved])
	check(refused > 5 and dropped > 20 and met > 100, "the rounds reached what they compare (%d, %d, %d)" % [refused, dropped, met])


func test_what_a_launchs_shots_share_is_set_as_one_by_one() -> void:
	var curve := Vector3(0.5, 1.5, 2.0)
	var slots: Array[PackedInt32Array] = []
	for at in 2:
		var mgr: ManagerScript = _pair[at]
		mgr.set_native(false)
		var caster: int = mgr.spawn(0, Vector2(50.0, 50.0), Vector2(10.0, 0.0), 2.0, 4.0, ManagerScript.LAYER_ENEMY)
		var its := PackedInt32Array([0, 0, 0])
		mgr.spawn_batch(0, Vector2(100.0, 100.0), PackedVector2Array([Vector2(90.0, 0.0), Vector2(INF, 0.0), Vector2(0.0, 30.0)]), 1.0, 3.0, ManagerScript.LAYER_ENEMY, 0, 0, its)
		slots.append(its)
		if at == 0:
			for slot: int in its:
				if slot >= 0:
					mgr.set_trail(slot, true)
					mgr.set_speed_curve(slot, curve.x, curve.y, curve.z)
					mgr.set_caster_shot(slot, caster)
					mgr.set_caster_point(slot, mgr.get_position_of(slot))
		else:
			mgr.set_trails(its, its.size())
			mgr.set_speed_curves(its, its.size(), curve)
			mgr.set_caster_places(its, its.size())
			for slot: int in its:
				if slot >= 0:
					check(not mgr.is_cast_by_wizard(slot), "where it stood is its caster")
					mgr._caster_slot[slot] = ManagerScript.CASTER_BODY
			mgr.set_caster_shots(its, its.size(), caster)
			check_equal(mgr._caster_slot[its[0]], caster, "the shot is its caster")
			for slot: int in its:
				if slot >= 0:
					mgr._caster_slot[slot] = ManagerScript.CASTER_BODY
			mgr.set_caster_places(its, its.size())
	check_equal(slots[1], slots[0], "the same slots")
	_compare(0)
