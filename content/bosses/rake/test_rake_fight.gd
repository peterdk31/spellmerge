extends "res://tests/support/suite.gd"
## The Rake's fight as the game plays it (docs/milestones/mini-bosses.md): by its trial run, on its own lawn, on the
## real autoloads. Its Comb scratches a furrow along every way its shots then fly, with room between them; from half
## its health it drags itself after whom it lies in wait for; and all it does is seen coming.
##
## This test is the Rake's own: deleting its folder deletes it (decision 28).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const TRIAL: StringName = &"rake_trial"
const STEP: float = 1.0 / 60.0
const SMACK: int = 0
const COMB: int = 1

var flow: FlowScript
var tick: TickScript
var input: Node
var boss: Actor
var look: FurrowLook


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	SessionRules.machine().boss_intros = 0
	flow.run_id_to_play = TRIAL


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	for seat in 4:
		input.call("leave", seat)
	await commands_applied()


## The fight begun with a wizard nothing kills at each of `offs` from the boss.
func _begin(offs: Array[Vector2]) -> void:
	for seat in offs.size():
		input.call("add_virtual_device", seat)
	EventBus.of(root).play_requested.emit(0)
	boss = flow.entrances.bodies[0] as Actor
	look = boss.find_children("*", "FurrowLook", true, false)[0] as FurrowLook
	for seat in offs.size():
		var wizard: Actor = _wizard(seat)
		wizard.health.invincible = true
		wizard.set_place(boss.place() + offs[seat])
	check(_until(func() -> bool: return not boss.is_spawning(), 10.0) >= 0.0, "it comes in")


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


## Seconds until `there` holds, or -1 after `most`.
func _until(there: Callable, most: float) -> float:
	for i in roundi(most / STEP):
		if there.call():
			return i * STEP
		tick.run(STEP)
	return -1.0


func test_its_data_is_sound() -> void:
	var registry: Node = root.get_node("Registry")
	var data: EnemyBase = registry.call("get_resource", &"bosses", &"rake") as EnemyBase
	check_equal(data.problems(), PackedStringArray(), "no problems")
	check(StoryValidator.check_lore("rake.tres", data.lore, true).is_empty(), "its story fits its card")
	var spells := own(SpellsScript.new()) as SpellsScript
	spells.registry = registry
	for entry: StaffCards in data.staffs:
		var called: String = entry.staff.display_name
		check_equal(SpellValidator.check_staff(entry.staff).size(), 0, "%s is a sound staff" % called)
		var view: Dictionary = spells.staff_view(entry.cards, entry.staff)
		check(not bool(view.get("empty", true)), "%s casts" % called)
		check_equal(view.get("wasted"), {}, "%s wastes no card" % called)
	for entry: StaffCards in data.phases[0].staffs:
		check_equal(SpellValidator.check_staff(entry.staff).size(), 0, "%s is sound from half its health" % entry.staff.display_name)
	for profile: AIProfile in data.profiles():
		for plan: AttackPlan in profile.attack_plans:
			if plan.lies != null:
				for cue: StringName in [plan.lies.flat_cue, plan.lies.tread_cue, plan.lies.miss_cue, plan.lies.laugh_cue, plan.lies.up_cue]:
					check(registry.call("get_resource", &"cues", cue) is CueBase, "the cue '%s'" % cue)


func test_its_comb_scratches_where_its_shots_fly_and_leaves_room_between() -> void:
	_begin([Vector2(-150.0, 0.0), Vector2(-190.0, 0.0)] as Array[Vector2])
	check(_until(func() -> bool: return boss.caster.is_winding(COMB), 40.0) >= 0.0, "it combs")
	var ways: PackedVector2Array = PackedVector2Array()
	# (Drawn by the frame, so the frames run it here.)
	for i in 60 * 3:
		if not boss.caster.is_winding(COMB):
			break
		if not look._rows.is_empty():
			ways = look._ways.duplicate()
		await physics_frame
	check_equal(ways.size(), 12, "six furrows")
	if ways.size() < 12:
		return
	var way: Vector2 = (ways[1] - ways[0]).normalized()
	for n in range(1, 6):
		check(absf(way.cross(ways[n * 2] - ways[n * 2 - 2])) >= 44.0, "room for a wizard between two (%.0f px)" % absf(way.cross(ways[n * 2] - ways[n * 2 - 2])))
	check_equal(look.furrows().lying(), 6, "the furrows stay")
	check(look.furrows().length_of(0) > 100.0, "as long as its shots fly (%.0f px)" % look.furrows().length_of(0))
	# One who stands in a furrow is hit; one who stands between two is not.
	for hand in 2:
		_wizard(hand).health.invincible = false
	_wizard(0).set_place((ways[4] + ways[6]) * 0.5 + way * 120.0 + Vector2(0.0, 6.0))
	# (Hit a little above their feet, and still clear.)
	_wizard(1).set_place(ways[8] + way * 120.0)
	# (Before its second comb, for the other of them, is let go.)
	_until(func() -> bool: return false, 0.75)
	check_equal(_wizard(0).health.health, _wizard(0).health.max_health, "nothing reaches who stands between two")
	check(_wizard(1).health.health < _wizard(1).health.max_health, "a shot flies along every furrow")


func test_all_it_does_comes_round_and_is_seen_coming() -> void:
	_begin([Vector2(-60.0, 0.0), Vector2(150.0, 40.0)] as Array[Vector2])
	for half in 2:
		var wound: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0]
		var struck: PackedInt32Array = [0, 0, 0, 0]
		var hands: int = boss.caster.staff_count
		boss.health.health = boss.health.max_health * (0.9 if half == 0 else 0.4)
		# (Its phase begins, which breaks off what it winds up.)
		_until(func() -> bool: return false, 2.0 if half == 1 else 0.0)
		for hand in hands:
			# (One it is in the middle of is none of these.)
			wound[hand] = 10.0 if boss.caster.is_winding(hand) else 0.0
		for i in 60 * 45:
			tick.run(STEP)
			boss.health.health = boss.health.max_health * (0.9 if half == 0 else 0.4)
			if i % 60 == 0:
				_wizard(0).set_place(boss.place() + Vector2(-60.0, 0.0))
				_wizard(1).set_place(boss.place() + Vector2(150.0, 40.0))
			if boss.ambush.stage == Ambush.Stage.LIES and boss.ambush.age > 0.8:
				_wizard(0).set_place(boss.place() + boss.ambush.way * 90.0)
			for hand in hands:
				if boss.caster.is_winding(hand):
					wound[hand] += STEP
				elif wound[hand] > 0.0:
					check(wound[hand] >= 0.49, "staff %d is warned of for %.2f s" % [hand, wound[hand]])
					struck[hand] += 1
					wound[hand] = 0.0
		check(struck[SMACK] > 0 and struck[COMB] > 0 and struck[2] > 0, "all of it struck in half %d (%s)" % [half + 1, struck])


func test_from_half_its_health_it_drags_itself_after_them() -> void:
	_begin([Vector2(-200.0, 0.0)] as Array[Vector2])
	boss.health.health = boss.health.max_health * 0.45
	check(_until(func() -> bool: return boss.phases.current >= 0, 5.0) >= 0.0, "its second half begins")
	_until(func() -> bool: return false, 2.0)
	_wizard(0).set_place(boss.place() + Vector2(-200.0, 0.0))
	check(_until(func() -> bool: return boss.ambush.stage == Ambush.Stage.LIES, 40.0) >= 0.0, "it lies")
	_wizard(0).set_place(boss.projectiles.grid().nearest_ground(boss.place() + boss.ambush.way * 220.0, 12.0))
	var from: Vector2 = boss.place()
	_until(func() -> bool: return boss.ambush.stage != Ambush.Stage.LIES, 4.0)
	check(boss.place().distance_to(from) > 40.0, "it has dragged itself along (%.0f px)" % boss.place().distance_to(from))


func test_it_falls_where_it_stands_and_leaves_nothing() -> void:
	_begin([Vector2(-150.0, 0.0)] as Array[Vector2])
	boss.combat.hit(_wizard(0).id, boss, 100000.0)
	check(boss.is_dying(), "it is down")
	_until(func() -> bool: return false, 3.0)
	check(flow.entrances.bodies.is_empty() or not is_instance_valid(flow.entrances.bodies[0]), "and gone")
