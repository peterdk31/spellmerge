extends "res://tests/support/relic_rig.gd"
## The stepping stones under a Void Step's wearer (gameplay/feel/void_stones.gd; the owner, 2026-12-09:
## "faint stepping stones of light appear under your feet as you go and fade behind you"): a stone under
## the wearer's feet once it stands over the void, another every SPACING pixels it walks, left and right
## of its way in turn, on the art grid; the one under its feet lit, the rest fading out, never popping
## (each lit and faded over frames); none for a wizard on floor or without the relic; a new world
## clears them at once.
const VoidStonesScript := preload("res://gameplay/feel/void_stones.gd")
const STEP: float = 1.0 / 60.0
const PIECE_A := Rect2(-200.0, -100.0, 160.0, 200.0)
const PIECE_B := Rect2(80.0, -100.0, 160.0, 200.0)

var _stones: VoidStonesScript


func before_each() -> void:
	super.before_each()
	_stones = VoidStonesScript.new()
	root.add_child(_stones)


func after_each() -> void:
	_stones.free()
	super.after_each()


func test_stones_follow_the_wearer_over_the_void_and_fade_behind_it() -> void:
	_world.projectiles.grid().wall_outside([PIECE_A, PIECE_B] as Array[Rect2])
	var wearer: Actor = _wizard([&"bolt"], &"void_step", 0, Vector2(-100.0, 0.0))
	var plain: Actor = _wizard([&"bolt"], &"", 1, Vector2(-100.0, 40.0))
	_stones.step(_world.table, STEP)
	check_equal(_stones.count(), 0, "on floor: no stone")
	var lit_seen: Array[float] = []
	var most: int = 0
	for _i in 120:
		_walk(wearer, Vector2(90.0, 0.0))
		_walk(plain, Vector2(90.0, 0.0))
		_stones.step(_world.table, STEP)
		most = maxi(most, _stones.count())
		var under: int = _stones.current_of(0)
		if under >= 0 and lit_seen.size() < 4:
			lit_seen.append(_stones.lit_of(under))
	check(most >= 5, "a stone every few steps over the void (%d at most)" % most)
	check(lit_seen.size() >= 2 and lit_seen[0] > 0.0 and lit_seen[0] < 1.0, "a new stone lights over frames, never at once (%s)" % [lit_seen])
	check_equal(_stones.current_of(1), -1, "none for a wizard without it")
	var under: int = _stones.current_of(0)
	if under >= 0:
		var at: Vector2 = _stones.at_of(under)
		check(is_equal_approx(fmod(at.x * ArtDetail.DETAIL, 1.0), 0.0) and is_equal_approx(fmod(at.y * ArtDetail.DETAIL, 1.0), 0.0), "on the art grid: %s" % at)
	# On B's floor now: no stone under it, and every one fades out over frames.
	for _i in 60:
		_walk(wearer, Vector2(90.0, 0.0))
		_stones.step(_world.table, STEP)
	check(not wearer.mover.on_void and _stones.current_of(0) == -1, "on floor again: no stone under it")
	var before: int = _stones.count()
	for _i in roundi(VoidStonesScript.FADE_OUT / STEP) + 2:
		_stones.step(_world.table, STEP)
	check_equal(_stones.count(), 0, "every stone faded out behind it (%d before)" % before)


func test_a_new_world_clears_them() -> void:
	_world.projectiles.grid().wall_outside([PIECE_A, PIECE_B] as Array[Rect2])
	var wearer: Actor = _wizard([&"bolt"], &"void_step", 0, Vector2(-100.0, 0.0))
	for _i in 60:
		_walk(wearer, Vector2(90.0, 0.0))
		_stones.step(_world.table, STEP)
	check(_stones.count() > 0, "stones lie")
	_stones.clear()
	check_equal(_stones.count(), 0, "a new world: none")


func _walk(body: Actor, velocity: Vector2) -> void:
	body.velocity = velocity
	body.move(STEP)
