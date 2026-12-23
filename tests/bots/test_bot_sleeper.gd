extends "res://tests/support/suite.gd"
## A bot walks up to a boss that lies asleep until a player is near (`BossEntrance`; bench/bots/bot.gd,
## "Travel"), as a player does, so its fight begins (graveyard GY10: the bots stood by the doors for ever).
## A boss made here in a room of its own, on the real autoloads.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const BotScript := preload("res://bench/bots/bot.gd")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const BOSS_ID: StringName = &"test_sleeper"
const LAIR: StringName = &"test_sleeper_lair"
## The most ticks a bot may take from the doors to the boss.
const WALK: int = 600

var flow: FlowScript
var input: Node
var bots: Array[BotScript] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	bots.clear()


func after_each() -> void:
	for bot in bots:
		bot.leave()
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	await commands_applied()


func _sleeper(registry: Node) -> EnemyBase:
	var data: EnemyBase = (registry.call("get_resource", &"enemies", &"ember_imp") as EnemyBase).duplicate() as EnemyBase
	data.id = BOSS_ID
	data.boss = true
	data.biomes = [LAIR] as Array[StringName]
	data.entrance = BossEntrance.new()
	data.entrance.near = 60.0
	data.entrance.seconds = 1.0
	return data


func test_the_bots_wake_it() -> void:
	var registry: Node = root.get_node("Registry")
	if registry.call("get_resource", &"bosses", BOSS_ID) == null:
		registry.call("add", &"bosses", _sleeper(registry))
	flow.run_id_to_play = PinnedRun.pin(registry, ARENA, LAIR, RoomKind.FILL_BOSS)
	for seat in 2:
		var bot := BotScript.new()
		check(bot.join(seat, BotScript.Mode.FIGHTER, input, flow), "bot %d joins" % seat)
		bots.append(bot)
	EventBus.of(root).play_requested.emit(0)
	check_equal(flow.entrances.bodies.size(), 1, "it lies asleep")
	var ticks: int = 0
	while ticks < WALK and not flow.entrances.bodies.is_empty() and (flow.entrances.bodies[0] as Actor).spawn_waits:
		await physics_frame
		ticks += 1
	check(ticks < WALK, "a bot came near and it wakes: %d ticks" % ticks)
