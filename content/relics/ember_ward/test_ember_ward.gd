extends "res://tests/support/relic_rig.gd"
## Ember Ward (content/relics/ember_ward/): fire never hurts its holder (a ward, `RelicBase.ward`; Combat takes the
## damage of its element out of every hit on its holder, from any source, and the hit still lands;
## docs/milestones/run-loop.md, "Relics").
const ID: StringName = &"ember_ward"


func test_it_wards_fire_and_nothing_else() -> void:
	_check_ward(ID, &"fire")


func test_two_copies_ward_as_one() -> void:
	# A ward already takes all of its element (the choice of RL7b): a second copy changes nothing.
	var body: Actor = _wizard([&"bolt"], ID)
	body.inventory.add(ItemStack.of(ItemKinds.RELIC, ID, 1))
	check_equal(body.inventory.count_of(ItemKinds.bag_of(ItemKinds.RELIC), ID), 2, "it holds two")
	check_equal(_world.combat.wards_of(body), RelicBase.bit_of(&"fire"), "the same ward")


func test_burning_takes_nothing_and_still_burns() -> void:
	# Its burn's ticks are fire (Combat's `BURN_WARDS`): the burn stays on, the health does not go.
	var body: Actor = _wizard([&"bolt"], ID)
	var full: float = body.health.health
	check(_world.combat.apply_status(-1, body, &"burn", 2.0, 4.0), "it catches fire")
	_world.run(8, false)
	check(_world.combat.has_status(body, &"burn"), "it still burns (the owner's answer S)")
	check_equal(body.health.health, full, "and loses nothing")
	var plain: Actor = _wizard([&"bolt"])
	plain.global_position = Vector2(200.0, 0.0)
	var whole: float = plain.health.health
	_world.combat.apply_status(-1, plain, &"burn", 2.0, 4.0)
	_world.run(8, false)
	check(plain.health.health < whole, "a wizard with no ward burns")
