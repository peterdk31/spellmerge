extends "res://tests/support/sigil_rig.gd"
## Cast after Moving (content/sigils/cast_after_move/): its staff casts by itself for 0.3 seconds after a
## move its holder's spell made ends (`caster_move_finished`: a dash, teleport, leap, pull, swap or recoil;
## the owner, 2026-12-03), never after another's.
const ID: StringName = &"cast_after_move"


func _moved(caster: int, mode: StringName = &"dash") -> void:
	_world.bus.caster_move_finished.emit(caster, mode, Vector2(60.0, 0.0), 0, false)


func test_it_is_valid_content() -> void:
	var sigil: SigilBase = _check_sigil(ID, &"move")
	check(sigil != null and is_equal_approx(sigil.amount, 0.3), "0.3 seconds")


func test_it_casts_only_after_its_holder_s_move() -> void:
	var body: Actor = _wizard(ID)
	check_equal(_casts_in(1.0), 0, "no move: it waits for a press")
	_moved(body.caster.number + 1)
	check_equal(_casts_in(1.0), 0, "another's move is not its holder's")
	_moved(body.caster.number)
	check_equal(_casts_in(0.3125), 1, "after its move: it casts by itself once in its 0.3 s")
	check_equal(_casts_in(1.0), 0, "then it waits again")


func test_any_move_a_card_makes_counts() -> void:
	var body: Actor = _wizard(ID)
	for mode: StringName in [&"teleport", &"leap", &"pull", &"swap", &"recoil"]:
		_run(1.0)
		var before: int = _casts
		_moved(body.caster.number, mode)
		check_equal(_casts_in(0.3125), 1, "after a %s: once" % mode)


func test_its_clock_is_state() -> void:
	var body: Actor = _wizard(ID)
	_run(0.5)
	_moved(body.caster.number)
	_check_through_snapshot(body, 1.0)
