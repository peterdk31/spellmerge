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
const LAWN: StringName = &"rake_lawn"
const STEP: float = 1.0 / 60.0
## The fights' seed: a run rolls its own, and which attack comes next is by it.
const RUN_SEED: int = 28122026
const COMB: StringName = &"Comb"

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


## The fight begun with a wizard nothing kills at each of `offs` from the boss, its lawn laid by `mirror`.
func _begin(offs: Array[Vector2], mirror: int = 0) -> void:
	for seat in offs.size():
		input.call("add_virtual_device", seat)
	if mirror == 0:
		EventBus.of(root).play_requested.emit(0)
		tick.sim.run_seed = RUN_SEED
	else:
		check(_start_mirrored(mirror), "its lawn, mirrored %d" % mirror)
	boss = flow.entrances.bodies[0] as Actor
	look = boss.find_children("*", "FurrowLook", true, false)[0] as FurrowLook
	for seat in offs.size():
		var wizard: Actor = _wizard(seat)
		wizard.health.invincible = true
		wizard.set_place(boss.place() + offs[seat])
	check(_until(func() -> bool: return not boss.is_spawning(), 10.0) >= 0.0, "it comes in")


## Its lawn alone laid by `mirror` (a run of the start room alone never mirrors it).
func _start_mirrored(mirror: int) -> bool:
	var map := BiomeMap.new()
	map.biome = &"gardens"
	map.add_room(LAWN, Vector2.ZERO, mirror, &"lair")
	map.work_out_depths()
	map.clear_gates()
	return flow.start_biome(0, map, [RoomFight.of([&"rake"] as Array[StringName])] as Array[RoomFight])


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


## Whether the staff called `called` winds up, on whichever hand it is now.
func _winds(called: StringName) -> bool:
	for hand in boss.caster.staff_count:
		if boss.caster.is_winding(hand) and boss.caster.staff_of(hand).display_name == called:
			return true
	return false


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


## Its rows are as wide as the lawn and no wider: with no room for all their shots the last would share a lane, and hit
## as one for as many times the harm, with nothing to show it.
func test_no_two_of_its_shots_fly_as_one() -> void:
	for mirror in [0, PieceShape.MIRROR_Y]:
		_begin([Vector2(-200.0, 0.0)] as Array[Vector2], mirror)
		var stacked: Dictionary[Vector2i, bool] = {}
		var seen: int = 0
		for half in 2:
			for i in 60 * 12:
				boss.health.health = boss.health.max_health * (0.9 if half == 0 else 0.4)
				tick.run(STEP)
				if i % 12 != 0:
					continue
				var here: Dictionary[Vector2i, Vector2] = {}
				for slot in boss.projectiles.shot_view.slot_high():
					if not boss.projectiles.is_alive(slot):
						continue
					seen += 1
					var at := Vector2i((boss.projectiles.get_position_of(slot) * 4.0).round())
					if here.has(at) and here[at].distance_to(boss.projectiles.get_velocity_of(slot)) < 1.0:
						stacked[at / 4] = true
					here[at] = boss.projectiles.get_velocity_of(slot)
		check(seen > 500, "it fills the lawn: %d" % seen)
		check(stacked.is_empty(), "mirrored %d: shots on top of each other at %s" % [mirror, stacked.keys().slice(0, 6)])
		await after_each()
		before_each()


func test_its_comb_scratches_where_its_shots_fly_and_leaves_room_between() -> void:
	_begin([Vector2(-150.0, 0.0), Vector2(-190.0, 0.0)] as Array[Vector2])
	check(_until(func() -> bool: return _winds(COMB), 40.0) >= 0.0, "it combs")
	var ways: PackedVector2Array = PackedVector2Array()
	# (Drawn by the frame, so the frames run it here.)
	for i in 60 * 3:
		if not _winds(COMB):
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
	check(look.furrows().lying() >= 6, "the furrows stay")
	check_equal(look.furrows().beds.size(), 3, "it knows the lawn's three flower beds, each in one piece")
	check(look.furrows().length_of(0) > 100.0, "as long as its shots fly (%.0f px)" % look.furrows().length_of(0))
	for i in 60:
		if look.furrows().surging() > 0:
			break
		await physics_frame
	check(look.furrows().surging() >= 6, "and the lawn rises along each as they fly")
	# One who stands in a furrow is hit; one who stands between two is not.
	for hand in 2:
		_wizard(hand).health.invincible = false
	_wizard(0).set_place((ways[4] + ways[6]) * 0.5 + way * 120.0 + Vector2(0.0, 6.0))
	# (Hit a little above their feet, and still clear.)
	_wizard(1).set_place(ways[8] + way * 120.0)
	# (The quick shots of its furrows alone: the slow rows from the lawn's sides are another attack's.)
	var struck: Array[int] = [0, 0]
	var hear := func(caster: int, target: Node, _amount: float, _at: Vector2, _kind: StringName, shot: int, _card: StringName) -> void:
		if caster == boss.id and shot >= 0 and boss.projectiles.get_velocity_of(shot).length() > 400.0:
			for seat in 2:
				struck[seat] += 1 if target == _wizard(seat) else 0
	boss.events.hit_landed.connect(hear)
	# (Before its second comb, for the other of them, is let go.)
	_until(func() -> bool: return false, 0.55)
	boss.events.hit_landed.disconnect(hear)
	check_equal(struck[0], 0, "nothing reaches who stands between two")
	check(struck[1] > 0, "a shot flies along every furrow")


func test_all_it_does_comes_round_and_is_seen_coming() -> void:
	_begin([Vector2(-60.0, 0.0), Vector2(150.0, 40.0)] as Array[Vector2])
	var data: EnemyBase = boss.data
	var wound: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0]
	var least: Dictionary[StringName, float] = {}
	# (A staff that pours winds up once and casts on: only what winds up is timed.)
	var left := func(caster: int, hand: int) -> void:
		if caster == boss.id and wound[hand] > 0.0:
			var called: StringName = boss.caster.staff_of(hand).display_name
			least[called] = minf(least.get(called, INF), wound[hand])
	boss.events.cast_left.connect(left)
	for half in 2:
		boss.health.health = boss.health.max_health * (0.9 if half == 0 else 0.4)
		if half == 1:
			# (Its phase begins, which breaks off what it winds up.)
			check(_until(func() -> bool: return boss.phases.current >= 0, 1.0) >= 0.0, "its second half begins")
		least.clear()
		for i in 60 * 45:
			for hand in boss.caster.staff_count:
				wound[hand] = wound[hand] + STEP if boss.caster.is_winding(hand) else 0.0
			tick.run(STEP)
			boss.health.health = boss.health.max_health * (0.9 if half == 0 else 0.4)
			if i % 60 == 0:
				_wizard(0).set_place(boss.place() + Vector2(-60.0, 0.0))
				_wizard(1).set_place(boss.place() + Vector2(150.0, 40.0))
			if boss.ambush.stage == Ambush.Stage.LIES and boss.ambush.age > 0.8:
				_wizard(0).set_place(boss.place() + boss.ambush.way * 90.0)
		for entry: StaffCards in (data.staffs if half == 0 else data.phases[0].staffs):
			var called: StringName = entry.staff.display_name
			check(least.has(called), "%s is made in half %d" % [called, half + 1])
			check(least.get(called, 0.0) >= entry.staff.wind_up - 0.05, "%s is warned of for %.2f s" % [called, least.get(called, 0.0)])
	boss.events.cast_left.disconnect(left)


## Nobody near: as it lies its furrows run out to whoever stays away, each in turn, from its head, and hurt them; and it
## is up again unhurt by the wait, with none of them left standing.
func test_as_it_lies_its_furrows_go_for_those_who_stay_away() -> void:
	_begin([Vector2(-230.0, 0.0), Vector2(0.0, 200.0)] as Array[Vector2])
	check(_until(func() -> bool: return boss.ambush.stage == Ambush.Stage.LIES, 40.0) >= 0.0, "it lies")
	var ways: Array[Vector2] = []
	var from: Array[Vector2] = []
	var hear := func(caster: int, hand: int, _card: StringName, origin: Vector2, way: Vector2, _s: float, _t: Color, _l: int, _tag: int, _cue: StringName, _c: Array[StringName], _ls: PackedFloat32Array) -> void:
		if caster == boss.id and boss.caster.staff_of(hand).display_name == "Furrows":
			ways.append(way)
			from.append(origin)
	boss.events.cast_winding.connect(hear)
	var head: Vector2 = boss.place() + boss.ambush.way * boss.ambush.lie.head_from
	_until(func() -> bool: return boss.ambush.stage != Ambush.Stage.LIES, 5.0)
	boss.events.cast_winding.disconnect(hear)
	check(ways.size() >= 3, "%d times" % ways.size())
	if ways.size() < 3:
		return
	for n in 2:
		check(from[n].distance_to(head) < 24.0, "from its head (%.0f px off)" % from[n].distance_to(head))
		check(ways[n].dot((_wizard(n).place() - head).normalized()) > 0.95, "at player %d" % (n + 1))
	check(not boss.caster.is_casting(), "nothing winds up as it gets up")
	_until(func() -> bool: return false, STEP * 2.0)
	for hand in boss.caster.staff_count:
		check(not (boss.spells.is_standing(boss.id, hand) and boss.caster.staff_of(hand).display_name == "Furrows"), "and none stands there")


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


## In the angle of each hedge corner with a wizard behind it, and the other way about: it comes round the hedge till
## nothing stands between them, and falls down to lie in wait only where its head lies on open ground.
## (Two corners each way the lawn lies, so all four of both.)
func test_it_finds_its_way_round_the_corners() -> void:
	_check_corners(0, [[Vector2(145, 118), Vector2(74, 74)], [Vector2(751, 446), Vector2(822, 508)]])


func test_it_finds_its_way_round_the_corners_of_a_mirrored_lawn() -> void:
	_check_corners(PieceShape.MIRROR_Y, [[Vector2(751, 118), Vector2(822, 74)], [Vector2(145, 446), Vector2(74, 508)]])


## `corners`: a place in the angle of each and one behind it, in the lawn as it is drawn.
func _check_corners(mirror: int, corners: Array[Array]) -> void:
	_begin([Vector2(-60.0, 20.0)] as Array[Vector2], mirror)
	var registry: Node = root.get_node("Registry")
	var shape: PieceShape = PieceShape.of_room(registry.call("get_resource", &"rooms", LAWN) as RoomBase)
	var grid: RoomGrid = boss.projectiles.grid()
	for corner: Array in corners:
		for out in 2:
			boss.health.health = boss.health.max_health
			check(_until(func() -> bool: return boss.ambush.stage == Ambush.Stage.NONE, 20.0) >= 0.0, "it stands")
			boss.set_place(grid.nearest_ground(shape.flip_point(corner[out], mirror), 9.0))
			_wizard(0).set_place(grid.nearest_ground(shape.flip_point(corner[1 - out], mirror), 9.0))
			var at: Vector2 = boss.place()
			check(not grid.walk_clear(at, _wizard(0).place()), "a hedge stands between %s and %s" % [at, _wizard(0).place()])
			var was: Array[int] = [boss.ambush.stage]
			var least: Array[float] = [INF]
			var took: float = _until(func() -> bool:
				if boss.ambush.stage == Ambush.Stage.LIES and was[0] != Ambush.Stage.LIES:
					least[0] = minf(least[0], grid.clear_run(boss.place(), boss.ambush.way, boss.ambush.lie.reach))
				was[0] = boss.ambush.stage
				return grid.walk_clear(boss.place(), _wizard(0).place()), 60.0)
			check(took >= 0.0, "from %s it comes round to %s (at %s after 60 s)" % [at, _wizard(0).place(), boss.place()])
			check(least[0] == INF or least[0] >= boss.ambush.lie.hit_at, "and lies in wait with its head on open ground, not through a hedge (%.0f px of room)" % least[0])


## The world's last gate may open in a boss's hall: a spot in the lawn's middle stays flat and dark, with nothing solid
## and no window, lamp or flower bed on it, however the lawn is laid.
func test_the_middle_of_its_lawn_is_clear() -> void:
	var room := root.get_node("Registry").call("get_resource", &"rooms", LAWN) as RoomBase
	var shape: PieceShape = PieceShape.of_room(room)
	var spot := Rect2(shape.size * 0.5 - Vector2(50.0, 50.0), Vector2(100.0, 100.0))
	var layout: Node = own(room.build())
	for mirror in PieceShape.MIRRORINGS:
		for prop: Node in layout.get_node("Props").get_children():
			var ground: Rect2 = (prop.get("prop") as PropBase).ground_rect()
			ground.position += (prop as Node2D).position
			check(not spot.intersects(shape.flip_rect(ground, mirror)), "mirrored %d: %s stands off it" % [mirror, prop.name])
		for thing: Sprite2D in layout.find_children("Window*", "Sprite2D", true, false) + layout.find_children("LampLight*", "Sprite2D", true, false) + layout.find_children("Bed*", "Sprite2D", true, false):
			var size: Vector2 = thing.get_rect().size * thing.scale
			check(not spot.intersects(shape.flip_rect(Rect2(thing.position - size * 0.5, size), mirror)), "mirrored %d: %s lies off it" % [mirror, thing.name])


func test_it_falls_where_it_stands_and_leaves_nothing() -> void:
	_begin([Vector2(-150.0, 0.0)] as Array[Vector2])
	boss.combat.hit(_wizard(0).id, boss, 100000.0)
	check(boss.is_dying(), "it is down")
	_until(func() -> bool: return false, 3.0)
	check(flow.entrances.bodies.is_empty() or not is_instance_valid(flow.entrances.bodies[0]), "and gone")


func test_whom_it_hits_sees_stars_and_a_shot_over_it_rustles() -> void:
	_begin([Vector2(150.0, 0.0)] as Array[Vector2])
	var around: AmbushLook = boss.get_node("AmbushLook") as AmbushLook
	var middle: Vector2 = boss.place()
	check(_until(func() -> bool:
		if boss.ambush.stage == Ambush.Stage.NONE:
			# (Clear of the flower beds, which keep no dent.)
			boss.set_place(middle)
			_wizard(0).set_place(middle + Vector2(150.0, 0.0))
		return boss.ambush.stage == Ambush.Stage.LIES, 40.0) >= 0.0, "it lies")
	# (Its own leaves out of the way: they would rustle too, or hit who treads on it before its blow does.)
	boss.spells.clear_air(boss.id)
	await physics_frame
	await physics_frame
	LookCues.clear()
	around.step(STEP)
	check_equal(_asked(), [] as Array[StringName], "quiet as it lies")
	var over: Vector2 = boss.place() + boss.ambush.way * around.over_at
	boss.projectiles.spawn(_wizard(0).id, over, Vector2(0.0, 1.0), 2.0)
	around.step(STEP)
	around.step(STEP)
	check_equal(_asked(), [&"rake_rustles"] as Array[StringName], "a shot over it rustles, once for a while")
	boss.spells.clear_air(boss.id)
	_wizard(0).set_place(boss.place() + boss.ambush.way * 90.0)
	check(_until(func() -> bool: return boss.ambush.stage == Ambush.Stage.WHIPS, 5.0) >= 0.0, "it whips up")
	_until(func() -> bool: return false, 0.2)
	await physics_frame
	await physics_frame
	check_equal(around.dizzy(), 1, "who stood on it sees stars")
	check_equal(look.furrows().dents(), 1, "and the lawn keeps a dent")


func test_a_comb_that_is_broken_off_raises_no_lawn() -> void:
	_begin([Vector2(-150.0, 0.0)] as Array[Vector2])
	check(_until(func() -> bool: return _winds(COMB), 40.0) >= 0.0, "it combs")
	for i in 60 * 3:
		if boss.seen.telegraph_progress() > 0.93 or not _winds(COMB):
			break
		await physics_frame
	check(_winds(COMB) and look.furrows().lying() == 6, "nearly drawn back")
	check(boss.spells.interrupt_winds(boss.id) > 0, "and broken off")
	for i in 20:
		await physics_frame
		check_equal(look.furrows().surging(), 0, "no wave runs with no shots")


## As it lies one cast of furrows follows on the last before that one's waves are at their end: each set runs out, and
## none is left standing in the lawn. Broken off, they fade at once, since nothing comes along them.
func test_the_waves_of_one_cast_run_on_under_the_next() -> void:
	_begin([Vector2(-190.0, 0.0)] as Array[Vector2])
	check(_until(func() -> bool: return boss.ambush.stage == Ambush.Stage.LIES, 40.0) >= 0.0, "it lies")
	var most: int = 0
	var since := {}
	var longest: int = 0
	for i in 60 * 4:
		await physics_frame
		most = maxi(most, look.furrows().surging())
		for row in Furrows.MOST:
			since[row] = int(since.get(row, 0)) + 1 if look.furrows().is_surging(row) else 0
			longest = maxi(longest, since[row])
		if boss.ambush.stage != Ambush.Stage.LIES:
			break
	check(most > 5, "the waves of two casts at once: %d" % most)
	check(longest < 150, "and none stands still: %d frames" % longest)
	check(_until(func() -> bool: return _winds(COMB), 40.0) >= 0.0, "it combs")
	for i in 60 * 3:
		if boss.seen.telegraph_progress() > 0.8 or not _winds(COMB):
			break
		await physics_frame
	var rows: PackedInt32Array = look._rows.duplicate()
	check(rows.size() == 6, "its furrows lie there")
	boss.spells.interrupt_winds(boss.id)
	for i in 3:
		await physics_frame
	for row in rows:
		check(look.furrows()._age[row] >= Furrows.LIES - Furrows.SPENT, "broken off, they fade")


func test_its_last_joke_is_on_itself() -> void:
	_begin([Vector2(-150.0, 0.0)] as Array[Vector2])
	await physics_frame
	await physics_frame
	var shaft: SelfStruckPart = boss.get_node("Sprite/Shaft") as SelfStruckPart
	check_equal(look.furrows().beds.size(), 3, "it knows the flower beds before its first cast")
	var bent: Array[Node2D] = [shaft.get_node("Middle") as Node2D, shaft.get_node("Middle/Top") as Node2D]
	for free: float in [-1.0, 1.0]:
		if look.furrows() == null:
			# (Its first death took them along.)
			look.setup(boss)
		# (The second time it dies bowed, as somebody has trodden on it.)
		for piece in bent:
			piece.rotation = 0.0 if free < 0.0 else 0.6
		var beds: Array[Rect2] = [Rect2(shaft.global_position + Vector2(-60.0 - free * 90.0, -80.0), Vector2(120.0, 160.0))]
		look.furrows().beds = beds
		LookCues.clear()
		var going: PartSelfStruck = shaft.depart() as PartSelfStruck
		check_equal(going.side(), free, "it falls to the side with no flower bed")
		root.add_child(going)
		going.global_transform = shaft.global_transform
		going.feet = boss.place().y
		var said: Array[StringName] = []
		var when: PackedFloat32Array = PackedFloat32Array()
		var most: float = 0.0
		var time: float = 0.0
		var was: Transform2D = going.global_transform
		while time < 10.0 and going.step(STEP):
			time += STEP
			if time > 0.5 and time < 1.0:
				check(absf(going.find_child("Top", true, false).get("rotation") as float) < 0.4, "it straightens up as it staggers")
			most = maxf(most, going.global_position.distance_to(was.origin) + 60.0 * absf(angle_difference(going.global_rotation, was.get_rotation())))
			was = going.global_transform
			for cue: StringName in _asked():
				said.append(cue)
				when.append(time)
		check_equal(said, [&"rake_bonks", &"rake_falls", &"rake_pings", &"rake_pings", &"rake_pings"] as Array[StringName], "struck, flat, and its tines one by one")
		check(most < 18.0, "it never jumps (%.1f px in a frame)" % most)
		check(absf(when[0] - PartSelfStruck.STRUCK) < 0.05 and when[1] > 2.2 and when[1] < 3.2, "struck at %.2f s, flat at %.2f s" % [when[0], when[1]])
		check(time < 6.0, "and it is over (%.1f s)" % time)
		check(signf(going.rotation) == free and absf(absf(going.rotation) - PI * 0.5) < 0.01, "flat on that side")
		check_equal(going.come_off(), 6, "one fan, two leaves, two fans and the bar came off")
		going.free()


## The cues its looks have asked for since the last time.
func _asked() -> Array[StringName]:
	var found: Array[StringName] = []
	LookCues.play(func(cue: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void: found.append(cue))
	return found
