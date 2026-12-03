extends "res://tests/support/sigil_rig.gd"
## Cast every Beat (content/sigils/cast_every_beat/): its staff casts by itself once every 3 seconds,
## counted from when the sigil was put on and from its last cast by itself; a press does not reset it.
const ID: StringName = &"cast_every_beat"


func test_it_is_valid_content() -> void:
	var sigil: SigilBase = _check_sigil(ID, &"beat")
	check(sigil != null and is_equal_approx(sigil.amount, 3.0), "3 seconds")


func test_it_casts_once_each_beat() -> void:
	var body: Actor = _wizard(ID)
	check_equal(_casts_in(2.875), 0, "under 3 s: not yet")
	check_equal(_casts_in(0.25), 1, "at 3 s: once")
	check_equal(_casts_in(2.75), 0, "then it waits its beat")
	check_equal(_casts_in(0.25), 1, "and casts again at the next")
	check(not body.caster.sigil_holds(0), "just cast: it does not hold")


func test_put_on_again_its_beat_starts_over() -> void:
	var body: Actor = _wizard(ID)
	_run(2.0)
	# Taken off and put on again: its beat counts from then.
	body.inventory.take_sigil(0, ID)
	body.inventory.put_sigil(0, ID)
	check_equal(_casts_in(2.875), 0, "counted from when it was put on again")
	check_equal(_casts_in(0.25), 1, "then once")


func test_its_clock_is_state() -> void:
	var body: Actor = _wizard(ID)
	_run(1.5)
	_check_through_snapshot(body, 2.5)


func test_a_cast_by_itself_made_later_still_starts_its_beat() -> void:
	# A cast by itself kept for a landing is made by `cast` with `own`, not by the auto cast's own call.
	var body: Actor = _wizard(ID)
	_run(3.0)
	check(not body.caster.sigil_holds(0), "the beat's own cast reset it")
	_run(2.0)
	check(body.caster.cast(0, false, true), "a cast by itself, made as a landing makes it")
	check_equal(_casts_in(2.875), 0, "its beat counts from that cast")
