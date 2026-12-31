extends SceneTree
## What a copy of the whole game's state costs (`Snapshot.take`: one pause of the game that is copied, for a
## machine coming into a run online): four bots play a run, and at each minute asked for the state is copied a few
## times, natively and in GDScript, each copy let go before the next is made.
##
## godot --headless --fixed-fps 60 --path . --script res://tests/benchmark/snapshot_cost.gd -- --run=chambers --minutes=0.5,5 [--players=4] [--seed=11]
##
## Prints a `BENCH:` line a minute asked for, and what writing it for the wire and reading it takes; gates nothing. Run it on a quiet machine.

const TIMES: int = 7


func _initialize() -> void:
	# The game's own nodes enter the tree after this returns.
	await process_frame
	await _play()
	quit()


func _play() -> void:
	# Loaded here, not preloaded: they name the game's autoloads, which are not there yet when this script is read.
	var bots_play: Script = load("res://bench/bots/bot.gd")
	var frames: Node = root.get_node("Frames")
	var flow: Node = root.get_node("Flow")
	var tick: Node = root.get_node("Tick")
	tick.set_physics_process(false)
	frames.set(&"auto_tick", true)
	flow.set(&"loading_enabled", false)
	flow.set(&"intro_enabled", false)
	flow.set(&"run_id_to_play", StringName(_told("run", "chambers")))
	var players: int = int(_told("players", "4"))
	# Kept: a bot plays while it lives.
	var bots: Array[RefCounted] = []
	for seat in players:
		var bot: RefCounted = bots_play.new()
		bot.call(&"join", seat, bots_play.get_script_constant_map()["Mode"]["FIGHTER"], root.get_node("PlayerInput"), flow)
		bots.append(bot)
	frames.call(&"record", &"play_requested", 0, int(_told("seed", "11")))
	var played: int = 0
	for minutes in _told("minutes", "0.5").split_floats(","):
		while played < int(minutes * 3600.0):
			frames.call(&"begin_step", 1.0 / 60.0)
			tick.call(&"run", 1.0 / 60.0)
			played += 1
			for seat in players:
				var wizard: Node = flow.call(&"get_wizard", seat)
				if wizard != null:
					wizard.get(&"health").set(&"invincible", true)
			if played % 20 == 0:
				await process_frame
		var areas: Dictionary = tick.call(&"state_areas")
		Snapshot.by_gdscript = true
		var script: float = _middle_ms(areas)
		Snapshot.by_gdscript = false
		var native: float = _middle_ms(areas)
		print("BENCH: snapshot %s, %.1f min, %d areas: %.1f ms natively, %.1f ms in GDScript" % [flow.get(&"run_id_to_play"), minutes, areas.size(), native, script])
		_ahead(areas)
		_wire(areas)


## The copy with the records of what rests made ready before (`SnapshotAhead`), and what making those takes.
func _ahead(areas: Dictionary) -> void:
	var took := PackedFloat32Array()
	var made: float = 0.0
	var ready: int = 0
	for _i in TIMES:
		var ahead := SnapshotAhead.new()
		var from: int = Time.get_ticks_usec()
		ahead.prepare(areas, root)
		made = (Time.get_ticks_usec() - from) / 1000.0
		ready = ahead.count()
		from = Time.get_ticks_usec()
		var snapshot := Snapshot.take(areas, root, ahead)
		took.append((Time.get_ticks_usec() - from) / 1000.0)
		snapshot = null
	took.sort()
	print("BENCH: snapshot, %d bodies made ready before in %.1f ms: %.1f ms" % [ready, made, took[TIMES / 2]])


## The same state written for the wire and read again: what each takes, and what it holds beside `StateForm`'s limits.
func _wire(areas: Dictionary) -> void:
	var snapshot := Snapshot.take(areas, root)
	var from: int = Time.get_ticks_usec()
	StateForm.script_number(self.get_script() as Script)
	GameFiles.stamp()
	var listed: float = (Time.get_ticks_usec() - from) / 1000.0
	var writer := StateWriter.new(snapshot, StateWriter.services_of(areas))
	var steps: int = 0
	var longest: int = 0
	from = Time.get_ticks_usec()
	var done: bool = false
	while not done:
		var at: int = Time.get_ticks_usec()
		done = writer.step(2000)
		longest = maxi(longest, Time.get_ticks_usec() - at)
		steps += 1
	var wrote: float = (Time.get_ticks_usec() - from) / 1000.0
	print("BENCH: wire, files listed in %.1f ms; written in %.1f ms (%d steps of 2 ms, the longest %.1f): %d bytes, %d packed%s" % [
			listed, wrote, steps, longest / 1000.0, writer.length, writer.bytes.size(), "" if writer.problem == "" else ", PROBLEM " + writer.problem])
	from = Time.get_ticks_usec()
	var reader := StateReader.new(writer.bytes, areas)
	print("BENCH: wire, read in %.1f ms: %s%s" % [(Time.get_ticks_usec() - from) / 1000.0, reader.counts(), "" if reader.problem == "" else ", PROBLEM " + reader.problem])


## The middle of TIMES copies.
func _middle_ms(areas: Dictionary) -> float:
	var took := PackedFloat32Array()
	for _i in TIMES:
		var from: int = Time.get_ticks_usec()
		var snapshot := Snapshot.take(areas, root)
		took.append((Time.get_ticks_usec() - from) / 1000.0)
		snapshot = null
	took.sort()
	return took[TIMES / 2]


func _told(name: String, otherwise: String) -> String:
	for word in OS.get_cmdline_user_args():
		if word.begins_with("--%s=" % name):
			return word.trim_prefix("--%s=" % name)
	return otherwise
