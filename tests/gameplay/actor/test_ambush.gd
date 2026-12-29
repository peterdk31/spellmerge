extends "res://tests/support/suite.gd"
## Lying in wait for a foot (`LieInWait`, `Ambush`; docs/milestones/mini-bosses.md, the Rake): shots pass over the body
## while it lies and what strikes along the floor reaches it, any weight on it springs its blow, who stays is thrown
## back over it, a miss dazes it, nobody's foot has it get up again, and it falls toward who trod on it least.

const StaffKit := preload("res://tests/support/staff_kit.gd")
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const STEP: float = 1.0 / 60.0
const START := Vector2(320.0, 240.0)
const WAYS: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(0.8, 0.6), Vector2(-0.6, 0.8)]

var fx: Fixture
var lie: LieInWait


func before_each() -> void:
	_world(1)


func after_each() -> void:
	fx.free_all()


func _world(players: int) -> void:
	fx = Fixture.new(root, players)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 480.0))
	lie = LieInWait.new()
	lie.most_seconds = 2.0
	lie.miss_takes = 1.5


## A body that does nothing but lie in wait; `far`: the cards it casts meanwhile at who stays away (none: nothing).
func _waiter(far: Array[StringName] = []) -> Actor:
	var plan := AttackPlan.new()
	plan.staffs = PackedInt32Array([0])
	plan.once = true
	plan.lies = lie
	plan.seconds = 1.0
	plan.pause = 0.5
	var profile: AIProfile = Fixture.exact().duplicate() as AIProfile
	profile.rest_scale = 0.0
	profile.attack_plans = [plan] as Array[AttackPlan]
	var data: EnemyBase = Fixture.staffed([])
	data.staffs.append(Fixture.staff_entry([&"heavy", &"bigger", &"bigger", &"bigger", &"hammer"] as Array[StringName], 1000.0, 1000.0, 1.0, 0.7))
	data.staffs[0].staff.strikes_along = true
	data.staffs[0].staff.flings_over = true
	if not far.is_empty():
		data.staffs.append(Fixture.staff_entry(far, 1000.0, 1000.0, 0.1, 0.3))
		data.staffs[1].staff.spares_own = true
		plan.staffs = PackedInt32Array([0, 1])
	data.contact_damage = 0
	data.move_speed = 40.0
	data.max_health = 1000.0
	data.profile = profile
	check_equal(data.problems(), PackedStringArray(), "sound data")
	var body: Actor = fx.imp(START, data)
	Fixture.ai(body).brain.profile = profile
	AIAttackPlans.restart(Fixture.ai(body).brain)
	return body


func _run(seconds: float, until: Callable = Callable()) -> bool:
	for i in roundi(seconds / STEP):
		for body: Actor in fx.enemies + fx.players:
			body.tick_step(STEP)
		fx.combat.step(STEP)
		fx.projectiles.step(STEP)
		fx.spells.step(STEP)
		if until.is_valid() and until.call():
			return true
	return false


func _until(body: Actor, stage: Ambush.Stage, seconds: float = 4.0) -> bool:
	return _run(seconds, func() -> bool: return body.ambush.stage == stage)


func test_it_lies_out_of_reach_and_gets_up_again() -> void:
	var body: Actor = _waiter()
	fx.players[0].set_place(START + Vector2(160.0, 0.0))
	var casts: Array[int] = [0]
	var count := func(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null, _e: Variant = null) -> void: casts[0] += 1
	body.caster.cast_done.connect(count)
	check(_until(body, Ambush.Stage.DOWN), "it falls")
	check(not fx.projectiles.lies_low(body), "and can be hit as it does")
	check(_until(body, Ambush.Stage.LIES), "it lies")
	check(fx.projectiles.lies_low(body), "and shots pass over it")
	check(body.ambush.way.dot(Vector2.RIGHT) > 0.95, "toward its target (%s)" % body.ambush.way)
	check(_until(body, Ambush.Stage.UP, 2.5), "nobody comes: it gets up")
	check(not fx.projectiles.lies_low(body), "and can be hit")
	check(_until(body, Ambush.Stage.NONE, 1.0) and casts[0] == 0, "having cast nothing (%d)" % casts[0])
	check(not fx.combat.own_dazed(body, body.id), "nor dazed")
	check(_until(body, Ambush.Stage.DOWN, 4.0), "then it lies down again")


func test_who_stays_on_it_is_thrown_over_its_foot() -> void:
	for way in WAYS:
		var body: Actor = _waiter()
		var wizard: Actor = fx.players[0]
		wizard.set_place(START + way * 160.0)
		check(_until(body, Ambush.Stage.LIES), "%s: it lies" % way)
		var foot: Vector2 = body.place()
		var lay: Vector2 = body.ambush.way
		wizard.set_place(foot + lay * 60.0)
		check(_until(body, Ambush.Stage.SPRUNG, 0.1), "%s: a foot on it springs it" % way)
		var health: float = wizard.health.health
		check(_until(body, Ambush.Stage.WHIPS, 1.2), "%s: it whips up" % way)
		_run(0.35)
		check(wizard.health.health < health, "%s: and strikes" % way)
		check((wizard.place() - foot).dot(lay) < 30.0, "%s: back over its foot (%.0f px along it)" % [way, (wizard.place() - foot).dot(lay)])
		check(not fx.combat.own_dazed(body, body.id), "%s: it is not dazed" % way)
		after_each()
		before_each()


func test_a_miss_dazes_it() -> void:
	var body: Actor = _waiter()
	var wizard: Actor = fx.players[0]
	wizard.set_place(START + Vector2(160.0, 0.0))
	check(_until(body, Ambush.Stage.LIES), "it lies")
	wizard.set_place(body.place() + body.ambush.way * 60.0)
	check(_until(body, Ambush.Stage.SPRUNG, 0.1), "trodden on")
	wizard.set_place(body.place() + body.ambush.way * 60.0 + body.ambush.way.orthogonal() * 70.0)
	var health: float = wizard.health.health
	check(_until(body, Ambush.Stage.NONE, 1.6), "it whips up all the same")
	check_equal(wizard.health.health, health, "past who stepped aside")
	check(fx.combat.own_dazed(body, body.id), "and stands dazed")
	_run(lie.miss_seconds - 0.2)
	check(fx.combat.own_dazed(body, body.id), "for as long as it says")
	_run(0.4)
	check(not fx.combat.own_dazed(body, body.id), "and no longer")


## With staffs after its blow in its attack: they are cast from its head at who stays away, again and again while it lies
## and no longer, and its own shots do not spring it.
func test_it_casts_at_who_stays_away_while_it_lies() -> void:
	var body: Actor = _waiter([&"bolt"] as Array[StringName])
	var wizard: Actor = fx.players[0]
	wizard.set_place(START + Vector2(0.0, 160.0))
	var stages: Array[Ambush.Stage] = []
	var off: Array[float] = []
	var hear := func(caster: int, hand: int, _card: StringName, origin: Vector2, way: Vector2, _s: float, _t: Color, _l: int, _tag: int, _cue: StringName, _c: Array[StringName], _ls: PackedFloat32Array) -> void:
		if caster == body.id and hand != body.ambush.blow:
			stages.append(body.ambush.stage)
			off.append(origin.distance_to(body.place() + body.ambush.way * body.ambush.lie.head_from))
			check(way.dot((wizard.place() - origin).normalized()) > 0.95, "at who stays away")
	fx.spells.events.cast_winding.connect(hear)
	check(_until(body, Ambush.Stage.LIES), "it lies")
	# (Round it once, so it is aimed anew each time.)
	_run(0.9)
	wizard.set_place(START + Vector2(-160.0, 60.0))
	check(_until(body, Ambush.Stage.UP), "nobody treads on it: it gets up")
	check(not body.caster.is_casting(), "and nothing winds up")
	_run(0.3)
	fx.spells.events.cast_winding.disconnect(hear)
	check(stages.size() >= 3 and stages.all(func(one: Ambush.Stage) -> bool: return one == Ambush.Stage.LIES), "cast as it lies: %s" % [stages])
	check(off.max() < 24.0, "from its head: %s" % [off])


## Only its blow is its blow: another staff of its own that casts on meanwhile does not end its wait for it, and a shot of
## its own that lands far away is nobody struck.
func test_only_its_blow_counts_as_its_blow() -> void:
	var body: Actor = _sprung()
	fx.spells.events.cast_left.emit(body.id, body.ambush.blow + 1)
	fx.spells.events.cast_interrupted.emit(body.id, body.ambush.blow + 1, 0)
	check_equal(body.ambush.stage, Ambush.Stage.SPRUNG, "another staff's cast is not its blow")
	fx.spells.events.hit_landed.emit(body.id, fx.players[0], 5.0, fx.players[0].place(), &"shot", 3, &"bolt")
	fx.spells.events.hit_landed.emit(body.id, fx.players[0], 5.0, fx.players[0].place(), &"status", -1, &"")
	check(not body.ambush.struck, "a shot or a status is not its blow")
	check(_until(body, Ambush.Stage.WHIPS, 1.0), "its own leaves")
	_run(0.6)
	check(fx.combat.own_dazed(body, body.id), "and, a miss, dazes it")


func test_only_a_foot_on_it_counts() -> void:
	lie.reach = 120.0
	check(lie.holds(Vector2(60.0, 9.0), Vector2.RIGHT) and not lie.holds(Vector2(60.0, 12.0), Vector2.RIGHT), "its shaft is thin")
	check(lie.holds(Vector2(100.0, 20.0), Vector2.RIGHT), "its head is wide")
	check(not lie.holds(Vector2(8.0, 0.0), Vector2.RIGHT) and not lie.holds(Vector2(121.0, 0.0), Vector2.RIGHT), "nothing at its foot or past it")
	check(not lie.holds(Vector2(-60.0, 0.0), Vector2.RIGHT), "nor behind it")


func test_it_lies_where_there_is_room() -> void:
	for pit: bool in [false, true]:
		var body: Actor = _waiter()
		var ahead := Rect2(START + Vector2(70.0, -30.0), Vector2(30.0, 60.0))
		if pit:
			fx.projectiles.grid().set_holes([ahead] as Array[Rect2])
		else:
			fx.projectiles.grid().add_wall(ahead)
		fx.players[0].set_place(START + Vector2(160.0, 0.0))
		check(_until(body, Ambush.Stage.LIES), "it lies")
		var free: bool = range(0, roundi(lie.reach), 4).all(func(along: int) -> bool: return not ahead.has_point(body.place() + body.ambush.way * along))
		check(free, "not across the %s (%s)" % ["pit" if pit else "wall", body.ambush.way])
		check(body.ambush.way.x > 0.3, "but as near to its target as there is room (%s)" % body.ambush.way)
		after_each()
		before_each()


## Shut in on every side it lies where there is most room, and what stands there takes room as a wall does (a hedge
## before the farthest wall; the Rake's lawn, 2026-12-26).
func test_shut_in_it_lies_away_from_what_stands_there() -> void:
	var body: Actor = _waiter()
	var grid: RoomGrid = fx.projectiles.grid()
	for wall: Rect2 in [Rect2(80, -200, 60, 400), Rect2(-120, -200, 60, 400), Rect2(-200, -120, 400, 60), Rect2(-200, 60, 400, 60)]:
		grid.add_wall(Rect2(START + wall.position, wall.size))
	grid.set_footprint(200, START + Vector2(40.0, 0.0), Vector2(16.0, 80.0), 0.0)
	fx.players[0].set_place(START + Vector2(70.0, 0.0))
	check(_until(body, Ambush.Stage.LIES), "it lies")
	check(grid.clear_run(body.place(), body.ambush.way, lie.reach) > 70.0, "not through what stands before the farthest wall (%s)" % body.ambush.way)


func test_it_creeps_after_its_target() -> void:
	lie.creeps = 30.0
	lie.turns = 40.0
	lie.most_seconds = 3.0
	var body: Actor = _waiter()
	fx.players[0].set_place(START + Vector2(200.0, 0.0))
	check(_until(body, Ambush.Stage.LIES), "it lies")
	var from: Vector2 = body.place()
	fx.players[0].set_place(from + Vector2(120.0, 150.0))
	_run(1.5)
	check((body.place() - from).length() > 20.0, "it drags itself on (%.0f px)" % (body.place() - from).length())
	check(body.ambush.way.y > 0.4, "and turns to them (%s)" % body.ambush.way)


## What flies passes over it; what strikes along the floor or comes down on it does not.
const OVER: Array[StringName] = [&"bolt", &"beam", &"atom", &"wisps"]
const REACHES: Array[StringName] = [&"katana", &"hammer", &"claws", &"whip", &"flail", &"scythe", &"javelin", &"chakram", &"spray", &"pulse", &"pool", &"rune", &"lob", &"thunderbolt", &"saw", &"black_hole", &"bell"]


## What a wizard's `card` cast at the lying body's head from `far` px beside it takes from it, and whether it sprang it.
func _struck_lying(card: StringName, far: float, cards: Array[StringName] = []) -> Array:
	lie.most_seconds = 8.0
	var body: Actor = _waiter()
	var wizard: Actor = fx.players[0]
	wizard.set_place(START + Vector2(160.0, 0.0))
	check(_until(body, Ambush.Stage.LIES), "%s: it lies" % card)
	var head: Vector2 = body.place() + body.ambush.way * lie.hit_at
	var from: Vector2 = head + Vector2(0.0, far)
	wizard.set_place(from)
	_run(STEP)
	var health: float = body.health.health
	cards = cards + ([card] as Array[StringName])
	StaffKit.build(fx.spells, wizard.id, 0, cards)
	# (A bell falls on its caster, but where one is told to come down elsewhere: a chained one, on the next foe.)
	if card == &"bell":
		fx.spells.set_strike_place(wizard.id, head)
	fx.spells.cast_staff(wizard.id, 0, from, Vector2.UP, 1000.0)
	var sprung: bool = false
	for i in roundi(3.0 / STEP):
		# (What its caster would tell each step: a cast that winds up leaves by it.)
		fx.spells.set_aim(wizard.id, from, Vector2.UP)
		fx.projectiles.set_anchor(wizard.id, from)
		body.tick_step(STEP)
		fx.combat.step(STEP)
		fx.projectiles.step(STEP)
		fx.spells.step(STEP)
		sprung = sprung or body.ambush.stage == Ambush.Stage.SPRUNG
		if body.ambush.stage == Ambush.Stage.WHIPS:
			break
	return [health - body.health.health, sprung]


func test_shots_fly_over_it_and_what_is_on_the_floor_reaches_it() -> void:
	for card in OVER:
		check_equal(_struck_lying(card, 60.0)[0], 0.0, "%s flies over it" % card)
		after_each()
		before_each()
	for card in REACHES:
		# (A lob comes down where it was thrown to, and a rune is laid at its caster's feet.)
		var best: float = 0.0
		for far: float in [40.0, 60.0, 120.0]:
			best = maxf(best, _struck_lying(card, far)[0])
			after_each()
			before_each()
			if best > 0.0:
				break
		check(best > 0.0, "%s reaches it" % card)


func test_a_heavy_push_springs_it_and_a_light_one_does_not() -> void:
	for card: StringName in [&"hammer", &"bell", &"katana", &"claws"]:
		var sprung: bool = false
		for far: float in [40.0, 60.0, 120.0]:
			sprung = sprung or _struck_lying(card, far)[1]
			after_each()
			before_each()
		check_equal(sprung, card == &"hammer" or card == &"bell", "%s springs it" % card)


func test_a_summoned_thing_springs_it_too() -> void:
	var body: Actor = _waiter()
	fx.players[0].set_place(START + Vector2(160.0, 0.0))
	check(_until(body, Ambush.Stage.LIES), "it lies")
	var other: Actor = fx.imp(body.place() + body.ambush.way * 90.0)
	check(_until(body, Ambush.Stage.SPRUNG, 0.1), "whoever stands on it (%s)" % other.id)


func test_it_falls_toward_who_trod_on_it_least() -> void:
	after_each()
	_world(2)
	var body: Actor = _waiter()
	var near: Actor = fx.players[0]
	var far: Actor = fx.players[1]
	var place: Callable = func() -> void:
		near.set_place(body.place() + Vector2(150.0, 0.0))
		far.set_place(body.place() + Vector2(-200.0, 0.0))
	place.call()
	check(_until(body, Ambush.Stage.LIES), "it lies")
	check_equal(body.ambush.after, near.id, "nobody has yet: toward the nearest")
	near.set_place(body.place() + body.ambush.way * 90.0)
	check(_until(body, Ambush.Stage.SPRUNG, 0.1), "they tread on it")
	near.set_place(body.place() + Vector2(0.0, 150.0))
	place.call()
	check(_until(body, Ambush.Stage.DOWN, 8.0), "it falls again")
	check_equal(body.ambush.after, far.id, "toward the other")
	check(body.ambush.way.x < -0.9, "that way (%s)" % body.ambush.way)


func test_a_phase_calls_it_off() -> void:
	var body: Actor = _waiter()
	fx.players[0].set_place(START + Vector2(160.0, 0.0))
	check(_until(body, Ambush.Stage.LIES), "it lies")
	body.ambush.cancel()
	check(not fx.projectiles.lies_low(body) and body.ambush.stage == Ambush.Stage.UP, "it gets up")
	_run(1.0)
	check(not fx.combat.own_dazed(body, body.id) and body.ambush.stage != Ambush.Stage.WHIPS, "and strikes nobody")


## Trodden on, and whoever did it gone.
func _sprung() -> Actor:
	var body: Actor = _waiter()
	var wizard: Actor = fx.players[0]
	wizard.set_place(START + Vector2(160.0, 0.0))
	check(_until(body, Ambush.Stage.LIES), "it lies")
	wizard.set_place(body.place() + body.ambush.way * 60.0)
	check(_until(body, Ambush.Stage.SPRUNG, 0.1), "trodden on")
	wizard.set_place(body.place() + body.ambush.way.orthogonal() * 200.0)
	_run(0.3)
	check_equal(body.ambush.stage, Ambush.Stage.SPRUNG, "its blow winds up")
	return body


## What breaks off its blow has it get up, never whip up nor tremble for a miss it did not make.
func test_a_blow_broken_off_is_no_miss() -> void:
	var breaks: Dictionary[String, Callable] = {
		"a stagger": func(body: Actor) -> void: fx.spells.interrupt_winds(body.id),
		"a daze": func(body: Actor) -> void: fx.combat.daze(body, 0.4),
		"another driver": func(body: Actor) -> void:
			var home: ActorController = body.controller
			body.drive(null)
			body.drive(home),
	}
	for name: String in breaks:
		var body: Actor = _sprung()
		breaks[name].call(body)
		check(_until(body, Ambush.Stage.UP, 0.1), "%s: it gets up (%d)" % [name, body.ambush.stage])
		check(not fx.projectiles.lies_low(body), "%s: and can be hit" % name)
		_run(0.45)
		for i in 60:
			_run(STEP)
			if fx.combat.own_dazed(body, body.id) or body.ambush.stage == Ambush.Stage.WHIPS:
				check(false, "%s: no blow and no daze of its own after it" % name)
				break
		after_each()
		before_each()


func test_a_phase_as_it_whips_up_judges_nobody() -> void:
	var body: Actor = _sprung()
	check(_until(body, Ambush.Stage.WHIPS, 1.0), "it whips up")
	body.ambush.cancel()
	_run(0.6)
	check(not fx.combat.own_dazed(body, body.id), "called off, it is not dazed")


func test_it_does_not_wait_flat_for_a_blow_that_never_comes() -> void:
	var body: Actor = _sprung()
	fx.spells.cancel_winds(body.id)
	# (Nobody's thinking: its attack is over.)
	for i in ceili(Ambush.WAITS / STEP) + 1:
		body.ambush.step(STEP)
	check_equal(body.ambush.stage, Ambush.Stage.UP, "it gets up")


## Snapshotted as it lies and as its blow winds up, it plays on as it did.
func test_a_snapshot_of_it_lying_plays_on_the_same() -> void:
	for stage: Ambush.Stage in [Ambush.Stage.LIES, Ambush.Stage.SPRUNG]:
		var body: Actor = _waiter()
		var wizard: Actor = fx.players[0]
		wizard.set_place(START + Vector2(160.0, 0.0))
		check(_until(body, Ambush.Stage.LIES), "it lies")
		if stage == Ambush.Stage.SPRUNG:
			wizard.set_place(body.place() + body.ambush.way * 60.0)
			check(_until(body, stage, 0.1), "trodden on")
		var world := {"body": body, "wizard": wizard}
		var taken := Snapshot.take(fx.areas(world))
		_run(1.0)
		var after: Array = [body.ambush.stage, body.ambush.age, wizard.health.health, wizard.place()]
		check_equal(taken.restore(fx.areas(world)), PackedStringArray(), "restored")
		check_equal(body.ambush.stage, stage, "as it was")
		check(fx.projectiles.lies_low(body), "still low on the floor")
		_run(1.0)
		check_equal([body.ambush.stage, body.ambush.age, wizard.health.health, wizard.place()], after, "and the same comes of it")
		after_each()
		before_each()


func test_it_keeps_an_eye_on_who_comes_near() -> void:
	lie.peeks_at = 60.0
	var body: Actor = _waiter()
	var wizard: Actor = fx.players[0]
	wizard.set_place(START + Vector2(160.0, 0.0))
	check(_until(body, Ambush.Stage.LIES), "it lies")
	var head: Vector2 = body.place() + body.ambush.way * lie.head_from
	wizard.set_place(head + Vector2(0.0, 90.0))
	check(not body.ambush.is_neared(), "nobody is near its head")
	wizard.set_place(head + Vector2(0.0, 50.0))
	check(body.ambush.is_neared(), "somebody is")
	var pose := LyingPose.new()
	for i in 120:
		pose.step(Ambush.Stage.LIES, 0.5, 0.0, Vector2.RIGHT, false, i >= 60, 1.0 / 60.0)
		if i == 59:
			check(pose.shut > 0.99 and pose.peek == 0.0, "both its eyes are shut")
	check(pose.shut > 0.99 and pose.peek > 0.99, "one of them opens")


func test_grass_stirred_again_and_again_never_jumps() -> void:
	var grass := own(LyingPart.new()) as LyingPart
	grass.texture = PlaceholderTexture2D.new()
	root.add_child(grass)
	var body := BodyPose.new()
	body.lying = LyingPose.new()
	body.lying.flat = 1.0
	var was: float = 0.0
	var most: float = 0.0
	for i in 90:
		body.time = i / 60.0
		if i % 7 == 0 and i < 60:
			grass.stir(grass.global_position)
		grass.show_pose(body)
		check(absf(grass.global_rotation - was) < 0.3, "from %.2f to %.2f in a frame" % [was, grass.global_rotation])
		was = grass.global_rotation
		most = maxf(most, absf(was))
	check(most > 0.2, "it sways")
	check_equal(was, 0.0, "and stands still again")


func test_unsound_numbers_are_named() -> void:
	check_equal(lie.problems(), PackedStringArray(), "the default is sound")
	lie.turns = 10.0
	lie.head_from = 500.0
	check_equal(lie.problems().size(), 2, "%s" % [lie.problems()])


## Down, its head slaps onto the lawn and its middle springs up off it, but nothing of it swings on through the floor;
## whipped over, it goes heavily over once, comes back and stands, with no wagging.
func test_it_lands_on_the_floor_and_whips_over_once() -> void:
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT]:
		var pose := LyingPose.new()
		var delta: float = 1.0 / 60.0
		var side: float = way.x
		var most: float = 0.0
		var bent: float = 0.0
		for i in 96:
			var down: bool = i < 36
			pose.step(Ambush.Stage.DOWN if down else Ambush.Stage.LIES, (i + 1) / 36.0 if down else 1.0, 0.0, way, false, false, delta)
			most = maxf(most, absf(pose.bent - bent))
			bent = pose.bent
			check(pose.turn * side < 91.0, "it does not go through the floor (%.0f degrees)" % pose.turn)
			check(i < 32 or pose.bent * side > -1.0, "its head lies on the floor (%.0f degrees bent)" % pose.bent)
			check(i < 80 or absf(pose.bent) < 0.3, "it lies still, and does not twitch (%.1f degrees)" % pose.bent)
		check(most < 25.0, "it does not land in a jump (bent by %.0f degrees in one frame)" % most)
		for i in 60:
			pose.step(Ambush.Stage.SPRUNG, (i + 1) / 60.0, (i + 1) / 60.0, way, false, false, delta)
		var over: float = 0.0
		var back: float = 0.0
		for i in 90:
			pose.step(Ambush.Stage.WHIPS, 0.0, 0.0, way, false, false, delta)
			over = maxf(over, pose.rise - 90.0)
			if over > 20.0:
				back = maxf(back, 90.0 - pose.rise)
		check(over > 30.0 and over < 60.0, "over its foot (%.0f degrees)" % over)
		check(back < 6.0, "it comes back to stand, and does not swing to the other side (%.0f degrees)" % back)


func test_drawn_it_never_jumps() -> void:
	for way in WAYS:
		var pose := LyingPose.new()
		var delta: float = 1.0 / 120.0
		var stages: Array[Array] = [[Ambush.Stage.DOWN, 0.6], [Ambush.Stage.LIES, 0.5], [Ambush.Stage.SPRUNG, 0.7], [Ambush.Stage.WHIPS, 0.3], [Ambush.Stage.NONE, 3.0]]
		var turned: float = 0.0
		var most: float = 0.0
		var over: float = 0.0
		var rang: float = 0.0
		for one: Array in stages:
			var seconds: float = one[1]
			for i in roundi(seconds / delta):
				var share: float = (i + 1) * delta / seconds
				pose.step(one[0], share, share if one[0] == Ambush.Stage.SPRUNG else 0.0, way, one[0] == Ambush.Stage.NONE, false, delta)
				most = maxf(most, absf(wrapf(pose.turn - turned, -180.0, 180.0)))
				turned = pose.turn
				check(absf(pose.ringing() - rang) < 0.1, "it does not ring all at once")
				rang = pose.ringing()
				over = maxf(over, pose.rise)
		check(most < 30.0, "%s: at most %.1f degrees in a 120th of a second" % [way, most])
		check(over > 120.0, "%s: it whips well over its foot (%.0f degrees)" % [way, over])
		check(pose.is_still() and absf(pose.turn) < 0.5 and pose.flat == 0.0, "%s: then stands as it did" % way)
