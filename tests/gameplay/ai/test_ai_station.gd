extends "res://tests/support/suite.gd"
## An AI's place in its room (graveyard GY10, `AIStation`; gameplay/ai/README.md, "Its place in its
## room"): its resting place, the attacks made there (`AttackPlan.at_rest`), how far below it a wizard may be, a profile that holds its fire, a relic that takes it to its resting place, and that nobody aims
## at a body others hold unhurt while its holders stand. A small enemy made here, in a small world.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const Manager := preload("res://core/projectiles/projectile_manager.gd")
const ROOM := Rect2(0.0, 0.0, 480.0, 320.0)
const REST := Vector2(240.0, 240.0)
const START := Vector2(100.0, 100.0)
const TURNING: Array = [&"mirror", &"orbit", &"beam"]
const STEP: float = Fixture.STEP

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root, 2)
	fx.projectiles.set_bounds(ROOM)
	_stand(Vector2(200.0, 100.0), Vector2(220.0, 100.0))


func after_each() -> void:
	fx.free_all()


func _stand(first: Vector2, second: Vector2) -> void:
	fx.players[0].set_local_place(first)
	fx.players[1].set_local_place(second)


func _profile() -> AIProfile:
	var profile: AIProfile = Fixture.exact().duplicate() as AIProfile
	profile.reaction = 0.05
	profile.rest_scale = 0.0
	profile.rest_at = Vector2(0.5, 0.75)
	return profile


## An attack of the staffs `staffs`, made at the resting place, `seconds` long and `pause` till the next.
func _there(seconds: float, pause: float, staffs: Array = [0]) -> AttackPlan:
	var plan := AttackPlan.new()
	plan.staffs = PackedInt32Array(staffs)
	plan.seconds = seconds
	plan.pause = pause
	plan.at_rest = true
	return plan


func _with(profile: AIProfile, plan: AttackPlan) -> AIProfile:
	profile.attack_plans = [plan] as Array[AttackPlan]
	return profile


## An enemy of the staffs `rows` ([cards, cooldown] each) that plays by `profile`.
func _enemy(rows: Array, profile: AIProfile, at: Vector2 = START, relics: Array[StringName] = []) -> Actor:
	var data: EnemyBase = Fixture.staffed([])
	for row: Array in rows:
		var entry: StaffCards = Fixture.staff_entry(row[0], 1000.0, 1000.0, row[1])
		data.staffs.append(entry)
	data.move_speed = 120.0
	data.max_health = 1000.0
	data.contact_damage = 0
	data.relics = relics
	data.profile = profile
	check_equal(data.problems(), PackedStringArray(), "sound data")
	var body: Actor = fx.imp(at, data)
	Fixture.ai(body).profile = profile
	Fixture.ai(body).brain.profile = profile
	return body


## The half of a body in two rests across the room from its whole's place, so the two work from two sides.
func test_a_half_rests_across_the_room() -> void:
	var profile: AIProfile = _profile()
	profile.rest_at = Vector2(0.25, 0.5)
	var whole: Actor = _enemy([[[&"bolt"], 1.0]], profile)
	var half: Actor = _enemy([[[&"bolt"], 1.0]], profile, START + Vector2(60.0, 0.0))
	check_equal(AIStation.rest_spot(Fixture.ai(half).brain), Vector2(120.0, 160.0), "by itself, where its profile says")
	half.become_half(whole)
	check_equal(AIStation.rest_spot(Fixture.ai(whole).brain), Vector2(120.0, 160.0), "the whole stays there")
	check_equal(AIStation.rest_spot(Fixture.ai(half).brain), Vector2(360.0, 160.0), "its half has the other side")


func _tick(body: Actor) -> void:
	body.tick_step(STEP)
	fx.combat.step(STEP)
	fx.projectiles.step(STEP)
	fx.spells.step(STEP)


## The first tick of `most` staff `at` winds up or casts in, or -1.
func _until_cast(body: Actor, at: int, most: int = 600) -> int:
	for i in most:
		if fx.spells.cooldown_left(body.caster.number, at) > 0.0:
			return i
		_tick(body)
	return -1


func test_it_casts_at_its_resting_place_and_stays_while_the_beams_turn() -> void:
	var body: Actor = _enemy([[TURNING, 8.0]], _with(_profile(), _there(4.0, 4.0)))
	check(_until_cast(body, 0) >= 0, "it casts")
	for i in 60:
		if not fx.spells.in_hand(body.caster.number):
			_tick(body)
	check(body.place().distance_to(REST) <= AIStation.THERE + 2.0, "at its resting place: %s" % body.place())
	check(fx.spells.in_hand(body.caster.number), "its beams are out")
	_stand(Vector2(60.0, 60.0), Vector2(80.0, 60.0))
	var held: int = 0
	while fx.spells.in_hand(body.caster.number) and held < 600:
		_tick(body)
		held += 1
		check(body.place().distance_to(REST) <= AIStation.THERE + 2.0, "it stays under its beams")
	check(held > 30 and held < 600, "for as long as they last: %d ticks" % held)


func test_it_is_back_as_the_next_attack_is_due() -> void:
	var profile: AIProfile = _profile()
	profile.press_on = 1.0
	_stand(Vector2(240.0, 60.0), Vector2(240.0, 50.0))
	var body: Actor = _enemy([[TURNING, 5.0], [[&"bolt"], 0.4]], _with(profile, _there(4.0, 4.0)))
	var brain: AIBrain = Fixture.ai(body).brain
	check(_until_cast(body, 0) >= 0, "it casts")
	var farthest: float = 0.0
	for i in 900:
		_tick(body)
		if brain.state != AIBrain.State.ATTACK:
			farthest = maxf(farthest, body.place().distance_to(REST))
		if brain.attack_due > 4.0 and brain.clock >= brain.attack_due - STEP:
			break
	check(farthest > 60.0, "it went off after its foe: %s px" % farthest)
	check(body.place().distance_to(REST) <= 12.0, "and is back in time: %s" % body.place())


func test_it_casts_there_however_far_its_foe_stands() -> void:
	_stand(Vector2(470.0, 10.0), Vector2(470.0, 20.0))
	fx.projectiles.set_walls([Rect2(300.0, 60.0, 16.0, 200.0)] as Array[Rect2])
	var body: Actor = _enemy([[[&"slow", &"slow", &"orbit", &"beam"], 8.0]], _with(_profile(), _there(4.0, 4.0)), REST)
	check(_until_cast(body, 0) >= 0, "a pattern for the whole room")


func test_with_nobody_able_to_stand_there_it_casts_from_anywhere() -> void:
	fx.projectiles.set_walls([Rect2(200.0, 200.0, 80.0, 80.0)] as Array[Rect2])
	var body: Actor = _enemy([[TURNING, 8.0]], _with(_profile(), _there(4.0, 4.0)))
	check(_until_cast(body, 0) >= 0, "never stuck for want of its place")


## A player's rune on its place keeps it off the spot, not from its pattern.
func test_a_rune_on_its_place_does_not_silence_it() -> void:
	var slot: int = fx.projectiles.spawn(fx.players[0].id, REST, Vector2.ZERO, 60.0, 18.0, Manager.ACTOR_LAYERS, 1 << 30, 0, Manager.MOTION_STILL)
	fx.projectiles.mark_hazard(slot)
	var body: Actor = _enemy([[TURNING, 8.0]], _with(_profile(), _there(4.0, 4.0)))
	_tick(body)
	check(Fixture.ai(body).brain.kept_off(REST), "a rune lies there")
	check(_until_cast(body, 0) >= 0, "it casts beside it")
	check(body.place().distance_to(REST) <= AIStation.BESIDE, "beside it, not from where it was: %s" % body.place())


## Whatever keeps it off its place for good (here it can't walk at all), it is never silent for good.
func test_kept_off_its_place_for_long_it_casts_from_where_it_is() -> void:
	var body: Actor = _enemy([[TURNING, 8.0]], _with(_profile(), _there(4.0, 4.0)))
	body.mover.speed = 0.0
	check_equal(_until_cast(body, 0, floori(AIStation.GIVES_UP / STEP) - 5), -1, "it tries first")
	check(_until_cast(body, 0, 200) >= 0, "then casts")


func test_nobody_stays_farther_below_it_than_its_profile_lets() -> void:
	var profile: AIProfile = _profile()
	profile.rest_at = Vector2(-1.0, -1.0)
	profile.most_below = 64.0
	profile.press_on = 1.0
	_stand(Vector2(120.0, 40.0), Vector2(300.0, 200.0))
	var body: Actor = _enemy([[[&"bolt"], 0.3]], profile, Vector2(100.0, 80.0))
	for i in 150:
		_tick(body)
	check(absf(200.0 - body.place().y - 64.0) <= 5.0, "it came down to them, no farther: %s" % body.place())
	_stand(Vector2(120.0, 20.0), Vector2(300.0, 180.0))
	for i in 150:
		_tick(body)
		check(180.0 - body.place().y <= 66.0, "and goes up only as far: %s" % body.place())
	check(body.place().y < 125.0, "though it does go up")
	check_equal(AIStation.lowest_wizard(body), 180.0, "the lowest of its room")
	fx.players[1].room = 7
	check_equal(AIStation.lowest_wizard(body), 20.0, "one in another room is not asked")


func test_it_can_hold_its_fire_and_rest() -> void:
	var profile: AIProfile = _profile()
	profile.rests = true
	profile.holds_fire = true
	var body: Actor = _enemy([[[&"bolt"], 0.3]], profile)
	check_equal(_until_cast(body, 0, 240), -1, "it casts nothing")
	check(body.place().distance_to(REST) <= AIStation.THERE + 2.0, "it went to its place: %s" % body.place())


func test_a_relic_takes_it_to_its_resting_place_when_that_is_due() -> void:
	var profile: AIProfile = _profile()
	profile.rests = true
	var plan := RelicPlan.new()
	plan.relic = &"glimmer_cape"
	plan.every = 0.2
	profile.relic_plans = [plan] as Array[RelicPlan]
	var body: Actor = _enemy([[[&"bolt"], 9.0]], profile, Vector2(150.0, 150.0), [&"glimmer_cape"] as Array[StringName])
	body.mover.speed = 1.0
	_stand(Vector2(60.0, 60.0), Vector2(80.0, 60.0))
	var gone: bool = false
	for i in 300:
		_tick(body)
		gone = gone or body.is_gone()
	check(gone, "it used it")
	check(body.place().distance_to(REST) <= 6.0, "and came back there: %s" % body.place())


func test_who_holds_a_body_is_aimed_at_before_it() -> void:
	var held: Actor = _enemy([], _profile(), Vector2(200.0, 160.0))
	var holder: Actor = _enemy([], _profile(), Vector2(200.0, 280.0))
	fx.combat.step(STEP)
	check(AIBrain.nearest_foe(fx.players[0]) == held, "the nearest")
	held.health.hold(true)
	check(AIBrain.nearest_foe(fx.players[0]) == holder, "but not while it can't be hurt")
	holder.queue_free()
	root.remove_child(holder)
	fx.enemies.erase(holder)
	check(AIBrain.nearest_foe(fx.players[0]) == held, "with nobody else, it")


## Two bodies to look past nearer than the one to hit (a held one and another, or a totem).
func test_two_held_bodies_are_both_looked_past() -> void:
	for at: Vector2 in [Vector2(200.0, 130.0), Vector2(200.0, 160.0)]:
		_enemy([], _profile(), at).health.hold(true)
	var holder: Actor = _enemy([], _profile(), Vector2(200.0, 280.0))
	fx.combat.step(STEP)
	var lures := own(Fixture.EntitiesScript.new()) as Fixture.EntitiesScript
	lures.projectiles = fx.projectiles
	check(AIBrain.nearest_foe(fx.players[0], lures) == holder, "their holder")


func test_a_tall_one_keeps_below_them() -> void:
	var profile: AIProfile = _profile()
	profile.rest_at = Vector2(-1.0, -1.0)
	profile.most_below = -30.0
	profile.press_on = 1.0
	_stand(Vector2(120.0, 60.0), Vector2(300.0, 100.0))
	var body: Actor = _enemy([[[&"bolt"], 0.3]], profile, Vector2(100.0, 80.0))
	for i in 150:
		_tick(body)
	check(absf(body.place().y - 130.0) <= 5.0, "it stands 30 px below the lowest of them: %s" % body.place())


func test_one_stays_in_its_part_of_the_room() -> void:
	var profile: AIProfile = _profile()
	profile.rest_at = Vector2(-1.0, -1.0)
	profile.press_on = 1.0
	profile.stays_in = Rect2(0.25, 0.25, 0.25, 0.5)
	_stand(Vector2(440.0, 300.0), Vector2(450.0, 300.0))
	var body: Actor = _enemy([[[&"bolt"], 0.3]], profile, Vector2(40.0, 100.0))
	for i in 300:
		_tick(body)
	check(Rect2(120.0, 80.0, 120.0, 160.0).grow(4.0).has_point(body.place()), "thrown out, it comes back in, and follows nobody out: %s" % body.place())
	check(body.place().x > 200.0, "though it goes as far as it may")


## Whoever stood south of all it may walk on held it still: it pushed south against its edge.
func test_a_tall_one_at_the_edge_of_its_part_still_follows_along_it() -> void:
	var profile: AIProfile = _profile()
	profile.rest_at = Vector2(-1.0, -1.0)
	profile.most_below = -24.0
	profile.press_on = 1.0
	profile.stays_in = Rect2(0.2, 0.25, 0.6, 0.25)
	_stand(Vector2(120.0, 280.0), Vector2(120.0, 280.0))
	var body: Actor = _enemy([[[&"bolt"], 0.3]], profile, Vector2(340.0, 158.0))
	for i in 300:
		_tick(body)
	check(body.place().x < 200.0, "it walks to them along its edge: %s" % body.place())
	check(body.place().y < 166.0, "and not over it")


func test_one_left_open_stands_still_for_whoever_steps_up() -> void:
	var profile: AIProfile = _profile()
	profile.rest_at = Vector2(-1.0, -1.0)
	profile.most_below = -24.0
	profile.stays_in = Rect2(0.1, 0.1, 0.8, 0.8)
	_stand(Vector2(200.0, 60.0), Vector2(200.0, 60.0))
	var plan := AttackPlan.new()
	plan.staffs = PackedInt32Array([0])
	plan.opening = AttackOpening.new()
	plan.opening.cue = &"proud"
	plan.opening.seconds = 2.0
	var body: Actor = _enemy([[[&"bolt"], 0.3]], _with(profile, plan), Vector2(200.0, 100.0))
	var brain: AIBrain = Fixture.ai(body).brain
	for i in 600:
		_tick(body)
		if brain.state == AIBrain.State.OPEN:
			break
	check_equal(brain.state, AIBrain.State.OPEN, "open")
	for i in 5:
		_tick(body)
	var from: Vector2 = body.place()
	_stand(from + Vector2(30.0, 20.0), from + Vector2(30.0, 20.0))
	for i in 20:
		_tick(body)
	check_equal(brain.state, AIBrain.State.OPEN, "still open")
	check(body.place().distance_to(from) < 1.0, "it stands, though they came below it: %s, was %s" % [body.place(), from])


func test_a_profile_says_what_is_wrong_with_its_places() -> void:
	var profile := AIProfile.new()
	profile.stays_in = Rect2(0.5, 0.5, 0.6, 0.2)
	check_equal(profile.place_problems(50.0).size(), 1, "a part that is not all in its room")
	profile.stays_in = Rect2()
	profile.rests = true
	profile.most_below = INF
	check_equal(profile.place_problems(50.0).size(), 2, "no such limit, a rest with no place: %s" % profile.place_problems(50.0))
	profile.most_below = 0.0
	profile.rest_at = Vector2(0.5, 1.5)
	check_equal(profile.place_problems(50.0).size(), 1, "a place outside its room")
	profile.rest_at = Vector2(0.5, 0.5)
	check_equal(profile.place_problems(50.0).size(), 0, "sound")
	check_equal(profile.place_problems(0.0).size(), 1, "a body that never walks there")


## A blow it stands through (`AttackPlan.rooted`): its place in its room walks it on only once that is over.
func test_a_rooted_attack_stands_where_it_began() -> void:
	for rooted: bool in [false, true]:
		var profile: AIProfile = _profile()
		profile.rest_at = Vector2.ZERO
		profile.most_below = -24.0
		var plan: AttackPlan = _there(1.0, 0.1)
		plan.at_rest = false
		plan.rooted = rooted
		var enemy: Actor = _enemy([[[&"bolt"], 0.1]], _with(profile, plan), Vector2(200.0, 60.0))
		var brain: AIBrain = Fixture.ai(enemy).brain
		var moved: float = 0.0
		var attacked: int = 0
		for n in 120:
			var from: Vector2 = enemy.place()
			var attacks: bool = brain.state == AIBrain.State.ATTACK
			fx.run(enemy, 1)
			if attacks and brain.state == AIBrain.State.ATTACK:
				attacked += 1
				moved += enemy.place().distance_to(from)
		check(attacked > 20, "it attacks (%d steps)" % attacked)
		check((moved < 1.0) == rooted, "rooted %s: it walked %.1f px in its attacks" % [rooted, moved])
