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


func test_each_staff_keeps_its_own_beat() -> void:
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
