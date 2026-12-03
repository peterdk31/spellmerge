extends SceneTree
## Balance probe for checkpoint C1: fighter bots play the run's first fight (the nearest fight
## room of the crypt's biome, which they travel to from the start room) with 1, 2, 3 and
## 4 players, one run after the other, and print a `BALANCE:` line per run (game
## seconds from the run's start to the fight's clear, health lost, wizards downed, casts). The fight is sized for four
## players (docs/milestones/M1-core-loop.md), so this is how "alone" and "with four"
## are compared from data.
##
## Gates, deliberately loose (the numbers are for people to read, not to pass):
##  - every run measures something: at least one game second and one cast (a run that clears at once
##    played nothing: the start room holds no fight and is cleared as it is entered, since the
##    biome run of 2026-11-19, CB8; only a fight room's clear counts, as in the 4-bot test),
##  - every run clears the room within TIME_LIMIT game seconds, or a wizard is
##    downed (a lost room restarts by itself, which is not a clear).
## Who gets downed is only reported: the bots play in real (scaled) time when the game is not run
## at fixed frames (`--fixed-fps`, as the unit test runner does), so the health lost varies from
## run to run and a gate on it could break the daily build. The time is the game's (each frame's
## delta), so a busy machine takes longer, not fewer game seconds.
## Reproducible: each run is recorded (`Frames.record`) under SEED, which deals its map and every roll;
## at `--fixed-fps 60` a run is the same tick by tick. Run it by hand, it is a `SceneTree` runner:
## `godot --headless --fixed-fps 60 --path . --script res://tests/bots/test_room_balance.gd`.
## The numbers are in docs/LOG.md.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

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


func _initialize() -> void:
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	var events: EventBus = EventBus.of(root)
	var flow: Node = root.get_node_or_null("Flow")
	var input: Node = root.get_node_or_null("PlayerInput")
	if events == null or flow == null or input == null:
		printerr("TEST FAILED: the Events, Flow and PlayerInput autoloads must exist")
		quit(1)
		return
	for count in COUNTS:
		await _run(count, events, flow, input)
	if _failures.is_empty():
		print("TEST OK: room balance (1-4 fighter bots; see the BALANCE lines)")
		quit(0)
	else:
		for reason in _failures:
			printerr("TEST FAILED: " + reason)
		quit(1)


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
	var frames: Node = root.get_node("Frames")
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
		await process_frame
		# The frame's game time (a tick's, at fixed frames).
		elapsed += root.get_process_delta_time()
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
	await process_frame
