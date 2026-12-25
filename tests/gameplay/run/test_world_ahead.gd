extends "res://tests/support/suite.gd"
## The next run's world made ahead (`WorldAhead`, gameplay/run/world_ahead.gd): the run told in advance
## (`run_foreseen`) takes the world a worker thread made, and it is, row for row, the one the run makes
## at its start without it; a run of another seed, party, meta or unlocks never takes it. And the seed
## asked ahead (`Frames.seed_ahead`) is the one the run is dealt.

const TickScript := preload("res://core/sim/tick.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const WorldHashes := preload("res://tests/support/world_hashes.gd")

var run: Node
var events: EventBus
var tick: TickScript
var frames: FramesScript


func before_each() -> void:
	run = root.get_node("Run")
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	frames = root.get_node("Frames") as FramesScript


func after_each() -> void:
	(run.get(&"_ahead") as WorldAhead).forget()
	tick.begin_run()


## The map of a crypt run of two players begun now.
func _map_begun() -> String:
	events.run_begun.emit(&"crypt", 2)
	return var_to_str(WorldHashes._rows(run.get(&"map") as BiomeMap)).md5_text()


func test_the_world_made_ahead_is_the_one_made_at_the_start() -> void:
	if not WorldAhead.can():
		return
	for k in 2:
		events.run_foreseen.emit(&"crypt", 2)
		var ahead: WorldAhead = run.get(&"_ahead")
		check(ahead.is_kept(), "told the run ahead, its world is being made")
		tick.begin_run()
		var taken: String = _map_begun()
		check(not ahead.is_kept(), "the run took it")
		check_equal(_map_begun(), taken, "and it is the world the run makes at its start")


## The thread that makes a world may write nothing of the game's (gameplay/run/world_ahead.gd): a release
## build has not read the rooms' places at its start, as a debug build's checks of the content have.
func test_making_a_world_reads_no_room_anew() -> void:
	var registry: Node = root.get_node("Registry")
	var crypt := registry.call(&"get_resource", &"runs", &"crypt") as RunDefinition
	var shapes := registry.call(&"run_shapes", crypt) as Dictionary
	var content := registry.call(&"run_content") as RunContent
	for room: RoomBase in content.rooms:
		room.set(&"_places", null)
	check(WorldGenerator.generate(crypt, content, shapes, SimApart.of_seed(3), 2).is_made(), "a world made")
	for room: RoomBase in content.rooms:
		check(room.get(&"_places") == null, "%s: its scene is not built, nor its places kept" % room.id)


func test_another_run_never_takes_it() -> void:
	if not WorldAhead.can():
		return
	var ahead: WorldAhead = run.get(&"_ahead")
	events.run_foreseen.emit(&"crypt", 2)
	tick.begin_run()
	var other := Sim.seeded(tick.sim.run_seed + 1)
	other.unlocks = tick.sim.unlocks
	other.meta = tick.sim.meta
	check(ahead.take(&"crypt", other, 2) == null, "another seed")
	check(ahead.take(&"crypt", tick.sim, 3) == null, "another party")
	check(ahead.take(&"chambers", tick.sim, 2) == null, "another run")
	other.run_seed = tick.sim.run_seed
	other.unlocks = RunUnlocks.of([&"some_flag"])
	check(ahead.take(&"crypt", other, 2) == null, "other unlocks")
	other.unlocks = tick.sim.unlocks
	other.meta = RunMeta.new()
	check(ahead.take(&"crypt", other, 2) == null, "another meta")
	check(ahead.take(&"crypt", tick.sim, 2) != null, "the very same run takes it")
	check(ahead.take(&"crypt", tick.sim, 2) == null, "once")


func test_the_seed_asked_ahead_is_the_one_dealt() -> void:
	for k in 3:
		var asked: int = frames.seed_ahead()
		check_equal(frames.seed_ahead(), asked, "asked twice, the same")
		check_equal(frames.next_run_seed(), asked, "with no replay on the deck")
	var replay := Replay.new()
	replay.run_seed = 77
	var tape: ReplayTape = ReplayTape.recording(replay)
	var plain: ReplayTape = ReplayTape.recording(replay)
	for k in 3:
		var dealt: int = plain.next_run_seed()
		check_equal(tape.seed_ahead(), dealt, "the replay's next seed")
		check_equal(tape.next_run_seed(), dealt, "still dealt after it was asked ahead")
	check_equal(tape.runs, 3, "asking ahead counts no run")
