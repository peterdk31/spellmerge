extends "res://tests/support/suite.gd"
## A wizard that vanishes and steers its glow (`FadeMove`, `FadeAway`; the owner, 2026-12-22: "Steer the
## glow", "Vanish should not allow walking over pits"): gone, nothing reaches it and its stick moves the
## glow where it could walk: walls, shut doors, props and a pit's lip stop it. One that hovers steers it
## over props and pits, and its hover ending there it is back and falls.

const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const ROOM := Rect2(0.0, 0.0, 640.0, 400.0)
const START := Vector2(100.0, 200.0)
const WALL := Rect2(200.0, 0.0, 32.0, 400.0)
const DOOR := Rect2(200.0, 160.0, 32.0, 80.0)
const STEP: float = 1.0 / 60.0

var _world: Fixture
var _move: FadeMove


func before_each() -> void:
	_world = Fixture.new(root, true)
	_world.projectiles.set_bounds(ROOM)
	_move = FadeMove.new()
	_move.out_seconds = 0.2
	_move.glow_seconds = 1.0
	_move.in_seconds = 0.25
	_move.steer_speed = 240.0


func after_each() -> void:
	WallSlide.use_native(true)
	_world.free_all()


func _grid() -> RoomGrid:
	return _world.projectiles.grid()


func _wizard(at: Vector2 = START, seat: int = 0) -> Actor:
	var body: Actor = _world.wizard(seat, at)
	_tick(body)
	return body


func _tick(body: Actor, count: int = 1) -> void:
	for i in count:
		_world.frames.tick(STEP)
		body.tick_step(STEP)
		_world.projectiles.step(STEP)
		_world.combat.step(STEP)


## Steps until `body`'s fade is at `stage`; the farthest it went in one step.
func _until(body: Actor, stage: FadeAway.Stage) -> float:
	var far: float = 0.0
	for i in 300:
		if body.fade.stage == stage:
			return far
		var from: Vector2 = body.place()
		_tick(body)
		far = maxf(far, from.distance_to(body.place()))
	check(false, "it comes to stage %d" % stage)
	return far


## A wizard vanished from `at` with `held` pressed all the while, back and whole; where it is.
func _vanish(at: Vector2, held: StringName = &"") -> Actor:
	var body: Actor = _wizard(at)
	if held != &"":
		_world.hold(0, held)
	check(body.fade.start(_move), "it starts")
	_until(body, FadeAway.Stage.GONE)
	var far: float = _until(body, FadeAway.Stage.NONE)
	check(far <= _move.steer_speed * STEP + 0.01, "no jump: %s a step" % far)
	if held != &"":
		_world.release(0, held)
	check(not body.is_gone() and not body.is_falling(), "back on its feet")
	check(not _grid().circle_blocked(body.place(), body.wall_radius() - 0.1, true), "on clear ground: %s" % body.place())
	return body


func test_the_stick_moves_the_glow_and_it_comes_back_there() -> void:
	var body: Actor = _wizard()
	_world.hold(0, &"move_right")
	check(body.fade.start(_move), "it starts")
	_tick(body)
	var from: Vector2 = body.place()
	_until(body, FadeAway.Stage.GONE)
	check(body.place().distance_to(from) < 1.0, "it stands while it fades out")
	_until(body, FadeAway.Stage.IN)
	check(absf(body.place().x - from.x - 240.0) < 9.0, "a second at its speed: %s from %s" % [body.place(), from])
	var back: Vector2 = body.place()
	_until(body, FadeAway.Stage.NONE)
	check(body.place().distance_to(back) < 1.0, "it stands while it fades in")
	_tick(body, 10)
	check(body.place().x > back.x + 1.0, "then it walks again")


func test_unsteered_the_glow_stays() -> void:
	var body: Actor = _vanish(START)
	check_equal(body.place(), START, "where it went")


func test_nothing_reaches_it_and_it_does_nothing() -> void:
	var body: Actor = _wizard()
	body.fade.start(_move)
	check(body.is_present() and _world.combat.hit(-1, body, 1.0), "fading out it is still there and hit")
	_until(body, FadeAway.Stage.GONE)
	check(not body.is_present() and not body.is_down(), "gone it is not present, and not down")
	check(not _world.combat.hit(-1, body, 1.0), "and not hit")
	check(_world.projectiles.target_owner_of(body) < 0 and not AIBrain.can_target(body), "and no target")
	var casts: Array = []
	body.caster.cast_done.connect(func(at: int, _origin: Vector2, _direction: Vector2) -> void: casts.append(at))
	_world.hold(0, &"staff_1")
	_tick(body, 20)
	_world.release(0, &"staff_1")
	check(body.is_gone() and casts.is_empty() and not body.intent.is_held(0), "it casts nothing")
	_until(body, FadeAway.Stage.IN)
	check(body.is_present() and _world.combat.hit(-1, body, 1.0), "back it is hit from the first step")


func test_a_wall_and_a_shut_door_stop_the_glow() -> void:
	_world.projectiles.set_walls([WALL] as Array[Rect2])
	for native: bool in [false, true]:
		WallSlide.use_native(native)
		var body: Actor = _vanish(START, &"move_right")
		check(body.place().x <= WALL.position.x - body.wall_radius() + 0.1 and body.place().x > WALL.position.x - 24.0, "at the wall (native %s): %s" % [native, body.place()])
		_world.wizards.erase(body)
		body.free()


func test_an_open_doorway_lets_it_through_and_a_shut_one_does_not() -> void:
	_world.projectiles.set_walls([Rect2(200.0, 0.0, 32.0, 160.0), Rect2(200.0, 240.0, 32.0, 160.0)] as Array[Rect2])
	_grid().add_mouth(DOOR)
	var body: Actor = _vanish(START, &"move_right")
	check(body.place().x > DOOR.end.x, "through the doorway: %s" % body.place())
	_world.wizards.erase(body)
	body.free()
	_grid().shut_mouth(DOOR, true)
	body = _vanish(START, &"move_right")
	check(body.place().x < DOOR.position.x, "held by the shut one: %s" % body.place())


## A prop and a pit's lip stop it as they stop its walk: just where the walk itself comes to.
func test_a_prop_and_a_lip_stop_the_glow_where_a_walk_stops() -> void:
	for pit: bool in [false, true]:
		for native: bool in [false, true]:
			WallSlide.use_native(native)
			if pit:
				_grid().set_footprint(200, Vector2.ZERO, Vector2.ZERO, 0.0)
				_world.projectiles.set_holes([Rect2(184.0, 0.0, 96.0, 400.0)] as Array[Rect2])
			else:
				_grid().set_footprint(200, Vector2(200.0, 200.0), Vector2(32.0, 380.0), 0.0)
			var body: Actor = _wizard()
			_world.hold(0, &"move_right")
			_tick(body, 120)
			var walked: Vector2 = body.place()
			_world.release(0, &"move_right")
			_world.wizards.erase(body)
			body.free()
			body = _vanish(START, &"move_right")
			check(walked.x > START.x + 40.0 and walked.x < 200.0 and body.place().distance_to(walked) < 2.0, "pit %s, native %s: %s, as a walk: %s" % [pit, native, body.place(), walked])
			_world.wizards.erase(body)
			body.free()


## The two together ("The boss uses a combination of both relics"): hovering, it vanishes this side of a
## pit and appears on the far one.
func test_hovering_it_vanishes_across_a_pit() -> void:
	_grid().set_footprint(200, Vector2(150.0, 200.0), Vector2(16.0, 64.0), 0.0)
	_world.projectiles.set_holes([Rect2(180.0, 0.0, 96.0, 400.0)] as Array[Rect2])
	var body: Actor = _wizard()
	body.mover.hover_for(4.0)
	_tick(body, 5)
	_world.hold(0, &"move_right")
	body.fade.start(_move)
	var left: float = body.mover.hover_left
	_until(body, FadeAway.Stage.GONE)
	_until(body, FadeAway.Stage.IN)
	_world.release(0, &"move_right")
	check(body.place().x > 276.0 and not body.is_falling(), "past the stone and over the pit: %s" % body.place())
	check(absf(left - body.mover.hover_left - 1.2) < 0.1, "its hover's time ran on: %s, %s" % [left, body.mover.hover_left])


## Its hover runs out while it is gone over a pit: it is back there and then, and falls at a fall's cost.
func test_its_hover_ending_under_the_glow_it_falls() -> void:
	_world.projectiles.set_holes([Rect2(140.0, 0.0, 400.0, 400.0)] as Array[Rect2])
	var body: Actor = _wizard()
	var health: float = body.health.health
	body.mover.hover_for(0.8)
	_tick(body)
	_world.hold(0, &"move_right")
	body.fade.start(_move)
	_until(body, FadeAway.Stage.GONE)
	for i in 60:
		_tick(body)
		if body.is_falling():
			break
	_world.release(0, &"move_right")
	check(body.is_falling() and body.fade.stage == FadeAway.Stage.IN and body.mover.hover_left == 0.0, "it is back, falling")
	check(not body.is_gone() and not body.is_out_of_reach() or body.is_falling(), "gone no more")
	_tick(body, 150)
	check(not body.is_falling() and body.health.health < health and not _grid().is_hole(body.place()), "back on the lip, hurt: %s" % body.place())
	check(not body.fade.is_fading() and body.fade.shown() == 1.0, "and whole")


## Over a prop when it ends, the glow comes off it by the nearest edge, no jump.
func test_its_hover_ending_over_a_prop_the_glow_comes_off_it() -> void:
	var stone := Rect2(130.0, 120.0, 200.0, 160.0)
	_grid().set_footprint(200, stone.get_center(), stone.size, 0.0)
	var body: Actor = _wizard()
	body.mover.hover_for(0.5)
	_tick(body)
	_world.hold(0, &"move_right")
	body.fade.start(_move)
	_until(body, FadeAway.Stage.GONE)
	var far: float = _until(body, FadeAway.Stage.NONE)
	_world.release(0, &"move_right")
	check(far <= _move.steer_speed * STEP + 0.01, "no jump: %s" % far)
	check(not _grid().over_ground(body.place(), body.wall_radius() - 0.1), "off the stone: %s" % body.place())


## Dazed, frozen, moved by a card or gone already: no vanish starts, and none is spent (the player's
## refusal is content/relics/stray_glimmer/).
func test_it_is_refused_when_it_cannot() -> void:
	var use := VanishUse.new()
	use.move = _move
	check_equal(use.problems(), PackedStringArray(), "sound numbers")
	var body: Actor = _wizard()
	check_equal(use.refusal(body), "", "standing it may")
	_world.bus.caster_move_requested.emit(body.caster_number(), &"dash", Vector2(60.0, 0.0), 0.3, SpellTag.make(body.caster_number(), 0, 0, 0))
	_tick(body)
	check_equal(use.refusal(body), UseEffect.NOT_NOW, "not in a dash")
	_tick(body, 40)
	use.begin(body)
	check(body.fade.is_fading(), "begun")
	check_equal(use.refusal(body), UseEffect.NOT_NOW, "not twice")
	var hover := HoverUse.new()
	check_equal(hover.refusal(body), UseEffect.NOT_NOW, "nor a hover in one")
	_until(body, FadeAway.Stage.NONE)
	for i in 3:
		_world.combat.apply_status(-1, body, &"chill", 3.0, 50.0)
	check(body.is_held(), "frozen")
	check_equal([use.refusal(body), hover.refusal(body)], [UseEffect.NOT_NOW, UseEffect.NOT_NOW], "nor held still")
	check_equal(use.refusal(null), UseEffect.NO_BODY, "a body without the part cannot")


func test_downed_as_it_fades_out_it_does_not_go() -> void:
	var body: Actor = _wizard()
	body.fade.start(_move)
	_tick(body, 3)
	body.set_down(true)
	_until(body, FadeAway.Stage.NONE)
	check(body.is_downed() and body.fade.shown() == 1.0, "down where it stood, and seen")


func test_placed_anew_it_is_whole_there() -> void:
	var body: Actor = _wizard()
	body.fade.start(_move)
	_until(body, FadeAway.Stage.GONE)
	body.set_place(Vector2(300.0, 100.0))
	body.placed()
	check(body.is_present() and body.fade.shown() == 1.0 and body.place() == Vector2(300.0, 100.0), "it is there")


func test_bad_numbers_are_told() -> void:
	var use := VanishUse.new()
	check_equal(use.problems().size(), 1, "no move")
	use.move = FadeMove.new()
	check(use.problems().is_empty(), "sound")
	use.move.steer_speed = 0.0
	check(use.problems().size() >= 1, "a glow nobody steers")
	use.move = _move
	_move.steer_speed = -1.0
	check(use.problems().size() >= 1, "a negative speed")
	var hover := HoverUse.new()
	hover.seconds = 0.2
	check_equal(hover.problems().size(), 1, "a hover too short to show its end")
