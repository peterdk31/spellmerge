extends RefCounted
## A machine that comes into a run under way on the real game, both of them one after the other in one process
## (docs/milestones/online-runs.md, step 4; tests/core/test_into_a_run.gd): the host's run is played with scripted players,
## recorded on from the middle, its state made ready (`StateOffer`) while it goes on, and played for a while more; then, in
## a game made fresh, what would have come over the wire (the join point, the state, the header, the ticks, all as bytes)
## is taken in (`Frames.play_from`) and played, and each tick's state is held beside the host's.
##
## The ticks are run by hand, one after another, with nothing drawn.

const FreshGame := preload("res://tests/support/fresh_game.gd")
const TickScript := preload("res://core/sim/tick.gd")
const DT: float = 1.0 / 60.0
## What a view keeps until it is told otherwise: the event, and how many of its arguments say of what.
const KEPT: Dictionary[StringName, int] = {
	&"staff_changed": 2, &"owned_staff_changed": 2, &"bag_changed": 2, &"hands_changed": 1, &"quick_bound": 2,
	&"relics_worn_changed": 1, &"player_stats_changed": 1, &"boss_shown": 1,
	&"hub_changed": 0, &"hub_dark_shown": 0, &"run_restored": 0,
}
## A tick's state is hashed every so many ticks.
const EVERY: int = 5
const BUDGET_USEC: int = 2000

var root: Window
var problems: PackedStringArray = PackedStringArray()
var offer: StateOffer = null
## The view events of KEPT as last said by the host's game at the end, then by the one that came in: [event, seat,
## which] to the rest of what was said.
var said: Dictionary[Array, Array] = {}
## The run's own ticks played by the host before and after the copy.
var ticks: int = 0
var _tree: SceneTree
var _replay: Replay = null
var _hashes: Dictionary[int, Dictionary] = {}


## A player that reads nothing of the game: it walks a square, turns and casts.
class Scripted:
	extends FrameSource
	var at: int = 0
	var seat: int = 0

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		at += 1
		frame.set_move(([Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP][(at / 30 + seat) % 4] as Vector2) * 0.7)
		frame.aim = posmod(at * 300 + seat * 1000, InputFrame.AIM_STEPS)
		if at % 40 == 5:
			frame.press(1)
		frame.hold(1, at % 90 >= 60)


class Feed:
	extends LiveFeed


func _init(tree: SceneTree) -> void:
	_tree = tree
	root = tree.root


func node(name: String) -> Node:
	return root.get_node(name)


## The game made fresh, its ticks run by hand, with no loading screen and no intro before a run.
func fresh() -> void:
	node("Frames").call(&"stop_recording")
	node("Frames").call(&"stop_playing")
	node("Flow").call(&"stop_run")
	await _tree.process_frame
	FreshGame.restart(root)
	await _tree.process_frame
	node("Tick").set_physics_process(false)
	node("Flow").set(&"loading_enabled", false)
	node("Flow").set(&"intro_enabled", false)


## Hears KEPT anew, from this game's bus.
func listen() -> void:
	said = {}
	for event: StringName in KEPT:
		if not EventBus.of(root).has_signal(event):
			continue
		EventBus.of(root).connect(event, func(...args: Array) -> void:
			var of: Array = [event]
			of.append_array(args.slice(0, KEPT[event]))
			said[of] = args.slice(KEPT[event]).map(func(value: Variant) -> String: return "a node" if value is Node else str(value)))


## `count` scripted players sit down.
func seat(count: int) -> void:
	for at in count:
		var player := Scripted.new()
		player.seat = at
		node("PlayerInput").call(&"add_virtual_device", at)
		node("Frames").call(&"set_source", at, player)


## Plays `count` ticks (its time's stops too).
func play(count: int) -> void:
	for i in count:
		step()


func step() -> void:
	node("Frames").call(&"begin_step", DT)
	node("Tick").call(&"run", DT)
	ticks += 1


## Plays until `is_there` says so, at most `most` ticks; a problem when it never does.
func play_until(is_there: Callable, what: String, most: int = 2400) -> bool:
	for i in most:
		if is_there.call():
			return true
		step()
	problems.append("%s never came (%d ticks)" % [what, most])
	return false


## The run is recorded from here and its state made ready while it goes on, then `after` ticks more. A larger
## `budget` a tick: the state is copied within a few ticks.
func offer_run(after: int, budget: int = BUDGET_USEC) -> void:
	var tick := node("Tick") as TickScript
	_replay = node("Frames").call(&"record_on") as Replay
	offer = StateOffer.new(tick.state_areas, root)
	while not offer.step(node("Frames"), budget):
		step()
		_note()
		OS.delay_msec(1)
	if offer.problem != "":
		problems.append("the state cannot be sent: %s" % offer.problem)
		return
	more(after)


## `count` ticks more of the run offered.
func more(count: int) -> void:
	for i in count:
		step()
		_note()


func _note() -> void:
	var at: int = _replay.tick_count()
	# Once: after the party's return to the hub the ticks go into another recording.
	if at % EVERY == 0 and not _hashes.has(at):
		_hashes[at] = _hash()


func _hash() -> Dictionary[String, int]:
	var walk := StateWalk.new()
	walk.with_paths = false
	return SimHash.areas((node("Tick") as TickScript).state_areas(), walk)


## A fresh game takes it in and plays the ticks since. `at_there` is called as the state is in its place, `before` as its game
## stands and the state is still to come. Returns the first tick hashed that is not the
## host's, and the areas; "" when each was, and at least `least` were hashed.
func come_in(at_there: Callable = Callable(), least: int = 11, before: Callable = Callable()) -> String:
	var header: PackedByteArray = _replay.header_bytes()
	var point := JoinPoint.new()
	if point.decode(offer.point.encode()) != "":
		return "the join point does not come across"
	await fresh()
	listen()
	if before.is_valid():
		before.call()
	var areas: Dictionary = (node("Tick") as TickScript).state_areas()
	var reader := StateReader.new(offer.bytes, areas, false)
	var steps: int = 0
	while not reader.step(BUDGET_USEC):
		steps += 1
	if reader.problem != "":
		return "the state is not taken: %s" % reader.problem
	var feed := Feed.new(0, 0)
	feed.replay = Replay.from_bytes(header)
	var why: String = node("Frames").call(&"play_from", feed, point, func() -> PackedStringArray:
		return reader.snapshot.restore((node("Tick") as TickScript).state_areas(), root))
	if why != "":
		return "the run does not go on: %s" % why
	if at_there.is_valid():
		at_there.call()
	for at in range(point.tick, _replay.tick_count()):
		var wrong: String = feed.replay.add_tick_bytes(_replay.tick_bytes(at))
		if wrong != "":
			return wrong
	var compared: int = 0
	for at in range(point.tick, _replay.tick_count()):
		step()
		if not _hashes.has(at + 1):
			continue
		compared += 1
		var here: Dictionary = _hash()
		if here != _hashes[at + 1]:
			var apart := PackedStringArray()
			for name: String in _hashes[at + 1]:
				if here.get(name) != _hashes[at + 1][name]:
					apart.append(name)
			for name: String in here:
				if not _hashes[at + 1].has(name):
					apart.append("+" + name)
			return "tick %d (%d after it came in): %s" % [at, at - point.tick, ", ".join(apart)]
	return "" if compared >= least else "only %d ticks compared" % compared
