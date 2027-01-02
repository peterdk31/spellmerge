extends Node
## The hit stop's cost (hit_stop_cost.gd, which says what it measures): added to the root once the
## tree stands, it plays the rounds and quits with 0 or 1.

const BotScript := preload("res://bench/bots/bot.gd")
const RunnerScript := preload("res://tests/smoke/four_bot_runner.gd")
const TickScript := preload("res://core/sim/tick.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

## The replay seed each round is recorded with (it deals the run's map and rolls).
const SEED: int = 11


## Combat's hit stop with each call it is made timed (its own time, the holds and the stop it
## makes included) and the holds and stops it starts counted. A call inside another (a kill's cue)
## counts in the outer one alone.
class TimedHitStop:
	extends HitStop

	var usec: int = 0
	var calls: int = 0
	## Bodies that began a hold (the actor table's `held_count` went up), and game stops begun.
	var holds: int = 0
	var stops: int = 0
	var _depth: int = 0
	var _at: int = 0
	var _held_before: int = 0
	var _stopped_before: bool = false

	func _open() -> void:
		_depth += 1
		if _depth == 1:
			_held_before = actors.held_count if actors != null else 0
			_stopped_before = sim != null and sim.hold_left > 0
			_at = Time.get_ticks_usec()

	func _close() -> void:
		_depth -= 1
		if _depth == 0:
			usec += Time.get_ticks_usec() - _at
			calls += 1
			if actors != null:
				holds += maxi(actors.held_count - _held_before, 0)
			if not _stopped_before and sim != null and sim.hold_left > 0:
				stops += 1

	func hit(by: int, target: int, kind: StringName, shot: int) -> void:
		_open()
		super.hit(by, target, kind, shot)
		_close()

	func cue(id: StringName, caster: int, target: int = ActorsScript.NONE, shot: int = -1) -> void:
		_open()
		super.cue(id, caster, target, shot)
		_close()

	func reaction(by: int, reaction_id: StringName, shot: int) -> void:
		_open()
		super.reaction(by, reaction_id, shot)
		_close()

	func killed(killer: int, enemy: Node, shot: int) -> void:
		_open()
		super.killed(killer, enemy, shot)
		_close()

	func impact(caster: int, carrier_card: StringName) -> void:
		_open()
		super.impact(caster, carrier_card)
		_close()

	func carrier_ended(caster: int, carrier_card: StringName) -> void:
		_open()
		super.carrier_ended(caster, carrier_card)
		_close()


var _failures: Array[String] = []


func _ready() -> void:
	var rounds: int = 3
	var seconds: float = 40.0
	var players: Array[int] = [1, 4]
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--rounds="):
			rounds = maxi(arg.substr(9).to_int(), 1)
		elif arg.begins_with("--seconds="):
			seconds = maxf(arg.substr(10).to_float(), 1.0)
		elif arg.begins_with("--players="):
			players.clear()
			for part: String in arg.substr(10).split(","):
				players.append(clampi(part.to_int(), 1, 4))
	var root: Window = get_tree().root
	var flow: Node = root.get_node_or_null("Flow")
	var input: Node = root.get_node_or_null("PlayerInput")
	var tick := root.get_node_or_null("Tick") as TickScript
	var combat := root.get_node_or_null("Combat") as CombatScript
	if flow == null or input == null or tick == null or combat == null:
		printerr("BENCH FAILED: the Flow, PlayerInput, Tick and Combat autoloads must exist")
		get_tree().quit(1)
		return
	# The timer's own cost, to read the timed calls against.
	var empty: int = Time.get_ticks_usec()
	for i in 100000:
		var _a: int = Time.get_ticks_usec()
		var _b: int = Time.get_ticks_usec()
	print("BENCH: hit stop timer pair %.3f us" % (float(Time.get_ticks_usec() - empty) / 100000.0))
	for count in players:
		var sums: Dictionary = {}
		for r in rounds:
			for on: bool in [true, false]:
				var got: Dictionary = await _round(count, on, seconds, flow, input, tick, combat)
				var key: String = "on" if on else "off"
				if not sums.has(key):
					sums[key] = []
				(sums[key] as Array).append(got)
		_report(count, sums)
	if _failures.is_empty():
		print("HIT STOP COST OK")
		get_tree().quit(0)
	else:
		for reason in _failures:
			printerr("BENCH FAILED: " + reason)
		get_tree().quit(1)


## One round: `count` fighter bots in the first fight, the rule `on`, for up to `seconds` of game
## time (to the fight's clear or a down). What it measured.
func _round(count: int, on: bool, seconds: float, flow: Node, input: Node, tick: TickScript, combat: CombatScript) -> Dictionary:
	var events: EventBus = EventBus.of(get_tree().root)
	var bots: Array[BotScript] = []
	for index in count:
		var bot := BotScript.new()
		if not bot.join(index, BotScript.Mode.FIGHTER, input, flow):
			_failures.append("bot %d could not take its virtual device" % (index + 1))
			for joined in bots:
				joined.leave()
			return {}
		bots.append(bot)
	SessionRules.machine().hit_stop = 1 if on else 0
	var tally: Dictionary = {"cleared": false, "downed": 0}
	var on_cleared := func(_room: StringName, number: int) -> void:
		if RunnerScript.counts_as_a_fight(flow.get(&"life") as RoomLife, number):
			tally["cleared"] = true
	var on_downed := func(_player: int) -> void: tally["downed"] = int(tally["downed"]) + 1
	events.connect("room_cleared", on_cleared)
	events.connect("player_downed", on_downed)
	var frames: Node = get_tree().root.get_node("Frames")
	flow.set(&"run_id_to_play", RunKinds.WORLD)
	frames.call("record", &"play_requested", 0, SEED)
	await get_tree().process_frame
	# Combat's hit stop, timed: its state carried over (the run just began).
	var timed := TimedHitStop.new()
	var was: HitStop = combat.hit_stop
	timed.steps = was.steps
	timed.sim = was.sim
	timed.bind(was.actors, was.projectiles, was.registry)
	combat.hit_stop = timed
	tick.profile_steps(Time.get_ticks_usec)
	var names: PackedStringArray = tick.step_names()
	var ticks: int = 0
	var held_ticks: int = 0
	var held_body_ticks: int = 0
	var stopped_ticks: int = 0
	var start_tick: int = tick.sim.tick
	var elapsed: float = 0.0
	while elapsed < seconds and not bool(tally["cleared"]) and int(tally["downed"]) == 0:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		var table: ActorsScript = timed.actors
		if table != null and table.held_count > 0:
			held_ticks += 1
			held_body_ticks += table.held_count
		if tick.sim.hold_left > 0:
			stopped_ticks += 1
	ticks = tick.sim.tick - start_tick
	var combat_usec: int = 0
	var all_usec: int = 0
	for i in mini(names.size(), tick.step_profile.size()):
		all_usec += tick.step_profile[i]
		if names[i].begins_with("Combat"):
			combat_usec += tick.step_profile[i]
	tick.stop_profile()
	# Combat's own hit stop back, its state carried on.
	was.steps = timed.steps
	was.set(&"_reaction_next", timed.get(&"_reaction_next"))
	combat.hit_stop = was
	events.disconnect("room_cleared", on_cleared)
	events.disconnect("player_downed", on_downed)
	for bot in bots:
		bot.leave()
	flow.call("stop_run")
	if bool(frames.call("is_recording")):
		frames.call("stop_recording")
	SessionRules.machine().hit_stop = 1
	await get_tree().process_frame
	if ticks < 60:
		_failures.append("%d player(s), hit stop %s: only %d ticks measured" % [count, "on" if on else "off", ticks])
	var got: Dictionary = {
		"ticks": ticks, "calls": timed.calls, "hit_stop_usec": timed.usec, "combat_usec": combat_usec,
		"sim_usec": all_usec, "holds": timed.holds, "stops": timed.stops, "held_ticks": held_ticks,
		"held_body_ticks": held_body_ticks, "stopped_ticks": stopped_ticks,
		"cleared": bool(tally["cleared"]), "downed": int(tally["downed"]),
	}
	print("BENCH: hit stop round %dp %s: %s" % [count, "on" if on else "off", got])
	return got


func _report(count: int, sums: Dictionary) -> void:
	for key: String in ["on", "off"]:
		var rows: Array = sums.get(key, [])
		var total: Dictionary = {}
		for row: Dictionary in rows:
			for field: String in row:
				if row[field] is int:
					total[field] = int(total.get(field, 0)) + int(row[field])
		var ticks: float = maxf(float(total.get("ticks", 0)), 1.0)
		var calls: float = maxf(float(total.get("calls", 0)), 1.0)
		print("BENCH: hit stop %dp %s: %d ticks | HitStop %.2f us/tick (%.2f calls/tick, %.3f us/call) | Combat %.1f us/tick | sim %.1f us/tick | HitStop share of Combat %.2f%%, of sim %.3f%% | holds %.2f/s, bodies held %.1f%% of ticks (%.2f bodies when any), game stopped %d ticks (%d stops)" % [
			count, key, int(ticks),
			float(total.get("hit_stop_usec", 0)) / ticks, float(total.get("calls", 0)) / ticks, float(total.get("hit_stop_usec", 0)) / calls,
			float(total.get("combat_usec", 0)) / ticks, float(total.get("sim_usec", 0)) / ticks,
			100.0 * float(total.get("hit_stop_usec", 0)) / maxf(float(total.get("combat_usec", 0)), 1.0),
			100.0 * float(total.get("hit_stop_usec", 0)) / maxf(float(total.get("sim_usec", 0)), 1.0),
			60.0 * float(total.get("holds", 0)) / ticks,
			100.0 * float(total.get("held_ticks", 0)) / ticks,
			float(total.get("held_body_ticks", 0)) / maxf(float(total.get("held_ticks", 0)), 1.0),
			int(total.get("stopped_ticks", 0)), int(total.get("stops", 0)),
		])
