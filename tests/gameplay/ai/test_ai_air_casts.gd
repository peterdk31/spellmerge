extends "res://tests/support/suite.gd"
## An enemy's brain while a jump has its body in the air (a body in the air casts nothing until it
## lands; the owner, 2026-12-01): its staffs are not ready up there (`Caster.cast_ready`), so it
## presses nothing, winds nothing up and leaves no cast waiting, and it plays on once it has landed.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root, 1)


func after_each() -> void:
	fx.free_all()


func test_a_brain_presses_nothing_while_its_body_is_in_the_air() -> void:
	fx.players[0].set_local_place(Vector2(90.0, 0.0))
	var leaper: Actor = fx.staffed_enemy([[&"leap"], [&"bolt"]])
	# [whether its body was in the air] of every cast it made and every wind-up it began.
	var casts: Array[bool] = []
	var winds: Array[bool] = []
	leaper.caster.cast_done.connect(func(_at: int, _origin: Vector2, _direction: Vector2) -> void:
		casts.append(leaper.is_airborne()))
	fx.bus.cast_winding.connect(func(caster: int, _staff: int, _card: StringName, _origin: Vector2, _aim: Vector2, _seconds: float, _tint: Color, _look: int, _tag: int, _cue: StringName, _look_cards: Array[StringName], _look_seconds: PackedFloat32Array) -> void:
		if caster == leaper.id:
			winds.append(leaper.is_airborne()))
	var up: int = 0
	var jumps: int = 0
	var was_up: bool = false
	for i in 400:
		fx.run(leaper, 1)
		if not is_instance_valid(leaper):
			break
		var now_up: bool = leaper.is_airborne()
		if now_up:
			up += 1
			check(not leaper.caster.cast_ready(10.0, 0) and not leaper.caster.cast_ready(10.0, 1), "no staff is ready in the air")
			check(not leaper.caster.is_waiting(0) and not leaper.caster.is_waiting(1), "and it left no press waiting")
		if now_up and not was_up:
			jumps += 1
		was_up = now_up
		if jumps >= 2 and not now_up:
			break
	check(up > 0, "it jumped (%d steps in the air)" % up)
	check(jumps >= 2, "and jumped again once it had landed (%d jumps)" % jumps)
	check(not casts.has(true), "it cast nothing in the air")
	check(not winds.has(true), "and wound nothing up there")
	check(casts.size() >= 2, "it cast on the floor (%d casts)" % casts.size())
