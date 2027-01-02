extends "res://tests/support/suite.gd"
## A run's new world waits for its screens (gameplay/flow/screen_wait.gd; the owner, 2026-12-15: "the
## run's simulation must not step while the loading screen is held; the run starts when the screen
## goes"): with the rule on (`SessionRules.screen_waits`; off for automation) the game stops as the
## world is made (`Sim.WORLD_SHOWN`, its picture drawn on), each seat's `world_shown_requested` lets
## its seat go, and the world goes once no seat with a wizard is waited for. On the real game the
## HUD's loading screen sends them once Feel's view has settled, and a recording plays back the same.
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const EventsScript := preload("res://core/events/events.gd")

var _told: Array[bool] = []


func _wait(bus: EventsScript) -> ScreenWait:
	_told.clear()
	var made := ScreenWait.new()
	made.events = bus
	bus.world_waiting_changed.connect(func(waiting: bool) -> void: _told.append(waiting))
	return made


## Any seat's machine moves it on (the owner, 2026-12-16), as a boss's intro: a slow guest never holds
## the others.
func test_the_world_goes_when_any_seat_has_drawn_it() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var wait: ScreenWait = _wait(bus)
	var game := Sim.new()
	game.rules.screen_waits = 1
	check(wait.begin(0b011, game), "it waits")
	check(game.stopped_for(Sim.WORLD_SHOWN), "the game stops for it")
	check(not game.stops_picture(), "its picture runs on: the screens draw behind it")
	check_equal(_told, [true] as Array[bool], "told")
	check(not wait.shown(2, 0b011, game), "a seat with no wizard moves nothing")
	check(game.stopped_for(Sim.WORLD_SHOWN), "still stopped")
	check(wait.shown(1, 0b011, game), "one seat's machine: it goes")
	check(not game.is_stopped(), "the game goes")
	check(not wait.shown(0, 0b011, game), "the other seat's word after changes nothing")
	check_equal(_told, [true, false] as Array[bool], "told once each way")


func test_with_every_wizard_gone_it_goes() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var wait: ScreenWait = _wait(bus)
	var game := Sim.new()
	game.rules.screen_waits = 1
	wait.begin(0b011, game)
	check(not wait.watch(0b001, game), "seat 1 left: seat 0 still has its wizard")
	check(wait.watch(0, game), "every wizard gone: it goes")
	check(not game.is_stopped(), "the game goes")


## It can never hang: a seat whose machine never says holds the world QUIET_MOST ticks at most (the
## game's own count, the same on every machine), then it goes and says it gave up.
func test_a_seat_that_never_says_is_let_go_after_quiet_most_ticks() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var wait: ScreenWait = _wait(bus)
	var game := Sim.new()
	game.rules.screen_waits = 1
	wait.begin(0b11, game)
	var most: int = TickScript.at_rate(ScreenWait.QUIET_MOST)
	for tick in most - 2:
		wait.watch(0b11, game)
	check(not wait.watch(0b11, game), "short of QUIET_MOST: it waits")
	check(wait.watch(0b11, game), "QUIET_MOST ticks with no word: it goes")
	check(wait.gave_up and not game.is_stopped(), "given up, the game goes")


func test_with_the_rule_off_nothing_waits() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var wait: ScreenWait = _wait(bus)
	var game := Sim.new()
	game.rules.screen_waits = 0
	check(not wait.begin(0b1, game), "no wait")
	check(not game.is_stopped(), "the game goes at once")
	check(_told.is_empty(), "nothing told")


func test_the_run_ending_lets_it_go() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var wait: ScreenWait = _wait(bus)
	var game := Sim.new()
	game.rules.screen_waits = 1
	wait.begin(0b1, game)
	check(wait.clear(game), "cleared")
	check(not game.is_stopped(), "the game goes")


func test_another_stop_still_stands_the_picture() -> void:
	var game := Sim.new()
	game.stop(Sim.WORLD_SHOWN)
	check(not game.stops_picture(), "the screens' stop alone: drawn on")
	game.stop(&"pause")
	check(game.stops_picture(), "with the pause menu's: the picture stands")


## The real game: Play with the rule on. The world stands stopped from its start, behind the loading
## screen, the tree unpaused (Feel draws its looks); the HUD tells it drawn once the view settled; it
## goes, then the screen goes up. Recorded, it plays back the same, going on the same tick.
func test_a_run_waits_for_its_screen_and_plays_back_the_same() -> void:
	var flow := root.get_node("Flow") as FlowScript
	var tick := root.get_node("Tick") as TickScript
	var frames: Node = root.get_node("Frames")
	var input: Node = root.get_node("PlayerInput")
	var veil: Node = root.get_node("Hud").find_child("Loading", true, false)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	SessionRules.machine().screen_waits = 1
	# A seat this machine plays (a virtual device is a bot's or another machine's: not told for).
	input.call("join", int(input.get("KEYBOARD")))
	await physics_frame
	var recorded := Desync.new()
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	frames.call("record", &"play_requested", 0)
	check(tick.sim.stopped_for(Sim.WORLD_SHOWN), "the new world stands stopped")
	check(flow.get_wizard(0) != null, "its wizard made")
	var stood: int = -1
	var screen_up_while_stopped: bool = true
	for i in 900:
		await physics_frame
		recorded.capture(tick.state_areas())
		if tick.sim.stopped_for(Sim.WORLD_SHOWN):
			check(not root.get_tree().paused, "the picture runs on while it waits")
			if i > 10 and not bool(veil.call(&"is_up")):
				screen_up_while_stopped = false
		elif stood < 0:
			stood = i
		if stood >= 0 and i >= stood + 30:
			break
	check(stood > 0, "it went, told drawn by the HUD once the view settled (after %d ticks)" % stood)
	check(screen_up_while_stopped, "the loading screen held while it stood")
	var replay: Replay = frames.call("stop_recording") as Replay
	check_equal(replay.rules.screen_waits, 1, "the rule in the replay's header")
	SessionRules.machine().screen_waits = 0
	flow.stop_run()
	var played := Desync.new()
	check(bool(frames.call("play", replay)), "it plays")
	check(tick.sim.stopped_for(Sim.WORLD_SHOWN), "the replay stands stopped too")
	var replay_stood: int = -1
	for i in replay.tick_count():
		await physics_frame
		played.capture(tick.state_areas())
		if replay_stood < 0 and not tick.sim.stopped_for(Sim.WORLD_SHOWN):
			replay_stood = i
	check_equal(replay_stood, stood, "it goes on the same tick")
	var parting: int = Desync.first_parting(recorded, played)
	check(parting < 0, "the same state at every tick: %s" % (Desync.compare(recorded, played) if parting >= 0 else ""))
	frames.call("stop_playing")
	flow.stop_run()
	flow.world_parent = null
	input.leave(0)
	await commands_applied()
	tick.begin_run()
