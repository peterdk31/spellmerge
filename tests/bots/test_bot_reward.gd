extends "res://tests/support/suite.gd"
## A bot takes a reward the way the game offers one now (RL3b, #1112: an ordinary fight offers
## nothing, only a chest room's clear does; gameplay/rewards/README.md, gameplay/flow/README.md): on
## the real autoloads, in the split test map (tests/support/biome_maps.gd: the start room 0, the
## antechamber 1, the court 2) with the court a challenge room (a chest room) holding one imp, one
## fighter bot walks there by its own travel (bench/bots/bot.gd, "Travel": it walks only to a fight
## still to come, never to a reward room with none) and beats the imp, the room's clear rolls its
## chest and it lies as the bot's item, and the bot answers it with the reward menu's command
## (`Bot.pick_reward`, through `rewards_waiting_changed` and the frames service), as a player's A
## does. The test fails if the bot never sees an offer, so it cannot go silent.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
const BotScript := preload("res://bench/bots/bot.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const TickScript := preload("res://core/sim/tick.gd")

const DT: float = 1.0 / 60.0
const COURT: int = 2
## The one foe the court holds (a bot only walks to a room with a fight still to come).
const IMP: StringName = &"ember_imp"
## How long the walk to the court and the pick may take (ticks).
const TICKS: int = 1800

var _bot: BotScript
var _flow: Node
var _events: EventBus
var _tick: TickScript
var _input: Node
var _frames: Node
var _rewards: Node
var _rolled: Array = []
var _asked: Array = []
var _taken: Array = []
var _refused: Array = []


func before_each() -> void:
	_flow = root.get_node("Flow")
	_events = EventBus.of(root)
	_tick = root.get_node("Tick") as TickScript
	_input = root.get_node("PlayerInput")
	_frames = root.get_node("Frames")
	_rewards = root.get_node("Rewards")
	_rolled.clear()
	_asked.clear()
	_taken.clear()
	_refused.clear()
	_events.connect("reward_rolled", _on_rolled)
	_events.connect("reward_pick_requested", _on_asked)
	_events.connect("reward_taken", _on_taken)
	_events.connect("reward_refused", _on_refused)
	_flow.world_parent = own(Node.new()) as Node
	root.add_child(_flow.world_parent)


func after_each() -> void:
	_events.disconnect("reward_rolled", _on_rolled)
	_events.disconnect("reward_pick_requested", _on_asked)
	_events.disconnect("reward_taken", _on_taken)
	_events.disconnect("reward_refused", _on_refused)
	if _bot != null:
		_bot.leave()
		_bot = null
	_flow.stop_run()
	_flow.world_parent = null
	_input.leave(0)
	_frames.call("begin_step", DT)


func _on_rolled(seat: int, offer: int, _choices: Array[Dictionary], _here: bool) -> void:
	_rolled.append([seat, offer])


func _on_asked(player: int, offer: int, choice: int) -> void:
	_asked.append([player, offer, choice])


func _on_taken(player: int, offer: int, choice: int, view: Dictionary) -> void:
	_taken.append([player, offer, choice, view])


func _on_refused(player: int, offer: int) -> void:
	_refused.append([player, offer])


func test_a_fighter_walks_into_a_chest_room_and_takes_its_chest() -> void:
	var map: BiomeMap = BiomeMaps.split(root.get_node("Registry"))
	map.room_kinds[COURT] = &"challenge"
	_bot = BotScript.new()
	check(_bot.join(0, BotScript.Mode.FIGHTER, _input, _flow), "the bot takes seat 0")
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.of([IMP])]
	check(_flow.start_biome(0, map, fights), "the biome starts")
	var wizard := _flow.get_wizard(0) as Actor
	check(wizard != null, "the bot's wizard stands in the biome's start room")
	if wizard == null:
		return
	# Before the walk: nothing offered (an ordinary room gives none), and the sigil bag is as it was.
	_tick.run(DT)
	check(_rolled.is_empty(), "no offer before the bot reaches a chest room")
	var before: int = _sigils(wizard)
	var ticks: int = 0
	while _taken.is_empty() and ticks < TICKS:
		_tick.run(DT)
		ticks += 1
	check(_flow.life.has(COURT, RoomLife.CLEARED), "the chest room was entered and cleared by the bot")
	check_equal(_rolled.size(), 1, "the chest was rolled once, for the one seat")
	check(not _rolled.is_empty() and int(_rolled[0][0]) == 0, "it is the bot's own offer")
	check(not _asked.is_empty(), "the bot asked for a pick (Bot.pick_reward ran)")
	check(not _asked.is_empty() and int(_asked[0][0]) == 0 and int(_asked[0][2]) == 0, "as seat 0, its first choice")
	check_equal(_taken.size(), 1, "the pick was taken once")
	check(_refused.is_empty(), "nothing refused: %s" % [_refused])
	if _taken.is_empty():
		return
	var view: Dictionary = _taken[0][3]
	check_equal(StringName(view["kind"]), ItemKinds.SIGIL, "the first chest's first choice is a sigil (RL3b)")
	check_equal(_sigils(wizard), before + int(view["count"]), "the sigil landed in the wizard's own bag")
	check((_rewards.call("waiting_of", 0) as Array).is_empty(), "nothing waits any more")
	check(ticks < TICKS, "within %d ticks" % TICKS)


## The sigils the wizard's bag holds.
func _sigils(wizard: Actor) -> int:
	var total: int = 0
	for stack: ItemStack in wizard.inventory.stacks_in(&"sigils"):
		total += stack.count
	return total
