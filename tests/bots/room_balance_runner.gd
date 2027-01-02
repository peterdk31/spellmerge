extends Node
## The room balance probe's runner (tests/bots/test_room_balance.gd, which says what it measures and
## gates): added to the root once the tree stands, it plays the runs and quits with 0 or 1.

const BotScript := preload("res://bench/bots/bot.gd")
const RunnerScript := preload("res://tests/smoke/four_bot_runner.gd")

const COUNTS: Array[int] = [1, 2, 3, 4]
const TIME_LIMIT: float = 120.0
## A wizard's full health (the Health of content/wizard/base/wizard.tscn).
const MAX_HEALTH: float = 100.0
## The replay seed each run is recorded with (it deals the run's map and rolls).
const SEED: int = 11
## What a run must have measured to count: game seconds and casts.
const MIN_SECONDS: float = 1.0

var _failures: Array[String] = []


func _ready() -> void:
	var root: Window = get_tree().root
	var events: EventBus = EventBus.of(root)
	var flow: Node = root.get_node_or_null("Flow")
	var input: Node = root.get_node_or_null("PlayerInput")
	if events == null or flow == null or input == null:
		printerr("TEST FAILED: the Events, Flow and PlayerInput autoloads must exist")
		get_tree().quit(1)
		return
	for count in COUNTS:
		await _run(count, events, flow, input)
	if _failures.is_empty():
		print("TEST OK: room balance (1-4 fighter bots; see the BALANCE lines)")
		get_tree().quit(0)
	else:
		for reason in _failures:
			printerr("TEST FAILED: " + reason)
		get_tree().quit(1)


func _run(count: int, events: EventBus, flow: Node, input: Node) -> void:
	var bots: Array[BotScript] = []
	var joined: bool = true
	for index in count:
		var bot := BotScript.new()
		if not bot.join(index, BotScript.Mode.FIGHTER, input, flow):
			_failures.append("bot %d could not take its virtual device" % (index + 1))
			joined = false
			break
		bots.append(bot)
	if not joined:
		for bot in bots:
			bot.leave()
		return
	var tally: Dictionary = {"cleared": false, "downed": 0, "casts": 0}
	# Only a fight room's clear: the start room (and a shop or reward room on the way) is cleared as it is entered.
	var on_cleared := func(_room: StringName, number: int) -> void:
		if RunnerScript.counts_as_a_fight(flow.get(&"life") as RoomLife, number):
			tally["cleared"] = true
	var on_downed := func(_player: int) -> void: tally["downed"] = int(tally["downed"]) + 1
	var on_cast := func(_player: int, _spell: StringName, _origin: Vector2, _direction: Vector2) -> void:
		tally["casts"] = int(tally["casts"]) + 1
	events.connect("room_cleared", on_cleared)
	events.connect("player_downed", on_downed)
	events.connect("spell_cast", on_cast)
	var frames: Node = get_tree().root.get_node("Frames")
	flow.set(&"run_id_to_play", RunKinds.WORLD)
	frames.call("record", &"play_requested", 0, SEED)
	var elapsed: float = 0.0
	var wizards: Array[Actor] = []
	for index in count:
		wizards.append(flow.call("get_wizard", index) as Actor)
	# Health is sampled every frame, so a restart that frees the wizards cannot undercount.
	var lowest: Array[float] = []
	lowest.resize(count)
	lowest.fill(MAX_HEALTH)
	while elapsed < TIME_LIMIT and not bool(tally["cleared"]) and int(tally["downed"]) < count:
		await get_tree().process_frame
		# The frame's game time (a tick's, at fixed frames).
		elapsed += get_process_delta_time()
		for index in count:
			if is_instance_valid(wizards[index]):
				lowest[index] = minf(lowest[index], wizards[index].health.health)
		# The bots think at each tick's start, filling their seats' frames (the Frames autoload).
	events.disconnect("room_cleared", on_cleared)
	events.disconnect("player_downed", on_downed)
	events.disconnect("spell_cast", on_cast)
	for bot in bots:
		bot.leave()
	flow.call("stop_run")
	if bool(frames.call("is_recording")):
		frames.call("stop_recording")
	var lost: float = 0.0
	for health: float in lowest:
		lost += MAX_HEALTH - health
	var cleared: bool = bool(tally["cleared"])
	print("BALANCE: %d player(s): %s in %.1f game seconds, %.1f health lost, %d downed, %d casts" % [
		count, "cleared" if cleared else "NOT cleared", elapsed, lost, int(tally["downed"]), int(tally["casts"])])
	if not cleared and int(tally["downed"]) == 0:
		_failures.append("%d player(s): the room was neither cleared nor lost in %d game seconds" % [count, int(TIME_LIMIT)])
	if elapsed < MIN_SECONDS or int(tally["casts"]) == 0:
		_failures.append("%d player(s): nothing was measured (%.1f game seconds, %d casts)" % [count, elapsed, int(tally["casts"])])
	await get_tree().process_frame
