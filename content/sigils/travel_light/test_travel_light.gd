extends "res://tests/support/sigil_rig.gd"
## Travel Light (content/sigils/travel_light/): a sigil that shapes (`SigilBase.shapes`). Its staff's spells deal 25% more
## damage for each of its slots with no card in it, told at once as cards go in and out.
const ID: StringName = &"travel_light"


func test_it_is_valid_content() -> void:
	var sigil: SigilBase = _check_sigil(ID, SigilBase.SHAPES)
	check(sigil != null and sigil.shapes() and is_equal_approx(sigil.empty_slot_damage, 0.25), "a quarter for each empty slot")


func test_each_empty_slot_makes_its_spells_stronger() -> void:
	var body: Actor = _wizard(ID)
	var full: Array[StringName] = [&"bolt", &"bolt", &"bolt"]
	var light: float = _damage(body)
	body.caster.set_staff(0, full)
	var plain: float = _damage(body)
	check(is_equal_approx(light, plain * 1.5), "two of three empty: half as much again (%s, %s)" % [light, plain])
	check_equal(body.inventory.take_sigil(0, ID), Inventory.Refusal.NONE, "taken off")
	body.caster.set_staff(0, [&"bolt"] as Array[StringName])
	check(is_equal_approx(_damage(body), plain), "nothing more")


## An element lent (a spell in the rain) lies in one of its empty slots and is no card of its holder's.
func test_an_element_lent_takes_nothing_of_it() -> void:
	var body: Actor = _wizard(ID)
	var mult: float = body.caster._shaping_of(0).damage(body.caster.cards_of(0), 3)
	body.caster.lend({&"fire": 0} as Dictionary[StringName, int])
	check_equal(body.caster._shaping_of(0).empty_slots, 2, "two empty still")
	check(is_equal_approx(mult, 1.5), "half as much again")


func test_it_comes_through_a_snapshot() -> void:
	var body: Actor = _wizard(ID)
	var was: float = _damage(body)
	_check_through_snapshot(body, 1.0)
	check(is_equal_approx(_damage(body), was), "as strong still")


func _damage(body: Actor) -> float:
	return _installed(body).casts[0].group.spells[0].damage


## The build its casts are made from, as it lies with the spells: not one compiled for the asking.
func _installed(body: Actor) -> CompiledStaff:
	return body.spells._installed[body.caster.number * SpellLimits.STAFFS]
