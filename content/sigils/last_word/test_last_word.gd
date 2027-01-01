extends "res://tests/support/sigil_rig.gd"
## Last Word (content/sigils/last_word/): a sigil that shapes (`SigilBase.shapes`). A foe its staff's spell kills casts
## that spell again from where it fell; put on and taken off, the staff is built anew. What a kill casts, and how it ends, is
## tests/core/test_spells_triggers.gd's.
const ID: StringName = &"last_word"


func test_it_is_valid_content() -> void:
	var sigil: SigilBase = _check_sigil(ID, SigilBase.SHAPES)
	check(sigil != null and sigil.shapes() and sigil.says_own_line(), "it shapes, and says a line of its own")


func test_on_a_staff_its_spells_are_cast_again_and_off_it_they_are_not() -> void:
	var body: Actor = _wizard(ID)
	check(_again(body), "put on: an On Kill that casts the spell again")
	check_equal(_casts_in(3.0), 0, "nothing is cast by itself")
	check(not body.caster.sigil_holds(0), "nor does it ever glow")
	check(body.caster.cast(0), "its holder casts it")
	check_equal(body.inventory.take_sigil(0, ID), Inventory.Refusal.NONE, "taken off")
	check(not _again(body), "the staff is as it was")
	check_equal(body.inventory.count_of(&"sigils", ID), 1, "and the sigil in the bag")


func test_it_comes_through_a_snapshot() -> void:
	var body: Actor = _wizard(ID)
	_check_through_snapshot(body, 1.0)
	check(_again(body), "on it still")


func _again(body: Actor) -> bool:
	return _installed(body).casts[0].group.spells[0].triggers.any(func(trigger: CompiledSpell.Trigger) -> bool: return trigger.again)


## The build its casts are made from, as it lies with the spells: not one compiled for the asking.
func _installed(body: Actor) -> CompiledStaff:
	return body.spells._installed[body.caster.number * SpellLimits.STAFFS]
