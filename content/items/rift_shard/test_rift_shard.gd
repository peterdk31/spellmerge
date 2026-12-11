extends "res://tests/support/suite.gd"
## The rift shard (open-world OW13, docs/milestones/open-world.md, "D. Pocket worlds";
## content/items/rift_shard): a fabled curio kept beside the potions whose use, consumed, asks Flow for
## a pocket world's portal where its user stands (`pocket_open_requested`). Its data is sound, the
## registry finds it under `items` as a curio, its tier is its own (fabled), it lies in the pocket
## chest's table, and its use through the inventory takes it and asks for the portal.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const SHARD: CurioBase = preload("res://content/items/rift_shard/rift_shard.tres")


func test_it_is_sound() -> void:
	check_equal(SHARD.problems(), PackedStringArray(), "its data")
	check_equal(SHARD.id, &"rift_shard", "its id is its folder's")
	check_equal(SHARD.shown_name(), "Rift Shard", "its name")
	var registry: Node = root.get_node("Registry")
	check(registry.call("get_resource", &"items", &"rift_shard") == SHARD, "the registry finds it under items")
	check_equal(ItemKinds.kind_of(SHARD), ItemKinds.CURIO, "a curio")
	check_equal(ItemKinds.bag_of(ItemKinds.CURIO), &"potions", "kept beside the potions")
	check_equal(ItemKinds.kind_in(&"potions", &"rift_shard"), ItemKinds.CURIO, "known by its bag and id alone")
	check(SHARD.icon != null and SHARD.icon_small != null, "its icons, 2x and 1x")


func test_its_tier_is_its_own_fabled() -> void:
	var registry: Node = root.get_node("Registry")
	check_equal(LootTier.of_item(ItemKinds.CURIO, &"rift_shard", registry, null), LootTier.FABLED, "fabled (the plan: a top-tier usable item)")


func test_its_use_opens_a_pocket_and_is_consumed() -> void:
	var use: ItemUse = SHARD.use_of()
	check(use != null and use.opens_pocket, "its use opens a pocket")
	check(use.consumed, "consumed")
	check(not use.gives_health(), "it heals nothing")
	check(not use.wasted_on(100.0, 100.0), "never refused as wasted on a whole body")
	check(ItemKinds.usable(&"potions", &"rift_shard", root.get_node("Registry")), "usable: it binds to a d-pad arm")


func test_a_pocket_chest_may_hold_one() -> void:
	var table := root.get_node("Registry").call("get_resource", &"rewards", &"pocket") as RewardTable
	check(table != null, "the pocket chest's table")
	var found: bool = false
	for entry: RewardEntry in table.entries:
		if entry.kind == ItemKinds.CURIO and entry.id == &"rift_shard":
			found = true
	check(found, "a rift shard is one of its lines")


func test_used_from_the_bag_it_asks_for_a_portal_where_its_user_stands() -> void:
	var world := Fixture.new(root)
	var wizard: Actor = world.wizard(0, Vector2(40.0, 24.0))
	world.run(1)
	check(wizard.inventory.add(ItemStack.of(ItemKinds.CURIO, &"rift_shard", 2)), "two shards taken")
	var asked: Array = []
	var heard := func(actor: int, place: Vector2, kind: StringName, id: StringName) -> void: asked.append([actor, place, kind, id])
	world.bus.pocket_open_requested.connect(heard)
	world.bus.bag_use_requested.emit(0, &"potions", &"rift_shard", wizard.key())
	world.run(1)
	world.bus.pocket_open_requested.disconnect(heard)
	check_equal(asked.size(), 1, "asked once")
	if asked.size() == 1:
		check_equal(asked[0][0], wizard.id, "by its user")
		check(asked[0][1].distance_to(wizard.place()) < 4.0, "where it stands")
		check_equal([asked[0][2], asked[0][3]], [ItemKinds.CURIO, &"rift_shard"], "the shard named, to lay back down if refused")
	check_equal(wizard.inventory.count_of(&"potions", &"rift_shard"), 1, "one taken")
	world.free_all()
