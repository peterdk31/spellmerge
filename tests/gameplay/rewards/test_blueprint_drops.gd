extends "res://tests/support/suite.gd"
## The blueprints on the floor (meta progression MP9, docs/milestones/meta-progression.md, "Blueprints";
## gameplay/rewards/blueprint_drops.gd): with a new save's meta, the Old Broom drops 2 blueprints round
## where it fell, each a different locked item's the save has not found, in that item's tier; the
## crypt's elites 1 at a chance of 0.05; the Bound Three 1 at its lair's clear, with its pile; one is
## taken by the first standing wizard whose feet reach it (`blueprint_taken`, for the save), never laid
## twice in a run; none with a meta of everything (tests and bots: the game as before, roll for roll),
## none in a dev run, none past the run's outcome; gone with its world; said again after a restore.

const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const IMP: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")
const EventsScript := preload("res://core/events/events.gd")

var _world: Fixture
var _rewards: RewardsScript
## Every blueprint_taken [seat, id] and blueprint_changed [sheet, at, id, tier, lying].
var _taken: Array = []
var _said: Array = []


func before_each() -> void:
	_world = Fixture.new(root)
	_rewards = _make(7, RunMeta.new())
	_taken.clear()
	_said.clear()
	_world.bus.blueprint_taken.connect(func(seat: int, id: StringName) -> void: _taken.append([seat, id]))
	_world.bus.blueprint_changed.connect(func(sheet: int, at: Vector2, id: StringName, tier: int, lying: bool) -> void: _said.append([sheet, at, id, tier, lying]))


func after_each() -> void:
	if is_instance_valid(_rewards):
		_rewards.free()
	_world.free_all()


## A Rewards area on a sim seeded `seed` whose run plays by `meta`.
func _make(seed: int, meta: RunMeta) -> RewardsScript:
	var made := RewardsScript.new()
	made.events = _world.bus
	made.actors = _world.table
	made.projectiles = _world.projectiles
	made.spells = _world.spells
	made.registry = _world.registry
	made.sim = Sim.seeded(seed)
	made.sim.meta = meta
	made.sim.rule_meta()
	root.add_child(made)
	return made


## A body of enemy id `id` (an elite with `elite`) of the fight room `room` dying at `at`.
func _dies(id: StringName, at: Vector2, room: int = RoomGrid.NO_PLACE, elite: bool = false) -> void:
	var body := Actor.new()
	body.data = IMP.duplicate() as EnemyBase
	body.data.id = id
	body.data.coins = 0
	body.home_room = room
	if elite:
		body.elite_card = &"fire"
	_world.bus.enemy_died.emit(0, body, at, -1)
	body.free()


func test_a_boss_drops_two_different_blueprints_round_where_it_fell() -> void:
	_dies(&"old_broom", Vector2(60, 40))
	var sheets: BlueprintDrops = _rewards.sheets
	check_equal(sheets.numbers.size(), 2, "2 blueprints (answer 24)")
	check(sheets.ids[0] != sheets.ids[1], "each a different item's")
	var pool: ContentPool = _rewards.sim.pool_of(_world.registry)
	for at in sheets.ids.size():
		check(pool.blueprints_unfound().has(sheets.ids[at]), "%s: a locked item whose blueprint is not found" % sheets.ids[at])
		check_equal(sheets.tiers[at], pool.blueprint_tier(sheets.ids[at]), "drawn in its item's tier")
		check(sheets.at[at] != Vector2(60, 40), "round where it fell, off its pile")
	check_equal(_rewards.dust.numbers.size(), 1, "its pile of Runedust where it fell too")
	check_equal(_said.size(), 2, "each said to the look")
	check(bool(_said[0][4]) and StringName(_said[0][2]) == sheets.ids[0], "said lying, with its id and tier")


func test_a_wizard_takes_one_for_the_save_and_it_is_never_laid_twice() -> void:
	_world.wizard(1, Vector2(200, 0))
	_world.frames.tick(Fixture.STEP)
	_dies(&"old_broom", Vector2(200, 8))
	var first: StringName = _rewards.sheets.ids[0]
	_rewards.sheets.at[1] = Vector2(-500, 0)
	_rewards.step(Fixture.STEP)
	check_equal(_taken, [[1, first]], "the first wizard whose feet reach it takes it (shared, first come)")
	check_equal(_rewards.sheets.numbers.size(), 1, "the one nobody reaches lies there still")
	check(not bool(_said.back()[4]), "the taken one said gone")
	for i in 30:
		_dies(&"old_broom", Vector2(i * 40, 900))
	var all: Array[StringName] = []
	for id: StringName in _rewards.sheets.ids:
		check(not all.has(id) and id != first, "%s laid once a run" % id)
		all.append(id)


func test_none_with_a_meta_of_everything_and_no_roll() -> void:
	_rewards.free()
	_rewards = _make(7, RunMeta.everything())
	_dies(&"old_broom", Vector2.ZERO)
	for i in 50:
		_dies(&"ember_imp", Vector2(i, 0), RoomGrid.NO_PLACE, true)
	check(_rewards.sheets.numbers.is_empty() and _said.is_empty(), "nothing to find: none laid")
	check_equal([_rewards.loot._blueprint_rolls, _rewards.loot._blueprint_picks], [0, 0], "and nothing rolled: tests and bots roll as before")


func test_elites_drop_one_rarely_the_same_on_the_same_seed() -> void:
	for i in 400:
		_dies(&"ember_imp", Vector2(i, 0), RoomGrid.NO_PLACE, true)
	var dropped: int = _rewards.sheets.numbers.size()
	check(dropped >= 5 and dropped <= 40, "about one elite in twenty drops one (%d of 400)" % dropped)
	check_equal(_rewards.loot._blueprint_rolls, 400, "a roll each, counted")
	var first: Array[StringName] = _rewards.sheets.ids.duplicate()
	_rewards.free()
	_rewards = _make(7, RunMeta.new())
	for i in 400:
		_dies(&"ember_imp", Vector2(i, 0), RoomGrid.NO_PLACE, true)
	check_equal(_rewards.sheets.ids, first, "the same seed, the same blueprints")
	_dies(&"ember_imp", Vector2.ZERO)
	check_equal(_rewards.loot._blueprint_rolls, 400, "a foe that is no elite rolls nothing")


func test_the_bound_three_drops_one_at_its_lair_s_clear() -> void:
	_dies(&"bound_three", Vector2(10, 10), 4)
	check(_rewards.sheets.numbers.is_empty(), "nothing as its body falls")
	_world.bus.burst_paid.emit(1, _data(&"bound_three"), 0, Vector2(30, 10))
	_world.bus.room_cleared.emit(&"lair", 4)
	_rewards.step(Fixture.STEP)
	check_equal(_rewards.sheets.numbers.size(), 1, "1, at its lair's clear (answer 24)")
	check_equal(_rewards.dust.at, PackedVector2Array([Vector2(30, 10)]), "its pile where its last piece fell")
	check(_rewards.sheets.at[0].distance_to(Vector2(30, 10)) < 20.0, "its blueprint beside it")


func _data(id: StringName) -> EnemyBase:
	var data: EnemyBase = IMP.duplicate() as EnemyBase
	data.id = id
	return data


func test_a_dev_run_and_the_run_s_outcome_lay_none_and_take_up_what_lies() -> void:
	_dies(&"old_broom", Vector2.ZERO)
	_world.bus.dev_run_marked.emit()
	check(_rewards.sheets.numbers.is_empty() and not bool(_said.back()[4]), "a dev run: what lies is gone, said gone")
	_dies(&"old_broom", Vector2.ZERO)
	check(_rewards.sheets.numbers.is_empty(), "and none more (answer 18)")
	_rewards.free()
	_rewards = _make(8, RunMeta.new())
	_dies(&"old_broom", Vector2.ZERO)
	_world.bus.run_outcome_decided.emit(true)
	_dies(&"old_broom", Vector2.ZERO)
	check(_rewards.sheets.numbers.is_empty(), "the run's outcome: lost, none more (answer 41, as the piles)")


func test_gone_with_its_world_and_said_again_after_a_restore() -> void:
	_dies(&"old_broom", Vector2.ZERO)
	var numbers: PackedInt32Array = _rewards.sheets.numbers.duplicate()
	_said.clear()
	_rewards.rebuild_derived()
	check_equal(_said.size(), 2, "a restore says each again")
	_world.bus.room_entered.emit(&"next", EventsScript.FIRST_ROOM)
	check(_rewards.sheets.numbers.is_empty() and not bool(_said.back()[4]), "a new world: gone, said gone")
	check_equal(_rewards.sheets.given.size(), numbers.size(), "never laid again in the run")
	_rewards.begin_run()
	check(_rewards.sheets.given.is_empty() and _rewards.sheets.next == 0, "a run's start: a fresh one's")


func test_a_chamber_left_brings_its_blueprints_along() -> void:
	_world.wizard(1, Vector2(-500, 0))
	_world.frames.tick(Fixture.STEP)
	_dies(&"old_broom", Vector2(60, 40))
	var lay: Array[StringName] = _rewards.sheets.ids.duplicate()
	_world.bus.chamber_left.emit(4)
	check_equal(_taken, [[1, lay[0]], [1, lay[1]]], "both, for the first seat with a wizard")
	check(_rewards.sheets.numbers.is_empty(), "none left lying")
