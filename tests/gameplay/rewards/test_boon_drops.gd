extends "res://tests/support/suite.gd"
## The Runekeeper's boons in the Rewards area (meta progression MP6, docs/milestones/meta-progression.md,
## "Balance"): a foe's coins times `coin_drop_scale` (Rich Dead: the whole part, one more by the
## fraction's chance; a scale of 1 rolls nothing and drops what it carried, as before), and a foe's
## healing potion by the `heal_drop` chance (Mending Drops: none at 0, every foe at 1): the content's
## `MetaRules.heal_drop_potion`, one copy, sent to the Items area as a walk-over drop
## (`walk_over_drop_requested`; MP6b, the owner's of 2026-12-16: "Into the bag"), which a wizard walks
## into its bag (tests/gameplay/items/test_items.gd) and drinks like any potion.

const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const IMP: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")

var _world: Fixture
var _rewards: RewardsScript
## Every walk_over_drop_requested [kind, id, count, place, room].
var _said: Array = []


func before_each() -> void:
	_world = Fixture.new(root)
	_rewards = RewardsScript.new()
	_rewards.events = _world.bus
	_rewards.actors = _world.table
	_rewards.projectiles = _world.projectiles
	_rewards.spells = _world.spells
	_rewards.registry = _world.registry
	_rewards.sim = Sim.seeded(7)
	root.add_child(_rewards)
	_said.clear()
	_world.bus.walk_over_drop_requested.connect(func(stack: ItemStack, place: Vector2, room: int) -> void: _said.append([stack.kind, stack.id, stack.count, place, room]))


func after_each() -> void:
	if is_instance_valid(_rewards):
		_rewards.free()
	_world.free_all()


## The run's stats ruled with `changes` (as a run of rooms begins: the meta's and the run's).
func _ruled(changes: Array[StatChange]) -> void:
	_world.bus.run_stats_ruled.emit(changes)


## A foe of the imp's data carrying `coins` (always dropped), in the tree so it carries them, of the
## fight room `room`.
func _foe(coins: int, room: int = 2) -> Actor:
	var data: EnemyBase = IMP.duplicate()
	data.coins = coins
	data.coins_most = 0
	data.coin_drop_chance = 1.0
	var foe := Actor.new()
	foe.data = data
	foe.room = room
	foe.home_room = room
	foe.events = _world.bus
	foe.combat = _world.combat
	foe.projectiles = _world.projectiles
	foe.spells = _world.spells
	foe.actors = _world.table
	foe.sim = Sim.seeded(7)
	root.add_child(foe)
	foe.ticking = false
	return foe


func _kill(foe: Actor, at: Vector2) -> void:
	_world.bus.enemy_died.emit(0, foe, at, -1)
	foe.free()


func test_a_scale_of_one_drops_what_it_carried_and_rolls_nothing() -> void:
	_world.wizard(0, Vector2(-400, 0))
	_ruled([] as Array[StatChange])
	_kill(_foe(3), Vector2(40, 0))
	check_equal(_rewards.coins_lying().size(), 3, "three carried, three laid")
	check_equal(_rewards.loot._coin_more_rolls, 0, "no roll for a scale of 1")


func test_rich_dead_scales_a_foes_coins() -> void:
	_world.wizard(0, Vector2(-400, 0))
	_ruled([StatChange.make(&"coin_drop_scale", 1.0)] as Array[StatChange])
	_kill(_foe(3), Vector2(40, 0))
	check_equal(_rewards.coins_lying().size(), 6, "× 2: six laid")
	check_equal(_rewards.loot._coin_more_rolls, 0, "a whole scale: no fraction, no roll")


func test_a_fraction_of_a_coin_is_one_more_by_its_chance() -> void:
	var loot := Loot.new()
	var more: int = 0
	var rolls: int = 200
	for key in rolls:
		var count: int = loot.coins(3, 1.1, key, Sim.seeded(5))
		check(count == 3 or count == 4, "3.3: three or four (%d)" % count)
		if count == 4:
			more += 1
	check(more > rolls / 10 and more < rolls / 2, "about three in ten get one more (%d of %d)" % [more, rolls])
	check_equal(Loot.new().coins(3, 1.1, 9, Sim.seeded(5)), Loot.new().coins(3, 1.1, 9, Sim.seeded(5)), "the same seed and key, the same")
	check_equal(loot.coins(0, 2.0, 1, Sim.seeded(5)), 0, "nothing carried, nothing dropped")


func test_no_heal_drop_by_default() -> void:
	_world.wizard(0, Vector2(-400, 0))
	_ruled([] as Array[StatChange])
	for i in 5:
		_kill(_foe(0), Vector2(40 + i, 0))
	check(_said.is_empty(), "a chance of 0: none")
	check_equal(_rewards.loot._heal_rolls, 0, "and no roll")


func test_mending_drops_drops_the_contents_potion_as_a_walk_over_drop() -> void:
	_world.wizard(0, Vector2(-400, 0))
	_ruled([StatChange.make(&"heal_drop", 1.0)] as Array[StatChange])
	_kill(_foe(0, 3), Vector2(60, 0))
	var rules: MetaRules = _world.registry.get_resource(&"meta", &"meta_rules") as MetaRules
	check_equal(_said, [[ItemKinds.POTION, rules.heal_drop_potion, 1, Vector2(60, 0), 3]], "a chance of 1: one potion where it fell, of its home room")
	check_equal(rules.heal_drop_potion, &"small_healing", "the Small Healing Potion")
	check(_world.registry.get_resource(&"potions", rules.heal_drop_potion) is PotionBase, "a potion the registry has")


func test_a_foe_with_no_home_room_drops_no_potion() -> void:
	_world.wizard(0, Vector2(-400, 0))
	_ruled([StatChange.make(&"heal_drop", 1.0)] as Array[StatChange])
	var foe: Actor = _foe(0)
	foe.home_room = -1
	_kill(foe, Vector2(60, 0))
	check(_said.is_empty(), "a placed dummy: none")
