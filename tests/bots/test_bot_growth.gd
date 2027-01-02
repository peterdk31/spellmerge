extends "res://tests/support/suite.gd"
## Bots keep up (run loop RL9b, docs/milestones/run-loop.md, "Bots keep up"; the owner's answer O): four
## fighter bots holding the default starter build play a crypt run to its boss's room, taking drops,
## buying at the shop and merging at the Spellmerger on the way (bench/bots/bot_shop.gd), and their
## builds have grown by then, over its runs: card levels above the first, or relics, and a merge (but in the run that has none, `_merges`). Their standing wizards are healed
## every half second (the playtest's `--sturdy`): this is about the shopping on the way, not the
## fights' balance (tests/content/test_starter_balance.gd). It prints a `BOT GROWTH:` line a bot.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BotScript := preload("res://bench/bots/bot.gd")

const DT: float = 1.0 / 60.0
const PLAYERS: int = 4
## The runs' recordings' seeds (each deals a crypt with a shop and a Spellmerger): whether a build
## grows by the boss depends on what its run's drops and shop offer it, so the party's growth is held
## over the runs. Pinned again on 2026-12-11 (still water's removal re-rolled the maps, and the first
## two seeds' runs grew long), and split over two files so each stays well under the unit runner's
## 900 s a file: this one here, seed 5 in test_bot_growth_more.gd (about 512); each run's party
## grows and merges on its own. Pinned again on 2026-12-15 (the boss's hall's three doorways
## re-rolled the maps; seed 3's merged nowhere): seed 1 (about 424 game seconds), and
## 0x2468_ace0 again (about 297 then; a relic, no merge), whose four bots stood in its first fight's room
## for the whole run, each holding fire for a teammate in its line round the last foe, until a bot
## whose shot is blocked stepped out of the line (`Bot.step_aside`). Split over three files on 2026-12-22, a
## run each: the two here took 731 of the 900 s with nothing beside them, and timed out in the suite. This
## one keeps 0x2468_ace0 (about 330 game seconds on that day's main, all four bots merging); seed 1 is in test_bot_growth_first.gd.
const RUN_SEEDS: Array[int] = [0x2468_ace0]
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
	var frames: Node = root.get_node("Frames")
	if bool(frames.call("is_recording")):
		frames.call("stop_recording")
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


## The runs' seeds this file plays (test_bot_growth_first.gd and test_bot_growth_more.gd play others).
func _run_seeds() -> Array[int]:
	return RUN_SEEDS


## Whether a bot merges in this file's runs.
func _merges() -> bool:
	return true


func test_a_four_bot_runs_builds_grow_by_the_boss() -> void:
	var grown: int = 0
	var shopped: int = 0
	var merged: int = 0
	for run_seed: int in _run_seeds():
		var got: Dictionary = await _run_to_boss(run_seed)
		grown += int(got["grown"])
		shopped += int(got["shopped"])
		merged += int(got["merged"])
	check(shopped > 0, "the bots took, bought or merged on the way")
	check(grown > 0, "the party's builds grew by the boss over the runs (card levels or relics)")
	if _merges():
		check(merged > 0, "a bot merged at a Spellmerger on the way")


## Four bots play the run of `run_seed` to its boss's room: what their shopping came to (`grown`: card
## levels above the first and relics, summed; `shopped`: takes, buys and merges sent; `merged`: merges
## the game made).
func _run_to_boss(run_seed: int) -> Dictionary:
	_bots.clear()
	_at_boss = false
	_merged = 0
	for seat in PLAYERS:
		var bot := BotScript.new()
		check(bot.join(seat, BotScript.Mode.FIGHTER, _input, _flow), "bot %d takes its seat" % seat)
		_bots.append(bot)
	# Recorded under `run_seed`, which deals the run's seed: a run's seed is the frames service's to
	# give (core/sim/sim_seed.gd), and one set on the sim before `start_run` is dealt anew by its
	# `Tick.begin_run` (found 2026-12-04: every run of this test was another map). Play starts it,
	# each seat with the default starter build (no Armory pick).
	var frames: Node = root.get_node("Frames")
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	frames.call("record", &"play_requested", 0, run_seed)
	check(_flow.mode == FlowScript.MODE_RUN and _flow.get_wizard(0) != null, "the crypt run of seed %d starts" % run_seed)
	var ticks: int = 0
	while not _at_boss and ticks < roundi(TIME_LIMIT / DT) and _flow.mode == FlowScript.MODE_RUN:
		_tick.run(DT)
		ticks += 1
		if ticks % HEAL_TICKS == 0:
			for seat in PLAYERS:
				var wizard := _flow.get_wizard(seat) as Actor
				if wizard != null and not wizard.is_down() and wizard.health != null:
					wizard.health.heal(wizard.health.max_health)
	check(_at_boss, "seed %d: the bots reached the boss's room within %d game seconds" % [run_seed, int(TIME_LIMIT)])
	var out: Dictionary = {"grown": 0, "shopped": 0, "merged": _merged}
	for bot in _bots:
		var got: Dictionary = BotScript.ShopScript.growth_of(_flow.get_wizard(bot.player) as Actor)
		out["grown"] = int(out["grown"]) + int(got["levels"]) + int(got["relics"])
		out["shopped"] = int(out["shopped"]) + bot.shop.takes + bot.shop.buys + bot.shop.merges
		print("BOT GROWTH: seed %d, P%d at the boss after %.0f s: took %d, bought %d, merged %d, sold %d; card levels above the first %d, relics %d" % [run_seed, bot.player + 1, float(ticks) * DT, bot.shop.takes, bot.shop.buys, bot.shop.merges, bot.shop.sales, int(got["levels"]), int(got["relics"])])
	for bot in _bots:
		bot.leave()
	_bots.clear()
	frames.call("stop_recording")
	_flow.stop_run()
	for seat in 4:
		_input.leave(seat)
	await commands_applied()
	return out
