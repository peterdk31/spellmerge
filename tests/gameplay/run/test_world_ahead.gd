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


## The map of a run of two players begun now.
func _map_begun(run_id: StringName = &"crypt") -> String:
	events.run_begun.emit(run_id, 2)
	return var_to_str(WorldHashes._rows(run.get(&"map") as BiomeMap)).md5_text()


func test_the_world_made_ahead_is_the_one_made_at_the_start() -> void:
	if not WorldAhead.can():
		return
	for run_id: StringName in [&"crypt", &"chambers"]:
		events.run_foreseen.emit(run_id, 2)
		var ahead: WorldAhead = run.get(&"_ahead")
		check(ahead.is_kept(), "told the run ahead, its world is being made")
		tick.begin_run()
		var taken: String = _map_begun(run_id)
		check(not ahead.is_kept(), "the run took it")
		check_equal(_map_begun(run_id), taken, "and it is the world the run makes at its start")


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
	var chambers := registry.call(&"get_resource", &"runs", &"chambers") as RunDefinition
	var rooms := registry.call(&"run_shapes", chambers) as Dictionary
	# As Run makes it: of a run played (`RunDefinition.for_sim`), its shapes gathered.
	check(ChamberGenerator.generate(chambers, content, rooms, SimApart.of_seed(3), 2).is_made(), "a map of rooms made")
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


## A sim of the seed, unlocks and meta the next run would start with.
func _next_sim() -> SimApart:
	var sim: SimApart = SimApart.of_seed(frames.seed_ahead())
	sim.unlocks = frames.next_run_unlocks()
	sim.meta = frames.next_run_meta()
	return sim


## The world of the run begun after `change`, told the run ahead before it (and not after): taken or not,
## it is the world that run makes with nothing made ahead.
func _begun_after(change: Callable, run_id: StringName = &"crypt", players: int = 2) -> void:
	events.run_foreseen.emit(&"crypt", 2)
	change.call()
	tick.begin_run()
	events.run_begun.emit(run_id, players)
	var got: String = var_to_str(WorldHashes._rows(run.get(&"map") as BiomeMap)).md5_text()
	check(not (run.get(&"_ahead") as WorldAhead).is_kept(), "nothing kept past a run's start")
	events.run_begun.emit(run_id, players)
	check_equal(got, var_to_str(WorldHashes._rows(run.get(&"map") as BiomeMap)).md5_text(), "the world of its own start")


func test_a_change_with_no_word_of_it_never_plays_the_old_world() -> void:
	if not WorldAhead.can():
		return
	_begun_after(func() -> void: pass, &"crypt", 1)
	_begun_after(func() -> void: pass, &"shore_trial")
	var bare := RunMeta.new()
	_begun_after(func() -> void: frames.hold_meta(bare))
	frames.hold_meta(null)
	_begun_after(func() -> void: frames.set_unlocks_source(func() -> RunUnlocks: return RunUnlocks.of([&"some_flag"])))
	frames.set_unlocks_source(run.get(&"unlocks_now") as Callable)
	# An online game's start: a recording begins, or a live one is played, with a seed of its own.
	_begun_after(func() -> void: frames.set(&"_seed_ahead", 4242))


## Told again with something changed, the world made is of the change, and the old one is given up.
func test_each_change_told_makes_the_world_anew() -> void:
	if not WorldAhead.can():
		return
	var ahead: WorldAhead = run.get(&"_ahead")
	events.run_foreseen.emit(&"crypt", 2)
	var first: WorldAhead.Job = ahead.get(&"_job")
	events.run_foreseen.emit(&"crypt", 2)
	check(ahead.get(&"_job") == first, "told the same again (the departure): the one being made goes on")
	events.run_foreseen.emit(&"crypt", 3)
	check(first.sim.is_given_up() and ahead.holds(&"crypt", _next_sim(), 3), "another party")
	events.run_foreseen.emit(&"shore_trial", 3)
	check(ahead.holds(&"shore_trial", _next_sim(), 3), "a trial")
	events.run_foreseen.emit(&"crypt", 2)
	var bare := RunMeta.new()
	frames.hold_meta(bare)
	events.hub_meta_told.emit(bare)
	check(ahead.holds(&"crypt", _next_sim(), 2) and (ahead.get(&"_job") as WorldAhead.Job).sim.meta.equals(bare), "a purchase in the hub")
	frames.hold_meta(null)
	events.run_foreseen.emit(&"chambers", 2)
	check(ahead.holds(&"chambers", _next_sim(), 2), "a run of rooms: its map")
	events.run_foreseen.emit(&"no_such_run", 2)
	check(not ahead.is_kept(), "a run there is none of: none")
	ahead.forget()
	events.hub_meta_told.emit(bare)
	events.run_begun.emit(&"crypt", 2)
	events.hub_meta_told.emit(bare)
	check(not ahead.is_kept(), "nothing foreseen in a run: a meta told makes none")


## However often it is told while the worker is at work, no second one is asked for, and the last told is the
## one made. The worker is stood in for: at work already, by its own word (`_working`).
func test_one_worker_at_the_most() -> void:
	if not WorldAhead.can():
		return
	var ahead: WorldAhead = run.get(&"_ahead")
	ahead.forget()
	ahead.set(&"_working", true)
	for k in 6:
		events.run_foreseen.emit(&"crypt", 1 + k % 4)
		check_equal(ahead.get(&"_task"), -1, "told %d times: no task of its own" % (k + 1))
		check((ahead.get(&"_next") as WorldAhead.Job).players == 1 + k % 4, "the worker's next is the last told")
	ahead.set(&"_working", false)
	events.run_foreseen.emit(&"crypt", 3)
	check(int(ahead.get(&"_task")) >= 0, "none at work: one is asked for")
	events.run_foreseen.emit(&"crypt", 2)
	var made: WorldMap = ahead.take(&"crypt", _next_sim(), 2).world
	check(made != null and made.is_made(), "the last told is made whole")


## A run's own meta told again (a snapshot of a run restored by a machine that stood in the hub).
func test_a_meta_told_in_a_run_makes_none() -> void:
	if not WorldAhead.can():
		return
	var ahead: WorldAhead = run.get(&"_ahead")
	_map_begun()
	run.set(&"_foreseen_run", &"crypt")
	events.hub_meta_told.emit(RunMeta.new())
	check(not ahead.is_kept(), "none in a run")
	run.set(&"_foreseen_run", &"")


func test_a_world_given_up_stops_soon_and_is_no_world() -> void:
	var registry: Node = root.get_node("Registry")
	var crypt := registry.call(&"get_resource", &"runs", &"crypt") as RunDefinition
	var sim: SimApart = SimApart.of_seed(3)
	var content := registry.call(&"run_content") as RunContent
	var shapes := registry.call(&"run_shapes", crypt) as Dictionary
	sim.give_up()
	var from: int = Time.get_ticks_msec()
	var made: WorldMap = WorldGenerator.generate(crypt, content, shapes, sim, 2)
	check(not made.is_made(), "not made")
	check(Time.get_ticks_msec() - from < 500, "and soon: %d ms" % (Time.get_ticks_msec() - from))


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
