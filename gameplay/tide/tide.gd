extends Node
## The tide area (autoload `Tide`; the beach, docs/milestones/third-place.md, BJ1): the waves that run
## in over the floor of a room whose data has a tide (`RoomBase.tide`, `RoomTide`). README.md has the
## contract. In short, a wave (`TideRun`) goes:
##
## - **Rest:** the room's tide counts to its next wave while its place is awake. One addition a tick a
##   room with a tide; a world with none costs an empty loop.
## - **Foam:** each lane's reach is laid (a slow bend rolled for this wave, up to the first wall) and
##   told once (`tide_told`): the view draws the wave from it and its time (`tide_moved`). An AI that looks at the floor
##   (`cover_danger_looked`) sees the lanes marked from now until the wave has passed.
## - **The wave**, `warn` seconds later: each tick, whoever stands in it is carried inland
##   (`body_washed`; Combat pushes), unless the push would carry them into a hole; the flying shots in
##   it go; and each row of cells its front comes over is touched by its element (`floor_passed`), so
##   the soaked sand is the cover area's own water.
##
## No `class_name` (it would hide the autoload). It calls no other area: it hears events and reads the
## actor table, the registry and the projectile manager.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")

const ROOM_FOLDER: StringName = &"rooms"
## The rolls' purposes (`Sim.chance`): the wait for a wave, and its lanes' bend (keyed by room).
const WAIT: StringName = &"tide_wait"
const BEND: StringName = &"tide_bend"
## The lanes' bend: two slow waves along the shore, so many lanes a turn.
const BEND_LONG: float = 23.0
const BEND_SHORT: float = 9.0
const BEND_LONG_SHARE: float = 0.7
## A push stops being given this many pixels before it could carry a body over a hole's lip.
const LIP: float = 6.0
## How finely the way before a body is looked along for a hole: a cell of the room grid.
const HOLE_STEP: float = 8.0
## The AI is shown the way out: past this much farther inland than it stands, the floor reads as safe,
## so one deep in a wave's way walks inland and not in circles. More than a brain's probe
## (`Brain.HARM_PROBE`), less than its look for a way out.
const WAY_OUT: float = 40.0

## Not state: the services, where each tide runs (from `room_built`) and scratch.
const DERIVED: Array[StringName] = [
	&"events", &"actors", &"registry", &"projectiles", &"sim", &"_shores",
	&"_ids", &"_wet_casters", &"_wet_tags", &"_wet_elements", &"_wet_at", &"_drain_at",
]

## The services. Only tests set these, before adding the node; otherwise the autoloads (and the
## Tick's `sim`).
var events: EventsScript = null
var actors: ActorsScript = null
var registry: RegistryScript = null
var projectiles: ProjectileManagerScript = null
var sim: Sim = null

## Where each room's tide runs, by the room's number.
var _shores: Dictionary[int, TideShore] = {}
## The tides in play, in the order their rooms were laid.
var _runs: Array[TideRun] = []
var _ids: PackedInt32Array = PackedInt32Array()
## A row's touches (`floor_passed`), as long as the last row's: made longer or shorter only where a
## row has another number of cells.
var _wet_casters: PackedInt32Array = PackedInt32Array()
var _wet_tags: PackedInt64Array = PackedInt64Array()
var _wet_elements: Array[StringName] = []
var _wet_at: PackedVector2Array = PackedVector2Array()
var _drain_at: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	SimArea.join(self, &"Tide").steps(&"Tide", step).renewed_by(begin_run)
	if events == null:
		events = EventBus.of(self)
	if actors == null:
		actors = get_node_or_null(^"/root/Actors") as ActorsScript
	if registry == null:
		registry = get_node_or_null(^"/root/Registry") as RegistryScript
	if projectiles == null:
		projectiles = get_node_or_null(^"/root/Projectiles") as ProjectileManagerScript
	_ids.resize(ActorsScript.ACTORS)
	if events == null:
		push_warning("Tide: the Events autoload is missing, so no tide runs.")
		return
	events.room_built.connect(_on_room_built)
	events.piece_laid.connect(_on_piece_laid)
	events.room_entered.connect(_on_room_entered)
	# After the cover area's own (an earlier autoload), whose answer begins the sight again.
	events.cover_danger_looked.connect(_on_cover_danger_looked)


## A run's start: the area is a fresh one's.
func begin_run() -> void:
	SimFresh.renew(self)


# --- Read ------------------------------------------------------------------------------

## The tide in play of room `number`, or null. Read only.
func run_of(number: int) -> TideRun:
	for run in _runs:
		if run.room == number:
			return run
	return null


## Where the tide of room `number` runs, or null. Read only.
func shore_of(number: int) -> TideShore:
	return _shores.get(number)


## How many tides are in play.
func count() -> int:
	return _runs.size()


# --- Heard -----------------------------------------------------------------------------

func _on_room_built(room_id: StringName, number: int, layout_root: Node) -> void:
	if number < 0:
		return
	if number == EventsScript.FIRST_ROOM:
		_shores.clear()
	_lay(room_id, number, layout_root)


func _on_piece_laid(room_id: StringName, number: int, layout_root: Node) -> void:
	if number >= 0:
		_lay(room_id, number, layout_root)


## Room `number`'s shore, when it has a tide. Its state is only made when there is none (a restore's
## is kept).
func _lay(room_id: StringName, number: int, layout_root: Node) -> void:
	var room: RoomBase = registry.get_resource(ROOM_FOLDER, room_id) as RoomBase if registry != null else null
	if room == null or room.tide == null:
		_shores.erase(number)
		return
	lay_shore(number, TideShore.of(room.tide, layout_root))


## Room `number`'s tide runs on `shore` (a test's own shore too).
func lay_shore(number: int, shore: TideShore) -> void:
	_shores[number] = shore
	if run_of(number) == null:
		var run := TideRun.new()
		run.room = number
		_runs.append(run)
		_rest(run, shore.tide)


## A new world starts in play: every tide of it at rest, and none of the last world's.
func _on_room_entered(_room_id: StringName, number: int) -> void:
	if number != EventsScript.FIRST_ROOM:
		return
	var at: int = 0
	while at < _runs.size():
		var shore: TideShore = shore_of(_runs[at].room)
		if shore == null:
			_runs.remove_at(at)
			continue
		_runs[at].waves = 0
		_rest(_runs[at], shore.tide)
		_runs[at].left_rows = 0
		at += 1


## After a snapshot was restored: each wave on its way in is told again, from where it is, and each sea
## at rest with no lanes, so the view lets go of a wave the restore undid.
func rebuild_derived() -> void:
	for run in _runs:
		_tell(run)


## An actor looks at the floor round it: the cells a wave on its way will come over are danger until it
## has, but those that lead out (`WAY_OUT`).
func _on_cover_danger_looked(_actor: int, at: Vector2, reach: float, sight: CoverSight) -> void:
	if sight == null or not at.is_finite():
		return
	for run in _runs:
		if run.phase == TideRun.Phase.COMING:
			var shore: TideShore = shore_of(run.room)
			if shore != null:
				_mark(run, shore, at, reach, sight)


func _mark(run: TideRun, shore: TideShore, at: Vector2, reach: float, sight: CoverSight) -> void:
	var far: float = shore.far_of(at)
	if far < -reach or far > run.most + reach:
		return
	# The cover area opened its window only where some cell of its own is danger.
	if sight.columns == 0 and not sight.open(at, reach, shore.columns, shore.rows, shore.origin):
		return
	var back: float = maxf(run.front(shore.tide) - shore.tide.depth, 0.0)
	for y in range(sight.origin.y, sight.origin.y + sight.rows):
		for x in range(sight.origin.x, sight.origin.x + sight.columns):
			var middle: Vector2 = sight.world_middle(Vector2i(x, y))
			var cell_far: float = shore.far_of(middle)
			var lane: int = shore.lane_of(middle)
			if lane >= 0 and lane < run.reaches.size() and cell_far >= back and cell_far <= run.reaches[lane] and cell_far < far + WAY_OUT:
				sight.mark(x, y)


# --- The step --------------------------------------------------------------------------

func step(delta: float) -> void:
	if _runs.is_empty():
		return
	var grid: RoomGrid = projectiles.grid() if projectiles != null else null
	for run in _runs:
		var shore: TideShore = shore_of(run.room)
		if shore == null or (grid != null and grid.places() > 0 and not grid.is_awake(run.room)):
			continue
		run.clock += delta
		if run.phase == TideRun.Phase.REST:
			_drain(run, shore, delta)
			if run.clock >= run.wait:
				_begin(run, shore, grid)
			continue
		if run.is_breaking(shore.tide):
			_break(run, shore, grid, delta)
		if run.phase == TideRun.Phase.COMING and events != null:
			events.tide_moved.emit(run.room, run.clock)


## The sea at rest until the next wave, what the last one left on the floor yet to go.
func _rest(run: TideRun, tide: RoomTide) -> void:
	run.left_reaches = run.reaches.duplicate()
	run.left_rows = run.wetted
	run.since = maxf(run.clock - tide.warn, 0.0)
	run.drained = 0
	run.phase = TideRun.Phase.REST
	run.clock = 0.0
	run.reaches.resize(0)
	run.most = 0.0
	run.wetted = 0
	run.wait = tide.every
	var game: Sim = _game()
	if game != null and tide.spread > 0.0:
		run.wait += game.chance_range(WAIT, run.room, run.waves, -tide.spread, tide.spread)


## A wave's foam sets out: how far each lane runs is laid for the whole wave.
func _begin(run: TideRun, shore: TideShore, grid: RoomGrid) -> void:
	var tide: RoomTide = shore.tide
	var game: Sim = _game()
	var long_at: float = game.chance_range(BEND, run.room * 2, run.waves, 0.0, TAU) if game != null else 0.0
	var short_at: float = game.chance_range(BEND, run.room * 2 + 1, run.waves, 0.0, TAU) if game != null else 0.0
	run.phase = TideRun.Phase.COMING
	run.clock = 0.0
	run.waves += 1
	run.wetted = 0
	run.most = 0.0
	run.reaches.resize(shore.lanes)
	for lane in shore.lanes:
		var bend: float = BEND_LONG_SHARE * DMath.sin(long_at + float(lane) * TAU / BEND_LONG) + (1.0 - BEND_LONG_SHARE) * DMath.sin(short_at + float(lane) * TAU / BEND_SHORT)
		var reach: float = tide.reach - tide.wobble * (0.5 - 0.5 * bend)
		if grid != null:
			var from: Vector2 = shore.point_at(lane, 0.0)
			reach = shore.far_of(grid.clip_to_walls(from, shore.point_at(lane, reach)))
		run.reaches[lane] = maxf(reach, 0.0)
		run.most = maxf(run.most, run.reaches[lane])
	_tell(run)


## A tick of the wave itself: bodies, shots, floor, and its end once it is past its farthest lane.
func _break(run: TideRun, shore: TideShore, grid: RoomGrid, delta: float) -> void:
	var front: float = run.front(shore.tide)
	if shore.tide.push > 0.0:
		_wash_bodies(run, shore, grid, front, delta)
	_wash_shots(run, shore, front)
	_wet(run, shore, front)
	if front - shore.tide.depth > run.most:
		_rest(run, shore.tide)


## Every body in the wave carried inland. One in the air, down, asleep or that nothing moves is let be.
func _wash_bodies(run: TideRun, shore: TideShore, grid: RoomGrid, front: float, delta: float) -> void:
	if actors == null or events == null:
		return
	var tide: RoomTide = shore.tide
	# How far a body still goes once it is let go of, from the push's fall-off, and this tick's own way.
	var slide: float = tide.push * tide.push / (2.0 * EventsScript.PUSH_FADE) + tide.push * delta + LIP
	for n in actors.open_ids(_ids):
		var id: int = _ids[n]
		var at: Vector2 = actors.places[id]
		if not run.holds(shore.lane_of(at), shore.far_of(at), front, tide.depth):
			continue
		if actors.asleep[id] != 0 or actors.out_of_play(id) or actors.in_air(id):
			continue
		var body := actors.node_of(id) as Actor
		if body == null or body.mover == null:
			continue
		if grid != null and grid.has_holes() and _meets_hole(grid, at, shore.inland, slide, actors.radii[id]):
			continue
		events.body_washed.emit(body, shore.inland, tide.push)


## Whether a body of `radius` going `far` pixels along `way` from `at` touches a hole.
static func _meets_hole(grid: RoomGrid, at: Vector2, way: Vector2, far: float, radius: float) -> bool:
	var gone: float = 0.0
	while gone < far:
		gone = minf(gone + HOLE_STEP, far)
		if grid.touches_hole(at + way * gone, radius):
			return true
	return false


## The flying shots in the wave go, whoever cast them, with no last blast. Every slot, each
## tick of a wave: a fast one is over its width in a few.
func _wash_shots(run: TideRun, shore: TideShore, front: float) -> void:
	if projectiles == null:
		return
	for slot in projectiles.get_high():
		if projectiles.motion_of(slot) == ProjectileManagerScript.MOTION_STRAIGHT:
			var at: Vector2 = projectiles.get_position_of(slot)
			if run.holds(shore.lane_of(at), shore.far_of(at), front, shore.tide.depth):
				projectiles.swallow(slot)


## Each row of cells the front has come over since the last tick is touched by the wave's element.
func _wet(run: TideRun, shore: TideShore, front: float) -> void:
	if shore.tide.element == &"" or events == null:
		return
	while true:
		var middle: float = (float(run.wetted) + 0.5) * TideShore.CELL
		if middle > front or middle > run.most:
			return
		run.wetted += 1
		var cells: int = 0
		for reach in run.reaches:
			cells += 1 if reach >= middle else 0
		if cells == 0:
			continue
		if _wet_at.size() != cells:
			_wet_at.resize(cells)
			_wet_casters.resize(cells)
			_wet_casters.fill(EventsScript.NO_PLAYER)
			_wet_tags.resize(cells)
			_wet_tags.fill(0)
			_wet_elements.resize(cells)
		var at: int = 0
		for lane in run.reaches.size():
			if run.reaches[lane] >= middle:
				_wet_at[at] = shore.point_at(lane, middle)
				at += 1
		_wet_elements.fill(shore.tide.element)
		events.floor_passed.emit(_wet_casters, _wet_tags, _wet_elements, _wet_at)


## The sea draws back at rest: each row of cells lets go what the wave left on it, from `stands`
## seconds after the wave set out, the farthest rows first and back to the sea at the wave's own speed.
func _drain(run: TideRun, shore: TideShore, delta: float) -> void:
	if run.drained >= run.left_rows:
		return
	run.since += delta
	var tide: RoomTide = shore.tide
	if tide.stands <= 0.0 or tide.element == &"" or events == null:
		return
	while run.drained < run.left_rows:
		var middle: float = (float(run.left_rows - run.drained) - 0.5) * TideShore.CELL
		if run.since < (float(run.drained) + 0.5) * TideShore.CELL / tide.speed + tide.stands:
			return
		run.drained += 1
		var cells: int = 0
		for reach in run.left_reaches:
			cells += 1 if reach >= middle else 0
		if cells == 0:
			continue
		if _drain_at.size() != cells:
			_drain_at.resize(cells)
		var at: int = 0
		for lane in run.left_reaches.size():
			if run.left_reaches[lane] >= middle:
				_drain_at[at] = shore.point_at(lane, middle)
				at += 1
		events.floor_drained.emit(run.room, tide.element, _drain_at)


func _tell(run: TideRun) -> void:
	var shore: TideShore = shore_of(run.room)
	if shore != null and events != null:
		events.tide_told.emit(run.room, shore.tide, shore.corner, shore.inland, shore.along, run.reaches.duplicate(), run.clock)


func _game() -> Sim:
	return sim if sim != null else Sim.found(self)
