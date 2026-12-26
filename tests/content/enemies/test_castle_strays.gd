extends "res://tests/support/suite.gd"
## The castle's five (CS3, docs/milestones/wizards-castle.md, "Enemies"), by their own data: each does its one trick
## and then has its weak moment (the Duster's only looks it), its eyes open and bright through all of it.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")
const CANDLE: PropBase = preload("res://content/props/hall_candle/hall_candle.tres")
const CANDELABRA: EnemyBase = preload("res://content/enemies/candelabra/candelabra.tres")
const DUSTER: EnemyBase = preload("res://content/enemies/feather_duster/feather_duster.tres")
const KNOCKER: EnemyBase = preload("res://content/enemies/door_knocker/door_knocker.tres")
const LATCHKEY: EnemyBase = preload("res://content/enemies/latchkey/latchkey.tres")
const GLOBE: EnemyBase = preload("res://content/enemies/snow_globe/snow_globe.tres")
const ALL: Array[EnemyBase] = [CANDELABRA, DUSTER, KNOCKER, LATCHKEY, GLOBE]
## Those with an attack of their own and a weak moment after it.
const OPENS: Array[EnemyBase] = [CANDELABRA, KNOCKER, LATCHKEY, GLOBE]
const STEP: float = 1.0 / 60.0
const TOUGH: float = 100000.0
const AT := Vector2(150.0, 150.0)
## An eye's light over its dark, at least this bright: it is seen in a black hall.
const BRIGHT: float = 0.7

var _world: AiFixture


func before_each() -> void:
	_world = AiFixture.new(root)
	_world.entities = own(EntitiesScript.new()) as EntitiesScript
	_world.entities.events = _world.bus
	_world.entities.projectiles = _world.projectiles
	root.add_child(_world.entities)
	_wizard().health.max_health = TOUGH
	_wizard().health.health = TOUGH


func after_each() -> void:
	_world.free_all()


func _wizard() -> Actor:
	return _world.players[0]


func _foe(data: EnemyBase, at: Vector2) -> Actor:
	var body: Actor = _world.enemy(data.scene, data, at)
	AiFixture.ai(body).profile = data.profile
	AiFixture.ai(body).started(body)
	return body


func _brain(body: Actor) -> AIBrain:
	return AiFixture.ai(body).brain


## `count` steps of the world as the tick makes them, each foe walking for itself: against walls, too.
func _run(count: int) -> void:
	for i in count:
		for body in _world.enemies:
			if is_instance_valid(body) and body.is_inside_tree():
				body.step(STEP)
				body.move(STEP)
		_world.combat.step(STEP)
		_world.projectiles.step(STEP)
		_world.spells.call("step", STEP)
		_world.board.step(STEP)
		_world.entities.step(STEP)


## Runs till `until` holds, `most` seconds at most; the seconds it took, -1 for never.
func _till(until: Callable, most: float) -> float:
	var took: float = 0.0
	while took < most:
		if until.call():
			return took
		_run(1)
		took += STEP
	return -1.0


func _is_open(body: Actor) -> bool:
	return _brain(body).state == AIBrain.State.OPEN


func test_their_data_is_sound_and_told_in_time() -> void:
	for data in ALL:
		check_equal(data.problems(), PackedStringArray(), "%s is sound" % data.id)
		check_equal(data.biomes, [&"castle"] as Array[StringName], "%s is the castle's alone" % data.id)
		for entry in data.staffs:
			check(entry.staff.wind_up >= 0.5, "%s: %.2f s to read" % [entry.staff.display_name, entry.staff.wind_up])
		if data in OPENS:
			var opening: AttackOpening = data.profile.attack_plans[0].opening
			check(opening.seconds >= 2.0 and opening.takes > 1.0, "%s: time to hit it, and it hurts" % data.id)
			var stances: Array[StaffStance] = _stances(data)
			check(stances.any(func(stance: StaffStance) -> bool: return stance.when == StaffStance.When.OPEN and stance.cue == opening.cue), "%s: its weak moment is acted" % data.id)


func _stances(data: EnemyBase) -> Array[StaffStance]:
	var scene := own(data.scene.instantiate()) as Node
	return (scene.get_node(^"CreatureLook") as CreatureLook).stances


func test_their_eyes_are_open_and_bright_in_all_they_do() -> void:
	_wizard().set_local_place(AT + Vector2(90.0, 0.0))
	for data in ALL:
		var body: Actor = _foe(data, AT)
		var face := body.get_node(^"Face") as Face
		check(face.glow.get_luminance() >= BRIGHT, "%s: its eyes glow (%.2f)" % [data.id, face.glow.get_luminance()])
		var shut: int = 0
		for i in 420:
			_run(1)
			if not (face.is_visible_in_tree() and face.modulate.a > 0.99) or body.is_down():
				shut += 1
		check_equal(shut, 0, "%s: its eyes are there, weak or not" % data.id)
		body.free()


func test_the_candelabra_throws_its_three_flames_and_is_dark_till_they_burn_again() -> void:
	_wizard().set_local_place(AT + Vector2(100.0, 0.0))
	var body: Actor = _foe(CANDELABRA, AT)
	var flames: Array[FlamePart] = []
	for path: NodePath in [^"Sprite/ArmLeft/FlameLeft", ^"Sprite/ArmRight/FlameRight", ^"Sprite/Knob/Flame"]:
		flames.append(body.get_node(path) as FlamePart)
	var lamp: BodyLamp = flames[2].lamp
	_run(60)
	check(flames.all(func(flame: FlamePart) -> bool: return flame.visible) and lamp.level > 0.9, "lit")
	check(_till(_is_open.bind(body), 8.0) >= 0.0, "it throws, and is open")
	_run(20)
	check(flames.all(func(flame: FlamePart) -> bool: return not flame.visible), "all three are thrown")
	check(lamp.level < 0.5 and lamp.level > 0.0 and lamp.is_visible_in_tree(), "it smoulders (%.2f)" % lamp.level)
	var back: PackedFloat32Array = [-1.0, -1.0, -1.0]
	var took: float = 0.0
	while _is_open(body) and took < 6.0:
		_run(1)
		took += STEP
		for at in 3:
			if back[at] < 0.0 and flames[at].visible:
				back[at] = took
	check(back[0] > 0.5 and back[0] < back[1] and back[1] < back[2], "one after another, the middle last (%s)" % back)
	check(took - back[2] < 0.7, "and it is whole as its last catches (%.2f s of %.2f)" % [back[2], took])
	check(lamp.level > 0.8, "it shines again")


func test_the_latchkey_sticks_in_a_wall_it_was_drawn_into() -> void:
	_world.projectiles.set_walls([Rect2(AT.x + 100.0, AT.y - 200.0, 32.0, 400.0)] as Array[Rect2])
	_wizard().set_local_place(AT + Vector2(70.0, 0.0))
	var body: Actor = _foe(LATCHKEY, AT)
	check(_till(func() -> bool: return body.mover.is_dashing(), 8.0) >= 0.0, "it runs")
	# Moved late, out of the lane.
	_wizard().set_local_place(AT + Vector2(40.0, 90.0))
	check(_till(_is_open.bind(body), 1.0) >= 0.0, "it is stuck")
	var stuck: Vector2 = body.place()
	check(body.aim.dot(Vector2.RIGHT) > 0.99, "with its bit in the wall, wherever they went (%s)" % body.aim)
	_run(90)
	check(_is_open(body) and body.place().distance_to(stuck) < 1.0, "and there it stays")
	var early: Array[bool] = [false]
	var free: float = _till(func() -> bool:
		early[0] = early[0] or (_is_open(body) and body.seen.is_telegraphing())
		return not _is_open(body), 3.0)
	check(free > 0.0, "till it has tugged itself out")
	check(not early[0], "and no next run is wound up, nor its lane drawn, before that")


func test_the_latchkey_that_meets_nothing_is_not_open() -> void:
	_wizard().set_local_place(AT + Vector2(80.0, 0.0))
	var body: Actor = _foe(LATCHKEY, AT)
	for run in 2:
		check(_till(func() -> bool: return body.mover.is_dashing(), 8.0) >= 0.0, "it runs")
		_wizard().set_local_place(body.place() + Vector2(0.0, 90.0))
		check(_till(_is_open.bind(body), 2.0) < 0.0, "nothing to stick in")
		_wizard().set_local_place(body.place() + Vector2(-80.0, 0.0))


func test_the_latchkey_does_not_run_at_a_wizard_behind_a_wall() -> void:
	_world.projectiles.set_walls([Rect2(AT.x + 40.0, AT.y - 60.0, 16.0, 120.0)] as Array[Rect2])
	_wizard().set_local_place(AT + Vector2(80.0, 0.0))
	var body: Actor = _foe(LATCHKEY, AT)
	var seen: Array[bool] = []
	for i in 600:
		var was: bool = _brain(body).state == AIBrain.State.ATTACK
		var clear: bool = _brain(body).line_clear
		_run(1)
		if not was and _brain(body).state == AIBrain.State.ATTACK:
			seen.append(clear or _brain(body).line_clear)
	check(not seen.is_empty(), "it walks round to where it sees them")
	check(not seen.has(false), "each run begins with its target in sight")


func _candle(at: Vector2, lit: bool) -> Actor:
	var candle: Actor = PropBody.make(CANDLE)
	candle.position = at
	_world.wire(candle)
	root.add_child(candle)
	candle.ticking = false
	candle.state_triggers.enter(&"lit" if lit else &"unlit")
	return candle


func test_the_duster_puts_out_the_nearest_lit_candle_before_all_else() -> void:
	var dark: Actor = _candle(AT + Vector2(50.0, 0.0), false)
	var near: Actor = _candle(AT + Vector2(0.0, 110.0), true)
	var far: Actor = _candle(AT + Vector2(260.0, 60.0), true)
	_wizard().set_local_place(AT + Vector2(-60.0, -40.0))
	var body: Actor = _foe(DUSTER, AT)
	check(_till(func() -> bool: return near.state_triggers.state_id() == &"smothered", 8.0) >= 0.0, "the nearest goes out")
	check_equal(far.state_triggers.state_id(), &"lit", "the farther still burns")
	check_equal(dark.state_triggers.state_id(), &"unlit", "one that never burnt is none of its business")
	check(_till(func() -> bool: return far.state_triggers.state_id() == &"smothered", 14.0) >= 0.0, "then the next")
	check_equal(_wizard().health.health, TOUGH, "and it hurt nobody on the way")
	check(_till(func() -> bool: return _wizard().health.health < TOUGH, 14.0) >= 0.0, "in the dark it comes for them")
	for candle in [dark, near, far]:
		candle.free()
	body.free()


func test_the_knocker_knocks_three_times_each_wider_then_listens() -> void:
	var widths: Array[float] = []
	_wizard().set_local_place(AT + Vector2(40.0, 0.0))
	var body: Actor = _foe(KNOCKER, AT)
	var casts: Array[int] = [0]
	body.caster.cast_done.connect(func(_at: int, _origin: Vector2, _way: Vector2) -> void: casts[0] += 1)
	_run(20)
	for at in 3:
		widths.append(_brain(body)._sense_of(at).close_reach)
	check(widths[0] < widths[1] and widths[1] < widths[2], "wider each time (%s)" % [widths])
	check(_till(_is_open.bind(body), 9.0) >= 0.0, "it listens")
	check_equal(casts[0], 3, "after three knocks")


func test_the_globe_lands_its_snow_where_they_stand_then_is_open() -> void:
	_wizard().set_local_place(AT + Vector2(80.0, 0.0))
	var body: Actor = _foe(GLOBE, AT)
	check(_till(_is_open.bind(body), 9.0) >= 0.0, "it has shaken itself")
	check(_till(func() -> bool: return _wizard().health.health < TOUGH, 2.0) >= 0.0, "and the snow comes down on who stands still")


func test_a_wind_up_broken_off_knocks_nothing() -> void:
	var stance := StaffStance.new()
	stance.comes = 0.1
	stance.goes = 0.05
	stance.squash = 5.0
	var body: Actor = _foe(KNOCKER, AT)
	for leaves: bool in [false, true]:
		var player := StancePlayer.new([stance] as Array[StaffStance])
		var motion := StaffMotion.new(StaffManner.new())
		for i in 20:
			player.step(STEP, body, motion, true, float(i) / 20.0)
		if leaves:
			motion.release(Vector2.RIGHT)
		var before: float = motion.tall_speed
		for i in 20:
			player.step(STEP, body, motion, false, 0.0)
		check_equal(motion.tall_speed != before, leaves, "it comes down hard only as its cast leaves (%s)" % leaves)
