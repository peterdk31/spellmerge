extends "res://tests/support/relic_rig.gd"
## The Pocket Watch (content/relics/pocket_watch/; the owner, 2026-12-26): used, its wearer's side plays on
## for two seconds while everything else stands, and it recharges. What stands and how it goes on:
## tests/core/test_stopped_time.gd.
const ID: StringName = &"pocket_watch"
const STEP: float = 1.0 / 60.0

var _refused: Array[String] = []


func before_each() -> void:
	super()
	_refused.clear()
	_world.bus.inventory_refused.connect(func(_player: int, reason: String) -> void: _refused.append(reason))


func _use(body: Actor) -> void:
	_refused.clear()
	_world.bus.quick_use_requested.emit(0, body.inventory.quick_slot_of(ItemKinds.bag_of(ItemKinds.RELIC), ID))


func test_it_is_an_active_relic_that_stops_time() -> void:
	var relic: RelicBase = _check_active_relic(ID)
	check(relic != null and relic.tier == LootTier.VERY_RARE, "a very rare relic")
	var stop := relic.active_use.effect as StopTimeUse
	check(stop != null and stop.seconds == 2.0, "it stops time for two seconds")
	check(relic.active_use.cooldown >= 20.0 * stop.seconds, "a long wait between")
	check(relic.description.length() <= 90, "its text is short")


func test_no_enemy_may_wear_it() -> void:
	var relic := root.get_node("Registry").call(&"get_resource", &"relics", ID) as RelicBase
	check(not relic.foe_problems(true).is_empty(), "refused in an enemy's data")


func test_used_its_wearers_side_plays_on_and_all_else_stands() -> void:
	var body: Actor = _wizard([&"bolt"], ID)
	var stopped: StoppedTime = body.actors.stopped
	_use(body)
	check_equal(_refused, [] as Array[String], "nothing refused")
	check(stopped.is_on(), "from the next steps on")
	stopped.step(STEP)
	check(stopped.stands(body.actors.TEAM_ENEMIES) and stopped.stands(body.actors.TEAM_WORLD) and not stopped.stands(body.team()), "theirs stands, not ours")
	var steps: int = 1
	while stopped.left > 0.0 and steps < 1000:
		stopped.step(STEP)
		steps += 1
	check_equal(steps - 1, 120, "two seconds of steps")
	check(not stopped.stands(body.actors.TEAM_ENEMIES), "and goes on")
	check(body.inventory.recharge_left(ItemKinds.bag_of(ItemKinds.RELIC), ID) > 0.0, "it recharges")


func test_a_second_watch_is_refused_while_time_stands() -> void:
	var body: Actor = _wizard([&"bolt"], ID)
	body.actors.stopped.stop_all_but(body.team(), 1.0)
	_use(body)
	check_equal(_refused, [StopTimeUse.STANDS_ALREADY] as Array[String], "not twice")
	check_equal(body.inventory.recharge_left(ItemKinds.bag_of(ItemKinds.RELIC), ID), 0.0, "nothing spent")
