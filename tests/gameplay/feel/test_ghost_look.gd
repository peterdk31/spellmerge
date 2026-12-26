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
	ghost.set_local_place(Vector2(30.0, 0.0))
	fx.wire(ghost)
	root.add_child(ghost)


func after_each() -> void:
	if is_instance_valid(ghost):
		ghost.free()
	fx.free_all()


func _shown(parameter: StringName) -> float:
	for drawn: Variant in look._drawn.values():
		return (drawn as GhostLookScript.Drawn).body.get_shader_parameter(parameter)
	return -1.0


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
	for i in 14:
		_frame()
		check(_shown(&"risen") >= risen and _shown(&"risen") - risen < 0.3, "up a little each frame")
		risen = _shown(&"risen")
	check_equal(risen, 1.0, "up")
	check_equal(_shown(&"shown"), 1.0, "and all there")
	ghost.ghost.send_away()
	var shown: float = 1.0
	for i in 10:
		_frame()
		check(_shown(&"shown") <= shown and shown - _shown(&"shown") < 0.2, "less of it each frame")
		shown = _shown(&"shown")
	check(shown < 0.15, "nearly gone")


func test_its_eyes_and_light_are_its_raisers() -> void:
	look.step(fx.actors)
	for drawn: Variant in look._drawn.values():
		var of: GhostLookScript.Drawn = drawn
		check_equal(of.body.get_shader_parameter(&"light"), ProjectileManagerScript.ramp_light(fx.actors.ramp_of(ghost.id)), "in its ramp's light")
		check(not of.face_items.is_empty(), "its eyes are drawn on their own")
		check(not of.items.is_empty(), "and its body")


func test_it_is_let_go_as_it_goes() -> void:
	look.step(fx.actors)
	ghost.free()
	look.step(fx.actors)
	check_equal(look.count(), 0, "nothing kept of one that is gone")


func test_the_other_fade_leaves_it_alone() -> void:
	var fades := own(FadeLookScript.new()) as Node
	root.add_child(fades)
	var before: int = fades.get_child_count()
	ghost.ghost.send_away()
	ghost.ghost.step(Fixture.STEP)
	fades.call("step", fx.actors)
	check_equal(fades.get_child_count(), before, "one look draws a ghost's fading")
