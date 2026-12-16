extends "res://tests/support/suite.gd"
## The Runekeeper's boons in the Rewards area (meta progression MP6, docs/milestones/meta-progression.md,
## "Balance"): a foe's coins times `coin_drop_scale` (Rich Dead: the whole part, one more by the
## fraction's chance; a scale of 1 rolls nothing and drops what it carried, as before), and a foe's
## healing drop by the `heal_drop` chance (Mending Drops: none at 0, every foe at 1), a walk-over
## pickup (`PickupReach.WALK_OVER`) a hurt wizard takes, healed by `MetaRules.heal_drop_health`
## through Combat, which a wizard at full health leaves lying; gone with its world, said again after a
## restore.

const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const IMP: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")

var _world: Fixture
var _rewards: RewardsScript
## Every heal_drop_changed [drop, lying] and health_gift_requested [actor, heal].
var _said: Array = []
var _gifts: Array = []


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
	_gifts.clear()
	_world.bus.heal_drop_changed.connect(func(drop: int, _at: Vector2, lying: bool) -> void: _said.append([drop, lying]))
	_world.bus.health_gift_requested.connect(func(actor: int, heal: float, _more: float) -> void: _gifts.append([actor, heal]))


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
	check(_rewards.heals.numbers.is_empty(), "a chance of 0: none")
	check_equal(_rewards.loot._heal_rolls, 0, "and no roll")


func test_mending_drops_lays_a_heal_a_hurt_wizard_takes_by_walking_over_it() -> void:
	var near: Actor = _world.wizard(0, Vector2(0, 0))
	var far: Actor = _world.wizard(1, Vector2(-400, 0))
	_ruled([StatChange.make(&"heal_drop", 1.0)] as Array[StatChange])
	_kill(_foe(0), Vector2(60, 0))
	check_equal(_rewards.heals.numbers.size(), 1, "a chance of 1: a drop where it fell")
	check_equal(_said, [[0, true]], "said lying")
	_rewards.step(Fixture.STEP)
	check_equal(_rewards.heals.numbers.size(), 1, "out of reach: it stays")
	Actor.set_local_place_of(near, Vector2(60.0 + PickupReach.WALK_OVER - 2.0, 0))
	_rewards.step(Fixture.STEP)
	check_equal(_rewards.heals.numbers.size(), 1, "a wizard at full health walks over it and leaves it")
	near.health.health = near.health.max_health - 40.0
	_rewards.step(Fixture.STEP)
	check(_rewards.heals.numbers.is_empty(), "a hurt wizard within the walk-over reach takes it")
	check_equal(_said.back(), [0, false], "said gone")
	var rules: MetaRules = _world.registry.get_resource(&"meta", &"meta_rules") as MetaRules
	check_equal(_gifts, [[near.id, float(rules.heal_drop_health)]], "healed by the content's heal_drop_health, through Combat")
	check(far != null, "the far wizard took nothing")


func test_heal_drops_go_with_their_world_and_are_said_again_after_a_restore() -> void:
	_world.wizard(0, Vector2(-400, 0))
	_ruled([StatChange.make(&"heal_drop", 1.0)] as Array[StatChange])
	_kill(_foe(0), Vector2(60, 0))
	_kill(_foe(0), Vector2(90, 0))
	_said.clear()
	_rewards.rebuild_derived()
	check_equal(_said, [[0, true], [1, true]], "a restore says each lying again")
	_said.clear()
	_world.bus.room_entered.emit(&"start", EventsScript.FIRST_ROOM)
	check(_rewards.heals.numbers.is_empty(), "a new world: gone")
	check_equal(_said, [[0, false], [1, false]], "each said gone")


const EventsScript := preload("res://core/events/events.gd")
