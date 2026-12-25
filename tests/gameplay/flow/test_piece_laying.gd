extends "res://tests/support/suite.gd"
## A biome's pieces laid round the party (open-world OW10a, docs/milestones/open-world.md, "Laid around
## the players"; gameplay/flow/piece_laying.gd, `BiomeWorld.lay_pieces`), on the real autoloads:
## - `LAY_DISTANCE` covers whatever a view can show round its wizards;
## - a long biome (CB2's twelve rooms in a row) lays only the pieces near the party: a piece not laid
##   has no layout and reads as built walls, and keeps its place;
## - every kind of room of a crypt map laid, freed and laid again leaves the world's state hash as it
##   was and stands nothing twice (no body, no `room_built` again: `piece_laid` and `piece_unlaid`);
## - what is laid comes back through a snapshot, freed and laid since;
## - a map teleport's, a rune's and a gather door's target is laid before the move;
## - one distance rule for a walker and a Void Step's wearer over the void (in no place);
## - nothing walks, flies or shoots into a piece not laid;
## - a piece with a foe chasing or a shot in it (awake) is never freed; asleep, after UNLAY_TICKS;
## - walking the row, pieces are laid ahead and freed behind only at a tick's boundary, and the wizard
##   never stands in a piece not laid.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const PartyCameraScript := preload("res://gameplay/feel/party_camera.gd")
const PictureGridScript := preload("res://core/display/picture_grid.gd")
const DT: float = 1.0 / 60.0
## The crypt's seeds whose maps are laid, freed and laid again room by room.
const SEEDS: Array[int] = [3, 8]

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var registry: Node
var projectiles: Node
var _built: Array[int] = []
var _laid: Array[int] = []
var _unlaid: Array[int] = []
## Whether every `piece_laid` and `piece_unlaid` came outside a tick's steps, with no tick open.
var _at_boundary: bool = true
var _teleported: Array = []


## A seat's frames: it walks `move`.
class Walk:
	extends FrameSource
	var move: Vector2 = Vector2.ZERO

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		frame.set_move(move)


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	registry = root.get_node("Registry")
	projectiles = root.get_node("Projectiles")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	_built.clear()
	_laid.clear()
	_unlaid.clear()
	_teleported.clear()
	_at_boundary = true
	events.room_built.connect(_on_built)
	events.piece_laid.connect(_on_laid)
	events.piece_unlaid.connect(_on_unlaid)
	events.wizard_teleported.connect(_on_teleported)


func after_each() -> void:
	events.room_built.disconnect(_on_built)
	events.piece_laid.disconnect(_on_laid)
	events.piece_unlaid.disconnect(_on_unlaid)
	events.wizard_teleported.disconnect(_on_teleported)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


func _on_built(_room_id: StringName, number: int, _layout: Node) -> void:
	_built.append(number)


func _on_laid(_room_id: StringName, number: int, layout: Node) -> void:
	_laid.append(number)
	_at_boundary = _at_boundary and not TreeLater.holding and not TreeLater.ticking and layout != null


func _on_unlaid(number: int) -> void:
	_unlaid.append(number)
	_at_boundary = _at_boundary and not TreeLater.holding and not TreeLater.ticking


func _on_teleported(seat: int, _from: Vector2, to: Vector2) -> void:
	# Laid before the move: every piece round where it lands.
	_teleported.append([seat, flow.laying.ready_at(to, flow.biome.laid_set()), flow.biome.is_laid(flow.projectiles.grid().place_at(to))])


## The twelve rooms in a row, seat 0 in the first, no fights.
func _start_row() -> BiomeMap:
	var map: BiomeMap = BiomeMaps.twelve_rooms(registry)
	input.add_virtual_device(0)
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.new())
	check(flow.start_biome(0, map, fights), "the biome starts")
	tick.run(DT)
	return map


## A crypt map of seed `seed_value` (every kind the crypt has), seat 0 in its start room, no fights.
func _start_crypt(seed_value: int) -> BiomeMap:
	var crypt := registry.call(&"get_resource", &"runs", &"crypt") as RunDefinition
	var map: BiomeMap = BiomeGenerator.generate(crypt, registry.call(&"run_content"), registry.call(&"run_shapes", crypt), Sim.seeded(seed_value), 1)
	input.add_virtual_device(0)
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.new())
	check(flow.start_biome(0, map, fights), "the crypt's biome of seed %d starts" % seed_value)
	tick.run(DT)
	return map


func _hash() -> int:
	var walk := StateWalk.new()
	walk.with_paths = false
	return SimHash.whole(SimHash.areas(tick.state_areas(), walk))


## Piece `piece` laid (its bridge's rooms with it) or freed now, between ticks, as the boundary lays.
## The laying's counts are changed by hand (`_counts` puts them back).
func _set_laid(piece: int, on: bool) -> void:
	flow.laying.out_ticks[piece] = 0 if on else PieceLaying.UNLAY_TICKS
	if on and piece >= flow.biome.map.rooms():
		for end in 2:
			flow.laying.out_ticks[flow.biome.map.end_room(piece - flow.biome.map.rooms(), end)] = 0
	if not on:
		# Its bridges go with it (a bridge is laid only with both its rooms).
		for bridge in flow.biome.map.bridges():
			if flow.biome.map.end_room(bridge, 0) == piece or flow.biome.map.end_room(bridge, 1) == piece:
				flow.laying.out_ticks[flow.biome.map.rooms() + bridge] = PieceLaying.UNLAY_TICKS
	flow._lay_pieces()


## The laying's counts put back to `counts` and the world laid as they say.
func _counts(counts: PackedInt32Array) -> void:
	flow.laying.out_ticks = counts.duplicate()
	flow._lay_pieces()


func _grid() -> RoomGrid:
	return projectiles.call(&"grid") as RoomGrid


func test_lay_distance_covers_what_the_camera_shows() -> void:
	var widest: Vector2 = Vector2(PictureGridScript.SIZE) / PartyCameraScript.MIN_ZOOM
	for axis in 2:
		check(PieceLaying.LAY_DISTANCE[axis] >= widest[axis] + RoomGrid.PLACE_CELL * 2.0, "the whole picture at its farthest zoom, and what is drawn past a piece's box, axis %d" % axis)


## The party's own camera, at its farthest zoom and held to the biome's area (so a wizard may stand at its very
## corner), never shows a piece not laid: a wizard put down in every room in turn (but the boss's), at its middle and near its
## corners, and moved on without a stop.
func test_no_view_ever_shows_a_piece_not_laid() -> void:
	for seed_value in SEEDS:
		var map: BiomeMap = _start_crypt(seed_value)
		var limits: Rect2 = flow.biome.area()
		var view := PartyCameraScript.new()
		var camera := own(Camera2D.new()) as Camera2D
		camera.limit_left = floori(limits.position.x)
		camera.limit_top = floori(limits.position.y)
		camera.limit_right = ceili(limits.end.x)
		camera.limit_bottom = ceili(limits.end.y)
		view.pull_zoom = PartyCameraScript.MIN_ZOOM
		view.follow(camera)
		var wizard := flow.get_wizard(0) as Actor
		var unlaid := PackedStringArray()
		var at_edge: bool = false
		var fewest: int = flow.biome.places()
		for room in map.rooms():
			var box: Rect2 = flow.biome.room_rect(room).grow(-48.0)
			if map.room_kinds[room] == &"boss":
				# With no fight its way home stands open and would end the run.
				continue
			for spot: Vector2 in [box.get_center(), box.position, box.end]:
				wizard.set_place(_grid().nearest_ground(spot, 8.0))
				wizard.placed()
				# Every piece's wait is over: only what this spot reaches is laid.
				flow.laying.out_ticks.fill(PieceLaying.UNLAY_TICKS)
				tick.run(DT)
				fewest = mini(fewest, flow.laying.laid_set().count(1))
				view.hold(Rect2(wizard.local_place(), Vector2.ZERO))
				view.snap()
				var shown: Rect2 = view.visible_rect()
				at_edge = at_edge or not shown.get_center().is_equal_approx(wizard.local_place())
				for piece in flow.biome.places():
					if flow.biome.piece_rects()[piece].intersects(shown) and not flow.biome.is_laid(piece) and not flow.laying.is_held(piece):
						unlaid.append("room %d: piece %d" % [room, piece])
		check_equal(unlaid, PackedStringArray(), "seed %d: every piece in the picture is laid" % seed_value)
		check(at_edge, "the area's edge pushed a view off its wizard")
		check(flow.biome.places() > 0, "the run is still on")
		check(fewest < flow.biome.places(), "and not simply everything is laid (%d of %d at the fewest)" % [fewest, flow.biome.places()])
		flow.stop_run()
		input.leave(0)
		await process_frame


func test_a_long_biome_lays_only_the_pieces_near_the_party() -> void:
	var map: BiomeMap = _start_row()
	var last: int = map.rooms() - 1
	check(flow.biome.is_laid(0), "the start room is laid")
	check(not flow.biome.is_laid(last), "the far end of the row is not")
	check(flow.biome.room_layout(0) != null, "a laid room has its layout")
	check(flow.biome.room_layout(last) == null, "a room not laid has none")
	var middle: Vector2 = flow.biome.room_rect(last).get_center()
	check((_grid().cell_at(middle) & RoomGrid.BUILT_CELL) != 0, "its cells read as built walls")
	check_equal(_grid().place_at(middle), last, "it keeps its place (a sleeping body there keeps its room)")
	check(flow.biome.room_places(last) != null and not flow.biome.room_places(last).enemy_spawns.is_empty(), "what is where in it is kept")
	check_equal(flow.biome.laid_set(), flow.laying.laid_set(), "the world lays what the laying says")
	check_equal(_built.size(), flow.biome.places(), "every piece was announced once, as the biome was laid whole")
	var near: int = flow.laying.reach_count(PackedVector2Array([flow.get_wizard(0).local_place()]), PieceLaying.LAY_DISTANCE)
	check(flow.laying.laid_set().count(1) >= near, "at least the pieces within reach are laid")


func test_every_kind_of_room_laid_freed_and_laid_again_leaves_the_state() -> void:
	for seed_value in SEEDS:
		var map: BiomeMap = _start_crypt(seed_value)
		var kinds: Dictionary = {}
		var bodies: int = int(root.get_node("Actors").call(&"open_count"))
		var before: int = _hash()
		_built.clear()
		for room in map.rooms():
			kinds[map.room_kinds[room]] = true
			var was: bool = flow.biome.is_laid(room)
			var counts: PackedInt32Array = flow.laying.out_ticks.duplicate()
			_set_laid(room, not was)
			check_equal(flow.biome.is_laid(room), not was, "seed %d: room %d (%s) laid or freed" % [seed_value, room, map.room_kinds[room]])
			check_equal(flow.biome.room_layout(room) != null, not was, "seed %d: its layout with it" % seed_value)
			_counts(counts)
			# The far props the laying gave ids to have given them back, or took them (`FarProps`).
			while flow.far_props.is_busy():
				flow._lay_far_props()
			check_equal(flow.biome.is_laid(room), was, "seed %d: room %d back as it was" % [seed_value, room])
			check_equal(_hash(), before, "seed %d: room %d (%s) laid, freed and laid again: the world's state as it was" % [seed_value, room, map.room_kinds[room]])
		check_equal(int(root.get_node("Actors").call(&"open_count")), bodies, "seed %d: nothing stood twice" % seed_value)
		check_equal(_built, [] as Array[int], "seed %d: no piece announced again (room_built is sent once a piece)" % seed_value)
		check(not _laid.is_empty() and not _unlaid.is_empty(), "seed %d: laid again and freed told" % seed_value)
		check(kinds.size() >= 4, "seed %d: many kinds of room: %s" % [seed_value, kinds.keys()])
		check(kinds.has(&"puzzle"), "seed %d: a puzzle room among them (open-world OW6)" % seed_value)
		flow.stop_run()
		tick.begin_run()


func test_what_is_laid_comes_back_through_a_snapshot() -> void:
	var map: BiomeMap = _start_row()
	var last: int = map.rooms() - 1
	_set_laid(last, true)
	var counts: PackedInt32Array = flow.laying.out_ticks.duplicate()
	var areas: Dictionary = tick.state_areas()
	var hashes: Dictionary = SimHash.areas(areas, StateWalk.new())
	var laid: PackedByteArray = flow.biome.laid_set()
	var walls: PackedByteArray = _grid().wall_image(true).get_data()
	var snapshot := Snapshot.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken")
	# Freed, and another laid, since.
	_set_laid(last, false)
	_set_laid(last - 3, true)
	check(flow.biome.laid_set() != laid, "the laid set changed")
	check(flow.laying.out_ticks != counts, "the counts changed")
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored")
	check_equal(flow.biome.laid_set(), laid, "the snapshot's laid set is laid again")
	check_equal(_grid().wall_image(true).get_data(), walls, "the grid as it was")
	check_equal(SimHash.areas(areas, StateWalk.new()), hashes, "every area hashes as it did")
	check(flow.biome.room_layout(last) != null, "the far room's layout is back")


## A piece in its stages (open-world OW10c) on the real game: told, its layout is told (`piece_laid`)
## and kept off the world; placed, it is in the world while its cells still read as built walls; a
## snapshot taken then restores the same stage, layout and grid (and one taken told, told again); its
## cells laid at the next stage, then freed with the layout a stage after.
func test_a_piece_in_its_stages_comes_back_through_a_snapshot() -> void:
	var map: BiomeMap = _start_row()
	var last: int = map.rooms() - 1
	var unlaid_walls: PackedByteArray = _grid().wall_image(true).get_data()
	check(not flow.biome.is_laid(last) and flow.biome.room_layout(last) == null, "the far room is not laid")
	# Built ahead, then placed, as the laying's stages say.
	flow.laying.staged = last
	flow.laying.stage = PieceLaying.STAGE_BUILT
	flow._lay_pieces()
	check(flow.biome.room_layout(last) == null and not _laid.has(last), "built ahead: nothing placed or told")
	flow.laying.stage = PieceLaying.STAGE_TOLD
	flow._lay_pieces()
	check(flow.biome.room_layout(last) == null and _laid.has(last), "told: its layout told, not in the world")
	check_equal(_grid().wall_image(true).get_data(), unlaid_walls, "told: the grid as with it not laid")
	var told_areas: Dictionary = tick.state_areas()
	var told_snapshot := Snapshot.take(told_areas, root)
	check_equal(told_snapshot.problems, PackedStringArray(), "taken told")
	_laid.clear()
	flow.laying.stage = PieceLaying.STAGE_PLACED
	flow._lay_pieces()
	check(flow.biome.room_layout(last) != null and _laid.is_empty(), "placed: its layout in the world, not told again")
	check_equal(told_snapshot.restore(told_areas, root), PackedStringArray(), "restored told")
	check(flow.laying.stage == PieceLaying.STAGE_TOLD and flow.biome.room_layout(last) == null and _laid.has(last), "told again, out of the world")
	flow.laying.stage = PieceLaying.STAGE_PLACED
	flow._lay_pieces()
	check(flow.biome.room_layout(last) != null and _laid.has(last), "placed: its layout in the world, told")
	check(not flow.biome.is_laid(last), "its cells not laid")
	check_equal(_grid().wall_image(true).get_data(), unlaid_walls, "the grid as with it not laid")
	var areas: Dictionary = tick.state_areas()
	var hashes: Dictionary = SimHash.areas(areas, StateWalk.new())
	var snapshot := Snapshot.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken")
	# Its cells laid since.
	flow.laying.out_ticks[last] = 0
	flow.laying.staged = PieceLaying.NONE
	flow.laying.stage = PieceLaying.STAGE_NONE
	flow._lay_pieces()
	check(flow.biome.is_laid(last), "laid")
	check(_grid().wall_image(true).get_data() != unlaid_walls, "its cells laid")
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored")
	check(flow.laying.staged == last and flow.laying.stage == PieceLaying.STAGE_PLACED, "the stage restored")
	check(flow.biome.room_layout(last) != null and not flow.biome.is_laid(last), "placed again, not laid")
	check_equal(_grid().wall_image(true).get_data(), unlaid_walls, "the grid as it was")
	check_equal(SimHash.areas(areas, StateWalk.new()), hashes, "every area hashes as it did")
	# Going: its cells freed first, then its layout.
	flow.laying.out_ticks[last] = 0
	flow.laying.staged = PieceLaying.NONE
	flow.laying.stage = PieceLaying.STAGE_NONE
	flow._lay_pieces()
	flow.laying.out_ticks[last] = PieceLaying.UNLAY_TICKS
	flow.laying.staged = last
	flow.laying.stage = PieceLaying.STAGE_GOING
	_unlaid.clear()
	flow._lay_pieces()
	check(not flow.biome.is_laid(last) and flow.biome.room_layout(last) != null and _unlaid.is_empty(), "going: its cells freed, its layout kept")
	check_equal(_grid().wall_image(true).get_data(), unlaid_walls, "the grid as with it not laid")
	flow.laying.staged = PieceLaying.NONE
	flow.laying.stage = PieceLaying.STAGE_NONE
	flow._lay_pieces()
	check(flow.biome.room_layout(last) == null and _unlaid.has(last), "then its layout goes, told")


## A layout let go (a piece's going, its last stage) is freed at a later laying that tells nothing and
## lays no cells, never in the laying that lets it go nor beside another piece's telling or cells (the
## laying's dips, 2026-12-14: one stage's cost a laying).
func test_a_layout_let_go_is_freed_at_a_light_laying() -> void:
	var map: BiomeMap = _start_row()
	var last: int = map.rooms() - 1
	var next: int = last - 1
	check(not flow.biome.is_laid(last) and not flow.biome.is_laid(next), "two far rooms not laid")
	# The far room laid, then going: its cells freed, then its layout let go.
	flow.laying.out_ticks[last] = 0
	flow._lay_pieces()
	flow.laying.out_ticks[last] = PieceLaying.UNLAY_TICKS
	flow.laying.staged = last
	flow.laying.stage = PieceLaying.STAGE_GOING
	flow._lay_pieces()
	flow.laying.staged = PieceLaying.NONE
	flow.laying.stage = PieceLaying.STAGE_NONE
	flow._lay_pieces()
	check(flow.biome.room_layout(last) == null, "its layout out of the world")
	check_equal(flow.biome._leaving.size(), 1, "and not freed in the laying that let it go")
	var layout: Node = flow.biome._leaving[0]
	# The other room's stages: told (a telling), then placed (light), then its cells laid.
	flow.laying.staged = next
	flow.laying.stage = PieceLaying.STAGE_TOLD
	flow._lay_pieces()
	check(is_instance_valid(layout), "not freed beside a telling")
	flow.laying.stage = PieceLaying.STAGE_PLACED
	flow._lay_pieces()
	check(not is_instance_valid(layout) and flow.biome._leaving.is_empty(), "freed at the placing, a light laying")
	flow.laying.out_ticks[next] = 0
	flow.laying.staged = PieceLaying.NONE
	flow.laying.stage = PieceLaying.STAGE_NONE
	flow._lay_pieces()
	check(flow.biome.is_laid(next) and flow.biome.room_layout(next) != null, "the other room laid")


func test_a_map_teleport_lays_its_target_before_the_move() -> void:
	var map: BiomeMap = _start_row()
	var last: int = map.rooms() - 1
	check(not flow.biome.is_laid(last), "the far room is not laid")
	flow.life.set_flag(last, RoomLife.ENTERED, true)
	flow.life.set_flag(last, RoomLife.CLEARED, true)
	events.map_teleport_requested.emit(0, last)
	for _i in MoveFade.STEPS:
		tick.run(DT)
	check(flow.fades.dark(1), "its view darkened first (the short fade, the owner's of 2026-12-13)")
	check(not flow.biome.is_laid(last), "nothing laid while it darkens")
	tick.run(DT)
	check_equal(_teleported.size(), 0, "the first dark tick lays the room at its boundary and moves nobody")
	check_equal(flow.teleports.waiting[0], last, "the pick waits")
	check(flow.biome.is_laid(last), "laid at the boundary")
	tick.run(DT)
	check_equal(_teleported.size(), 1, "the tick after, the wizard goes")
	check(_teleported.size() == 1 and _teleported[0][1] and _teleported[0][2], "everything round where it lands was laid before the move")
	check_equal(flow.get_wizard(0).room, last, "it stands in the far room")
	check_equal(flow.teleports.waiting[0], MapTeleport.NONE, "nothing waits")


func test_a_rune_waits_on_its_far_end_being_laid() -> void:
	var map: BiomeMap = BiomeMaps.rune_secret(registry)
	input.add_virtual_device(0)
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.new())
	check(flow.start_biome(0, map, fights), "the biome starts")
	tick.run(DT)
	if flow.runes.runes() == 0:
		check(false, "the rune map has a rune")
		return
	var secret: int = map.rune_room(0, 1)
	var at: Vector2 = flow.runes.spot_of(0, 0)
	var wizard := flow.get_wizard(0) as Actor
	wizard.set_local_place(at + Vector2(0.0, 60.0))
	events.emit_signal("floor_touched", 0, flow.locks.element_of(secret), at + Vector2(10.0, 0.0), 8.0, 0)
	tick.run(DT)
	check(flow.locks.is_open(secret), "the rune is found")
	wizard.set_local_place(at)
	wizard.find_room()
	var refused: int = flow.runes.step(DT, map, flow.locks, flow.life, flow.get_wizard, flow._driven_bodies(), func(_seat: int, _where: Vector2) -> bool: return false)
	check_equal(refused, 0, "a far end not laid: the wizard waits on its rune")
	check_equal(wizard.local_place(), at, "it has not moved")
	var went: int = flow.runes.step(DT, map, flow.locks, flow.life, flow.get_wizard, flow._driven_bodies(), func(_seat: int, where: Vector2) -> bool: return flow._ready_to_move(where))
	check_equal(went, 1, "laid, it goes")
	check_equal(wizard.room, secret, "to the secret room")


func test_a_move_to_a_far_place_lays_it_first() -> void:
	var map: BiomeMap = _start_row()
	var last: int = map.rooms() - 1
	var spot: Vector2 = flow.biome.room_rect(last).get_center()
	check(not flow._ready_to_move(spot), "a far place not laid: the move waits")
	check(flow.biome.is_laid(last), "between ticks, laid at once (the boundary is now)")
	check(flow._ready_to_move(spot), "then the move may go")
	# A gather door's room: its spawns and middle are what is laid first.
	var spots: PackedVector2Array = flow._gate_spots(last)
	check(spots.size() >= 1 and spots[0] == spot, "a gather door lays its room's middle and spawns first")
	check(flow._ready_to_move_all(spots), "all laid")


func test_one_rule_for_a_walker_and_a_void_step_wearer() -> void:
	var map: BiomeMap = _start_row()
	var wizard := flow.get_wizard(0) as Actor
	# Over the void between two rooms, north of the row: in no place, as a wearer of Void Step stands.
	var room_rect: Rect2 = flow.biome.room_rect(4)
	var over_void := Vector2(room_rect.get_center().x, room_rect.position.y - 96.0)
	wizard.set_local_place(over_void)
	wizard.find_room()
	check_equal(wizard.room, RoomGrid.NO_PLACE, "the wearer stands in no place")
	check(flow._party_places().has(over_void), "its place still counts")
	var rule := PieceLaying.new()
	rule.begin(flow.biome.piece_rects(), flow.biome.bridge_ends(), map.rooms())
	rule.want_near(PackedVector2Array([over_void]))
	tick.run(DT)
	tick.run(DT)
	var laid: PackedByteArray = flow.laying.laid_set()
	for piece in laid.size():
		if rule.is_laid(piece):
			check_equal(laid[piece], 1, "piece %d within reach of the wearer is laid, as for a walker there" % piece)
	# A walker in the room below lays by the same arithmetic.
	wizard.set_local_place(room_rect.get_center())
	wizard.find_room()
	check_equal(wizard.room, 4, "the walker stands in room 4")
	tick.run(DT)
	var walker := PieceLaying.new()
	walker.begin(flow.biome.piece_rects(), flow.biome.bridge_ends(), map.rooms())
	walker.want_near(PackedVector2Array([room_rect.get_center()]))
	for piece in laid.size():
		if walker.is_laid(piece):
			check(flow.laying.is_laid(piece), "piece %d within reach of the walker is laid" % piece)


func test_nothing_walks_flies_or_shoots_into_a_piece_not_laid() -> void:
	var map: BiomeMap = _start_row()
	var first_unlaid: int = flow.biome.laid_set().find(0)
	check(first_unlaid > 0 and first_unlaid < map.rooms(), "the row's first room not laid: %d" % first_unlaid)
	var inside: Vector2 = flow.biome.room_rect(first_unlaid).get_center()
	var laid_room: Vector2 = flow.biome.room_rect(first_unlaid - 1).get_center()
	var grid: RoomGrid = _grid()
	check(grid.circle_blocked(inside, 6.0), "nothing stands in it")
	check(grid.circle_blocked(inside, 6.0, false, true), "a body that walks the void neither")
	check(grid.wall_hit(laid_room, inside) < 1.0, "a shot from the laid room beside it stops short of it")
	check(not flow.biome.room_rect(first_unlaid).has_point(grid.clip_to_walls(laid_room, inside)), "a move clipped to the walls stops short of it")
	check(not grid.line_clear(laid_room, inside), "an AI's line of fire neither")
	var slid: Vector2 = grid.slide_body(laid_room, inside - laid_room, 6.0, false, true, true)
	check(not flow.biome.room_rect(first_unlaid).has_point(slid), "a wizard's walk, through mouths and over the void, stops at it")


func test_a_piece_awake_is_never_freed_and_one_asleep_after_its_wait() -> void:
	var rule := PieceLaying.new()
	rule.begin([Rect2(0, 0, 100, 100), Rect2(10000, 0, 100, 100)] as Array[Rect2])
	var near := PackedVector2Array([Vector2(10050, 50)])
	rule.want_near(near)
	check(rule.is_laid(1), "the far piece laid round the party")
	var away := PackedVector2Array([Vector2(50, 50)])
	var awake := PackedByteArray([1, 1])
	for i in PieceLaying.UNLAY_TICKS * 2:
		rule.step(away, awake)
	check(rule.is_laid(1), "awake (a foe chasing, a shot in it): never freed")
	awake[1] = 0
	var freed_at: int = -1
	for i in PieceLaying.UNLAY_TICKS + 2:
		if rule.step(away, awake) and freed_at < 0:
			freed_at = i
	check(not rule.is_laid(1), "asleep and out of reach: freed")
	check_equal(freed_at, PieceLaying.UNLAY_TICKS - 1, "after UNLAY_TICKS asleep")
	check(rule.is_laid(0), "the party's own piece stays laid")


## Laid early, one at a time (open-world OW10c): pieces in the band past LAY_DISTANCE are laid one at a
## time, the nearest first, each in its four stages SPREAD_TICKS apart (built, told, placed, laid), never on
## a tick that lays what it must, and kept while within the band; a piece within LAY_DISTANCE is laid
## at once whatever else waits.
func test_pieces_in_the_early_band_are_laid_one_at_a_time_nearest_first() -> void:
	var rule := PieceLaying.new()
	var side: float = 100.0
	var edge: float = PieceLaying.LAY_DISTANCE.x
	# The body at x = 0; three pieces in the early band (nearest: 2, then 0, then 1), one past it.
	var rects: Array[Rect2] = [
		Rect2(edge + 120.0, 0.0, side, side),
		Rect2(edge + 200.0, 0.0, side, side),
		Rect2(edge + 40.0, 0.0, side, side),
		Rect2(edge + PieceLaying.EARLY + 64.0, 0.0, side, side),
	]
	rule.begin(rects)
	var at := PackedVector2Array([Vector2(0.0, 50.0)])
	var none := PackedByteArray([0, 0, 0, 0])
	var order: Array[int] = []
	var laid_at: Array[int] = []
	var spread: int = PieceLaying.SPREAD_TICKS
	for tick in spread * 14:
		var was: PackedByteArray = rule.laid_set()
		rule.step(at, none)
		var now: PackedByteArray = rule.laid_set()
		for piece in now.size():
			if now[piece] != 0 and was[piece] == 0:
				order.append(piece)
				laid_at.append(tick)
	check_equal(order, [2, 0, 1] as Array[int], "the nearest first, one at a time")
	check_equal(laid_at, [spread * 3, spread * 7, spread * 11] as Array[int], "each in four stages SPREAD_TICKS apart")
	check(not rule.is_laid(3), "one past the band is not laid")
	for _tick in PieceLaying.UNLAY_TICKS + 4:
		rule.step(at, none)
	check(rule.is_laid(0) and rule.is_laid(1) and rule.is_laid(2), "kept laid while within the band")
	# A piece within LAY_DISTANCE is laid at once, and the early one after it, begun SPREAD_TICKS on.
	var must := PieceLaying.new()
	must.begin([Rect2(edge - 200.0, 0.0, side, side), Rect2(edge + 40.0, 0.0, side, side)] as Array[Rect2])
	check(must.step(at, PackedByteArray([0, 0])), "the laid set changed")
	check(must.is_laid(0), "a piece within LAY_DISTANCE laid at once")
	check(not must.is_laid(1) and must.staged == PieceLaying.NONE, "the early one waits")
	for _tick in spread - 1:
		must.step(at, PackedByteArray([0, 0]))
	check(must.staged == PieceLaying.NONE, "for SPREAD_TICKS")
	must.step(at, PackedByteArray([0, 0]))
	check(must.building() == 1 and not must.is_laid(1), "then its layout is built ahead")
	for _tick in spread * 3:
		must.step(at, PackedByteArray([0, 0]))
	check(must.is_laid(1), "and it is laid three stages on")
	# Within LAY_DISTANCE while it waits, or in its stages: at once.
	var dash := PieceLaying.new()
	dash.begin([Rect2(edge + 40.0, 0.0, side, side), Rect2(edge + 80.0, 0.0, side, side)] as Array[Rect2])
	for _tick in spread * 3 + 1:
		dash.step(at, PackedByteArray([0, 0]))
	check(dash.is_laid(0) and not dash.is_laid(1), "one laid early, the other waits")
	dash.step(PackedVector2Array([Vector2(400.0, 50.0)]), PackedByteArray([0, 0]))
	check(dash.is_laid(1), "a dash that brings it within LAY_DISTANCE lays it at once")
	var staged := PieceLaying.new()
	staged.begin([Rect2(edge + 40.0, 0.0, side, side)] as Array[Rect2])
	for _tick in spread * 2 + 1:
		staged.step(at, PackedByteArray([0]))
	check(staged.stage == PieceLaying.STAGE_PLACED and staged.placed_set() == PackedByteArray([1]) and not staged.is_laid(0), "placed, its cells not laid yet")
	check(staged.step(PackedVector2Array([Vector2(400.0, 50.0)]), PackedByteArray([0])), "a dash in its stages lays it")
	check(staged.is_laid(0) and staged.staged == PieceLaying.NONE, "at once, its stages left")


## A piece in its stages (open-world OW10c): told before it is placed, placed before its cells are
## laid, its cells freed before its layout goes; one held leaves its stages; and what is placed, told
## and built follows the stages alone, one stage a laying.
func test_a_piece_is_laid_and_freed_in_stages() -> void:
	var rule := PieceLaying.new()
	var edge: float = PieceLaying.LAY_DISTANCE.x
	var spread: int = PieceLaying.SPREAD_TICKS
	rule.begin([Rect2(edge + 40.0, 0.0, 100.0, 100.0)] as Array[Rect2])
	var at := PackedVector2Array([Vector2(0.0, 50.0)])
	var none := PackedByteArray([0])
	check(rule.step(at, none), "begun: a laying")
	check(rule.building() == 0 and rule.told() == PieceLaying.NONE and rule.placed_set() == PackedByteArray([0]) and not rule.is_laid(0), "built ahead: nothing told, placed or laid")
	for _tick in spread - 1:
		check(not rule.step(at, none), "no laying while it waits")
	check(rule.step(at, none), "told: a laying")
	check(rule.building() == PieceLaying.NONE and rule.told() == 0 and rule.placed_set() == PackedByteArray([0]) and not rule.is_laid(0), "told, not placed")
	for _tick in spread - 1:
		check(not rule.step(at, none), "no laying while it waits again")
	check(rule.step(at, none), "placed: a laying")
	check(rule.told() == PieceLaying.NONE and rule.placed_set() == PackedByteArray([1]) and rule.laid_set() == PackedByteArray([0]), "placed, not laid")
	for _tick in spread:
		rule.step(at, none)
	check(rule.is_laid(0) and rule.staged == PieceLaying.NONE, "then laid, its stages done")
	# Going: its cells first, then its layout.
	var away := PackedVector2Array([Vector2(-50000.0, 0.0)])
	var cells_at: int = -1
	var layout_at: int = -1
	for tick in PieceLaying.UNLAY_TICKS + spread * 2:
		rule.step(away, none)
		if cells_at < 0 and not rule.is_laid(0):
			cells_at = tick
			check(rule.stage == PieceLaying.STAGE_GOING and rule.placed_set() == PackedByteArray([1]), "its cells freed, its layout still placed")
		if layout_at < 0 and rule.placed_set() == PackedByteArray([0]):
			layout_at = tick
	check_equal(layout_at - cells_at, spread, "its layout goes a stage on")
	# Held in its stages: it leaves them.
	var held := PieceLaying.new()
	held.begin([Rect2(edge + 40.0, 0.0, 100.0, 100.0)] as Array[Rect2])
	for _tick in spread + 1:
		held.step(at, none)
	check(held.told() == 0, "told")
	check(held.hold(PackedByteArray([1])), "held: its layout goes")
	check(held.staged == PieceLaying.NONE and held.told() == PieceLaying.NONE and held.placed_set() == PackedByteArray([0]), "out of its stages")


## Freed one at a time (open-world OW10c): in two stages SPREAD_TICKS apart, the last by number whose
## count is up, so a bridge goes before the rooms it keeps laid; every piece out of reach is freed in
## the end.
func test_pieces_are_freed_one_at_a_time_a_bridge_before_its_rooms() -> void:
	var rule := PieceLaying.new()
	# Two rooms and the bridge between them, all far from where the body goes.
	var rects: Array[Rect2] = [Rect2(0.0, 0.0, 300.0, 300.0), Rect2(400.0, 0.0, 300.0, 300.0), Rect2(300.0, 100.0, 100.0, 100.0)]
	rule.begin(rects, PackedInt32Array([0, 1]), 2)
	rule.want_near(PackedVector2Array([Vector2(350.0, 150.0)]))
	check(rule.is_laid(0) and rule.is_laid(1) and rule.is_laid(2), "all laid round the party")
	var away := PackedVector2Array([Vector2(50000.0, 0.0)])
	var none := PackedByteArray([0, 0, 0])
	var freed: Array[int] = []
	var freed_at: Array[int] = []
	for tick in PieceLaying.UNLAY_TICKS + PieceLaying.SPREAD_TICKS * 6:
		var was: PackedByteArray = rule.laid_set()
		rule.step(away, none)
		var now: PackedByteArray = rule.laid_set()
		for piece in now.size():
			if was[piece] != 0 and now[piece] == 0:
				freed.append(piece)
				freed_at.append(tick)
	check_equal(freed, [2, 1, 0] as Array[int], "the bridge first, then its rooms, the last by number first")
	var first: int = PieceLaying.UNLAY_TICKS - 1
	check_equal(freed_at, [first, first + PieceLaying.SPREAD_TICKS * 2, first + PieceLaying.SPREAD_TICKS * 4] as Array[int], "two stages SPREAD_TICKS apart each")


## The frame-dips task of 2026-12-13: tests/benchmark/world_crossing.gd's walk (16 px a tick, ten
## times a wizard's) through pieces one every 160 px lays each in its stages before it is reached
## within LAY_DISTANCE, never one whole at once (with SPREAD_TICKS 4 a piece's stages took 192 px of
## the walk and the walk caught up).
func test_a_fast_walk_lays_every_piece_ahead_in_its_stages() -> void:
	var rule := PieceLaying.new()
	var rects: Array[Rect2] = []
	for k in 20:
		rects.append(Rect2(PieceLaying.KEEP_DISTANCE.x + 160.0 * k, 0.0, 100.0, 100.0))
	rule.begin(rects)
	var at := PackedVector2Array([Vector2(0.0, 50.0)])
	rule.want_near(at)
	var none := PackedByteArray()
	none.resize(rects.size())
	for _tick in 220:
		at[0] += Vector2(16.0, 0.0)
		rule.step(at, none)
	check(rule.is_laid(rects.size() - 1), "the walk reached the row's end")
	check_equal(rule.laid_whole, 0, "no piece laid whole at once")


## A free never waits on the early lays (open-world OW10c): a walk lays one early after another, and a
## piece whose count is up is begun to be freed as the piece in its stages is done, before the next
## early lay (`freed_last`).
func test_a_free_is_not_kept_waiting_by_early_lays() -> void:
	var rule := PieceLaying.new()
	var edge: float = PieceLaying.LAY_DISTANCE.x
	# Piece 0 is left behind; a row of pieces lies ahead in the band, one every 40 px.
	var rects: Array[Rect2] = [Rect2(-50000.0, 0.0, 100.0, 100.0)]
	for k in 60:
		rects.append(Rect2(edge + 8.0 + 4.0 * k, 0.0, 4.0, 100.0))
	rule.begin(rects)
	rule.want_near(PackedVector2Array([Vector2(-50000.0, 50.0)]))
	check(rule.is_laid(0), "the piece behind is laid")
	var at := PackedVector2Array([Vector2(0.0, 50.0)])
	var none := PackedByteArray()
	none.resize(rects.size())
	var freed_at: int = -1
	# The piece in its stages when the count is up has at most three stages to go.
	var slot: int = PieceLaying.SPREAD_TICKS * 3
	for tick in PieceLaying.UNLAY_TICKS + slot:
		rule.step(at, none)
		if freed_at < 0 and not rule.is_laid(0):
			freed_at = tick
	check(not rule.is_laid(rects.size() - 1), "pieces ahead still wait to be laid early")
	check(freed_at >= PieceLaying.UNLAY_TICKS - 1 and freed_at < PieceLaying.UNLAY_TICKS - 1 + slot, "the piece behind freed as the piece in its stages is done (tick %d)" % freed_at)


## A room kept by a laid bridge that stays awake is never the one chosen to free, so the other pieces
## whose counts are up are freed (the review's: it was chosen every slot and laid again at once).
func test_a_room_a_bridge_keeps_never_holds_the_frees_back() -> void:
	var rule := PieceLaying.new()
	# Rooms 0 and 1 far off, room 2 and the bridge (3) from room 1 to room 2.
	var rects: Array[Rect2] = [Rect2(0.0, 0.0, 300.0, 300.0), Rect2(20000.0, 0.0, 300.0, 300.0), Rect2(20400.0, 0.0, 300.0, 300.0), Rect2(20300.0, 100.0, 100.0, 100.0)]
	rule.begin(rects, PackedInt32Array([1, 2]), 3)
	rule.want_near(PackedVector2Array([Vector2(150.0, 150.0), Vector2(20350.0, 150.0)]))
	check(rule.is_laid(0) and rule.is_laid(1) and rule.is_laid(2) and rule.is_laid(3), "all laid")
	var away := PackedVector2Array([Vector2(-60000.0, 0.0)])
	# The bridge counts out first, then stays awake (a shot in it) at its last tick.
	var asleep := PackedByteArray([0, 0, 0, 1])
	rule.out_ticks[3] = PieceLaying.UNLAY_TICKS - 1
	var changes: int = 0
	for _tick in PieceLaying.UNLAY_TICKS + PieceLaying.SPREAD_TICKS * 4:
		if rule.step(away, asleep):
			changes += 1
	check(not rule.is_laid(0), "the far room is freed")
	check(rule.is_laid(1) and rule.is_laid(2) and rule.is_laid(3), "the awake bridge and the rooms it keeps stay")
	check_equal(changes, 2, "the far room's two stages, no other laying")

func test_walking_the_row_lays_ahead_and_frees_behind_at_the_boundary() -> void:
	var map: BiomeMap = _start_row()
	var wizard := flow.get_wizard(0) as Actor
	# Along the row's middles, rooms and bridges in turn, a few pixels a tick (put there, as a walk
	# through the doorways would take it).
	var route := PackedVector2Array([wizard.local_place()])
	for room in range(1, map.rooms()):
		route.append(flow.biome.bridge_rect(room - 1).get_center())
		route.append(flow.biome.room_rect(room).get_center())
	var never_unlaid: bool = true
	var ticks: int = 0
	for leg in range(1, route.size()):
		var from: Vector2 = route[leg - 1]
		var steps: int = maxi(ceili(from.distance_to(route[leg]) / 8.0), 1)
		for step in steps:
			wizard.set_local_place(from.lerp(route[leg], float(step + 1) / steps))
			tick.run(DT)
			ticks += 1
			var place: int = wizard.room
			if place >= 0 and not flow.biome.is_laid(place):
				never_unlaid = false
	check_equal(wizard.room, map.rooms() - 1, "the wizard went down the row (%d ticks)" % ticks)
	check(not _laid.is_empty(), "pieces were laid ahead")
	# Freed one at a time (open-world OW10c): two stages SPREAD_TICKS apart for each piece.
	for _i in PieceLaying.UNLAY_TICKS + 4 + flow.laying.pieces() * PieceLaying.SPREAD_TICKS * 2:
		tick.run(DT)
	# Every piece out of the keeping reach (LAY_DISTANCE and the early band, open-world OW10c) freed,
	# one a tick.
	var out_of_reach: int = 0
	var freed_all: bool = true
	var ends: PackedInt32Array = flow.biome.bridge_ends()
	var kept_ends: Array[int] = []
	for bridge in map.bridges():
		if flow.biome.is_laid(map.rooms() + bridge):
			kept_ends.append_array([ends[bridge * 2], ends[bridge * 2 + 1]])
	for piece in flow.laying.pieces():
		var rect: Rect2 = flow.biome.piece_rects()[piece]
		# A laid bridge keeps both its rooms laid.
		if not kept_ends.has(piece) and not PieceLaying.reaches(wizard.local_place(), rect, PieceLaying.KEEP_DISTANCE):
			out_of_reach += 1
			freed_all = freed_all and not flow.biome.is_laid(piece)
	check(out_of_reach > 0 and not _unlaid.is_empty(), "pieces behind went out of reach and were freed (%d)" % out_of_reach)
	check(freed_all, "every one out of reach")
	check(_at_boundary, "every laying at a tick's boundary, never in a step")
	check(never_unlaid, "the wizard never stood in a piece not laid")
	check_equal(flow.biome.laid_set(), flow.laying.laid_set(), "the world lays what the laying says")


## The views that show what is not laid draw it from the whole map, read once a world as it was laid
## whole (open-world OW10a, "Views that show what is not laid"): the held Y map has a floor for every
## piece, the mouth looks every bridge's two mouths, laid or not; after a restore too.
func test_the_y_map_and_the_mouths_hold_the_pieces_not_laid() -> void:
	var map: BiomeMap = _start_row()
	var feel: Node = root.get_node("Feel")
	var party_map: Object = feel.call(&"party_map")
	var mouths: Object = feel.call(&"mouth_looks")
	var last: int = map.rooms() - 1
	check(not flow.biome.is_laid(last), "the far room is not laid")
	var floors: Array = party_map.get(&"_floors")
	check_equal(floors.size(), flow.biome.places(), "the Y map knows every piece")
	check(floors.size() > last and floors[last] != null, "and draws the far room's floor, not laid")
	check_equal(int(mouths.call(&"mouths")), map.bridges() * 2, "every bridge's two mouths have their looks")
	var areas: Dictionary = tick.state_areas()
	var snapshot := Snapshot.take(areas, root)
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored")
	floors = party_map.get(&"_floors")
	check(floors.size() > last and floors[last] != null, "after a restore the far room's floor is still drawn")
	check_equal(int(mouths.call(&"mouths")), map.bridges() * 2, "and every mouth")


## A bridge laid keeps both its rooms laid: a room is never freed before a bridge to it.
func test_a_bridge_laid_keeps_its_rooms() -> void:
	var rule := PieceLaying.new()
	# Two rooms far apart, a bridge between them (piece 2), the party by the bridge's far end only.
	rule.begin([Rect2(0, 0, 100, 100), Rect2(6000, 0, 100, 100), Rect2(100, 40, 5900, 20)] as Array[Rect2], PackedInt32Array([0, 1]), 2)
	rule.want_near(PackedVector2Array([Vector2(5000, 50)]))
	check(rule.is_laid(2), "the bridge in reach is laid")
	check(rule.is_laid(0) and rule.is_laid(1), "both its rooms with it, the far one out of reach too")
	var away := PackedVector2Array([Vector2(-9000, 50)])
	var awake := PackedByteArray([0, 0, 1])
	for i in PieceLaying.UNLAY_TICKS + 2:
		rule.step(away, awake)
	check(rule.is_laid(2) and rule.is_laid(0) and rule.is_laid(1), "the bridge awake: it and its rooms stay laid, the rooms asleep")


## Open-world OW6 with OW10a: a beam puzzle room with a mirror turned, freed and laid again, keeps its
## puzzle as it was (its state is Flow's, never the piece's): the mirror's way, the world's state hash,
## its stones back on the grid where its pieces stand and nothing where none does; freed, the view
## draws it not.
func test_a_puzzle_room_freed_and_laid_again_keeps_its_puzzle() -> void:
	var found: bool = false
	for seed_value in range(1, 40):
		var map: BiomeMap = _start_crypt(seed_value)
		var puzzle: int = -1
		for at in flow.puzzles.puzzles():
			if flow.puzzles.type_of(at) == PuzzleLook.BEAM:
				puzzle = at
		if puzzle < 0:
			flow.stop_run()
			tick.begin_run()
			continue
		found = true
		var room: int = flow.puzzles.room_of(puzzle)
		var pieces: PackedByteArray = flow.puzzles.board_row(puzzle, flow.puzzles.pieces)
		var mirror: int = pieces.find(PuzzleLook.MIRROR)
		var empty: int = pieces.find(PuzzleLook.EMPTY)
		_set_laid(room, true)
		var way: int = flow.puzzles.board_row(puzzle, flow.puzzles.ways)[mirror]
		events.emit_signal("floor_struck", 0, flow.puzzles.cell_middle(puzzle, mirror), 0.0, 0)
		tick.run(DT)
		check_equal(flow.puzzles.board_row(puzzle, flow.puzzles.ways)[mirror], 1 - way, "seed %d: a mirror turned" % seed_value)
		var counts: PackedInt32Array = flow.laying.out_ticks.duplicate()
		var before: int = _hash()
		_set_laid(room, false)
		check(not flow.biome.is_laid(room), "seed %d: the puzzle room freed" % seed_value)
		var looks: Node = root.get_node("Feel").call(&"puzzle_looks")
		ViewLater.run()
		check(not looks.call(&"is_shown", puzzle), "seed %d: freed, its board is not drawn" % seed_value)
		_set_laid(room, true)
		ViewLater.run()
		check(looks.call(&"is_shown", puzzle), "seed %d: laid again, drawn" % seed_value)
		check_equal(flow.puzzles.board_row(puzzle, flow.puzzles.ways)[mirror], 1 - way, "seed %d: laid again, the mirror as it was turned" % seed_value)
		check(_grid().circle_blocked(flow.puzzles.cell_middle(puzzle, mirror), 1.0, true), "seed %d: its stones back on the grid" % seed_value)
		check(not _grid().circle_blocked(flow.puzzles.cell_middle(puzzle, empty), 1.0, true), "seed %d: nothing where no piece stands" % seed_value)
		_counts(counts)
		check_equal(_hash(), before, "seed %d: freed and laid again, the world's state as it was" % seed_value)
		flow.stop_run()
		tick.begin_run()
		break
	check(found, "a crypt map with a beam puzzle room")


## Open-world OW6 with OW10c's early laying: a beam puzzle room freed, then a body of the party past
## LAY_DISTANCE from it but within EARLY more: it is laid early (one laying at a time), its stones on
## the grid with it and its board drawn, its turned mirror as it was.
func test_a_puzzle_room_laid_early_relays_and_draws() -> void:
	var puzzle: int = -1
	for seed_value in range(1, 40):
		_start_crypt(seed_value)
		for at in flow.puzzles.puzzles():
			if flow.puzzles.type_of(at) == PuzzleLook.BEAM:
				puzzle = at
		if puzzle >= 0:
			break
		flow.stop_run()
		tick.begin_run()
	check(puzzle >= 0, "a crypt map with a beam puzzle room")
	if puzzle < 0:
		return
	var room: int = flow.puzzles.room_of(puzzle)
	var mirror: int = flow.puzzles.board_row(puzzle, flow.puzzles.pieces).find(PuzzleLook.MIRROR)
	var at_mirror: Vector2 = flow.puzzles.cell_middle(puzzle, mirror)
	_set_laid(room, true)
	var way: int = flow.puzzles.board_row(puzzle, flow.puzzles.ways)[mirror]
	events.emit_signal("floor_struck", 0, at_mirror, 0.0, 0)
	tick.run(DT)
	_set_laid(room, false)
	check(not flow.biome.is_laid(room), "the puzzle room freed")
	# A body of the party half the early band past the lay distance, east of the room.
	var rect: Rect2 = flow.biome.room_rect(room)
	var point := Vector2(rect.end.x + PieceLaying.LAY_DISTANCE.x + PieceLaying.EARLY * 0.5, rect.get_center().y)
	var points := PackedVector2Array([point])
	check(not PieceLaying.reaches(point, rect, PieceLaying.LAY_DISTANCE), "out of the lay distance")
	check(PieceLaying.reaches(point, rect, PieceLaying.KEEP_DISTANCE), "within the early band")
	for _step in 400:
		if flow.laying.is_laid(room):
			break
		if flow.laying.step(points, flow.life.awake):
			flow.call(&"_lay_pieces")
	flow.call(&"_lay_pieces")
	check(flow.biome.is_laid(room), "laid early")
	check(_grid().circle_blocked(at_mirror, 1.0, true), "its stones on the grid with it")
	check_equal(flow.puzzles.board_row(puzzle, flow.puzzles.ways)[mirror], 1 - way, "its mirror as it was turned")
	ViewLater.run()
	check(root.get_node("Feel").call(&"puzzle_looks").call(&"is_shown", puzzle), "its board drawn")


## The pieces near a party that stands still are found once (`PieceLaying._found_already`), and what a
## step then counts is what one that looks again counts: a party that stands, walks and stands, a piece
## held and let go, a far place asked for in between.
func test_a_party_standing_still_counts_as_one_looked_for_again() -> void:
	var rects: Array[Rect2] = []
	for n in 8:
		rects.append(Rect2(n * 2000.0, 0.0, 1200.0, 800.0))
	var kept := PieceLaying.new()
	var again := PieceLaying.new()
	kept.begin(rects)
	again.begin(rects)
	var held := PackedByteArray()
	held.resize(rects.size())
	var awake := PackedByteArray()
	awake.resize(rects.size())
	var at := Vector2(600.0, 400.0)
	for tick in 1500:
		if tick % 300 >= 150:
			at.x = minf(at.x + 40.0, 14600.0)
		if tick % 400 == 100:
			# The first beside the party while it stands (tick 100), the rest far off.
			held[1] = 1 - held[1]
			kept.hold(held)
			again.hold(held)
		if tick == 40:
			# Its boxes set again, the first far off now.
			rects[0] = Rect2(-9000.0, 0.0, 1200.0, 800.0)
			kept.rebuild(rects)
			again.rebuild(rects)
		if tick % 250 == 60:
			var far := PackedVector2Array([Vector2(13000.0, 400.0)])
			kept.want_near(far)
			again.want_near(far)
		again.set(&"_near_reach", PieceLaying.NOT_FOUND)
		var points := PackedVector2Array([at, at + Vector2(90.0, 0.0)])
		var changed: bool = kept.step(points, awake)
		if changed != again.step(points, awake) or kept.out_ticks != again.out_ticks or kept.staged != again.staged or kept.stage != again.stage:
			check(false, "tick %d: %s, looked for again %s" % [tick, kept.out_ticks, again.out_ticks])
			return
	check(kept.is_laid(7) or kept.is_laid(6), "the walk came far")
