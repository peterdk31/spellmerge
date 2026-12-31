extends "res://tests/support/suite.gd"
## The Fishing Rod's fight as the game plays it (docs/milestones/mini-bosses.md): by its trial run, in its own room
## with the tide, against wizards nothing hurts, on the real autoloads. It hooks who stands in the open and brings
## them to its feet; driftwood in the way holds its hook; from half its health two hooks take two players; nobody is
## ever left in a wall or a hole; and its look shows all of it and is taken out to sea.
##
## This test is the Fishing Rod's own: deleting its folder deletes it (decision 28).
# unit-test-heavy

const StaffKit := preload("res://tests/support/staff_kit.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const AIFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const WayThrough := preload("res://tests/support/way_through.gd")
const TRIAL: StringName = &"rod_trial"
const STEP: float = 1.0 / 60.0
## The fights' seed: a run rolls its own, and which attack comes next is by it.
const RUN_SEED: int = 28122026
## How far behind its driftwood a wizard stands (px), and how long its name is read before it winds up (s).
const BEHIND: float = 45.0
const READ: float = 3.0

var flow: FlowScript
var tick: TickScript
var input: Node
var boss: Actor
var look: LineLook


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


## The fight begun with a wizard nothing hurts at each of `offs` from the boss.
func _begin(offs: Array[Vector2]) -> void:
	for seat in offs.size():
		input.call("add_virtual_device", seat)
	EventBus.of(root).play_requested.emit(0)
	tick.sim.run_seed = RUN_SEED
	boss = flow.entrances.bodies[0] as Actor
	look = boss.find_children("*", "LineLook", true, false)[0] as LineLook
	for seat in offs.size():
		var wizard: Actor = _wizard(seat)
		wizard.health.invincible = true
		wizard.set_place(boss.place() + offs[seat])
	check(_until(func() -> bool: return not boss.is_spawning(), 10.0) >= 0.0, "it comes in")


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


func _nearest_driftwood() -> Actor:
	var found: Actor = null
	for id in boss.actors.ACTORS:
		var body := boss.actors.node_of(id) as Actor
		if body != null and body.prop != null and body.prop.id == &"driftwood" and (found == null or body.place().distance_to(boss.place()) < found.place().distance_to(boss.place())):
			found = body
	return found


## Seconds until `there` holds, or -1 after `most`.
func _until(there: Callable, most: float) -> float:
	for i in roundi(most / STEP):
		if there.call():
			return i * STEP
		tick.run(STEP)
	return -1.0


func test_its_data_is_sound() -> void:
	var data: EnemyBase = root.get_node("Registry").call("get_resource", &"bosses", &"fishing_rod") as EnemyBase
	check_equal(data.problems(), PackedStringArray(), "no problems")
	var hooked: AttackPlan = data.phases[0].profile.attack_plans.filter(func(plan: AttackPlan) -> bool: return plan.hooks != null)[0]
	check_equal(hooked.staffs.size(), Hooks.MOST, "as many hooks at once as a body has")
	var loose := data.duplicate() as EnemyBase
	loose.staffs = data.phases[0].staffs
	loose.profile = data.phases[0].profile.duplicate() as AIProfile
	var opened := hooked.duplicate() as AttackPlan
	opened.hooks = null
	loose.profile.attack_plans = [opened] as Array[AttackPlan]
	check(" ".join(loose.problems()).contains("staff"), "a second hook held with no plan for it is told (%s)" % [loose.problems()])
	var sudden: Array[StaffCards] = data.staffs.duplicate()
	sudden[0] = data.staffs[0].duplicate() as StaffCards
	sudden[0].staff = sudden[0].staff.duplicate() as StaffBase
	sudden[0].staff.wind_up = 0.0
	var told: PackedStringArray = data.profile.attack_plan_problems(sudden, 4)
	check(told.size() == 1 and "once" in told[0], "a hook with no wind-up is told (%s)" % [told])
	for profile: AIProfile in [data.profile, data.phases[0].profile]:
		check(profile.attack_plans[0].opens and profile.attack_plans[0].stands_once, "the shoal comes first, and stands under the rest")
	var cues: Node = root.get_node("Registry")
	for entry: StaffCards in data.staffs + data.phases[0].staffs:
		for cue: StringName in [entry.staff.wind_cue, entry.staff.cast_cue]:
			check(cue == &"" or cues.call("get_resource", &"cues", cue) != null, "%s: %s" % [entry.staff.display_name, cue])
	check(StoryValidator.check_lore("fishing_rod.tres", data.lore, true).is_empty(), "its story fits its card")


func test_it_brings_who_stands_in_the_open_to_its_feet() -> void:
	_begin([Vector2(-180.0, 0.0)] as Array[Vector2])
	check(_until_it_tows(), "it hooks it")
	var brain: AIBrain = (boss.controller as AIController).brain
	var others: int = 0
	var number: int = boss.caster_number()
	# What it has begun before the hook took hold may still leave.
	_until(func() -> bool: return false, 0.1)
	var before: Array = range(1, 4).map(func(hand: int) -> int: return boss.spells.casts_made(number, hand))
	var let_go: Callable = func() -> bool:
		others += int(boss.seen.is_telegraphing() and brain.attack_next != 1)
		return not boss.hooks.states.has(Hooks.State.TOWS)
	check(_until(let_go, 4.0) >= 0.0, "and lets it go")
	var far: float = _wizard(0).place().distance_to(boss.place())
	check(far > 20.0 and far < 64.0, "at its feet (%.0f px)" % far)
	check_equal(others, 0, "and winds up nothing else at whom it draws in")
	check_equal(range(1, 4).map(func(hand: int) -> int: return boss.spells.casts_made(number, hand)), before, "nor does its shoal swim meanwhile")


## Whether it hooks the first wizard, who stands in the open again and again until it does.
func _until_it_tows() -> bool:
	var there: Callable = func() -> bool:
		if not boss.hooks.states.has(Hooks.State.TOWS):
			_wizard(0).set_place(boss.place() + Vector2(-180.0, 0.0))
		return boss.hooks.states.has(Hooks.State.TOWS)
	return _until(there, 40.0) >= 0.0


func test_its_name_can_be_read_before_its_first_warning() -> void:
	_begin([Vector2(-180.0, 0.0)] as Array[Vector2])
	var first: float = _until(func() -> bool: return [0, 1, 2].any(func(hand: int) -> bool: return boss.caster.is_winding(hand)), 8.0)
	check(first >= READ, "it winds up %.1f s after it stands" % first)


func test_it_never_stands_on_whom_it_fights() -> void:
	_begin([Vector2(-180.0, 0.0)] as Array[Vector2])
	var stood: int = 0
	var longest: int = 0
	for i in 60 * 20:
		tick.run(STEP)
		# A tow or a wave may carry them past its foot; it steps back.
		stood = stood + 1 if boss.place().distance_to(_wizard(0).place()) < 24.0 else 0
		longest = maxi(longest, stood)
	check(longest < 60, "it steps back off whom it fights (stood on them for %d steps)" % longest)


func test_every_attack_comes_round_and_is_seen_coming() -> void:
	_begin([Vector2(-180.0, 0.0)] as Array[Vector2])
	for phase in 2:
		if phase == 1:
			boss.health.health = boss.health.max_health * 0.5
			check(_until(func() -> bool: return boss.phases.current == 0, 3.0) >= 0.0, "its second half")
		var profile: AIProfile = boss.data.profile if phase == 0 else boss.data.phases[0].profile
		var health: float = boss.health.health
		# How long each hand has wound up, and which attacks were made.
		var wound: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0]
		var made: Dictionary[int, bool] = {}
		var brain: AIBrain = (boss.controller as AIController).brain
		for i in 60 * 80:
			tick.run(STEP)
			boss.health.health = health
			if not boss.hooks.is_busy():
				_wizard(0).set_place(boss.place() + Vector2(-180.0 if i % 600 < 400 else -40.0, 0.0))
			if brain.state == AIBrain.State.ATTACK:
				made[brain.attack_next] = true
			for hand in 4:
				if boss.caster.is_winding(hand):
					wound[hand] += STEP
				elif wound[hand] > 0.0:
					# (A daze may break one off.)
					check(wound[hand] >= 0.5 or boss.combat.dazed_left(boss.id) > 0.0, "hand %d is warned of for %.2f s" % [hand, wound[hand]])
					wound[hand] = 0.0
			if made.size() == profile.attack_plans.size():
				break
		check_equal(made.size(), profile.attack_plans.size(), "every attack of half %d came round: %s" % [phase + 1, made.keys()])


## Each pattern by itself, played again and again from one spot, leaves a wizard who only walks a way through, from wherever they start.
func test_every_pattern_leaves_a_way_through() -> void:
	var data: EnemyBase = root.get_node("Registry").call("get_resource", &"bosses", &"fishing_rod") as EnemyBase
	for phase in 2:
		var profile: AIProfile = data.profile if phase == 0 else data.phases[0].profile
		var staffs: Array[StaffCards] = data.staffs if phase == 0 else data.phases[0].staffs
		for plan: AttackPlan in profile.attack_plans:
			# (With nobody in it: a cast that winds up leaves from the body of its actor, if there is one.)
			var fx := AIFixture.new(root, 0)
			var way := WayThrough.new(fx.spells, fx.projectiles)
			var compiled: Array[CompiledStaff] = []
			var waits := PackedFloat32Array()
			var words := PackedStringArray()
			for at: int in plan.staffs:
				var entry: StaffCards = staffs[at]
				compiled.append(StaffKit.foes_staff(fx.spells, entry.cards, entry.staff, data.stats.spell_scale))
				waits.append(entry.staff.cooldown + (0.0 if entry.staff.pours else entry.staff.wind_up))
				words.append(entry.staff.display_name)
			way.play(compiled, waits, plan.seconds + 3.0, plan.gap)
			check(way.struck or plan.hooks != null, "%s: something of it was thrown at all" % " and ".join(words))
			check(way.lost().is_empty(), "%s: no way out from %s" % [" and ".join(words), way.lost()])
			fx.free_all()


## Its shoals' rows are as wide as its beach and no wider: with no room for all their shots the last two would share a
## way (`Broadside.origin_of`), and hit as one for twice the harm, with nothing to show it. (Regression: 13 for 12.)
func test_no_two_of_its_shots_fly_as_one() -> void:
	for mirror: int in [0, PieceShape.MIRROR_X, PieceShape.MIRROR_Y, PieceShape.MIRROR_X | PieceShape.MIRROR_Y]:
		_begin_mirrored(mirror)
		for left: float in [0.9, 0.4]:
			var seen: int = 0
			var stacked: Dictionary[Vector2i, bool] = {}
			for i in 60 * 14:
				boss.health.health = boss.health.max_health * left
				tick.run(STEP)
				if i % 12 != 0:
					continue
				var here: Dictionary[Vector2i, Vector2] = {}
				for slot in boss.projectiles.shot_view.slot_high():
					if not boss.projectiles.is_alive(slot):
						continue
					seen += 1
					var at := Vector2i((boss.projectiles.get_position_of(slot) * 4.0).round())
					var way: Vector2 = boss.projectiles.get_velocity_of(slot)
					if here.has(at) and here[at].distance_to(way) < 1.0:
						stacked[at / 4] = true
					here[at] = way
			check(seen > 500, "mirrored %d, at %.1f: its shoals fill the beach (%d)" % [mirror, left, seen])
			check(stacked.is_empty(), "mirrored %d, at %.1f: shots on top of each other at %s" % [mirror, left, stacked.keys().slice(0, 6)])
		await after_each()
		before_each()


## The fight with one wizard nothing hurts, its room alone laid by `mirror` (its trial run never mirrors it).
func _begin_mirrored(mirror: int) -> void:
	input.call("add_virtual_device", 0)
	var map := BiomeMap.new()
	map.biome = &"shore"
	map.add_room(&"shore_snags", Vector2.ZERO, mirror, &"lair")
	map.work_out_depths()
	map.clear_gates()
	check(flow.start_biome(0, map, [RoomFight.of([&"fishing_rod"] as Array[StringName])] as Array[RoomFight]), "its beach, mirrored %d" % mirror)
	tick.sim.run_seed = RUN_SEED
	boss = flow.entrances.bodies[0] as Actor
	_wizard(0).health.invincible = true
	_wizard(0).set_place(boss.place() + Vector2(-150.0, 0.0))
	check(_until(func() -> bool: return not boss.is_spawning(), 10.0) >= 0.0, "it comes in")


## From the far end of the beach too there is always something to dodge: the shoal swims on under its other attacks.
func test_its_shoal_swims_on_under_its_other_attacks() -> void:
	_begin([Vector2(-180.0, 0.0)] as Array[Vector2])
	_wizard(0).set_place(boss.place() + Vector2(-300.0, 0.0))
	for phase in 2:
		if phase == 1:
			boss.health.health = boss.health.max_health * 0.5
			_until(func() -> bool: return boss.phases.current == 0, 3.0)
		_until(func() -> bool: return false, 4.5)
		var brain: AIBrain = (boss.controller as AIController).brain
		var health: float = boss.health.health
		var stood: int = 0
		var others: int = 0
		for i in 60 * 20:
			tick.run(STEP)
			boss.health.health = health
			var stands: bool = brain.stand_left.count(0.0) < brain.stand_left.size()
			stood += int(stands)
			others += int(stands and brain.state == AIBrain.State.ATTACK and brain.attack_next > 0)
		check(stood > 60 * 15, "half %d: it swims %d of %d ticks" % [phase + 1, stood, 60 * 20])
		check(others > 60 * 5, "half %d: the rod casts through it, %d ticks" % [phase + 1, others])


## Its reel runs away as it is warned of, sparks, and comes to rest after.
func test_its_reel_runs_away_with_its_line() -> void:
	_begin([Vector2(-180.0, 0.0)] as Array[Vector2])
	check_equal(look.runs_by, &"rod_runaway", "in the attack it is named in")
	var ran: bool = false
	for i in 60 * 40:
		await physics_frame
		if boss.caster.is_winding(0) or boss.caster.is_winding(1) or boss.caster.is_winding(2) or boss.caster.is_winding(3):
			ran = ran or boss.seen.winds_by() == &"rod_runaway" and look._runs_left > 0.0
		elif ran:
			break
	check(ran, "it ran")
	for i in 60 * 3:
		if boss.seen.is_telegraphing() and boss.seen.winds_by() == &"rod_runaway":
			break
		await physics_frame
	check(look._runs_left == 0.0 or boss.seen.winds_by() == &"rod_runaway", "and rests again")


func test_driftwood_holds_its_hook() -> void:
	_begin([Vector2(-180.0, 0.0)] as Array[Vector2])
	var log: Actor = _nearest_driftwood()
	var hides: Callable = func() -> bool:
		_wizard(0).set_place(log.place() + (log.place() - boss.place()).normalized() * BEHIND)
		return boss.hooks.states.has(Hooks.State.STUCK)
	var stuck: float = _until(hides, 16.0)
	check(stuck >= 0.0, "the driftwood holds it")
	check(boss.combat.dazed_left(boss.id) > 2.0, "it can do nothing meanwhile")
	check(_until(func() -> bool: return boss.combat.dazed_left(boss.id) <= 0.0, 4.0) > 0.0, "it comes loose")
	for i in 60:
		tick.run(STEP)
		check(not boss.caster.is_winding(0), "loose again it does not cast again at once (%.2f s)" % (i * STEP))


func test_two_hooks_take_two_players_and_nobody_ends_in_a_wall_or_a_hole() -> void:
	_begin([Vector2(-180.0, 0.0), Vector2(-60.0, -150.0), Vector2(-60.0, 150.0), Vector2(90.0, -120.0)] as Array[Vector2])
	boss.health.health = boss.health.max_health * 0.45
	var grid: RoomGrid = boss.projectiles.grid()
	# Whom its hooks took, and when.
	var took: Array[Vector2] = []
	var last: PackedInt32Array = [-1, -1]
	for i in 60 * 45:
		tick.run(STEP)
		boss.health.health = maxf(boss.health.health, boss.health.max_health * 0.3)
		for row in Hooks.MOST:
			var who: int = boss.hooks.who[row] if boss.hooks.states[row] == Hooks.State.TOWS else -1
			if who != -1 and last[row] == -1:
				took.append(Vector2(who, i * STEP))
			last[row] = who
		for seat in 4:
			var wizard: Actor = _wizard(seat)
			check(not grid.circle_blocked(wizard.place(), wizard.wall_radius() - 1.0, false), "player %d stands in a wall at %s" % [seat, wizard.place()])
			check(not wizard.is_falling(), "player %d falls at %s" % [seat, wizard.place()])
		if i % 240 == 0:
			# They walk off again, round it, out to the room's edges.
			for seat in 4:
				var off: Vector2 = [Vector2(-150.0, 0.0), Vector2(-20.0, -130.0), Vector2(-20.0, 140.0), Vector2(110.0, 60.0)][seat]
				_wizard(seat).set_place(grid.nearest_ground(boss.place() + off, 12.0))
	var pairs: int = 0
	for n in range(1, took.size()):
		if took[n].y - took[n - 1].y < 1.5:
			check(took[n].x != took[n - 1].x, "its two hooks took one player at %.1f s, with four there" % took[n].y)
			pairs += 1
	check(pairs >= 2, "two casts of two hooks that both took somebody (%s)" % [took])


func test_two_furrows_at_once_never_run_into_each_other() -> void:
	var marks: LineMarks = own(LineMarks.new()) as LineMarks
	root.add_child(marks)
	for n in 120:
		marks.drag(0, Vector2(100.0 + n * 5.0, 100.0), Vector2.RIGHT)
		marks.drag(1, Vector2(700.0 - n * 5.0, 400.0), Vector2.LEFT)
		marks.step(STEP)
	check(marks.longest_stretch() < 12.0, "the longest stretch is %.0f px" % marks.longest_stretch())
	check(marks.furrow_points() > 40, "and both are there")


func test_it_bends_the_more_the_further_it_has_reeled_in_and_its_reel_stays_round() -> void:
	_begin([Vector2(-180.0, 0.0)] as Array[Vector2])
	var far: Callable = func() -> bool:
		_wizard(0).set_place(boss.place() + Vector2(-180.0, 0.0))
		return boss.hooks.states.has(Hooks.State.TOWS)
	var reel: LoadedPart = boss.get_node("Sprite/Rod1/Rod2/Reel") as LoadedPart
	var squashed: float = 0.0
	for i in 60 * 40:
		far.call()
		await physics_frame
		if boss.hooks.states.has(Hooks.State.TOWS):
			break
		var stretch: Vector2 = (boss.get_node("Sprite") as Node2D).scale
		squashed = maxf(squashed, absf(stretch.x / stretch.y - 1.0))
		_check_round(reel, "as it winds up")
	check(squashed > 0.02 and boss.hooks.states.has(Hooks.State.TOWS), "it crouched (%.3f), and tows" % squashed)
	var pupils: LoadedPart = boss.get_node("Sprite/Rod1/Rod2/Reel/Spool/Pupils") as LoadedPart
	var stunned: LoadedPart = boss.get_node("Sprite/Rod1/Rod2/Reel/Spool/Stunned") as LoadedPart
	check(pupils.self_modulate.a == 1.0 and stunned.self_modulate.a == 0.0, "it looks out of its own eyes")
	var spool: LoadedPart = reel.get_node("Spool") as LoadedPart
	var early: float = -1.0
	var late: float = 0.0
	var spun: float = 0.0
	var was: float = spool.rotation
	for i in 90:
		if not boss.hooks.states.has(Hooks.State.TOWS):
			break
		await physics_frame
		if i == 10:
			early = look.bent()
		late = maxf(late, look.bent())
		spun += absf(angle_difference(was, spool.rotation))
		was = spool.rotation
		_check_round(reel, "as it tows")
	check(early > 0.0 and late > early + 0.2, "more bent as it has reeled in more (%.2f, then %.2f)" % [early, late])
	check(spun > PI, "its face spins as it winds in (%.1f)" % spun)


func _check_round(reel: LoadedPart, when: String) -> void:
	var shape: Vector2 = reel.global_transform.get_scale().abs()
	check(absf(shape.x / shape.y - 1.0) < 0.012 or absf(reel.faces) < 1.0, "its reel is round %s (%s)" % [when, shape])


func test_its_foot_stays_where_it_stands_as_it_winds_up() -> void:
	_begin([Vector2(-180.0, 0.0)] as Array[Vector2])
	var foot: LoadedPart = boss.get_node("Sprite/Rod1") as LoadedPart
	var most: float = 0.0
	for i in 60 * 8:
		_wizard(0).set_place(boss.place() + Vector2(-180.0, 0.0))
		await physics_frame
		if boss.caster.is_winding(0):
			most = maxf(most, absf((foot.global_transform * Vector2(0.0, 18.0)).x - BodyView.drawn_of(boss).x))
	check(most > 0.0 and most < 9.0, "its foot is over its shadow as it winds up (%.1f px off)" % most)


## Its lash begins from however it is bent: a hook still out may have it bent the other way as its next cast winds up.
func test_it_lashes_from_however_it_is_bent() -> void:
	_begin([Vector2(-180.0, 0.0)] as Array[Vector2])
	var lashed: int = 0
	var most: float = 0.0
	for i in 60 * 8:
		_wizard(0).set_place(boss.place() + Vector2(-180.0, 0.0))
		var was: float = look._load
		if boss.caster.is_winding(0) and look._lashed < 0.01:
			look._load = 1.0
			was = 1.0
		await physics_frame
		if look._lashed > 0.0 and boss.caster.is_winding(0):
			lashed += 1
			most = maxf(most, absf(look._load - was))
	check(lashed > 3, "it lashed (%d)" % lashed)
	# (Its own fast end is 0.6 of it.)
	check(most < 0.9, "with no jump (%.2f of its load in one frame)" % most)


func test_its_reel_runs_wild_in_its_second_half() -> void:
	var reel := LineReel.new()
	for i in 30:
		reel.step(STEP, 0.0, 0.0, 0.0, false, Vector2.ZERO)
	check(reel.turned == 0.0 and reel.wild == 0.0, "at rest it stands upright")
	for i in 30:
		reel.step(STEP, 0.0, 0.0, 0.0, true, Vector2.ZERO)
	check(reel.wild > 0.4 and reel.wild < 1.0 and reel.shock() > 0.9, "it spins free, and its body is startled")
	for i in 300:
		reel.step(STEP, 0.0, 0.0, 0.0, true, Vector2.ZERO)
	check(reel.wild == 1.0 and reel.shock() == 0.0 and absf(wrapf(reel.turned, -180.0, 180.0)) < 30.0, "then it rocks, upright (%.0f)" % reel.turned)
	reel.step(STEP, 900.0, 0.0, 1.0, true, Vector2.ZERO)
	reel.settle(false)
	check(reel.turned == 0.0 and reel.wild == 0.0, "settled, it is as it began")


func test_its_look_pops_out_of_the_sand_ploughs_it_and_is_taken_out_to_sea() -> void:
	for seat in 1:
		input.call("add_virtual_device", seat)
	EventBus.of(root).play_requested.emit(0)
	tick.sim.run_seed = RUN_SEED
	boss = flow.entrances.bodies[0] as Actor
	look = boss.find_children("*", "LineLook", true, false)[0] as LineLook
	var shaft: LoadedPart = boss.get_node("Sprite/Rod1") as LoadedPart
	_wizard(0).health.invincible = true
	for i in 30:
		await physics_frame
	var sprite := boss.get_node("Sprite") as Sprite2D
	var told: Rect2 = BodyPart.drawn_box(sprite, sprite.global_transform)
	check(told.end.y < boss.global_position.y + 12.0 and told.size.y > 110.0, "it is told as it will stand (%s)" % told)
	var hook: Rect2 = look.drawn_box()
	check(hook.has_area(), "its hook is told with it (%s)" % hook)
	check(look.risen() == 0.0 and shaft.sunk > 60.0 and shaft.ground_cut() != null, "it lies in the sand up to its eyes")
	_wizard(0).set_place(boss.place() + Vector2(-180.0, 0.0))
	var brow: LoadedPart = boss.get_node("Sprite/Rod1/Rod2/Reel/Spool/Brow") as LoadedPart
	var stunned: LoadedPart = boss.get_node("Sprite/Rod1/Rod2/Reel/Spool/Stunned") as LoadedPart
	var was: Vector2 = Vector2(brow.position.y, stunned.self_modulate.a)
	var jump: Vector2 = Vector2.ZERO
	var widest: float = 0.0
	var lowest: float = 0.0
	var highest: float = 0.0
	for i in 60 * 4:
		await physics_frame
		highest = minf(highest, shaft.sunk)
		var now: Vector2 = Vector2(brow.position.y, stunned.self_modulate.a)
		jump = jump.max((now - was).abs())
		was = now
		lowest = maxf(lowest, brow.position.y - brow.rest_position.y)
		widest = maxf(widest, now.y)
		if not boss.is_spawning():
			break
	check(lowest > 8.0, "it dozed, its lids down (%.0f)" % lowest)
	check(widest == 1.0 and jump.x < 6.0 and jump.y < 0.5, "startled out of its doze, but never in one jump (%s)" % jump)
	check(highest < -10.0, "it hops off the ground (%.0f px)" % -highest)
	for i in 3:
		await physics_frame
	check(shaft.sunk == 0.0 and shaft.ground_cut() == null, "and stands")
	var ploughed: int = 0
	var bent: float = 0.0
	for i in 60 * 40:
		if ploughed > 10 and bent > 0.6:
			break
		if not boss.hooks.is_busy():
			_wizard(0).set_place(boss.place() + Vector2(-180.0, 0.0))
		await physics_frame
		ploughed = maxi(ploughed, look.marks().furrow_points())
		bent = maxf(bent, look.bent())
	check(ploughed > 10 and bent > 0.6, "who is dragged ploughs a furrow (%d), its tip bends (%.2f)" % [ploughed, bent])
	var marks: LineMarks = look.marks()
	var going: PartLeaving = shaft.depart()
	check(going is PulledAway, "it is pulled off the beach")
	root.add_child(going)
	going.global_position = Vector2(500.0, 300.0)
	check(marks.get_parent() == going and going.find_children("Hook*", "Sprite2D", false, false).size() == Hooks.MOST, "its hooks and what they ploughed go on with it")
	var steps: int = 0
	while going.step(STEP) and steps < 600:
		steps += 1
	check(going.global_position.x < 100.0, "out to sea, on the left (%s)" % going.global_position)
	going.free()
