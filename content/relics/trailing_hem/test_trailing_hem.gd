extends "res://tests/support/relic_rig.gd"
## Trailing Hem (content/relics/trailing_hem/; the owner, 2026-12-22: a hover that is always on, for the
## players too): worn, its wearer hovers over pits and props for as long as it is worn, and off over a pit
## they fall. What a hover does and how it ends: tests/gameplay/actor/test_hover_ends.gd.
const ID: StringName = &"trailing_hem"
const STEP: float = 1.0 / 60.0
const PIT := Rect2(60.0, -200.0, 96.0, 400.0)


func _tick(body: Actor, count: int) -> void:
	for i in count:
		_world.frames.tick(STEP)
		body.tick_step(STEP)
		_world.projectiles.step(STEP)
		_world.combat.step(STEP)


func test_it_is_a_passive_relic_that_hovers() -> void:
	var relic: RelicBase = _check_relic(ID)
	check(relic != null and relic.hovers and relic.tier == LootTier.VERY_RARE, "a very rare relic that hovers")
	var effects: RelicEffects = RelicEffects.of([relic, relic])
	check(effects.hovers and not effects.same_as(null) and not effects.same_as(RelicEffects.new()), "its summary hovers")


## The owner, 2026-12-22: it comes only from the boss that wears it (`EnemyBase.relic_drops`).
func test_no_reward_table_holds_it() -> void:
	for table: RewardTable in _world.registry.get_all(&"rewards"):
		for entry: RewardEntry in table.entries:
			check(entry.id != ID, "a reward table holds it")


func test_only_a_worn_one_hovers_and_copies_hover_as_one() -> void:
	var body: Actor = _wizard([&"bolt"], ID)
	check(body.hovers(), "worn, it hovers")
	check(body.inventory.take_off_relic(0) == Inventory.Refusal.NONE and not body.hovers(), "carried in the bag it does nothing")
	check(body.inventory.wear_relic(0, ID) == Inventory.Refusal.NONE and body.hovers(), "worn again")
	body.inventory.add(ItemStack.of(ItemKinds.RELIC, ID, 1))
	body.inventory.take(ItemKinds.bag_of(ItemKinds.RELIC), ID)
	check(body.hovers(), "two copies, one let go: still")
	check(not _wizard([&"bolt"], &"", 1, Vector2(0.0, 40.0)).hovers(), "a wizard without it does not")


func test_its_wearer_crosses_a_pit_and_falls_with_it_off() -> void:
	_world.projectiles.set_holes([PIT] as Array[Rect2])
	var body: Actor = _wizard([&"bolt"], ID)
	_tick(body, 1)
	_world.hold(0, &"move_right")
	for i in 120:
		_tick(body, 1)
		if PIT.has_point(body.place()):
			break
	_world.release(0, &"move_right")
	_tick(body, 600)
	check(PIT.grow(12.0).has_point(body.place()) and not body.is_falling(), "ten seconds over the pit: %s" % body.place())
	body.inventory.take_off_relic(0)
	body.set_place(PIT.get_center())
	_tick(body, 2)
	check(body.is_falling(), "off, it falls")
