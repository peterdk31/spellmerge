extends "res://tests/support/suite.gd"
## The look of a ghost (`ghost_look.gd`; the Second Chance card): drawn from the body's state, coming up and fading
## smoothly, its own art and node left alone, and no other body drawn as one.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const GhostLookScript := preload("res://gameplay/feel/ghost_look.gd")
const FadeLookScript := preload("res://gameplay/feel/fade_look.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")

var fx: Fixture = null
var look: GhostLookScript = null
var ghost: Actor = null
var _last: float = 0.0


func before_each() -> void:
	fx = Fixture.new(root)
	look = own(GhostLookScript.new()) as GhostLookScript
	root.add_child(look)
	var fallen: Actor = fx.imp(Vector2(30.0, 0.0))
	fallen.registry = fx.registry
	ghost = Risen.make(fallen, fx.players[0], 2.0)
	ghost.ramp = fx.actors.ramp_of(fx.players[0].id)
	ghost.set_local_place(Vector2(30.0, 0.0))
	fx.wire(ghost)
	root.add_child(ghost)


func after_each() -> void:
	if is_instance_valid(ghost):
		ghost.free()
	fx.free_all()


func _shown(parameter: StringName) -> float:
	return look.material_of(ghost).get_shader_parameter(parameter)


## Steps the ghost's own clock and spawn, then draws it.
func _frame() -> void:
	ghost.ghost.step(Fixture.STEP)
	ghost.tick_step(Fixture.STEP)
	look.step(fx.actors, null, Fixture.STEP)


func test_only_a_ghost_is_drawn_as_one() -> void:
	fx.imp(Vector2(90.0, 0.0))
	look.step(fx.actors)
	check_equal(look.count(), 1, "the ghost alone, not the foe beside it nor the wizard")
	check(ghost.seen.is_ghost, "told by its view")


func test_it_comes_up_and_fades_with_no_jump() -> void:
	look.step(fx.actors)
	var risen: float = _shown(&"risen")
	check(risen < 0.1, "in the ground at first")
	for i in 20:
		_frame()
		check(_shown(&"risen") >= risen and _shown(&"risen") - risen < 0.3, "up a little each frame")
		risen = _shown(&"risen")
	check_equal(risen, 1.0, "up")
	check_equal(_shown(&"gone"), 0.0, "and all there")
	ghost.ghost.send_away()
	var gone: float = 0.0
	for i in 15:
		_frame()
		check(_shown(&"gone") >= gone and _shown(&"gone") - gone < 0.15, "a little less of it each frame")
		gone = _shown(&"gone")
	check(gone > 0.85, "nearly gone")


func test_it_flickers_in_its_last_seconds_alone() -> void:
	ghost.ghost.left = 4.0
	var least: float = 1.0
	for i in 200:
		_frame()
		if ghost.ghost.left > GhostLookScript.FLICKERS:
			check_equal(_shown(&"strength"), 1.0, "steady before")
		least = minf(least, _shown(&"strength"))
		check(_shown(&"strength") >= 1.0 - GhostLookScript.FLICKER_DEPTH - 0.001, "never quite out")
	check(least < 0.6, "then it flickers")


func test_it_hangs_behind_the_way_it_goes() -> void:
	look.step(fx.actors)
	ghost.velocity = Vector2(80.0, 0.0)
	var last: Vector2 = Vector2.ZERO
	for i in 20:
		look.step(fx.actors, null, 1.0 / 60.0)
		var trail: Vector2 = look.material_of(ghost).get_shader_parameter(&"trail")
		check(trail.distance_to(last) < 3.0, "eased")
		last = trail
	check(last.x < -5.0 and last.length() <= GhostLookScript.TRAIL_MOST, "behind it, and no further than its most")


func test_its_eyes_and_light_are_its_raisers() -> void:
	look.step(fx.actors)
	check_equal(look.material_of(ghost).get_shader_parameter(&"light"), ProjectileManagerScript.ramp_light(fx.actors.ramp_of(ghost.id)), "in its ramp's light")
	check_equal(fx.actors.ramp_of(ghost.id), fx.actors.ramp_of(fx.players[0].id), "its raiser's")
	check(not look._drawn[ghost.get_instance_id()].eyes.is_empty(), "its eyes are marked")


func test_it_is_let_go_as_it_goes() -> void:
	look.step(fx.actors)
	ghost.free()
	look.step(fx.actors)
	check_equal(look.count(), 0, "nothing kept of one that is gone")


func test_the_other_fade_leaves_it_alone() -> void:
	var fades := own(FadeLookScript.new()) as Node
	root.add_child(fades)
	ghost.ghost.send_away()
	ghost.ghost.step(Fixture.STEP)
	check(ghost.seen.fade_shown() < 1.0, "it fades, as its bars and lights do")
	fades.call("step", fx.actors)
	check_equal(fades.call("drawn"), 0, "by its own look alone")


func test_eyes_lifted_over_the_dark_are_not_marked() -> void:
	look.step(fx.actors)
	var drawn: GhostLookScript.Drawn = look._drawn[ghost.get_instance_id()]
	check(not drawn.eyes.is_empty() and not ghost.face().eyes_lifted(), "marked eyes")
	ghost.face().lift_eyes(RoomBase.LIT_Z, Color.WHITE)
	look.step(fx.actors)
	check(ghost.face().eyes_lifted(), "lifted, they are drawn past the group, as they are")


func test_one_that_leaves_as_it_vanishes_stays_apart() -> void:
	var fades := own(FadeLookScript.new()) as Node
	root.add_child(fades)
	var part: FadeAway = ghost.vanisher()
	var move := FadeMove.new()
	move.out_seconds = 0.6
	for i in 20:
		_frame()
	check(part.start(move), "up, it vanishes")
	for i in 4:
		ghost.tick_step(Fixture.STEP)
	fades.call("step", fx.actors)
	check_equal(fades.call("drawn"), 1, "coming apart by the fade's look")
	var shown: float = ghost.seen.fade_shown()
	ghost.ghost.send_away()
	ghost.ghost.step(Fixture.STEP)
	fades.call("step", fx.actors)
	check_equal(fades.call("drawn"), 1, "and it is not put together again as it leaves")
	check(ghost.seen.fade_shown() <= shown, "only less of it shows")
