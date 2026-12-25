extends "res://tests/support/relic_rig.gd"
## Rime Ward (content/relics/rime_ward/): frost never hurts its holder (a ward, `RelicBase.ward`; Combat takes the
## damage of its element out of every hit on its holder, from any source, and the hit still lands;
## docs/milestones/run-loop.md, "Relics").
const ID: StringName = &"rime_ward"


func test_it_wards_frost_and_nothing_else() -> void:
	_check_ward(ID, &"frost")


func test_two_copies_ward_as_one() -> void:
	# A ward already takes all of its element (the choice of RL7b): a second copy changes nothing.
	var body: Actor = _wizard([&"bolt"], ID)
	body.inventory.add(ItemStack.of(ItemKinds.RELIC, ID, 1))
	check_equal(body.inventory.count_of(ItemKinds.bag_of(ItemKinds.RELIC), ID), 2, "it holds two")
	check_equal(_world.combat.wards_of(body), RelicBase.bit_of(&"frost"), "the same ward")


func test_it_is_still_chilled_and_its_shatter_takes_nothing() -> void:
	# The owner's answer S: a frost-warded wizard is still chilled. A shatter of its chill (a reaction
	# with frost in it) is warded; the storm hit that set it off is not.
	var body: Actor = _wizard([&"bolt"], ID)
	var full: float = body.health.health
	check(_world.combat.apply_status(-1, body, &"chill", 3.0, 30.0), "it is chilled")
	check(_world.combat.has_status(body, &"chill"), "the chill lands")
	_world.bus.floor_strike_requested.emit(-1, body, &"storm", 2.0, 0)
	check_equal(body.health.health, full - 2.0, "only the storm's own 2: the shatter's 6 is warded")
