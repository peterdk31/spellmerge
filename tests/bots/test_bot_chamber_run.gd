extends "res://tests/support/suite.gd"
## A party of bots plays the whole chamber run (docs/milestones/chamber-runs.md, CH4), as Flow makes it
## from content/runs/chambers.tres: the Vaults, the Graveyard, the Lost Shore, the gardens and the wizard's castle, each
## ending at its boss, and home by the run's own ending, the run told by its id in the summary. With a save that is not full, the Wright's
## cage stands in the first boss's room; nothing is left to unlock.
##
## The bots walk, vote, shop and fight, and cannot be hurt; the test leaves each foe a last point of
## health. So it asks whether the run holds together, never how strong a bot is
## (`tests/bots/playtest.gd -- --run=chambers` plays the fights as they are).
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BotScript := preload("res://bench/bots/bot.gd")
const ChamberMaps := preload("res://tests/support/chamber_maps.gd")
const DT: float = 1.0 / 60.0
const SECOND: int = 60
const SEED: int = 11
## The most ticks the run may take: twenty-two minutes of play.
const MOST: int = 22 * 60 * SECOND
## How often the foes standing in the party's fight are weakened.
const WEAKEN_EVERY: int = SECOND / 2

var flow: FlowScript
var tick: TickScript
var events: EventBus
var input: Node
var run: Node
var bots: Array[BotScript] = []
var _ended: Array[bool] = []
var _summary: Array[Dictionary] = []
var _flags: Array[StringName] = []
var _freed: Array[StringName] = []
var _endings: int = 0


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	events = EventBus.of(root)
	input = root.get_node("PlayerInput")
	run = root.get_node("Run")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	events.run_ended.connect(_on_ended)
	events.run_summary_told.connect(_on_summary)
	events.unlock_gained.connect(_on_unlock)
	events.folk_freed.connect(_on_freed)
	events.ending_opened.connect(_on_ending)


func after_each() -> void:
	events.run_ended.disconnect(_on_ended)
	events.run_summary_told.disconnect(_on_summary)
	events.unlock_gained.disconnect(_on_unlock)
	events.folk_freed.disconnect(_on_freed)
	events.ending_opened.disconnect(_on_ending)
	for bot in bots:
		bot.leave()
	bots.clear()
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	root.get_node("Frames").call(&"set_meta_source", Callable(run, &"meta_now"))
	tick.begin_run()
	await commands_applied()


func _on_ended(won: bool) -> void:
	_ended.append(won)


func _on_summary(rows: Array[Dictionary]) -> void:
	_summary = rows


func _on_unlock(flag: StringName) -> void:
	_flags.append(flag)


func _on_ending(_seat: int, _fell_at: Vector2, _ticks: int, fresh: bool, _farewell: bool) -> void:
	_endings += int(fresh)


func _on_freed(_seat: int, folk: StringName, _at: Vector2) -> void:
	_freed.append(folk)


func test_every_level_from_the_start_room_to_the_summary() -> void:
	for seat in 2:
		var bot := BotScript.new()
		check(bot.join(seat, BotScript.Mode.FIGHTER, input, flow), "bot %d joins" % seat)
		bots.append(bot)
	# A save with nobody rescued and nothing unlocked, as a new player's.
	root.get_node("Frames").call(&"set_meta_source", func() -> RunMeta: return RunMeta.new())
	flow.run_id_to_play = ChamberMaps.RUN
	# The run's seed is the engine's next roll (`SimSeed.fresh`): the same run every time.
	seed(SEED)
	check(flow.start_run(0), "the chamber run starts")
	var map := run.get(&"map") as ChamberMap
	if map == null:
		check(false, "a chamber map")
		return
	var bosses := PackedInt32Array([map.first_room(1) - 1, map.first_room(2) - 1, map.first_room(3) - 1, map.first_room(4) - 1, map.rooms() - 1])
	var cages: Dictionary[int, StringName] = {}
	for cage: CagedFolk in run.get(&"cages") as Array[CagedFolk]:
		cages[cage.room] = cage.folk
	check_equal(cages, {map.room_kinds.find(&"rescue"): &"scribe", bosses[0]: &"wright"} as Dictionary[int, StringName], "the Scribe waits in the rescue room, the Wright in the first boss's")
	var rooms := PackedInt32Array()
	for at in MOST:
		if not _ended.is_empty():
			break
		var here: int = flow.chamber_doors.room
		if flow.chamber_doors.is_on() and (rooms.is_empty() or rooms[-1] != here):
			rooms.append(here)
		for seat in bots.size():
			var wizard := flow.get_wizard(seat) as Actor
			if wizard != null:
				wizard.health.hold(true)
		tick.run(DT)
		if at % WEAKEN_EVERY == 0:
			_weaken(here)
		if flow.life.has(here, RoomLife.CLEARED):
			_break_the_cage(here)
	check(_endings == 1, "by the run's own ending, no portal home")
	check_equal(_ended, [true] as Array[bool], "the run is won (rooms: %s)" % [rooms])
	var rows := PackedInt32Array()
	for room: int in rooms:
		rows.append(map.depths[room])
	check_equal(rows, PackedInt32Array(range(map.depths[bosses[-1]] + 1)), "a room of every row of every level, in order")
	check(Array(bosses).all(func(boss: int) -> bool: return rooms.has(boss)), "every boss's among them")
	check_equal([map.room_kinds[map.first_room(1)], map.room_kinds[map.first_room(2)], map.room_kinds[map.first_room(3)], map.room_kinds[map.first_room(4)]], [&"rest", &"rest", &"rest", &"rest"], "a rest room after each boss but the last")
	var met: Array[StringName] = []
	for room: int in rooms:
		if cages.has(room):
			met.append(cages[room])
	check(met.has(&"wright"), "the cage stood in the first boss's room")
	check_equal(_freed, met, "and everybody met is freed, once")
	check_equal(_flags, [] as Array[StringName], "every place is in the first run: nothing to unlock")
	check_equal(_summary.size(), 2, "a summary a player")
	for row: Dictionary in _summary:
		check_equal([row["run"], row["victory"]], [ChamberMaps.RUN, true], "naming the run, won")


## Every foe standing in room `room` has a last point of health left: the next hit fells it.
func _weaken(room: int) -> void:
	if not flow.life.has(room, RoomLife.STARTED) or flow.life.has(room, RoomLife.CLEARED):
		return
	for enemy: Node in flow.get(&"_enemies"):
		var foe := enemy as Actor
		if foe != null and foe.room == room and not foe.is_dying():
			foe.health.health = minf(foe.health.health, 1.0)


## Seat 0's spell on the folk's cage in room `room`, once it stands.
func _break_the_cage(room: int) -> void:
	for node: Node in flow.world.find_children("*", "", true, false):
		var cage := node as Actor
		if cage != null and cage.prop != null and cage.prop.id == FolkBase.CAGE_PROP and cage.room == room:
			events.hit_landed.emit((flow.get_wizard(0) as Actor).id, cage, 10.0, cage.place(), &"shot", -1, &"bolt")
			return
