extends "res://tests/support/sigil_rig.gd"
## Cast when Still (content/sigils/cast_when_still/): its staff casts by itself while its holder has not
## moved for 0.4 seconds; any move counts from 0 again.
const ID: StringName = &"cast_when_still"


## `seconds` with the body moved a pixel before each step.
func _walk(body: Actor, seconds: float) -> int:
	var before: int = _casts
	for i in roundi(seconds / Fixture.STEP):
		body.set_local_place(body.position + Vector2(1.0, 0.0))
		_world.run(1, false)
	return _casts - before


func test_it_is_valid_content() -> void:
	var sigil: SigilBase = _check_sigil(ID, &"still")
	check(sigil != null and is_equal_approx(sigil.amount, 0.4), "0.4 seconds")


func test_it_casts_only_while_its_holder_stands_still() -> void:
	var body: Actor = _wizard(ID)
	check_equal(_walk(body, 1.0), 0, "walking: it waits for a press")
	check_equal(_casts_in(0.3125), 0, "stopped under 0.4 s: not yet")
	var still: int = _casts_in(1.0)
	check(still >= 2 and still <= 3, "still: it casts by itself at its own pace (%d)" % still)
	check_equal(_walk(body, 1.0), 0, "walking again: it stops")


func test_its_clock_is_state() -> void:
	var body: Actor = _wizard(ID)
	_walk(body, 0.5)
	_run(0.25)
	_check_through_snapshot(body, 1.0)
