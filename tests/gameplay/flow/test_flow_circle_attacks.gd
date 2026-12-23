extends "res://tests/gameplay/flow/fixtures/adds_games.gd"
## Attacks a body has its circling adds make (graveyard GY14, `AttackPlan.by_circle`, `AICircle`;
## gameplay/ai/README.md, "Attacks its circle plays"), on the real autoloads and the real tick with a test
## boss made here: in turns on one beat, straight out or at whoever stands inside, one of its own while
## alone, a smaller circle evenly round, one circle woken from several kinds of prop, and through a snapshot.

const RADIUS: float = 60.0
const BEAT: float = 1.0
var was_profile: AIProfile
var was_speed: float


func before_each() -> void:
	super()
	was_profile = boss_data.profile
	was_speed = boss_data.move_speed
	adds.count = 4
	adds.circle_radius = RADIUS
	adds.circle_speed = 30.0
	adds.circle_slide = 200.0
	adds.health = 50.0
	adds.staffs = [_pressed_staff()] as Array[StaffCards]


func after_each() -> void:
	boss_data.profile = was_profile
	boss_data.phases[0].profile = null
	await super()


func _pressed_staff() -> StaffCards:
	var entry: StaffCards = _staff_of([&"bolt"], 1)
	entry.staff.wind_up = 0.3
	entry.staff.cooldown = 0.0
	entry.staff.mana_regen = 1000.0
	return entry


func _attack(by_circle: bool, seconds: float = 4.0) -> AttackPlan:
	var plan := AttackPlan.new()
	plan.staffs = PackedInt32Array([0])
	plan.seconds = seconds
	plan.pause = 0.3
	plan.by_circle = by_circle
	plan.beat = BEAT if by_circle else 0.0
	plan.turns = 2 if by_circle else 1
	plan.alone = not by_circle
	return plan


## The boss's phase has it make `plans`; begun, with its circle closed.
func _begun(plans: Array[AttackPlan], players: int = 1) -> Actor:
	var profile := AIProfile.new()
	profile.attack_plans = plans
	profile.rest_scale = 0.0
	profile.reaction = 0.05
	boss_data.phases[0].profile = profile
	check_equal(boss_data.problems(), PackedStringArray(), "sound data")
	var boss: Actor = _start(players)
	for seat in players:
		(flow.get_wizard(seat) as Actor).set_place(boss.place() + Vector2(-150.0, 20.0 * seat))
	_begin(boss)
	check_equal(boss.circled_by, adds.count, "they circle it from their call")
	return boss


func _brain(body: Actor) -> AIBrain:
	return (body.controller as AIController).brain


## Ticks until `there`, -1 after `most` seconds.
func _until(there: Callable, most: float) -> int:
	for at in roundi(most / STEP):
		if there.call():
			return at
		tick.run(STEP)
	return -1


## The places on the circle whose adds wind up now, sorted.
func _winding() -> Array[int]:
	var found: Array[int] = []
	for add: Actor in _called():
		if add.caster.is_winding(0):
			found.append(add.circle_place)
	found.sort()
	return found


func test_every_second_one_then_the_others_once_they_are_in_place() -> void:
	var boss: Actor = _begun([_attack(true)] as Array[AttackPlan])
	while boss.circled_coming > 0:
		check(_brain(boss).state != AIBrain.State.ATTACK and _winding().is_empty(), "nothing before the circle has closed")
		tick.run(STEP)
	for add: Actor in _called():
		check(absf(add.place().distance_to(boss.place()) - RADIUS) < 8.0, "each in its place")
	var turns: Array[Array] = []
	var begun: Array[int] = []
	for at in roundi(4.0 / STEP):
		var now: Array[int] = _winding()
		if now.size() == 2 and (turns.is_empty() or turns[-1] != now):
			turns.append(now)
			begun.append(at)
		tick.run(STEP)
	check(turns.size() >= 6, "on and on: %s" % [turns])
	var first: int = 0 if turns[0] == [0, 2] else 1
	for n in turns.size():
		var odd: int = (first + n) % 2
		check_equal(turns[n], [odd, odd + 2], "by turns: %s" % [turns])
	for n in range(1, begun.size()):
		check(absf((begun[n] - begun[n - 1]) * STEP - BEAT / 2.0) < 0.09, "half a beat apart: %s" % [begun])


func test_out_from_the_middle_and_in_at_whoever_stands_inside() -> void:
	var boss: Actor = _begun([_attack(true, 30.0)] as Array[AttackPlan])
	check(_until(func() -> bool: return _brain(boss).state == AIBrain.State.ATTACK, 8.0) >= 0, "it begins")
	_play(0.2)
	for add: Actor in _called():
		check(add.aim.dot((add.place() - boss.place()).normalized()) > 0.99, "straight out")
	var wizard := flow.get_wizard(0) as Actor
	wizard.set_place(boss.place() + Vector2(15.0, 10.0))
	_play(1.0)
	for add: Actor in _called():
		check(add.aim.dot((wizard.place() - add.place()).normalized()) > 0.9, "at the one inside: %s" % add.aim.dot((wizard.place() - add.place()).normalized()))
	wizard.set_place(boss.place() + Vector2(-150.0, 0.0))
	_play(1.0)
	for add: Actor in _called():
		check(add.aim.dot((add.place() - boss.place()).normalized()) > 0.99, "and out again")


## With the last of them down the attack is over at once, and it makes its own till they come again; the
## fewer that come stand evenly round.
func test_alone_it_makes_its_own_and_a_smaller_circle_is_even() -> void:
	adds.wave_count = 2
	adds.after_last = 5.0
	var boss: Actor = _begun([_attack(true, 30.0), _attack(false, 1.0)] as Array[AttackPlan])
	check(_until(func() -> bool: return _brain(boss).state == AIBrain.State.ATTACK, 8.0) >= 0, "it begins")
	check_equal(_brain(boss).attack_next, 0, "its circle's")
	for add: Actor in _called():
		_kill(add)
	check(_until(func() -> bool: return boss.circled_by == 0, 0.5) >= 0, "none round it")
	check(_until(func() -> bool: return boss.caster.is_winding(0), 2.0) >= 0, "it casts itself")
	check_equal([_brain(boss).attack_next, boss.circled_coming], [1, 0], "its own attack, waiting for nobody")
	check(_until(func() -> bool: return boss.circled_by == 2 and boss.circled_coming == 0, 10.0) >= 0, "two come again")
	var ways: Array = _called().map(func(add: Actor) -> float: return (add.place() - boss.place()).angle())
	check(absf(absf(angle_difference(ways[0], ways[1])) - PI) < 0.2, "opposite each other: %s" % [ways])
	check(_until(func() -> bool: return _brain(boss).state == AIBrain.State.ATTACK and _brain(boss).attack_next == 0, 5.0) >= 0, "and play again")


## Regression: a frame that reads its own copy of the bodies (the threaded mode) was never told that the circle
## had closed or gone, so its sound (`EnemyAdds.circle_sound`) did not follow it.
func test_a_detached_view_sees_the_circle_close_and_break() -> void:
	adds.wave_count = 2
	adds.after_last = 1.0
	var boss: Actor = _begun([_attack(true, 30.0), _attack(false, 1.0)] as Array[AttackPlan])
	var view: ActorsView = boss.actors.view
	view.detach()
	tick.run(STEP)
	check(not boss.seen.circled(), "still closing")
	for many: int in [4, 2]:
		check(_until(func() -> bool: return boss.seen.circled(), 10.0) >= 0, "seen closed")
		check_equal([boss.circled_by, boss.circled_coming], [many, 0], "as it is")
		for add: Actor in _called():
			_kill(add)
		check(_until(func() -> bool: return boss.circled_by == 0, 0.5) >= 0, "broken")
		check(not boss.seen.circled(), "and seen so")
	view.attach()


## A daze of the body that leads is its players' opening: its circle is silent, and goes on after it.
func test_its_circle_is_silent_while_it_is_dazed() -> void:
	var pours: AttackPlan = _attack(true, 30.0)
	pours.beat = 0.0
	pours.turns = 1
	for plan: AttackPlan in [pours, _attack(true, 30.0)]:
		var boss: Actor = _begun([plan] as Array[AttackPlan])
		check(_until(func() -> bool: return _winding().size() > 0, 8.0) >= 0, "it begins")
		combat.call("daze", boss, 2.0, 1.0)
		_play(0.5)
		for at in roundi(1.3 / STEP):
			tick.run(STEP)
			check(_winding().is_empty(), "no cast while it is dazed")
		check(_until(func() -> bool: return _winding().size() > 0, 2.5) >= 0, "and on again")
		await _leave()


## A phase's circles count by the one with the fewest staffs, whatever their order; none listed is told.
func test_the_fewest_staffs_of_its_circles_count() -> void:
	var bare := adds.duplicate() as EnemyAdds
	bare.staffs = [] as Array[StaffCards]
	var phase := EnemyPhase.new()
	for order: Array in [[bare, adds], [adds, bare]]:
		phase.adds.assign(order)
		check_equal(phase.circle_staffs(), 0, "none")
	phase.adds.assign([adds])
	check_equal(phase.circle_staffs(), 1, "its one")


## No circle and nothing of its own: it waits, and never hangs on an attack nobody makes.
func test_with_no_circle_a_circles_attack_is_not_made() -> void:
	var boss: Actor = _begun([_attack(true)] as Array[AttackPlan])
	for add: Actor in _called():
		_kill(add)
	_play(3.0)
	check(_brain(boss).state != AIBrain.State.ATTACK and not boss.caster.is_winding(0), "none")


## One held off its place for good does not silence the rest.
func test_one_that_never_comes_is_not_waited_for_for_ever() -> void:
	var boss: Actor = _begun([_attack(true)] as Array[AttackPlan])
	var late: Actor = _called()[0]
	var spot: Vector2 = boss.place() + Vector2(0.0, -120.0)
	var took: int = _until(func() -> bool:
		late.set_place(spot)
		return _brain(boss).state == AIBrain.State.ATTACK, 12.0)
	check(took * STEP > 4.0 and took >= 0, "after a while it begins without it: %s s" % (took * STEP))


func test_one_circle_of_several_kinds_of_prop() -> void:
	adds.at = EnemyAdds.At.PROPS
	adds.prop_roles = [ROLE, OTHER_ROLE] as Array[StringName]
	adds.prop_enemies = {OTHER_ROLE: &"fallen_frost"} as Dictionary[StringName, StringName]
	var boss: Actor = _start(1)
	for at in 4:
		_crate(boss, Vector2(40.0 + 20.0 * at, 20.0), ROLE if at % 2 == 0 else OTHER_ROLE)
	_begin(boss)
	check_equal([woken, boss.circled_by], [4, 4], "all on one circle")
	check_equal(_called().filter(func(add: Actor) -> bool: return add.data.id == &"fallen_frost").size(), 2, "two of the other kind")
	for add: Actor in _called():
		check_equal(add.health.max_health, 50.0, "with the entry's numbers")
	adds.prop_enemies = {&"no_role": &"fallen_frost"} as Dictionary[StringName, StringName]
	check_equal(adds.problems().size(), 1, "a role it does not wake is told")


func test_a_plan_of_a_circle_says_what_is_wrong_with_it() -> void:
	check_equal(_attack(true).problems(1, false), PackedStringArray(), "sound")
	check_equal(_attack(true).problems(0, false).size(), 1, "adds with no staff of it")
	for row: Array in [["alone", true], ["beat", -1.0], ["beat", 0.0], ["beat", INF]]:
		var plan: AttackPlan = _attack(true)
		plan.set(row[0], row[1])
		check_equal(plan.problems(1, false).size(), 1, "%s" % [row])
	var own_one: AttackPlan = _attack(false)
	own_one.beat = 1.0
	check_equal(own_one.problems(1, false).size(), 1, "a beat of its own")


func test_restored_in_a_circles_attack_it_plays_on_the_same() -> void:
	var boss: Actor = _begun([_attack(true), _attack(false, 1.0)] as Array[AttackPlan], 2)
	check(_until(func() -> bool: return _brain(boss).state == AIBrain.State.ATTACK, 8.0) >= 0, "it begins")
	_play(0.7)
	var snapshot: Snapshot = Snapshot.take(tick.state_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	var first: Array[Dictionary] = []
	for round in 2:
		if round == 1:
			check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "restored without problems")
		for at in 240:
			tick.run(STEP)
			if round == 0:
				first.append(_hashes())
			elif _hashes() != first[at]:
				check(false, "tick %d: the state parted" % at)
				return
