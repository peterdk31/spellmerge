extends "res://tests/support/sigil_rig.gd"
## Cast on Kill (content/sigils/cast_on_kill/): its staff casts by itself for half a second after its
## holder's kill (combat's `enemy_died`, its killer), never for another's.
const ID: StringName = &"cast_on_kill"


func _kill(by: int) -> void:
	_world.bus.enemy_died.emit(by, null, Vector2(40.0, 0.0), -1)


func test_it_is_valid_content() -> void:
	var sigil: SigilBase = _check_sigil(ID, &"kill")
	check(sigil != null and is_equal_approx(sigil.amount, 0.5), "half a second")


func test_it_casts_only_after_its_holder_s_kill() -> void:
	var body: Actor = _wizard(ID)
	check_equal(_casts_in(1.0), 0, "no kill: it waits for a press")
	_kill(body.caster.number + 1)
	check_equal(_casts_in(1.0), 0, "another's kill is not its holder's")
	_kill(body.caster.number)
	var after: int = _casts_in(0.5)
	check(after >= 1 and after <= 2, "after its kill: it casts by itself at its own pace (%d)" % after)
	check_equal(_casts_in(1.0), 0, "half a second on: it waits again")
	_kill(body.caster.number)
	check(_casts_in(0.5) >= 1, "the next kill starts it again")


func test_its_clock_is_state() -> void:
	var body: Actor = _wizard(ID)
	_run(0.5)
	_kill(body.caster.number)
	_run(0.0625)
	_check_through_snapshot(body, 1.0)
