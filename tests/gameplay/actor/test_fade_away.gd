extends "res://tests/support/suite.gd"
## An enemy that vanishes and appears elsewhere (graveyard GY13; the owner, 2026-12-22: by the relic a
## player uses, `VanishUse`, `FadeAway`), a small enemy made here in a small world: its stages and their
## times, where its AI comes back (`AILanding`: never near a wizard, in a wall, a hole, a prop or the
## void, for 1 to 4 players, and only as far as its glow goes), that nothing reaches it while it is gone,
## and what becomes of its casts, the statuses on it, a homing shot after it and a possessor aboard.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ROOM := Rect2(0.0, 0.0, 480.0, 320.0)
const START := Vector2(80.0, 80.0)
const STEP: float = Fixture.STEP
const GLIMMER: StringName = &"glimmer_cape"
const RECHARGE: float = 12.0

var fx: Fixture


func before_each() -> void:
	_world(1)


func after_each() -> void:
	fx.free_all()


func _world(players: int) -> void:
	if fx != null:
		fx.free_all()
	fx = Fixture.new(root, players)
	fx.projectiles.set_bounds(ROOM)
	for i in players:
		fx.players[i].set_local_place(Vector2(240.0 + 20.0 * i, 160.0))
		fx.players[i].drive(null)


func _move() -> FadeMove:
	var move := FadeMove.new()
	move.out_seconds = 0.5
	move.glow_seconds = 0.75
	move.in_seconds = 0.25
	return move


func _plan(every: float = 1.0) -> RelicPlan:
	var plan := RelicPlan.new()
	plan.relic = GLIMMER
	plan.every = every
	plan.clearance = 100.0
	plan.quiet_seconds = 0.5
	return plan


func _enemy(plan: RelicPlan, cards: Array = [], at: Vector2 = START, hovers: bool = false) -> Actor:
	var data: EnemyBase = Fixture.staffed(cards)
	data.id = &"test_fader"
	data.relics = Array([GLIMMER, &"trailing_hem"] if hovers else [GLIMMER], TYPE_STRING_NAME, &"", null)
	data.max_health = 200.0
	data.contact_damage = 5
	data.profile = Fixture.exact().duplicate() as AIProfile
	data.profile.relic_plans = Array([plan] if plan != null else [], TYPE_OBJECT, &"Resource", RelicPlan)
	var body: Actor = fx.imp(at, data)
	# The fixture gives every AI its own profile: this one plays by its data's.
	Fixture.ai(body).profile = data.profile
	Fixture.ai(body).brain.profile = data.profile
	return body


## Its relic ready at once, as if it had recharged.
func _ready_again(body: Actor) -> void:
	body.inventory.set_recharges([[ItemKinds.bag_of(ItemKinds.RELIC), GLIMMER, 0.0, RECHARGE]])


func _tick(body: Actor, ticks: int = 1) -> void:
	for i in ticks:
		if is_instance_valid(body):
			body.tick_step(STEP)
		fx.combat.step(STEP)
		fx.projectiles.step(STEP)
		fx.spells.step(STEP)


func _until(body: Actor, stage: FadeAway.Stage, most: int = 200) -> int:
	for i in most:
		if body.fade.stage == stage:
			return i
		_tick(body)
	check(false, "it never reached the stage %s" % stage)
	return -1


## A body with nobody driving it.
func _still(cards: Array = [], hovers: bool = false) -> Actor:
	var body: Actor = _enemy(null, cards, START, hovers)
	body.drive(null)
	return body


func test_an_enemy_without_a_relic_has_no_part_of_it() -> void:
	var body: Actor = fx.imp(START, Fixture.staffed([]))
	check(body.fade == null and not body.is_gone() and not body.holds_casts(), "nothing is added")


func test_its_stages_last_their_times() -> void:
	var body: Actor = _still()
	check(body.fade.start(_move()), "it starts")
	check_equal(body.fade.shown(), 1.0, "whole at first")
	_tick(body, 4)
	check_equal(body.fade.stage, FadeAway.Stage.OUT, "fading out")
	check_equal(body.fade.shown(), 0.5, "half gone at half its time")
	_tick(body, 4)
	check(body.is_gone(), "gone")
	_tick(body, 6)
	check_equal(body.fade.glow(), 0.5, "the glow half way")
	check(body.place().is_equal_approx(START), "steered by nobody it stays there")
	_tick(body, 6)
	check_equal(body.fade.stage, FadeAway.Stage.IN, "coming back")
	check(body.holds_casts(), "it still casts nothing")
	_tick(body, 4)
	check(not body.fade.is_fading() and body.fade.shown() == 1.0 and not body.holds_casts(), "whole again")


## The moments its data names are shown as it starts to go and as it comes back, once each.
func test_its_moments_are_shown() -> void:
	var body: Actor = _still()
	body.data.vanish_cue = &"test_go"
	body.data.appear_cue = &"test_come"
	var heard: Array[StringName] = []
	fx.bus.cue_shown.connect(func(_a: int, cue: StringName, _at: Vector2, _d: Vector2, _s: float, _t: Color, _l: int) -> void: heard.append(cue))
	body.fade.start(_move())
	check_equal(heard, [&"test_go"] as Array[StringName], "as it goes")
	_until(body, FadeAway.Stage.IN)
	_tick(body, 30)
	check_equal(heard, [&"test_go", &"test_come"] as Array[StringName], "as it comes back")


## Used by its AI as a player uses it: after its plan's wait, then as the relic has recharged (12 s), its
## glow going no faster than the relic's, to where nobody is near.
func test_its_ai_uses_the_relic_as_it_recharges() -> void:
	var body: Actor = _enemy(_plan(2.0))
	var first: int = _until(body, FadeAway.Stage.OUT)
	check(first >= 31, "it waits its plan's time first: %d ticks" % first)
	check(body.inventory.recharge_left(ItemKinds.bag_of(ItemKinds.RELIC), GLIMMER) > RECHARGE - 0.5, "the relic recharges as a player's does")
	_until(body, FadeAway.Stage.GONE)
	var from: Vector2 = body.place()
	var far: float = 0.0
	while body.is_gone():
		var was: Vector2 = body.place()
		_tick(body)
		far = maxf(far, was.distance_to(body.place()))
	check(far <= 220.0 * STEP + 0.01, "it goes as fast as the relic lets it: %s a step" % far)
	check(body.place().distance_to(from) >= AILanding.LEAST_WAY - 2.0, "elsewhere: %s from %s" % [body.place(), from])
	check(body.place().distance_to(fx.players[0].place()) >= 98.0, "far from the wizard")
	_until(body, FadeAway.Stage.NONE)
	var again: int = _until(body, FadeAway.Stage.OUT, 400)
	check(first + again > roundi((RECHARGE - 1.6) / STEP), "and again no sooner than it recharges: %d ticks" % again)


## Every place it picks is one it can stand on and gets to: what a steered glow could do.
func test_it_comes_back_far_from_every_wizard_on_clear_floor_within_reach() -> void:
	var wall := Rect2(200.0, 0.0, 32.0, 120.0)
	var hole := Rect2(0.0, 240.0, 160.0, 80.0)
	var stone := Rect2(120.0, 140.0, 60.0, 60.0)
	for count: int in [1, 2, 4]:
		for hovers: bool in [false, true]:
			_world(count)
			fx.projectiles.set_walls([wall] as Array[Rect2])
			fx.projectiles.set_holes([hole] as Array[Rect2])
			fx.projectiles.grid().set_footprint(200, stone.get_center(), stone.size, 0.0)
			for wizard: Actor in fx.players:
				wizard.set_local_place(Vector2(420.0, 60.0))
			fx.players[0].set_local_place(Vector2(200.0, 260.0))
			var body: Actor = _still([], hovers)
			var over: int = 0
			var spots: Dictionary = {}
			for n in 60:
				var at: Vector2 = AILanding.find(body, _plan(), 0.0, 220.0, 1.5, n / 60.0)
				if not at.is_finite():
					check(false, "a place is always found (%d players)" % count)
					break
				spots[at] = true
				check(at.distance_to(START) <= 220.0, "within reach: %s" % at)
				for wizard: Actor in fx.players:
					check(at.distance_to(wizard.place()) >= 100.0, "far from each of %d wizards: %s" % [count, at])
				check(not fx.projectiles.grid().circle_blocked(at, body.wall_radius(), true, false, hovers), "clear floor (hovers %s): %s" % [hovers, at])
				check(at.x < wall.position.x or at.y > 120.0, "never through the wall: %s" % at)
				over += int(stone.has_point(at) or hole.has_point(at))
			check(spots.size() > 8, "all over the room: %d spots" % spots.size())
			check((over > 0) == hovers, "over a prop or a pit only when it hovers: %d" % over)


func test_nobody_is_farther_below_it_than_its_profile_lets() -> void:
	fx.players[0].set_local_place(Vector2(240.0, 240.0))
	var body: Actor = _still()
	var plan: RelicPlan = _plan()
	var found: int = 0
	for n in 40:
		var at: Vector2 = AILanding.find(body, plan, 64.0, 220.0, 1.5, n / 40.0)
		if at.is_finite():
			found += 1
			check(at.y >= 176.0, "at most 64 above the wizard: %s" % at)
	check_equal(found, 40, "and it finds them all")


## A hover that would run out before it is back holds up no landing over a pit.
func test_a_hover_too_short_lands_on_ground() -> void:
	fx.projectiles.set_holes([Rect2(100.0, 0.0, 380.0, 320.0)] as Array[Rect2])
	fx.players[0].set_local_place(Vector2(460.0, 300.0))
	var body: Actor = _still()
	body.mover.hover_for(2.0)
	for n in 20:
		var at: Vector2 = AILanding.find(body, _plan(), 0.0, 220.0, 1.5, n / 20.0)
		check(not at.is_finite() or not fx.projectiles.is_hole(at), "on ground: %s" % at)
	body.mover.hover_for(6.0)
	var over: int = 0
	for n in 20:
		over += int(fx.projectiles.is_hole(AILanding.find(body, _plan(), 0.0, 220.0, 1.5, n / 20.0)))
	check(over > 0, "one long enough does")


func test_a_body_led_on_a_circle_does_not_start_one() -> void:
	var body: Actor = _still()
	body.mover.glide_to(START + Vector2(40.0, 0.0), 100.0)
	check(not body.fade.start(_move()), "it keeps its place on the circle")
	body.mover.glide_off()
	check(body.fade.start(_move()), "its own again, it may")


func test_it_finds_the_one_place_there_is() -> void:
	# A room of walls but for where it stands and a pocket beside it, far from the wizard.
	fx.projectiles.set_walls([Rect2(0.0, 112.0, 480.0, 208.0), Rect2(0.0, 0.0, 480.0, 48.0), Rect2(288.0, 0.0, 192.0, 320.0)] as Array[Rect2])
	fx.players[0].set_local_place(Vector2(110.0, 80.0))
	var body: Actor = _still()
	for n in 20:
		var at: Vector2 = AILanding.find(body, _plan(), 0.0, 220.0, 1.5, n / 20.0)
		check(Rect2(210.0, 48.0, 78.0, 64.0).has_point(at), "the pocket: %s" % at)


func test_with_no_place_it_stays_put() -> void:
	var plan: RelicPlan = _plan(0.5)
	plan.clearance = 2000.0
	var body: Actor = _enemy(plan)
	_tick(body, 60)
	check(not body.fade.is_fading() and body.inventory.recharge_left(ItemKinds.bag_of(ItemKinds.RELIC), GLIMMER) == 0.0, "it uses nothing")
	# The last place goes while it fades out: it comes back where it was.
	plan.clearance = 0.0
	_until(body, FadeAway.Stage.OUT)
	var from: Vector2 = body.place()
	plan.clearance = 2000.0
	_until(body, FadeAway.Stage.GONE)
	_until(body, FadeAway.Stage.IN)
	check(body.place().distance_to(from) < 8.0, "where it stood: %s, %s" % [body.place(), from])
	check(not body.is_out_of_reach(), "and in reach")


## Its brain keeps no place from an earlier vanish: one begun by another driver, and left to it half way,
## stays where it was left.
func test_a_vanish_it_did_not_begin_is_not_steered_to_an_old_place() -> void:
	var body: Actor = _enemy(_plan(1.0))
	_until(body, FadeAway.Stage.GONE)
	_until(body, FadeAway.Stage.NONE)
	body.set_place(START)
	body.drive(null)
	check(body.fade.start(_move()), "another begins one")
	_tick(body, 9)
	body.release()
	var from: Vector2 = body.place()
	check(body.is_gone() and body.controller == body.home_controller, "its brain is back in the middle")
	_tick(body, 6)
	check(body.place().distance_to(from) < 1.0, "it stays: %s, %s" % [from, body.place()])


func test_nothing_reaches_it_while_it_is_gone() -> void:
	var body: Actor = _still()
	body.fade.start(_move())
	_tick(body, 2)
	check(fx.combat.hit(0, body, 3.0), "fading out it is still hit")
	_until(body, FadeAway.Stage.GONE)
	var before: float = body.health.health
	check(not fx.combat.hit(0, body, 3.0), "gone it is not")
	check_equal(body.health.health, before, "its health stands")
	check(fx.projectiles.target_owner_of(body) < 0, "it is no target")
	check(not AIBrain.can_target(body), "nor an AI's")
	check(fx.actors.in_air(body.id), "its row says so")
	# A wizard on the glow is not touched; once it is back, it is.
	fx.players[0].set_local_place(body.place())
	var health: float = fx.players[0].health.health
	while body.is_gone():
		check_equal(fx.players[0].health.health, health, "it touches nobody")
		_tick(body)
	_tick(body, 2)
	check(fx.players[0].health.health < health, "back, it touches")
	check(AIBrain.can_target(body) and fx.combat.hit(0, body, 3.0), "and is hit from the first of its fade in")


func test_a_status_on_it_stands_still_while_it_is_gone() -> void:
	var body: Actor = _still()
	body.fade.start(_move())
	_until(body, FadeAway.Stage.GONE)
	body.fade.drop()
	fx.combat.apply_status(0, body, &"burn", 4.0, 8.0)
	body.fade.start(_move())
	_until(body, FadeAway.Stage.GONE)
	_tick(body)
	var left: float = fx.combat.status_left(body, &"burn")
	var health: float = body.health.health
	check(left > 0.0, "it still burns")
	_tick(body, 8)
	check(body.is_gone(), "still gone")
	check_equal(fx.combat.status_left(body, &"burn"), left, "the burn's time stands")
	check_equal(body.health.health, health, "and takes nothing")
	fx.combat.apply_status(0, body, &"chill", 4.0, 0.5)
	check_equal(fx.combat.status_left(body, &"chill"), 0.0, "nothing new lands on it")
	_until(body, FadeAway.Stage.NONE)
	_tick(body, 8)
	check(fx.combat.status_left(body, &"burn") < left and body.health.health < health, "back, it burns on")


func test_a_freeze_holds_its_fading_out() -> void:
	var body: Actor = _still()
	body.fade.start(_move())
	for i in 3:
		fx.combat.apply_status(0, body, &"chill", 3.0, 50.0)
	check(fx.combat.status_left(body, &"freeze") > 0.0, "three chills freeze it")
	var shown: float = body.fade.shown()
	_tick(body, 4)
	check_equal(body.fade.shown(), shown, "it stands as it is")
	_until(body, FadeAway.Stage.GONE)


func test_a_homing_shot_loses_it() -> void:
	var body: Actor = _still()
	fx.projectiles.step(STEP)
	var found: Node2D = fx.projectiles.nearest_target(START, 60.0, 0xffffffff, null, null, ActorsScript.TEAM_WIZARDS)
	check_equal(found, body, "it is what a homing shot finds")
	body.fade.start(_move())
	_until(body, FadeAway.Stage.GONE)
	fx.projectiles.step(STEP)
	check(fx.projectiles.nearest_target(body.place(), 60.0, 0xffffffff, null, null, ActorsScript.TEAM_WIZARDS) != body, "gone, it finds it no more")


func test_it_casts_nothing_while_it_fades() -> void:
	var body: Actor = _still([["bolt"]])
	_tick(body)
	check(body.caster.cast_ready(1.0, 0), "it could cast")
	body.fade.start(_move())
	check(not body.caster.cast_ready(1.0, 0) and not body.caster.cast(0), "not as it fades")
	_until(body, FadeAway.Stage.NONE)
	check(body.caster.cast(0), "whole, it may")


func test_its_ai_fades_between_casts_never_in_one() -> void:
	var plan: RelicPlan = _plan(0.5)
	var body: Actor = _enemy(plan, [["bolt"]])
	fx.players[0].set_local_place(Vector2(200.0, 80.0))
	var casts: Array[int] = [0]
	body.caster.cast_done.connect(func(_at: int, _origin: Vector2, _direction: Vector2) -> void: casts[0] += 1)
	var fades: int = 0
	var was: FadeAway.Stage = FadeAway.Stage.NONE
	var back_at: int = -100
	for i in 600:
		_ready_again(body)
		var made: int = casts[0]
		_tick(body)
		if was != FadeAway.Stage.NONE and body.fade.stage == FadeAway.Stage.NONE:
			back_at = i
		if casts[0] > made:
			check(i - back_at >= 7, "it casts nothing just after one: %d ticks" % (i - back_at))
		if body.fade.stage == FadeAway.Stage.OUT and was != FadeAway.Stage.OUT:
			fades += 1
		if body.fade.is_fading():
			check(not body.caster.is_casting(), "no cast is under way")
		was = body.fade.stage
	check(fades >= 3, "it fades again and again: %d" % fades)
	check(casts[0] >= 3, "and casts in between: %d" % casts[0])


func test_a_live_beam_keeps_it_and_ends_quietly_as_it_begins_to_go() -> void:
	var body: Actor = _still([["beam"]])
	_tick(body)
	body.aim = Vector2.RIGHT
	check(body.caster.cast(0), "it casts a beam")
	for i in 40:
		if fx.spells.in_hand(body.id):
			break
		_tick(body)
	check(body.caster.is_casting() and fx.spells.in_hand(body.id), "a beam from its hand is a cast under way")
	# Its AI would not; a fade started all the same ends it at once, not once the body is gone.
	check(body.fade.start(_move()), "it fades")
	check_equal(body.fade.stage, FadeAway.Stage.OUT, "still there")
	check(not fx.spells.in_hand(body.id), "its beam is not")


## One that a cast still winding up lets out while it fades ends too.
func test_no_beam_burns_on_from_a_body_that_fades_out() -> void:
	var body: Actor = _still([["beam"]])
	_tick(body)
	body.aim = Vector2.RIGHT
	check(body.caster.cast(0) and body.caster.is_winding(0), "it winds up a beam")
	check(body.fade.start(_move()), "it fades")
	var burned: int = 0
	for i in 60:
		_tick(body)
		burned += 1 if fx.spells.in_hand(body.id) else 0
	check(burned <= 1, "none burns for more than the tick it left: %d" % burned)


func test_a_thrown_ring_and_a_burst_to_come_are_casts_under_way() -> void:
	for cards: Array in [["chakram"], ["hammer"], ["javelin"], ["burst", "bolt"], ["echo", "bolt"]]:
		_world(1)
		var body: Actor = _still([cards])
		_tick(body)
		body.aim = Vector2.RIGHT
		check(body.caster.cast(0), "%s: it casts" % [cards])
		var worked: int = 0
		for i in 60:
			_tick(body)
			if not body.caster.is_winding(0) and body.caster.is_casting():
				worked += 1
		check(worked >= 1, "%s: under way after its wind-up: %d ticks" % [cards, worked])
		check(not body.caster.is_casting(), "%s: and over in the end" % [cards])


func test_its_ai_fades_with_any_staff_that_works_from_its_hand() -> void:
	for cards: Array in [["chakram"], ["spray"], ["katana"], ["claws"]]:
		_world(1)
		fx.players[0].set_local_place(Vector2(150.0, 80.0))
		var body: Actor = _enemy(_plan(0.5), [cards])
		var fades: int = 0
		var was: FadeAway.Stage = FadeAway.Stage.NONE
		for i in 500:
			_ready_again(body)
			var casting: bool = body.caster.is_casting()
			_tick(body)
			if body.fade.stage == FadeAway.Stage.OUT and was != FadeAway.Stage.OUT:
				fades += 1
				check(not casting, "%s: never in a cast" % [cards])
			was = body.fade.stage
		check(fades >= 2, "%s: it fades all the same: %d" % [cards, fades])


func test_a_possession_goes_on_through_it() -> void:
	var body: Actor = _enemy(_plan())
	var wizard: Actor = fx.players[0]
	wizard.drive(wizard.home_controller)
	check(body.fade.start(_move()), "it fades out")
	check(body.take_possession(wizard.id, 6.0) != null, "it can be possessed as it fades")
	_until(body, FadeAway.Stage.GONE)
	check(body.possessed_by != null, "its possessor is still aboard while it is gone")
	_until(body, FadeAway.Stage.NONE)
	check(body.possessed_by != null and body.controller == wizard.home_controller, "and drives it after")
	_tick(body, 40)
	check(not body.fade.is_fading(), "it starts none itself")


func test_a_gone_body_cannot_be_possessed() -> void:
	var body: Actor = _still()
	fx.players[0].drive(fx.players[0].home_controller)
	body.fade.start(_move())
	_until(body, FadeAway.Stage.GONE)
	check(body.take_possession(fx.players[0].id, 6.0) == null, "nobody takes it")


func test_a_phase_calls_off_a_fade_that_has_not_gone_and_waits_for_one_that_has() -> void:
	var data: EnemyBase = Fixture.staffed([])
	data.max_health = 100.0
	data.profile = Fixture.exact()
	var phase := EnemyPhase.new()
	phase.health_below = 0.5
	data.relics = [GLIMMER] as Array[StringName]
	data.phases = [phase] as Array[EnemyPhase]
	var body: Actor = fx.imp(START, data)
	body.drive(null)
	body.fade.start(_move())
	_tick(body, 2)
	fx.combat.hit(0, body, 60.0)
	var shown: float = body.fade.shown()
	body.phases.step(0.0)
	check_equal(body.phases.current, 0, "the phase began")
	check_equal(body.fade.stage, FadeAway.Stage.IN, "and called the fade off")
	check(absf(body.fade.shown() - shown) < 0.001, "it shows again from as far as it had faded")
	_until(body, FadeAway.Stage.NONE)
	check(body.place().is_equal_approx(START), "it stayed")
	body.phases.current = -1
	body.phases.step(0.0)
	body.phases.current = -1
	body.health.health = 100.0
	body.fade.start(_move())
	_until(body, FadeAway.Stage.GONE)
	body.health.health = 10.0
	_tick(body, 3)
	check_equal(body.phases.current, -1, "none begins while it is gone")
	_until(body, FadeAway.Stage.IN)
	_tick(body)
	check_equal(body.phases.current, 0, "it does as it comes back")


func test_bad_numbers_are_told() -> void:
	var data: EnemyBase = Fixture.staffed([])
	data.profile = AIProfile.new()
	data.relics = [GLIMMER] as Array[StringName]
	var fine: int = data.problems().size()
	data.profile.relic_plans = [_plan()] as Array[RelicPlan]
	check_equal(data.problems().size(), fine, "a sound plan")
	data.profile.relic_plans[0].clearance = -1.0
	data.relics = [] as Array[StringName]
	check_equal(data.problems().size(), fine + 2, "a relic it does not wear and a distance below 0: %s" % data.problems())
	var move: FadeMove = _move()
	check_equal(move.problems(), PackedStringArray(), "sound numbers")
	move.glow_seconds = 0.0
	move.steer_speed = 0.0
	check_equal(move.problems().size(), 2, "a glow of no time that nobody could steer")
