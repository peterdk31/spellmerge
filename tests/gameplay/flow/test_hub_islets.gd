extends "res://tests/support/suite.gd"
## The hub's islets (meta progression MP7, docs/milestones/meta-progression.md, "Hub folk and islets";
## gameplay/flow/hub_islets.gd): the hub laid from the meta's islets raised. With none, the hub is the
## first island alone; an islet whose folk was rescued waits at its coast socket (a place with no prop,
## told to the seat that stands at it), where the place command raises it (its row's `apply`,
## Progression's; `islet_raised`); the raising plays on the tick (the climb, then the bridge's glyphs a
## tick each), and only then are its floor and its bridge walked, by a wizard that walks across. A
## meta that has it raised lays it up at the landing. A snapshot mid-rise plays on the same. Until MP8
## brings the folk, a test's meta marks the folk rescued (the islet ready).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const HUB: RoomBase = preload("res://content/rooms/hub/hub.tres")
const WRIGHT: IsletBase = preload("res://content/islets/wright/wright_islet.tres")

const DT: float = 1.0 / 60.0
## The circle's area every spawn stays near (hub awakening's rule).
const SPAWN_REACH: float = 96.0

var flow: FlowScript
var input: Node
var events: EventBus
var frames: Node
var tick: TickScript
var registry: Node
## Every `islet_shown` heard, as [id, stage, ticks]; every `place_near_changed` as [seat, place];
## every `islet_raised` id; every `place_act_done` as [seat, why].
var shown: Array[Array] = []
var near: Array[Array] = []
var raised: Array[StringName] = []
var done: Array[Array] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	frames = root.get_node("Frames")
	tick = root.get_node("Tick") as TickScript
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	shown.clear()
	near.clear()
	raised.clear()
	done.clear()
	events.islet_shown.connect(_on_shown)
	events.place_near_changed.connect(_on_near)
	events.islet_raised.connect(_on_raised)
	events.place_act_done.connect(_on_done)


func after_each() -> void:
	events.islet_shown.disconnect(_on_shown)
	events.place_near_changed.disconnect(_on_near)
	events.islet_raised.disconnect(_on_raised)
	events.place_act_done.disconnect(_on_done)
	flow.stop_run()
	flow.world_parent = null
	frames.call(&"hold_meta", null)
	for index in 4:
		input.leave(index)
	await commands_applied()


func _on_shown(id: StringName, stage: int, ticks: int, _socket: Vector2, _facing: int, _bridge: Rect2, _area: Rect2) -> void:
	shown.append([id, stage, ticks])


func _on_near(seat: int, place: StringName, _at: Vector2) -> void:
	near.append([seat, place])


func _on_raised(id: StringName) -> void:
	raised.append(id)


func _on_done(seat: int, _place: StringName, _row: StringName, why: String) -> void:
	done.append([seat, why])


## The hub, landed with `meta` (held on the frames service as a circle run's would be), `seats` seats.
func _land(meta: RunMeta, seats: int = 1) -> void:
	frames.call(&"hold_meta", meta)
	for seat in seats:
		input.add_virtual_device(seat)
	events.emit_signal("hub_requested", 0)


## A meta with the folk of `ready` rescued and the islets `up` raised.
func _meta(ready: Array[StringName], up: Array[StringName] = []) -> RunMeta:
	var meta := RunMeta.new()
	for folk: StringName in ready:
		meta.add(RunMeta.FOLK, folk)
	for id: StringName in up:
		meta.add(RunMeta.ISLETS, id)
	return meta


func _tick(count: int = 1) -> void:
	for i in count:
		tick.run(DT)


func _last_shown(id: StringName) -> Array:
	for i in range(shown.size() - 1, -1, -1):
		if shown[i][0] == id:
			return shown[i]
	return []


func _laid(id: StringName) -> Node:
	var layout: Node = flow.get(&"_layout") as Node
	return layout.get_node_or_null(NodePath("%s/%s" % [HubIslets.HOLDER, id])) if layout != null else null


func _grid() -> RoomGrid:
	return root.get_node("Projectiles").call(&"grid") as RoomGrid


## Whether every 4 px of the line from `from` to `to` (room pixels) is ground (no hole).
func _walked(from: Vector2, to: Vector2) -> bool:
	var steps: int = ceili(from.distance_to(to) / 4.0)
	for i in steps + 1:
		if _grid().is_hole(from.lerp(to, float(i) / float(steps))):
			return false
	return true


func _islets() -> HubIslets:
	return flow.islets


# --- The content ----------------------------------------------------------------------------------


func test_every_islet_is_one_folder_at_its_own_socket_inside_the_hub() -> void:
	var places: RoomPlaces = HUB.places()
	check_equal(places.coast_number.size(), 6, "the first island offers six coast sockets")
	var all: Array[IsletBase] = HubIslets.islets_of(registry)
	check(all.size() >= 5, "the five islets of the plan are found: %d" % all.size())
	check_equal(IsletBase.socket_problems(all), PackedStringArray(), "one islet a socket")
	var sockets: Array[int] = []
	var probe := HubIslets.new()
	probe.read(places, registry)
	var room := Rect2(Vector2.ZERO, places.size)
	var island: Array[Rect2] = []
	for data: IsletBase in all:
		check_equal(data.problems(places.coast_number), PackedStringArray(), "%s keeps the rules" % data.id)
		check(not sockets.has(data.socket), "%s's socket %d is its own" % [data.id, data.socket])
		sockets.append(data.socket)
		check(not data.floor_rects().is_empty(), "%s has a floor" % data.id)
		var area: Rect2 = probe.floor_of(data)
		check(room.encloses(area.grow(16.0)), "%s's floor %s lies inside the hub %s" % [data.id, area, room])
		check(MetaContent.is_one(data) and MetaContent.sets_of(data) == [RunMeta.ISLETS], "%s is meta content kept as an islet raised" % data.id)
		for other: Rect2 in island:
			check(not other.intersects(area.grow(8.0)), "%s's floor keeps clear of another islet's" % data.id)
		island.append(area)
		check(not area.intersects(HubRules.area_of(places, HubRules.ROLE_RUN_START).grow(SPAWN_REACH)), "%s stands off the circle and its spawns" % data.id)


func test_the_unlocked_save_has_every_islet_raised() -> void:
	var save: SaveMeta = SaveMeta.everything(registry)
	for data: IsletBase in HubIslets.islets_of(registry):
		check(save.has(SaveMeta.ISLETS, data.id), "%s raised" % data.id)


# --- The hub laid from the meta ----------------------------------------------------------------------


func test_with_no_islet_the_hub_is_the_first_island_alone() -> void:
	_land(RunMeta.new())
	_tick()
	check_equal(flow.mode, FlowScript.MODE_HUB, "the hub")
	for data: IsletBase in _islets().islets():
		check(_laid(data.id) == null, "%s not laid" % data.id)
		check_equal(_last_shown(data.id), [data.id, IsletBase.Stage.HIDDEN, 0], "%s hidden" % data.id)
	check(_islets().spot_places().is_empty(), "no place at the coast")
	var socket: Vector2 = _islets().socket_at(WRIGHT)
	check(_grid().is_hole(socket + Vector2(-80.0, 0.0)), "the void past the coast")


func test_a_raised_islet_stands_up_at_the_landing_walked_from_the_circle() -> void:
	_land(_meta([], [WRIGHT.id]))
	_tick()
	check(_laid(WRIGHT.id) != null, "laid with the hub")
	check_equal(_last_shown(WRIGHT.id), [WRIGHT.id, IsletBase.Stage.UP, 0], "up")
	var socket: Vector2 = _islets().socket_at(WRIGHT)
	var place: Vector2 = _islets().origin_of(WRIGHT) + WRIGHT.place_at
	check(_walked(socket + Vector2(24.0, 0.0), place), "the bridge and the islet are walked from the coast to its place")
	# Nothing to raise; its folk's place, which has rows (the blueprint table, MP9), is a place there.
	check_equal(_islets().spot_places(), [WRIGHT.place] as Array[StringName], "its folk's place is offered, nothing to raise")
	check_equal(_islets().spot_points(), PackedVector2Array([place]), "where its place stands")
	Actor.set_local_place_of(flow.get_wizard(0), place + Vector2(6.0, 0.0))
	_tick()
	check_equal(near.back(), [0, WRIGHT.place], "the seat at the place is told it is at the blueprint table")


func test_a_raised_islet_s_folk_place_with_rows_is_told() -> void:
	var archivist: IsletBase = load("res://content/islets/archivist/archivist_islet.tres") as IsletBase
	_land(_meta([], [archivist.id]))
	_tick()
	var place: Vector2 = _islets().origin_of(archivist) + archivist.place_at
	# MP12: the codex's pages are its rows, so the Archivist's place is one, where it stands.
	check_equal(_islets().spot_places(), [archivist.place] as Array[StringName], "its folk's place, not the raising")
	check_equal(_islets().spot_points(), PackedVector2Array([place]), "at its place_at")
	Actor.set_local_place_of(flow.get_wizard(0), place + Vector2(0.0, 12.0))
	_tick()
	check_equal(near.back(), [0, archivist.place], "the seat there is told it is at the codex")


func test_a_ready_islet_waits_at_its_socket_and_the_seat_there_is_told() -> void:
	_land(_meta([WRIGHT.folk]))
	_tick()
	check_equal(_last_shown(WRIGHT.id), [WRIGHT.id, IsletBase.Stage.READY, 0], "ready")
	check(_laid(WRIGHT.id) == null, "not laid yet")
	check_equal(_islets().spot_places(), [WRIGHT.row_place()] as Array[StringName], "its socket is a place")
	Actor.set_local_place_of(flow.get_wizard(0), _islets().socket_at(WRIGHT) + Vector2(8.0, 0.0))
	_tick()
	check_equal(near.back(), [0, WRIGHT.row_place()], "the seat at the socket is told it is at the islet's place")
	var row: PlaceRow = PlaceRow.find(registry, WRIGHT.row_place(), IsletBase.RAISE)
	check(row == WRIGHT or (row != null and (row as IsletBase).id == WRIGHT.id), "its place offers the raising")


func test_the_place_command_raises_it_and_the_raising_plays_on_the_tick() -> void:
	_land(_meta([WRIGHT.folk]))
	_tick()
	var socket: Vector2 = _islets().socket_at(WRIGHT)
	var place: Vector2 = _islets().origin_of(WRIGHT) + WRIGHT.place_at
	events.call("apply_command", &"place_act_requested", [0, WRIGHT.row_place(), IsletBase.RAISE, 0])
	_tick()
	check_equal(raised, [WRIGHT.id] as Array[StringName], "islet_raised told once")
	check_equal(done.back(), [0, ""], "the seat's act was done")
	check(_laid(WRIGHT.id) != null, "its ground laid as it starts to rise")
	check_equal(_last_shown(WRIGHT.id)[1], IsletBase.Stage.RISING, "rising")
	var whole: int = WRIGHT.lit_at()
	check(whole > IsletBase.RISE_TICKS, "its bridge lights after the climb (%d)" % whole)
	var ticks_told: Array[int] = []
	for row: Array in shown:
		if row[0] == WRIGHT.id and row[1] == IsletBase.Stage.RISING:
			ticks_told.append(row[2])
	_tick(whole - 3)
	for row: Array in shown:
		if row[0] == WRIGHT.id and row[1] == IsletBase.Stage.RISING and not ticks_told.has(row[2]):
			ticks_told.append(row[2])
	check(ticks_told.size() >= whole - 3, "told every tick it rises (%d)" % ticks_told.size())
	check(not _walked(socket + Vector2(24.0, 0.0), place), "not walked while it rises")
	_tick(4)
	check_equal(_last_shown(WRIGHT.id), [WRIGHT.id, IsletBase.Stage.UP, 0], "up once its last glyph is lit")
	check(_walked(socket + Vector2(24.0, 0.0), place), "walked once up")
	# The same place command again is refused: it is up.
	events.call("apply_command", &"place_act_requested", [0, WRIGHT.row_place(), IsletBase.RAISE, 0])
	_tick()
	check_equal(raised.size(), 1, "raised once")
	check_equal(done.back(), [0, "Raised"], "a second raising says why not")


func test_two_seats_raising_in_one_tick_raise_it_once() -> void:
	_land(_meta([WRIGHT.folk]), 2)
	_tick()
	events.call("apply_command", &"place_act_requested", [0, WRIGHT.row_place(), IsletBase.RAISE, 0])
	events.call("apply_command", &"place_act_requested", [1, WRIGHT.row_place(), IsletBase.RAISE, 0])
	_tick()
	check_equal(raised, [WRIGHT.id] as Array[StringName], "raised once")
	check_equal(done, [[0, ""], [1, "Raised"]], "the lower seat's first, the second refused")


func test_an_islet_not_ready_is_not_raised() -> void:
	_land(RunMeta.new())
	_tick()
	events.call("apply_command", &"place_act_requested", [0, WRIGHT.row_place(), IsletBase.RAISE, 0])
	_tick()
	check(raised.is_empty(), "nothing raised")
	check_equal(done.back(), [0, "Rescue its owner in a run first"], "why not")
	check(_laid(WRIGHT.id) == null, "nothing laid")


func test_a_wizard_walks_across_the_bridge_onto_the_islet() -> void:
	_land(_meta([], [WRIGHT.id]))
	_tick()
	var wizard := flow.get_wizard(0) as Actor
	var socket: Vector2 = _islets().socket_at(WRIGHT)
	Actor.set_local_place_of(wizard, socket + Vector2(16.0, 0.0))
	_tick()
	input.call("send_virtual", 0, &"move_left", 1.0)
	var target: float = _islets().origin_of(WRIGHT).x + WRIGHT.place_at.x
	for i in 240:
		_tick()
		if Actor.local_place_of(wizard).x <= target:
			break
	input.call("send_virtual", 0, &"move_left", 0.0)
	check(Actor.local_place_of(wizard).x <= target, "the wizard walked over the bridge to the islet's middle (%s)" % Actor.local_place_of(wizard))
	check(not wizard.is_down(), "standing, not fallen")


func test_every_spawn_stays_near_the_circle_with_every_islet_up() -> void:
	var all: Array[StringName] = []
	for data: IsletBase in HubIslets.islets_of(registry):
		all.append(data.id)
	_land(_meta([], all), 4)
	_tick()
	var circle: Rect2 = HubRules.area_of(HUB.places(), HubRules.ROLE_RUN_START)
	for spawn: Vector2 in HUB.places().player_spawns:
		var nearest: Vector2 = spawn.clamp(circle.position, circle.end)
		check(spawn.distance_to(nearest) <= SPAWN_REACH, "a spawn %s within %.0f of the circle" % [spawn, SPAWN_REACH])
	for data: IsletBase in _islets().islets():
		check(_laid(data.id) != null, "%s laid" % data.id)
		check_equal(_last_shown(data.id)[1], IsletBase.Stage.UP, "%s up" % data.id)


func test_a_snapshot_mid_rise_plays_on_the_same() -> void:
	_land(_meta([WRIGHT.folk]))
	_tick()
	events.call("apply_command", &"place_act_requested", [0, WRIGHT.row_place(), IsletBase.RAISE, 0])
	_tick(40)
	var areas: Dictionary = tick.call(&"state_areas")
	var snapshot := Snapshot.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	var hashes: Array = []
	var told: Array = []
	for i in WRIGHT.lit_at():
		_tick()
		var walk := StateWalk.new()
		walk.with_paths = false
		hashes.append(SimHash.areas(areas, walk))
		told.append(_last_shown(WRIGHT.id).duplicate())
	check_equal(_last_shown(WRIGHT.id)[1], IsletBase.Stage.UP, "up before the restore")
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored without problems")
	check(_laid(WRIGHT.id) != null, "laid again after the restore")
	var socket: Vector2 = _islets().socket_at(WRIGHT)
	var place: Vector2 = _islets().origin_of(WRIGHT) + WRIGHT.place_at
	check(not _walked(socket + Vector2(24.0, 0.0), place), "not walked again: it rises")
	for i in WRIGHT.lit_at():
		_tick()
		var walk := StateWalk.new()
		walk.with_paths = false
		check_equal(SimHash.areas(areas, walk), hashes[i], "tick %d: the same state" % i)
		check_equal(_last_shown(WRIGHT.id), told[i], "tick %d: the same rise told" % i)
	check(_walked(socket + Vector2(24.0, 0.0), place), "walked once up again")


func test_out_of_the_hub_nothing_is_laid_or_offered() -> void:
	_land(_meta([WRIGHT.folk], [&"scribe_islet"]))
	_tick()
	check(_laid(&"scribe_islet") != null, "laid in the hub")
	flow.stop_run()
	check(_islets().islets().is_empty() and _islets().spot_places().is_empty(), "nothing known or offered out of the hub")
