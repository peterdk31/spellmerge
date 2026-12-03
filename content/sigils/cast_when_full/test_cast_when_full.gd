extends "res://tests/support/sigil_rig.gd"
## Cast when Full (content/sigils/cast_when_full/): its staff casts by itself whenever its own pool is
## full, so as fast as its mana comes back.
const ID: StringName = &"cast_when_full"


func test_it_is_valid_content() -> void:
	_check_sigil(ID, &"full")


func test_it_casts_only_while_its_pool_is_full() -> void:
	_staff.mana_regen = 0.0
	var body: Actor = _wizard(ID)
	check_equal(_casts_in(2.0), 1, "full: one cast, then its pool is short of full and it waits")
	body.caster.set_mana(0, 100.0)
	check_equal(_casts_in(2.0), 1, "full again: once more")


func test_it_casts_as_its_mana_comes_back() -> void:
	# 5 mana a second back, a bolt's 5 spent each cast: about one cast a second.
	_staff.mana_regen = 5.0
	var body: Actor = _wizard(ID)
	var casts: int = _casts_in(4.0)
	check(casts >= 3 and casts <= 5, "about once a second (%d in 4 s)" % casts)
	check(not body.caster.sigil_holds(0) or body.caster.mana_of(0) >= body.caster.max_mana_of(0), "it holds only when full")


func test_its_state_through_a_snapshot() -> void:
	_staff.mana_regen = 5.0
	var body: Actor = _wizard(ID)
	_run(0.5)
	_check_through_snapshot(body, 2.0)
