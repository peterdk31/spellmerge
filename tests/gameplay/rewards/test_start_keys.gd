extends "res://tests/support/suite.gd"
## The keys at a run's start (meta progression MP14, the perk Pocket Key; docs/milestones/
## meta-progression.md, "Perks: unlocks in groups"): every player's wizard starts a run with the run stat
## `start_keys` of keys (`KeyBase.START_STAT`) in its currency bag, once a run, with its starting coins:
## none by default, one with the perk set (the run's meta ruling, read by Rewards as a run of rooms
## begins), more by a rule change.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const BAG: StringName = &"currency"

var _world: Fixture
var _rewards: RewardsScript


func before_each() -> void:
	_world = Fixture.new(root)
	_rewards = RewardsScript.new()
	_rewards.events = _world.bus
	_rewards.actors = _world.table
	_rewards.projectiles = _world.projectiles
	_rewards.spells = _world.spells
	_rewards.registry = _world.registry
	_rewards.sim = Sim.seeded(3)
	root.add_child(_rewards)


func after_each() -> void:
	if is_instance_valid(_rewards):
		_rewards.free()
	_world.free_all()


func _tick() -> void:
	_world.frames.tick(Fixture.STEP)
	_rewards.step(Fixture.STEP)


## The run's meta ruling with the perk `id` (content/perks) set.
func _with_perk(id: StringName) -> void:
	var perk: PerkBase = _world.registry.get_resource(PerkBase.FOLDER, id) as PerkBase
	check(perk != null, "the perk '%s' is content" % id)
	var ruling := MetaRuling.new()
	MetaEffects.apply_all(perk.effects, 1, ruling)
	_rewards.sim.meta_ruling = ruling


func test_no_key_at_the_start_by_default() -> void:
	_world.bus.run_stats_ruled.emit([] as Array[StatChange])
	var body: Actor = _world.wizard(0)
	_tick()
	check_equal(body.inventory.count_of(BAG, KeyBase.ID), 0, "no key")
	check_equal(RunStats.base_of(KeyBase.START_STAT), 0.0, "a run stat, 0 by default")


func test_pocket_key_gives_every_player_a_key_once_a_run() -> void:
	_with_perk(&"pocket_key")
	_world.bus.run_stats_ruled.emit([] as Array[StatChange])
	var one: Actor = _world.wizard(0)
	var two: Actor = _world.wizard(1, Vector2(40, 0))
	_tick()
	_tick()
	for body: Actor in [one, two]:
		check_equal(body.inventory.count_of(BAG, KeyBase.ID), 1, "one key, in the currency bag")


func test_a_rule_change_adds_to_the_perk() -> void:
	_with_perk(&"pocket_key")
	_world.bus.run_stats_ruled.emit([StatChange.make(KeyBase.START_STAT, 1.0)] as Array[StatChange])
	var body: Actor = _world.wizard(0)
	_tick()
	check_equal(body.inventory.count_of(BAG, KeyBase.ID), 2, "the perk's and the rule's")
