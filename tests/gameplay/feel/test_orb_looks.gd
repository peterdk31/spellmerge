extends "res://tests/support/suite.gd"
## Ball lightning's look (`OrbLooks`): an enemy's large, slow shot of lightning is drawn as a ball as large as it
## hits, telling how near its end it is; no other shot is, and a ball goes with its shot.

const Manager := preload("res://core/projectiles/projectile_manager.gd")
const ENEMY_RAMP: int = 4
const STEP: float = 1.0 / 60.0


func _bits(ids: Array[StringName]) -> int:
	var bits: int = 0
	for id: StringName in ids:
		bits |= 1 << (LookNames.layer_of(id) - 1)
	return bits


## A view of one shot a row: its look, its ramp, its radius and its seconds left.
func _view(rows: Array[Array]) -> ShotView:
	var view := ShotView.new()
	view.detached = true
	view._cap = rows.size()
	view._slots = rows.size()
	view._high = rows.size()
	for row: Array in rows:
		view._alive.append(1)
		view._look.append(row[0])
		view._ramp.append(row[1])
		view._radius.append(row[2])
		view._life.append(row[3])
		view._seq.append(view._seq.size() + 40)
		view._pos.append(Vector2(10.0, 0.0) * view._pos.size())
		view._prev.append(Vector2(10.0, 0.0) * view._prev.size())
		view._vel.append(Vector2.RIGHT * 40.0)
	return view


func test_only_an_enemys_ball_is_drawn_as_one() -> void:
	check(not Manager.is_hat_ramp(ENEMY_RAMP), "an enemy's ramp")
	var ball: int = _bits(OrbLooks.WANTED + ([&"weave"] as Array[StringName]))
	var view: ShotView = _view([[_bits([&"sparks"]), ENEMY_RAMP, 5.0, 1.0], [ball, 0, 20.0, 3.0], [ball, ENEMY_RAMP, 20.0, 3.0]])
	var looks: OrbLooks = own(OrbLooks.new()) as OrbLooks
	looks.step(view, STEP, 1.0)
	check_equal(Array(looks._slots), [2], "not a bolt, nor a player's")
	check_equal(looks._rows[12], 20.0, "as large as it hits")
	check_equal(looks._rows[13], 0.0, "far from its end")
	view._life[2] = OrbLooks.LAST * 0.25
	looks.step(view, STEP, 1.0)
	check(absf(looks._rows[13] - 0.75) < 0.001, "near it: %.2f" % looks._rows[13])
	view._ramp[2] = 0
	view._life[2] = 3.0
	looks._ages[0] = 1.0
	looks.step(view, STEP, 1.0)
	check(looks.shown() == 1 and looks._rows[13] > 0.7, "thrown back: it fades as it was")
	for i in ceili(OrbLooks.GROWS / STEP):
		looks.step(view, STEP, 1.0)
	check_equal(looks.shown(), 0, "and is gone")
	view._ramp[2] = ENEMY_RAMP
	looks.step(view, STEP, 1.0)
	view._seq[2] += 1
	view._look[2] = 0
	looks.step(view, STEP, 1.0)
	check_equal(looks.shown(), 0, "its slot is another shot's: it is gone")
	looks.step(null, STEP, 1.0)
	check_equal(looks.shown(), 0, "none with no shots")


## Every slot in use is looked at, LOOKED a step and on from there, one past the view's arrays as an empty one;
## a slot whose shot has ended still holds its look, and is no ball.
func test_a_ball_is_found_in_any_slot() -> void:
	var ball: int = _bits(OrbLooks.WANTED)
	var rows: Array[Array] = []
	for i in OrbLooks.LOOKED + 40:
		rows.append([0, ENEMY_RAMP, 5.0, 3.0])
	var last: int = rows.size() - 1
	for slot: int in [0, 7, last] as Array[int]:
		rows[slot] = [ball, ENEMY_RAMP, 20.0, 3.0]
	var view: ShotView = _view(rows)
	view._alive[7] = 0
	view._high += 10
	var looks: OrbLooks = own(OrbLooks.new()) as OrbLooks
	looks.step(view, STEP, 1.0)
	check_equal(Array(looks._slots), [], "past the first slot, up to LOOKED: none is a ball")
	looks.step(view, STEP, 1.0)
	check_equal(Array(looks._slots), [last, 0], "on from there, round to the first: both that fly")
	for i in 4:
		looks.step(view, STEP, 1.0)
	check_equal(Array(looks._slots), [last, 0], "each once")
