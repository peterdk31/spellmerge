extends "res://tests/support/relic_rig.gd"
## Spark Ward (content/relics/spark_ward/): lightning never hurts its holder (a ward, `RelicBase.ward`; Combat takes the
## damage of its element out of every hit on its holder, from any source, and the hit still lands;
## docs/milestones/run-loop.md, "Relics").
const ID: StringName = &"spark_ward"


func test_it_wards_lightning_and_nothing_else() -> void:
	_check_ward(ID, &"lightning")


func test_two_copies_ward_as_one() -> void:
	# A ward already takes all of its element (the choice of RL7b): a second copy changes nothing.
	var body: Actor = _wizard([&"bolt"], ID)
	body.inventory.add(ItemStack.of(ItemKinds.RELIC, ID, 1))
	check_equal(body.inventory.count_of(ItemKinds.bag_of(ItemKinds.RELIC), ID), 2, "it holds two")
	check_equal(_world.combat.wards_of(body), RelicBase.bit_of(&"lightning"), "the same ward")


func test_a_current_through_it_takes_nothing() -> void:
	# A soaked wizard struck by lightning: the hit and the Current it sets off (a reaction of
	# lightning) are both warded, and the soak is spent as ever.
	var body: Actor = _wizard([&"bolt"], ID)
	var full: float = body.health.health
	check(_world.combat.apply_status(-1, body, &"soak", 3.0, 20.0), "it is soaked")
	_world.bus.floor_strike_requested.emit(-1, body, &"lightning", 3.0, 0)
	check(not _world.combat.has_status(body, &"soak"), "the Current ran: its soak is spent")
	check_equal(body.health.health, full, "and nothing of it hurt")
