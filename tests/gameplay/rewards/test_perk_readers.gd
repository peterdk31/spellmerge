extends "res://tests/support/suite.gd"
## The Rewards area's perk rows (meta progression MP14b, docs/milestones/meta-progression.md, "Perks:
## unlocks in groups"): each reads its own run stat of the run's meta ruling as a run of rooms begins,
## never a perk by id. Merger's Thumb (`merge_price_scale` × 0.75) makes a merge cheaper; Fence's Eye
## (`sell_scale` × 1.5) a sale richer; Spare Rune (`start_reward_rerolls` + 1) a second reroll at the
## start; Lucky Start (`first_treasure_bonus` + 1) a second offer for each seat at the run's first
## treasure clear only, lying a step below its first; Second Wind (`biome_heals` + 1) a healing potion
## by the party as each world of a run begins, never in the hub.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const EventsScript := preload("res://core/events/events.gd")
const CURRENCY: StringName = &"currency"

var _world: Fixture
var _rewards: RewardsScript
## Every `walk_over_drop_requested` as [kind, id, count, room].
var _drops: Array[Array] = []


func before_each() -> void:
	_world = Fixture.new(root)
	_rewards = RewardsScript.new()
	_rewards.events = _world.bus
	_rewards.actors = _world.table
	_rewards.projectiles = _world.projectiles
	_rewards.spells = _world.spells
	_rewards.registry = _world.registry
	_rewards.sim = Sim.seeded(11)
	root.add_child(_rewards)
	_drops.clear()
	_world.bus.walk_over_drop_requested.connect(func(stack: ItemStack, _at: Vector2, room: int) -> void: _drops.append([stack.kind, stack.id, stack.count, room]))


func after_each() -> void:
	if is_instance_valid(_rewards):
		_rewards.free()
	_world.free_all()


func _tick() -> void:
	_world.frames.tick(Fixture.STEP)
	_rewards.step(Fixture.STEP)


## A run of rooms begins with the perks `ids` (content/perks) set: the run's meta ruling, then the run's
## stats ruled (Run's, with none of its own).
func _run_with(ids: Array[StringName]) -> void:
	var ruling := MetaRuling.new()
	for id: StringName in ids:
		var perk: PerkBase = _world.registry.get_resource(PerkBase.FOLDER, id) as PerkBase
		check(perk != null, "the perk '%s' is content" % id)
		if perk != null:
			MetaEffects.apply_all(perk.effects, 1, ruling)
	_rewards.sim.meta_ruling = ruling
	_world.bus.run_stats_ruled.emit([] as Array[StatChange])


func _clear(room: int, table: StringName) -> void:
	_world.bus.room_cleared.emit(&"test_room", room)
	_world.bus.room_rewards_due.emit(room, table, PackedVector2Array([Vector2(0, 0), Vector2(40, 0), Vector2(80, 0), Vector2(120, 0)]))
	_rewards.step(Fixture.STEP)


func test_mergers_thumb_makes_a_merge_cheaper() -> void:
	_world.wizard(0)
	_run_with([] as Array[StringName])
	var plain: int = _rewards.merge_price_for(0, CardLevels.FIRST)
	_run_with([&"mergers_thumb"] as Array[StringName])
	check_equal(_rewards.merge_price_for(0, CardLevels.FIRST), Merger.price_for(CardLevels.FIRST, 0.75), "three quarters of the price")
	check(_rewards.merge_price_for(0, CardLevels.FIRST) < plain, "cheaper than %d" % plain)


func test_fences_eye_makes_a_sale_richer() -> void:
	_world.wizard(0)
	_run_with([] as Array[StringName])
	var card: StringName = &"fire"
	var plain: int = _rewards.sell_price_for(0, card)
	_run_with([&"fences_eye"] as Array[StringName])
	check_equal(_rewards.sell_price_for(0, card), Altars.scaled(plain, 1.5), "half again as much")
	check(_rewards.sell_price_for(0, card) > plain, "richer than %d" % plain)


func test_spare_rune_gives_a_second_reroll_at_the_start() -> void:
	_run_with([&"spare_rune"] as Array[StringName])
	var body: Actor = _world.wizard(0)
	_tick()
	check_equal(body.inventory.count_of(CURRENCY, RerollBase.REWARD), 2, "two reward rerolls")


func test_lucky_start_gives_a_second_chest_at_the_first_treasure_clear_only() -> void:
	_run_with([&"lucky_start"] as Array[StringName])
	_world.wizard(0)
	_world.wizard(1, Vector2(40, 0))
	_tick()
	_clear(3, &"treasure")
	check_equal([_rewards.waiting_of(0).size(), _rewards.waiting_of(1).size()], [2, 2], "two offers each at the first treasure clear")
	_clear(4, &"treasure")
	check_equal([_rewards.waiting_of(0).size(), _rewards.waiting_of(1).size()], [3, 3], "one more each at the next")


func test_no_second_chest_without_the_perk() -> void:
	_run_with([] as Array[StringName])
	_world.wizard(0)
	_tick()
	_clear(3, &"treasure")
	check_equal(_rewards.waiting_of(0).size(), 1, "one offer")
	var table: RewardTable = _world.registry.get_resource(&"rewards", &"treasure") as RewardTable
	check_equal(table.first_bonus, &"first_treasure_bonus", "the treasure table names Lucky Start's row")
	check_equal(table.problems(), PackedStringArray(), "and has no problems")


func test_second_wind_lays_a_potion_as_each_world_of_a_run_begins() -> void:
	_run_with([&"second_wind"] as Array[StringName])
	_world.wizard(0)
	_world.bus.room_entered.emit(&"test_room", EventsScript.FIRST_ROOM)
	_tick()
	_tick()
	var potion: StringName = MetaRules.new().heal_drop_potion
	check_equal(_drops.size(), 1, "one drop")
	if _drops.size() == 1:
		check_equal(_drops[0].slice(0, 3), [ItemKinds.POTION, potion, 1], "a small healing potion, as a walk-over drop")
	_world.bus.room_entered.emit(&"test_room", EventsScript.FIRST_ROOM)
	_tick()
	check_equal(_drops.size(), 2, "another as the next world begins")


func test_no_potion_in_the_hub_or_without_the_perk() -> void:
	# The hub: no run stats ruled.
	_rewards.sim.meta_ruling = MetaRuling.new()
	_world.wizard(0)
	_world.bus.room_entered.emit(&"hub", EventsScript.FIRST_ROOM)
	_tick()
	check(_drops.is_empty(), "none in the hub")
	_run_with([] as Array[StringName])
	_world.bus.room_entered.emit(&"test_room", EventsScript.FIRST_ROOM)
	_tick()
	check(_drops.is_empty(), "none without the perk")
