extends "res://tests/support/suite.gd"
## Bots keep up (run loop RL9b, docs/milestones/run-loop.md, "Bots keep up"; the owner's answer O): four
## fighter bots holding the default starter build play a crypt run to its boss's room, taking drops,
## buying at the shop and merging at the Spellmerger on the way (bench/bots/bot_shop.gd), and their
## builds have grown by then: card levels above the first, or relics. Their standing wizards are healed
## every half second (the playtest's `--sturdy`): this is about the shopping on the way, not the
## fights' balance (tests/content/test_starter_balance.gd). It prints a `BOT GROWTH:` line a bot.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BotScript := preload("res://bench/bots/bot.gd")

const DT: float = 1.0 / 60.0
const PLAYERS: int = 4
## The run's seed: the run of the 4-bot playtest's replay seed 11, whose crypt has a Spellmerger and a
## shop on the way to its boss.
const RUN_SEED: int = 1402821896
## How long the run may take to reach its boss's room (game seconds).
const TIME_LIMIT: float = 1200.0
## Ticks between two heals of the standing wizards.
const HEAL_TICKS: int = 30

var _flow: FlowScript
var _tick: TickScript
var _input: Node
var _events: EventBus
var _bots: Array[BotScript] = []
var _at_boss: bool = false
## The merges the game made for the bots (`card_merged`).
var _merged: int = 0


func before_each() -> void:
	_flow = root.get_node("Flow") as FlowScript
	_tick = root.get_node("Tick") as TickScript
	_input = root.get_node("PlayerInput")
	_events = EventBus.of(root)
	_flow.world_parent = own(Node.new()) as Node
	root.add_child(_flow.world_parent)
	_bots.clear()
	_at_boss = false
	_merged = 0
	_events.connect("room_entered", _on_room_entered)
	_events.connect("card_merged", _on_card_merged)


func after_each() -> void:
	_events.disconnect("room_entered", _on_room_entered)
	_events.disconnect("card_merged", _on_card_merged)
	for bot in _bots:
		bot.leave()
	_bots.clear()
	_flow.stop_run()
	_flow.world_parent = null
	for seat in 4:
		_input.leave(seat)
	await commands_applied()


func _on_room_entered(_room_id: StringName, room: int) -> void:
	var map: BiomeMap = _flow.biome.map if _flow.biome != null else null
	if map != null and room >= 0 and room < map.rooms() and map.room_kinds[room] == &"boss":
		_at_boss = true


func _on_card_merged(_player: int, _card: StringName, _level: int, _coins: int, _at: Vector2) -> void:
	_merged += 1


func test_a_four_bot_runs_builds_grow_by_the_boss() -> void:
	var registry: Node = root.get_node("Registry")
	var default: StarterBuild = StarterBuild.all_of(registry)[0]
	var party := PartyLoadout.new()
	for seat in PLAYERS:
		var bot := BotScript.new()
		check(bot.join(seat, BotScript.Mode.FIGHTER, _input, _flow), "bot %d takes its seat" % seat)
		_bots.append(bot)
		party.put(seat, default.loadout(registry))
	_flow.mode = FlowScript.MODE_RUN
	_tick.begin_run()
	_tick.sim.run_seed = RUN_SEED
	check(_flow.start_run(0, party), "the crypt run starts")
	var ticks: int = 0
	while not _at_boss and ticks < roundi(TIME_LIMIT / DT) and _flow.mode == FlowScript.MODE_RUN:
		_tick.run(DT)
		ticks += 1
		if ticks % HEAL_TICKS == 0:
			for seat in PLAYERS:
				var wizard := _flow.get_wizard(seat) as Actor
				if wizard != null and not wizard.is_down() and wizard.health != null:
					wizard.health.heal(wizard.health.max_health)
	check(_at_boss, "the bots reached the boss's room within %d game seconds" % int(TIME_LIMIT))
	var grown: int = 0
	var shopped: int = 0
	for bot in _bots:
		var got: Dictionary = BotScript.ShopScript.growth_of(_flow.get_wizard(bot.player) as Actor)
		grown += int(got["levels"]) + int(got["relics"])
		shopped += bot.shop.takes + bot.shop.buys + bot.shop.merges
		print("BOT GROWTH: P%d at the boss after %.0f s: took %d, bought %d, merged %d, sold %d; card levels above the first %d, relics %d" % [bot.player + 1, float(ticks) * DT, bot.shop.takes, bot.shop.buys, bot.shop.merges, bot.shop.sales, int(got["levels"]), int(got["relics"])])
	check(shopped > 0, "the bots took, bought or merged on the way")
	check(grown > 0, "the party's builds grew by the boss (card levels or relics)")
	check(_merged > 0, "a bot merged at the Spellmerger on the way")
