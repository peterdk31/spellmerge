extends "res://tests/support/sigil_rig.gd"
## Cast when Drained (content/sigils/cast_when_drained/): its staff casts by itself while its own pool
## is below a quarter of its most, with what mana is left.
const ID: StringName = &"cast_when_drained"


func test_it_is_valid_content() -> void:
	var sigil: SigilBase = _check_sigil(ID, &"drained")
	check(sigil != null and is_equal_approx(sigil.amount, 0.25), "a quarter")


func test_it_casts_only_while_its_pool_runs_low() -> void:
	_staff.mana_regen = 0.0
	var body: Actor = _wizard(ID)
	check_equal(_casts_in(1.0), 0, "full: it waits for a press")
	body.caster.set_mana(0, 30.0)
	check_equal(_casts_in(1.0), 0, "at 30 of 100: not yet")
	body.caster.set_mana(0, 20.0)
	check_equal(_casts_in(3.0), 4, "at 20: four 5-mana bolts, then its pool is empty")


func test_its_state_through_a_snapshot() -> void:
	_staff.mana_regen = 0.0
	var body: Actor = _wizard(ID)
	body.caster.set_mana(0, 20.0)
	_run(0.25)
	_check_through_snapshot(body, 1.0)
