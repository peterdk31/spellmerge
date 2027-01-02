extends "res://tests/support/suite.gd"
## Determinism on the real game, through a replay (online-ready N2, docs/milestones/online-ready.md):
## a run on the real autoloads (Flow, Coop, the wizards' PlayerControllers, the spell runtime, the
## projectile manager, Combat, the AI) is recorded by the Frames autoload, and the replay played
## back from the same start gives the same state hash in every area at every tick. When they part,
## the desync report names the first tick, the areas and each differing member.
##
## The runs (a scripted player in the hub, a room of two bots), how each
## starts from a fresh game and what is held to the tick until N3 and N4 are in
## tests/support/replay_run.gd, which the platform runner (N2b) shares.
##
## Each run takes seconds: the runner plays them in processes of their own (tests/support/suite.gd):
# unit-test-shards: 6

const ReplayRun := preload("res://tests/support/replay_run.gd")

## Ticks recorded and played (four seconds of game).
const TICKS: int = 240

var _run: ReplayRun


func before_each() -> void:
	_run = ReplayRun.new(tree)
	_run.ticks = TICKS
	_run.run_id = RunKinds.WORLD


func after_each() -> void:
	await _run.fresh()


func test_a_scripted_hub_run_replays_tick_for_tick() -> void:
	await _check_replay(&"hub_requested", 0, 1)


func test_a_room_of_bots_replays_tick_for_tick() -> void:
	await _check_replay(&"play_requested", 2, 0)


## The hub (online-lobby L1): a player walks onto the teleporter stone and presses A, which starts
## the run in the same recording; the replay starts it on the same tick and plays on the
## same (its frames carry the press; nothing else does).
func test_a_run_started_from_the_hub_replays_tick_for_tick() -> void:
	_run.stone_press_at = 120
	await _check_replay(&"hub_requested", 0, 1)
	var flow: Node = root.get_node("Flow")
	check_equal(flow.get(&"mode"), &"run", "the replay started the run from the stone")
	var map: BiomeMap = root.get_node("Run").get(&"map") as BiomeMap
	check(map != null and flow.get(&"room_id") == map.room_templates[0], "in the start room of the run's biome")


## A run starts from a fresh game's state (online-ready N3b): a replay recorded in a fresh game
## plays the same after other runs in the same game, and a run recorded after other runs plays the
## same as the one recorded fresh (the same frames and seed). The other runs between use what the
## run does not (a room's AI, the hub's dummies), and every service's clocks, counters,
## pools and slots. Without `Tick.begin_run` the runs part at tick 0.
func test_a_hub_replay_plays_the_same_after_other_runs() -> void:
	await _check_after_other_runs(&"hub_requested", 0, 1, [&"play_requested", &"play_requested"])


func test_a_room_replay_plays_the_same_after_other_runs() -> void:
	await _check_after_other_runs(&"play_requested", 2, 0, [&"hub_requested", &"play_requested"])


## Back to the main menu (`main_menu_requested`, the pause menu's "Main menu"; online lobby) in the
## middle of a hub, with the game stopped by the pause menu: the hub played next, from the menu,
## plays as one recorded in a fresh game (the menu leaves nothing of the run behind, and the game
## is not left stopped). The HUD's main menu is a stand-in here, which the next run's world
## replaces as the current scene, as the real menu is.
func test_a_hub_after_one_left_for_the_main_menu_plays_as_one_recorded_fresh() -> void:
	var stand_in := PackedScene.new()
	var menu := Node.new()
	menu.name = "MenuStandIn"
	stand_in.pack(menu)
	menu.free()
	var runs: Array[Desync] = await _hub_then_menu_then_hub(stand_in, -1)
	for problem in _run.problems:
		check(false, problem)
	check_equal(runs[1].hashes.size(), TICKS, "the hub after the menu played every tick")
	var tick: int = Desync.first_parting(runs[0], runs[1])
	if tick >= 0:
		# Again, keeping the parting tick's leaves, so the report names the members.
		var again: Array[Desync] = await _hub_then_menu_then_hub(stand_in, tick)
		check_equal(Desync.compare(again[0], again[1]), "", "it plays as the hub recorded fresh")


## The hub recorded in a fresh game; another hub (a bot and a scripted player), stopped by the
## player's pause menu and left for the main menu as the pause menu leaves it; the hub recorded
## again from the menu. The hashes of the first and the last, keeping tick `keep`'s leaves.
func _hub_then_menu_then_hub(stand_in: PackedScene, keep: int) -> Array[Desync]:
	_run.run_seed = 0x5eed
	_run.fresh_game = true
	var fresh := Desync.new(keep)
	await _run.record(&"hub_requested", 0, 1, fresh)
	_run.fresh_game = false
	# The game's HUD, after the fresh game above made it anew.
	var hud: Node = root.get_node("Hud")
	hud.set(&"main_menu", stand_in)
	_run.run_seed = 0x0dd
	_run.ticks = TICKS / 2
	await _run.record(&"hub_requested", 1, 1, Desync.new())
	_run.ticks = TICKS
	_run.run_seed = 0x5eed
	var events: EventBus = EventBus.of(root)
	var flow: Node = root.get_node("Flow")
	# A shot of the bot's in the air, so leaving has something of the run to end.
	var projectiles: Node = root.get_node("Projectiles")
	for i in 120:
		if int(projectiles.call("get_count")) > 0:
			break
		await physics_frame
	events.emit_signal("pause_requested", 1, 1)
	await physics_frame
	await physics_frame
	check(paused, "the pause menu stopped the game")
	check(int(projectiles.call("get_count")) > 0, "shots of the run are in the air")
	# As the pause menu sends them: it closes first, then the machine leaves.
	events.emit_signal("pause_requested", 1, 0)
	events.emit_signal("main_menu_requested", 1)
	check(flow.get(&"world") == null and int(flow.get(&"state")) == 0, "Flow is idle, its world gone")
	check(current_scene != null and current_scene.name == "MenuStandIn", "the HUD's main menu is the current scene")
	check_equal(int(projectiles.call("get_count")), 0, "no shot of the run goes on under the menu")
	check(not (root.get_node("Tick").get(&"sim") as Sim).is_stopped(), "nor its stop")
	await physics_frame
	await physics_frame
	check(not paused, "the game is not left stopped under the menu")
	var late := Desync.new(keep)
	await _run.record(&"hub_requested", 0, 1, late)
	hud.set(&"main_menu", null)
	_run.fresh_game = true
	return [fresh, late]


## The run started by `start` with `bots` bots and `scripted` scripted players, recorded fresh,
## played after `others[0]`, and recorded again after `others[1]`: all three agree at every tick.
func _check_after_other_runs(start: StringName, bots: int, scripted: int, others: Array[StringName]) -> void:
	var runs: Array[Desync] = await _after_other_runs(start, bots, scripted, others, -1)
	for problem in _run.problems:
		check(false, problem)
	check_equal(runs[1].hashes.size(), TICKS, "%s: the replay after other runs played every tick" % start)
	var what: Array[String] = ["", "a replay played after other runs plays as recorded", "a run recorded after other runs plays as one recorded fresh"]
	for at in [1, 2]:
		var tick: int = Desync.first_parting(runs[0], runs[at])
		if tick < 0:
			continue
		# Again, keeping the parting tick's leaves, so the report names the members.
		var again: Array[Desync] = await _after_other_runs(start, bots, scripted, others, tick)
		check_equal(Desync.compare(again[0], again[at]), "", "%s: %s" % [start, what[at]])


## The run recorded in a fresh game; the first other run; its replay played in the same game (its
## bots watching); the second other run; the run recorded again in the same game. The hashes of the
## first, the replay and the last, keeping tick `keep`'s leaves.
func _after_other_runs(start: StringName, bots: int, scripted: int, others: Array[StringName], keep: int) -> Array[Desync]:
	_run.run_seed = 0x5eed
	_next_run(RunKinds.WORLD)
	_run.fresh_game = true
	var fresh := Desync.new(keep)
	var replay: Replay = await _run.record(start, bots, scripted, fresh)
	_run.fresh_game = false
	await _other_run(others[0])
	var played := Desync.new(keep)
	if replay != null:
		await _run.play(replay, bots, played)
	await _other_run(others[1])
	var late := Desync.new(keep)
	await _run.record(start, bots, scripted, late)
	_run.fresh_game = true
	return [fresh, played, late]


## The kind of run this game starts next, in the game as it is (a hub's scripted player may have hit
## the run switch: chamber runs CH1c).
func _next_run(id: StringName) -> void:
	root.get_node("Flow").set(&"run_id_to_play", id)


## A run of two fighter bots started by `start`, half as long, for its leftovers only (its own
## seed: another game than the one replayed; a chamber run, or a hub with one chosen, where the one
## replayed is the world run's: neither leaves the other anything).
func _other_run(start: StringName) -> void:
	var seed_before: int = _run.run_seed
	_run.run_seed = 0x0dd
	_run.ticks = TICKS / 2
	_next_run(&"chambers")
	await _run.record(start, 2, 0, Desync.new())
	_next_run(RunKinds.WORLD)
	_run.ticks = TICKS
	_run.run_seed = seed_before


## A run plays by its rules (online-ready N11, core/sim/session_rules.gd): a replay recorded on a
## machine whose "Max shots" is 750, with a seat moving it to 500 mid-run, plays to the same hashes
## at every tick on a machine whose own cap is 6,000; the run's cap is the replay's, then the
## command's, and the machine keeps its own.
func test_a_replay_plays_by_its_rules_on_a_machine_with_other_settings() -> void:
	_run.cap = 750
	_run.cap_request = Vector2i(120, 500)
	var recorded := Desync.new()
	var replay: Replay = await _run.record(&"hub_requested", 0, 1, recorded)
	check(replay != null and replay.rules.shot_cap == 750, "the replay carries the run's cap")
	if replay == null:
		return
	var game: Sim = root.get_node("Tick").get(&"sim") as Sim
	check_equal(game.rules.shot_cap, 500, "the seat's request applied in the run")
	var asked: bool = false
	var frames: Array[InputFrame] = []
	for seat in 4:
		frames.append(InputFrame.new())
	for tick in replay.tick_count():
		replay.read_tick(tick, frames)
		for command in frames[0].commands:
			asked = asked or (command[0] == &"shot_cap_requested" and command[1] == 500)
	check(asked, "the request is in the replay, at its tick")
	_run.cap = 6000
	_run.cap_request = Vector2i(-1, 0)
	var played := Desync.new()
	await _run.play(Replay.from_bytes(replay.to_bytes()), 0, played)
	for problem in _run.problems:
		check(false, problem)
	check_equal(played.hashes.size(), TICKS, "the replay played every tick")
	check_equal(Desync.first_parting(recorded, played), -1, "it plays as recorded, on this machine's other cap")
	game = root.get_node("Tick").get(&"sim") as Sim
	check_equal(game.rules.shot_cap, 500, "the run's cap, not this machine's")
	check_equal(SessionRules.machine().shot_cap, 6000, "the machine keeps its own")


## A replay of other content is not played.
func test_a_replay_of_other_content_is_refused() -> void:
	var frames: Node = root.get_node("Frames")
	var replay := Replay.new()
	replay.content = 12345
	check(not bool(frames.call("play", replay)), "refused")
	check(not bool(frames.call("is_playing")), "nothing plays")


## A run started by `start` with `bots` fighter bots and `scripted` scripted players (seats in that
## order), recorded and played back; the hashes must agree at every tick.
func _check_replay(start: StringName, bots: int, scripted: int) -> void:
	var recorded := Desync.new()
	var replay: Replay = await _run.record(start, bots, scripted, recorded)
	check(replay != null and replay.tick_count() == TICKS, "%s: the replay holds every tick (%d)" % [start, replay.tick_count() if replay != null else -1])
	if replay == null:
		return
	if scripted > 0:
		check(ReplayRun.has_command(replay), "%s: the rebuild is in the replay" % start)
	# Through its bytes, as a file would carry it.
	var again: Replay = Replay.from_bytes(replay.to_bytes())
	check(again != null, "%s: the replay reads back from its bytes" % start)
	if again == null:
		return
	var played := Desync.new()
	await _run.play(again, bots, played)
	for problem in recorded.problems:
		check(false, "%s: %s" % [start, problem])
	for problem in _run.problems:
		check(false, problem)
	check_equal(played.hashes.size(), TICKS, "%s: the replay played every tick" % start)
	var tick: int = Desync.first_parting(recorded, played)
	if tick < 0:
		return
	# Again, keeping the parting tick's leaves, so the report names the members.
	var recorded2 := Desync.new(tick)
	var replay2: Replay = await _run.record(start, bots, scripted, recorded2)
	var played2 := Desync.new(tick)
	await _run.play(replay2, bots, played2)
	check(false, "%s: the replay parts from the run it recorded: %s" % [start, Desync.compare(recorded2, played2)])


## "Pause on big hits" flipped in a run (`hit_stop_requested`, the owner's of 2026-12-14: at once, as a
## command): recorded with its tick, so the replay plays to the same hashes at every tick, and a
## snapshot taken after the flip resumes the same (the run's rule is state).
func test_a_hit_stop_flip_in_a_run_replays_and_survives_a_snapshot() -> void:
	const SNAPSHOT_AT: int = 150
	_run.hit_stop_request = Vector2i(60, 0)
	_run.snapshot_at = SNAPSHOT_AT
	var recorded := Desync.new()
	var replay: Replay = await _run.record(&"hub_requested", 0, 1, recorded)
	_run.hit_stop_request = Vector2i(-1, 0)
	_run.snapshot_at = -1
	check(replay != null and replay.rules.hit_stop == 1, "the run starts with the hit stop on")
	if replay == null or _run.snapshot == null:
		check(false, "recorded with its snapshot")
		return
	check_equal((root.get_node("Tick").get(&"sim") as Sim).rules.hit_stop, 0, "the seat's request applied in the run")
	check_equal(SessionRules.machine().hit_stop, 1, "this machine's rule is not the command's")
	var asked: int = -1
	var frames: Array[InputFrame] = []
	for seat in 4:
		frames.append(InputFrame.new())
	for tick in replay.tick_count():
		replay.read_tick(tick, frames)
		for command in frames[0].commands:
			if command[0] == &"hit_stop_requested" and command[1] == 0:
				asked = tick
	check(asked > 0 and asked < SNAPSHOT_AT, "the request is in the replay, at its tick (%d)" % asked)
	var played := Desync.new()
	await _run.play(Replay.from_bytes(replay.to_bytes()), 0, played)
	check_equal(Desync.first_parting(recorded, played), -1, "the replay plays as recorded")
	check_equal((root.get_node("Tick").get(&"sim") as Sim).rules.hit_stop, 0, "off at its end")
	var resumed := Desync.new()
	await _run.resume(replay, _run.snapshot, SNAPSHOT_AT, 0, resumed)
	for problem in _run.problems:
		check(false, problem)
	var after := Desync.new()
	after.hashes = recorded.hashes.slice(SNAPSHOT_AT + 1)
	check(resumed.hashes.size() > 0, "the resumed run played on")
	check_equal(Desync.first_parting(after, resumed), -1, "resumed from the snapshot after the flip, it plays on as recorded")
	check_equal((root.get_node("Tick").get(&"sim") as Sim).rules.hit_stop, 0, "the snapshot kept the rule off")
