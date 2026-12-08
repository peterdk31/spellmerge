extends "res://tests/support/suite.gd"
## The pick on the large map (the owner, 2026-11-19 and 2026-12-08; hud/panels/map_picker.gd): while
## the large map is open and Flow says there are rooms to go to (`teleport_rooms_shown`), a room is
## picked (the last one if it still may be, else the first), a step moves it to the room that arm
## leads to (`ways_from`: the nearest in the arm's quarter, else the nearest free one on its side, no
## two arms to one room while another is free), A sends `map_teleport_requested` once a press, and the
## pick and its arms are told to the view (`map_pick_changed`), none as the map shuts.

const EventsScript := preload("res://core/events/events.gd")
const MapPickerScript := preload("res://hud/panels/map_picker.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")

var _bus: EventsScript
var _picker: MapPickerScript
var _asked: Array = []
var _picks: Array = []


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_picker = MapPickerScript.new()
	_picker.bind(_bus)
	_asked = []
	_picks = []
	_bus.map_teleport_requested.connect(func(seat: int, room: int) -> void: _asked.append([seat, room]))
	_bus.map_pick_changed.connect(func(seat: int, room: int, ways: PackedInt32Array) -> void: _picks.append([seat, room, ways]))
	# Three rooms: the start room in the middle, one west of it, one north-east of it.
	_bus.teleport_rooms_shown.emit(0, PackedInt32Array([0, 3, 5]), PackedVector2Array([Vector2(500, 500), Vector2(100, 500), Vector2(900, 100)]))


func test_nothing_is_picked_while_the_map_is_shut() -> void:
	check(not _picker.poll(0, false, Vector2.ZERO, true), "A with the map shut is not the map's")
	check_equal(_picker.pick_of(0), MapPickerScript.NONE, "nothing picked")
	check(_asked.is_empty(), "no teleport asked")


func test_open_a_room_is_picked_and_a_step_moves_it_that_way() -> void:
	_picker.poll(0, true, Vector2.ZERO, false)
	check_equal(_picker.pick_of(0), 0, "the first room picked")
	check(_picker.picking(0), "the seat picks")
	check_equal(_picks.back(), [0, 0, PackedInt32Array([5, -1, -1, 3])], "told to the view, with each arm's room: up the north-east one, left the west one")
	_picker.poll(0, true, Vector2.LEFT, false)
	check_equal(_picker.pick_of(0), 3, "left: the room west")
	_picker.poll(0, true, Vector2.ZERO, false)
	check_equal(_picker.pick_of(0), 3, "no press, it stays")
	_picker.poll(0, true, Vector2.LEFT, false)
	check_equal(_picker.pick_of(0), 3, "nothing further west: it stays")
	_picker.poll(0, true, Vector2.RIGHT, false)
	check_equal(_picker.pick_of(0), 0, "right: back to the middle room")
	_picker.poll(0, true, Vector2.UP, false)
	check_equal(_picker.pick_of(0), 5, "up: the room north-east, within the cone")
	_picker.poll(0, true, Vector2.DOWN, false)
	check_equal(_picker.pick_of(0), 0, "down: back to the middle room")


func test_a_sends_the_teleport_once_and_letting_go_clears_the_pick() -> void:
	_picker.poll(0, true, Vector2.ZERO, false)
	check(_picker.poll(0, true, Vector2.ZERO, true), "A on the open map is the map's")
	check_equal(_asked, [[0, 0]], "the teleport asked, once")
	_picker.poll(0, true, Vector2.ZERO, false)
	check_equal(_asked.size(), 1, "no second ask without a press")
	_picker.poll(0, false, Vector2.ZERO, false)
	check_equal(_picker.pick_of(0), MapPickerScript.NONE, "let go: no pick")
	check_equal(_picks.back(), [0, MapPickerScript.NONE, PackedInt32Array([-1, -1, -1, -1])], "told to the view")


func test_nowhere_to_go_picks_nothing_and_a_is_not_the_maps() -> void:
	_bus.teleport_rooms_shown.emit(0, PackedInt32Array(), PackedVector2Array())
	check(not _picker.poll(0, true, Vector2.ZERO, true), "in a fight A is not the map's")
	check(_asked.is_empty(), "no teleport asked")
	check_equal(_picker.pick_of(1), MapPickerScript.NONE, "another seat has nothing")


func test_the_last_pick_is_kept_while_it_may_still_be_gone_to() -> void:
	_picker.poll(0, true, Vector2.ZERO, false)
	_picker.poll(0, true, Vector2(-1, 0), false)
	_picker.poll(0, false, Vector2.ZERO, false)
	_picker.poll(0, true, Vector2.ZERO, false)
	check_equal(_picker.pick_of(0), 3, "opened again: the room picked last")


## Rooms at `points` (numbered from 0) and each arm's room from room `from`.
static func _ways(points: Array[Vector2], from: int) -> PackedInt32Array:
	var rooms := PackedInt32Array()
	var at := PackedVector2Array()
	for room in points.size():
		rooms.append(room)
		at.append(points[room])
	return MapPickerScript.ways_from(rooms, at, from)


func test_each_arm_leads_to_the_nearest_room_in_its_quarter() -> void:
	# A plus: one room each way, the up one far off and slightly askew.
	var points: Array[Vector2] = [Vector2(0, 0), Vector2(30, -400), Vector2(200, 0), Vector2(0, 200), Vector2(-200, 20)]
	check_equal(_ways(points, 0), PackedInt32Array([1, 2, 3, 4]), "up, right, down, left: each its own room")
	# Two rooms up and right of the middle: the nearer in each quarter, never the same one twice.
	points = [Vector2(0, 0), Vector2(100, -300), Vector2(300, -100)]
	check_equal(_ways(points, 0), PackedInt32Array([1, 2, -1, -1]), "up to the one mostly up, right to the one mostly right; down and left lead nowhere")
	# A diagonal is up's or down's.
	points = [Vector2(0, 0), Vector2(100, -100)]
	check_equal(_ways(points, 0), PackedInt32Array([1, -1, -1, -1]), "a room on the diagonal is up's, and right does not lead there too")


func test_an_arm_with_an_empty_quarter_takes_the_nearest_free_room_on_its_side() -> void:
	# Two rooms up: the near one is up's; right's quarter is empty, so right takes the other up room
	# that lies to the right, rather than nothing or the same one.
	var points: Array[Vector2] = [Vector2(0, 0), Vector2(0, -100), Vector2(150, -300)]
	check_equal(_ways(points, 0), PackedInt32Array([1, 2, -1, -1]), "right takes the free room on its side")
	# Up's room is the only one: right does not lead there as well.
	points = [Vector2(0, 0), Vector2(20, -100)]
	check_equal(_ways(points, 0), PackedInt32Array([1, -1, -1, -1]), "no two arms to one room")
	# Nothing behind: an arm whose side is empty leads nowhere.
	points = [Vector2(0, 0), Vector2(-100, 0)]
	check_equal(_ways(points, 0), PackedInt32Array([-1, -1, -1, 1]), "only left leads anywhere")


func test_every_room_is_reached_by_some_arm_from_a_crowd() -> void:
	# Six rooms round the middle at odd angles: no two arms share a room, and each arm that leads
	# somewhere leads to a room on its side.
	var points: Array[Vector2] = [Vector2(0, 0), Vector2(50, -200), Vector2(-60, -180), Vector2(220, 40), Vector2(180, 160), Vector2(-40, 210), Vector2(-250, -30)]
	var ways: PackedInt32Array = _ways(points, 0)
	var seen: Array[int] = []
	for arm in 4:
		if ways[arm] < 0:
			continue
		check(not seen.has(ways[arm]), "arm %d's room %d is no other arm's" % [arm, ways[arm]])
		seen.append(ways[arm])
		check(points[ways[arm]].dot(InputManagerScript.QUICK_WAYS[arm]) > 0.0, "arm %d leads to a room on its side" % arm)
	check_equal(ways.count(-1), 0, "four arms, four rooms")


func test_the_arms_follow_rooms_told_under_an_open_map() -> void:
	_picker.poll(0, true, Vector2.ZERO, false)
	check_equal(_picker.ways_of(0), PackedInt32Array([5, -1, -1, 3]), "two arms")
	_bus.teleport_rooms_shown.emit(0, PackedInt32Array([0, 3, 5, 7]), PackedVector2Array([Vector2(500, 500), Vector2(100, 500), Vector2(900, 100), Vector2(500, 900)]))
	check_equal(_picker.ways_of(0), PackedInt32Array([5, -1, 7, 3]), "a room cleared below: down leads there now")
	check_equal(_picks.back(), [0, 0, PackedInt32Array([5, -1, 7, 3])], "told to the view")


func test_a_step_with_nowhere_that_way_keeps_the_pick() -> void:
	_picker.poll(0, true, Vector2.ZERO, false)
	_picker.poll(0, true, Vector2.DOWN, false)
	check_equal(_picker.pick_of(0), 0, "down leads nowhere: the pick stays")
	_picker.poll(0, true, Vector2(0.3, -0.9), false)
	check_equal(_picker.pick_of(0), 5, "a slanted step is its nearest arm's (up)")


## True when stepping along `rooms`' arms reaches every room from every room.
static func _all_reached(rooms: PackedInt32Array, at: PackedVector2Array) -> bool:
	var table: PackedInt32Array = MapPickerScript.ways_table(rooms, at)
	for start in rooms.size():
		var seen: Array[int] = [start]
		var queue: Array[int] = [start]
		while not queue.is_empty():
			var here: int = queue.pop_back()
			for arm in 4:
				var to: int = rooms.find(table[here * 4 + arm])
				if to >= 0 and not seen.has(to):
					seen.append(to)
					queue.append(to)
		if seen.size() != rooms.size():
			return false
	return true


## Each room's arms in `table` lead to distinct rooms, each on its arm's side.
func _check_arms(rooms: PackedInt32Array, at: PackedVector2Array, what: String) -> void:
	var table: PackedInt32Array = MapPickerScript.ways_table(rooms, at)
	for here in rooms.size():
		var to: Array[int] = []
		for arm in 4:
			var room: int = table[here * 4 + arm]
			if room < 0:
				continue
			check(not to.has(room), "%s: room %d's arms lead to %d once" % [what, rooms[here], room])
			to.append(room)
			check((at[rooms.find(room)] - at[here]).dot(InputManagerScript.QUICK_WAYS[arm]) > 0.0, "%s: room %d's arm %d leads its own way" % [what, rooms[here], arm])


func test_two_near_rooms_never_shut_out_a_third() -> void:
	# The review's case: from P right leads to the nearer of X and Y, and X and Y lead left to each
	# other; P must still be reached.
	var rooms := PackedInt32Array([0, 1, 2])
	var at := PackedVector2Array([Vector2(0, 0), Vector2(300, 100), Vector2(300, 50)])
	check(_all_reached(rooms, at), "every room reached from every room")
	_check_arms(rooms, at, "the review's case")


func test_every_room_is_reached_on_many_seeded_layouts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026_12_08
	for layout in 300:
		var count: int = rng.randi_range(2, 14)
		var rooms := PackedInt32Array()
		var at := PackedVector2Array()
		for room in count:
			rooms.append(room * 2 + 1)
			at.append(Vector2(rng.randi_range(0, 40), rng.randi_range(0, 30)) * 64.0)
		# Two rooms in one place are never laid; keep each layout's middles apart.
		var apart: bool = true
		for a in count:
			for b in a:
				apart = apart and at[a] != at[b]
		if not apart:
			continue
		check(_all_reached(rooms, at), "layout %d (%d rooms): every room reached" % [layout, count])
		_check_arms(rooms, at, "layout %d" % layout)


func test_every_room_is_reached_on_every_test_biome() -> void:
	var registry: Object = root.get_node("Registry")
	var projectiles: Object = root.get_node("Projectiles")
	var maps: Array[BiomeMap] = [BiomeMaps.split(registry), BiomeMaps.walk_through(registry), BiomeMaps.twelve_rooms(registry), BiomeMaps.wall_secret(registry), BiomeMaps.rune_secret(registry)]
	for map in maps:
		var into := own(Node2D.new()) as Node2D
		root.add_child(into)
		var world: BiomeWorld = BiomeMaps.laid(registry, projectiles, into, map)
		var rooms := PackedInt32Array()
		var at := PackedVector2Array()
		for room in map.rooms():
			rooms.append(room)
			at.append(world.room_rect(room).get_center())
		check(_all_reached(rooms, at), "a biome of %d rooms: every room reached" % rooms.size())
		_check_arms(rooms, at, "a biome of %d rooms" % rooms.size())
		# Any room standing out (the wizard's own is never told): the rest still all reached.
		for out in rooms.size():
			var some := rooms.duplicate()
			var some_at := at.duplicate()
			some.remove_at(out)
			some_at.remove_at(out)
			check(_all_reached(some, some_at), "a biome of %d rooms but %d: every room reached" % [rooms.size(), out])
