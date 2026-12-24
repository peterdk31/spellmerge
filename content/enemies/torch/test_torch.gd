extends "res://tests/support/suite.gd"
## The Torch (BJ4, docs/milestones/third-place.md): it pours a pool of fire, which burns the jungle as any fire
## does. Its choice: stand by a hedge and let it burn you a way.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const FOE: EnemyBase = preload("res://content/enemies/torch/torch.tres")
const THICKET: PropBase = preload("res://content/props/thicket/thicket.tres")
const PLENTY: float = 10000.0

var _world: AiFixture


func before_each() -> void:
	_world = AiFixture.new(root)
	_world.players[0].health.max_health = PLENTY
	_world.players[0].health.health = PLENTY


func after_each() -> void:
	_world.free_all()


func _foe(at: Vector2 = Vector2.ZERO) -> Actor:
	var body: Actor = _world.enemy(FOE.scene, FOE, at)
	AiFixture.ai(body).profile = FOE.profile
	return body


func test_it_is_the_beachs_alone_told_and_one_a_room() -> void:
	check_equal(FOE.problems(), PackedStringArray(), "its data is sound")
	check_equal(FOE.biomes, [&"shore"] as Array[StringName], "it fights on the beach, in no ordinary run")
	check(FOE.staffs[0].staff.wind_up >= 0.8, "its fire is told long before (%.2f s)" % FOE.staffs[0].staff.wind_up)
	check(FOE.shows_lanes, "and how far it reaches is always marked")
	check_equal(FOE.most_in_room, 1, "one a room")


## The trick: who stands by a hedge has it burnt down for them; who stands clear of it has not.
func test_it_burns_the_hedge_you_stand_by() -> void:
	check_equal(_hedge_after(36.0), &"burnt", "a step behind who it aims at, the hedge burns down")
	check_equal(_hedge_after(60.0), &"thick", "well behind them, it stands")


## What a thicket `behind` px past its target is after its first fire.
func _hedge_after(behind: float) -> StringName:
	after_each()
	before_each()
	_world.players[0].set_local_place(Vector2(110.0, 0.0))
	_foe()
	var thicket: Actor = PropBody.make(THICKET)
	thicket.position = Vector2(110.0 + behind, 8.0)
	_world.wire(thicket)
	root.add_child(thicket)
	for i in 160:
		_world.players[0].set_place(Vector2(110.0, 0.0))
		_world.run_all(1)
		thicket.step(AiFixture.STEP)
	var state: StringName = thicket.state_triggers.state_id()
	thicket.free()
	return state


## Who walks on is out of its fire soon: it pours one pool at a time, not a floor of them.
func test_its_fire_leaves_room() -> void:
	_world.players[0].set_local_place(Vector2(60.0, 0.0))
	var body: Actor = _foe()
	var casts: Array[int] = [0]
	body.caster.cast_done.connect(func(_at: int, _origin: Vector2, _way: Vector2) -> void: casts[0] += 1)
	var steps: int = int(20.0 / AiFixture.STEP)
	for i in steps:
		_world.players[0].set_place(Vector2(60.0, 0.0))
		_world.run_all(1)
	check(casts[0] >= 3 and casts[0] <= 5, "%d fires in 20 s" % casts[0])


## Its flame flares as it winds up, ducks at a hit, burns low while it is soaked, and never jumps.
func test_its_flame_flares_ducks_and_drowns() -> void:
	var look := _foe(Vector2(-300.0, 0.0)).get_node(^"CreatureLook") as CreatureLook
	var flame := look.sprite.get_node(^"Flame") as FlamePart
	var rest: float = _burns(look, flame, 60, -1.0)
	check(_burns(look, flame, 60, 1.0) > rest * 1.25, "it flares")
	_burns(look, flame, 90, -1.0)
	look.motion().struck(Vector2.RIGHT)
	check(_burns(look, flame, 6, -1.0) < rest * 0.75, "it ducks at a hit")
	check(absf(_burns(look, flame, 60, -1.0) - rest) < rest * 0.12, "and is up again")
	look.motion().wet = true
	check(_burns(look, flame, 40, -1.0) < rest * 0.4, "it burns low soaked")
	look.motion().wet = false
	check(absf(_burns(look, flame, 60, -1.0) - rest) < rest * 0.12, "and is up again dry")


## Its look tells its flame that its body is soaked.
func test_water_reaches_its_flame() -> void:
	var body: Actor = _foe(Vector2(-300.0, 0.0))
	var look := body.get_node(^"CreatureLook") as CreatureLook
	_world.run_all(10)
	check(not look.motion().wet, "dry")
	_world.combat.apply_status(0, body, &"soak", 3.0, 1.0)
	_world.run_all(10)
	check(look.motion().wet, "soaked")


## Its flame's width after `frames` more, `progress` through a wind-up.
func _burns(look: CreatureLook, flame: FlamePart, frames: int, progress: float) -> float:
	for i in frames:
		var before: float = flame.scale.x
		look.motion().step(1.0 / 60.0, Vector2.ZERO, Vector2.RIGHT, progress, false, true, false, false)
		flame.show_pose(look.body())
		check(absf(flame.scale.x - before) < 0.16, "no jump (%.2f to %.2f)" % [before, flame.scale.x])
	return flame.scale.x
