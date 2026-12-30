extends "res://tests/support/suite.gd"
## The world run's last gate (open-world OW12; the owner, 2026-12-25: "opens where the last boss fell"),
## on the real autoloads, in the world run without its last place: past the wizard's castle a run ends by its own
## ending, with no gate (test_last_place_door.gd). For each place's boss as the last one:
##
## - no gate stands in any hall before (the last boss fights for real, the others are said to be down);
## - it opens in that hall, whole on free floor, clear of the rewards, what the boss dropped, its grave and
##   every way out, with nobody in it, however the boss fell (here: in the middle of the hall);
## - alone, the wizard ends the run by walking in; with four, those elsewhere are brought once those there
##   stand in it;
## - a snapshot keeps it, played on the same, and the Y map marks it over that hall and nowhere else.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const PartyMapViewScript := preload("res://gameplay/feel/party_map_view.gd")
const TideScript := preload("res://gameplay/tide/tide.gd")
const DT: float = 1.0 / 60.0
const SECOND: int = 60
const HALLS: int = 4
const NO_CASTLE: StringName = &"crypt_without_the_castle"
const SEED: int = 0x1a57
## The grain the floor is walked by, in pixels.
const GRAIN: float = 8.0

var flow: FlowScript
var tick: TickScript
var input: Node
var events: EventBus
## The portal homes told (`gather_door_shown`).
var _told: Array[Rect2] = []
## The waves the last boss calls before it falls, one of them on its way in as it does (null: none).
var _high_tide: RoomTide = null


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	flow.mode = FlowScript.MODE_RUN
	var registry: Node = root.get_node("Registry")
	var run: RunDefinition = (registry.call(&"get_resource", &"runs", FlowScript.DEFAULT_RUN_ID) as RunDefinition).copied()
	run.id = NO_CASTLE
	run.world.biomes_held = HALLS
	registry.call(&"add", &"runs", run)
	flow.run_id_to_play = run.id
	SessionRules.machine().boss_intros = 0
	_told.clear()
	events.gather_door_shown.connect(_on_door)


func after_each() -> void:
	_high_tide = null
	events.gather_door_shown.disconnect(_on_door)
	flow.stop_run()
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	root.get_node("Registry").call(&"remove", &"runs", NO_CASTLE)
	flow.world_parent = null
	for seat in 4:
		input.leave(seat)
	await commands_applied()
	tick.begin_run()


func _on_door(door: int, rule: StringName, area: Rect2, _gathered: int, _standing: int, _held: bool, _open: bool) -> void:
	if door >= 0 and rule == RoomKind.DOOR_PORTAL_HOME:
		_told.append(area)


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


func _grid() -> RoomGrid:
	return root.get_node("Projectiles").call(&"grid") as RoomGrid


func _map_view() -> PartyMapViewScript:
	return root.get_node("Feel").call(&"party_map") as PartyMapViewScript


## The boss's hall of the world's place number `place`.
func _hall(place: int) -> int:
	var map: BiomeMap = flow.biome.map
	for room in range(map.first_room(place), map.first_room(place + 1)):
		if map.room_kinds[room] == &"boss":
			return room
	return -1


## Seat `seat`'s wizard on the ground nearest `at` (world-local).
func _put(seat: int, at: Vector2) -> void:
	# On floor nobody has laid yet the nearest ground would be looked for over the whole world.
	for _tick in SECOND:
		_wizard(seat).set_local_place(at)
		tick.run(DT)
		if flow.laying.ready_at(at, flow.biome.laid_set()):
			break
	_wizard(seat).set_local_place(_grid().nearest_ground(at, 10.0))


## The world run with `players`, every boss but place `last`'s down, seat 0 (and 1) in that place's hall
## and its boss killed in the hall's middle, the others in other places; the hall, or -1.
func _fell_last(last: int, players: int) -> int:
	for seat in players:
		input.add_virtual_device(seat)
	# The run's seed is the machine's chance (`SimSeed.fresh`): pinned, so every run of this is the same.
	seed(SEED + last)
	check(flow.start_run(0), "the run starts")
	for place in HALLS:
		if place != last:
			# Said to be down: clearing a hall nobody has come near lays its rewards over the whole world's floor, slowly.
			flow.life.set_flag(_hall(place), RoomLife.CLEARED, true)
	check(_told.is_empty() and flow.gates.portal_room == GatherDoors.NONE, "three bosses down: no gate stands anywhere")
	var hall: int = _hall(last)
	var middle: Vector2 = flow.biome.room_rect(hall).get_center()
	for seat in players:
		var place: int = last if seat < 2 else (last + seat) % HALLS
		_put(seat, middle + Vector2(-40.0 + 80.0 * seat, 60.0) if seat < 2 else flow.biome.room_rect(flow.biome.map.first_room(place)).get_center())
	for at in 40 * SECOND:
		tick.run(DT)
		for seat in players:
			_wizard(seat).health.call(&"reset", 1000.0)
		for enemy: Node in (flow.get(&"_enemies") as Array).duplicate():
			var foe := enemy as Actor
			if foe != null and foe.spawn_waits:
				# It sleeps till somebody comes near.
				_wizard(0).set_local_place(_grid().nearest_ground(foe.local_place() + Vector2(0.0, 40.0), 10.0))
			if foe == null or foe.is_spawning() or foe.is_dying() or foe.room != hall:
				continue
			if foe.data.boss:
				foe.set_local_place(_grid().nearest_ground(middle, 16.0))
				if _high_tide != null and not _high_tide_comes(foe):
					continue
			foe.combat.call("hit", _wizard(0).id, foe, 1.0e6, Vector2.RIGHT)
		if flow.life.has(hall, RoomLife.CLEARED):
			return hall
	var left := PackedStringArray()
	for enemy: Node in flow.get(&"_enemies"):
		var foe := enemy as Actor
		if foe != null and foe.room == hall:
			left.append("%s%s" % [foe.data.id, " coming" if foe.is_spawning() else ""])
	check(false, "the last boss fell: left %s, seat 0 in room %d of hall %d%s" % [left, _wizard(0).room, hall, "" if flow.life.has(hall, RoomLife.STARTED) else ", not started"])
	return -1


func _check_gate(hall: int, name_of: String) -> void:
	var gates: GatherDoors = flow.gates
	check_equal(gates.portal_room, hall, "%s: the gate opens in the hall the last boss fell in" % name_of)
	var area: Rect2 = gates.portal_area
	check(flow.biome.room_rect(hall).encloses(area), "%s: inside it" % name_of)
	var x: float = area.position.x
	while x <= area.end.x:
		var y: float = area.position.y
		while y <= area.end.y:
			if _grid().circle_blocked(Vector2(x, y).clamp(area.position + Vector2.ONE, area.end - Vector2.ONE), 0.5, true):
				check(false, "%s: not on free floor at %s" % [name_of, Vector2(x, y) - area.position])
				return
			y += 8.0
		x += 8.0
	for spot: Vector2 in flow.call(&"_reward_spots", hall):
		check(not area.grow(8.0).has_point(spot), "%s: a reward in it" % name_of)
		var chest := Rect2(FlowScript.CHEST_COVERS.position + spot, FlowScript.CHEST_COVERS.size)
		check(not Rect2(area.get_center() - FlowScript.PORTAL_HALF, FlowScript.PORTAL_HALF * 2.0).intersects(chest), "%s: the chest at %s is over the hole" % [name_of, spot - area.get_center()])
	check(Graves.room_round(_to_global(area.get_center()), _grid(), FlowScript.PORTAL_HALF.x), "%s: clear ground under all the hole" % name_of)
	check(flow.graves.drops.size() >= 1, "%s: where the boss's drops lie is known" % name_of)
	for spot: Vector2 in flow.graves.drops:
		check(not area.grow(16.0).has_point(spot), "%s: the boss's drops in it" % name_of)
	for row in flow.graves.rooms.size():
		check(not area.has_point(flow.graves.places[row]), "%s: a grave in it" % name_of)
	var map: BiomeMap = flow.biome.map
	for bridge in map.bridges():
		for end in 2:
			if map.end_room(bridge, end) == hall:
				check(not area.grow(16.0).intersects(flow.biome.mouth_rect(bridge, end)), "%s: before a way out" % name_of)
	check(not area.has_point(_wizard(0).local_place()), "%s: nobody stands in it unasked" % name_of)
	check(_walks(_wizard(0).local_place(), area.get_center(), flow.biome.room_rect(hall)), "%s: it can be walked to" % name_of)


## True when a wizard can walk from `from` to `to` inside `within`: a flood over its ground by GRAIN.
func _walks(from: Vector2, to: Vector2, within: Rect2) -> bool:
	var goal := Vector2i((to / GRAIN).floor())
	var queue: Array[Vector2i] = [Vector2i((from / GRAIN).floor())]
	var seen: Dictionary[Vector2i, bool] = {queue[0]: true}
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		if cell == goal:
			return true
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			var at: Vector2 = (Vector2(next) + Vector2(0.5, 0.5)) * GRAIN
			if not seen.has(next) and within.has_point(at) and not _grid().circle_blocked(at, 7.0, true):
				seen[next] = true
				queue.append(next)
	return false


func _check_won(name_of: String) -> void:
	var middle: Vector2 = flow.gates.portal_area.get_center()
	for seat in 2:
		if _wizard(seat) != null:
			_wizard(seat).set_local_place(middle + Vector2(-6.0 + 12.0 * seat, 0.0))
	for at in 4 * SECOND:
		tick.run(DT)
		if flow.departure.is_under_way():
			break
	check(flow.departure.is_under_way() and flow.departure.won, "%s: everyone in it, the run is won" % name_of)
	for seat in 4:
		if _wizard(seat) != null:
			check(flow.gates.portal_area.has_point(_wizard(seat).local_place()), "%s: seat %d is in it" % [name_of, seat])


func _check_alone(place: int) -> void:
	var hall: int = _fell_last(place, 1)
	if hall < 0:
		return
	_check_gate(hall, "place %d alone" % place)
	_check_won("place %d alone" % place)


func _check_four(place: int) -> void:
	var hall: int = _fell_last(place, 4)
	if hall < 0:
		return
	_check_gate(hall, "place %d with four" % place)
	check(_wizard(2).room != hall and _wizard(3).room != hall, "two are elsewhere")
	_check_won("place %d with four" % place)


func test_the_vaults_boss_last_alone() -> void:
	_check_alone(0)


func test_the_graveyards_boss_last_alone() -> void:
	_check_alone(1)


func test_the_shores_boss_last_alone() -> void:
	_check_alone(2)


func test_the_gardens_boss_last_alone() -> void:
	_check_alone(3)


func test_the_vaults_boss_last_with_four() -> void:
	_check_four(0)


func test_the_graveyards_boss_last_with_four() -> void:
	_check_four(1)


func test_the_shores_boss_last_with_four() -> void:
	_check_four(2)


func test_the_gardens_boss_last_with_four() -> void:
	_check_four(3)


## Kept off the ground landward of the Shore's middle (as by drops there), it goes elsewhere but never where the
## waves of that hall run in.
func test_it_never_opens_where_the_waves_reach() -> void:
	var hall: int = _fell_last(2, 1)
	if hall < 0:
		return
	var middle: Vector2 = flow.biome.room_rect(hall).get_center()
	# The hall may be laid mirrored: the sea is on either side.
	var sea: float = -1.0 if bool(flow.call(&"_is_washed", _to_global(middle + Vector2(-190.0, 0.0)))) else 1.0
	check(bool(flow.call(&"_is_washed", _to_global(middle + Vector2(190.0 * sea, 0.0)))) and not bool(flow.call(&"_is_washed", _to_global(middle))), "the waves reach one side of the middle, not the middle")
	for x in range(-120, 201, 40):
		for y in range(-200, 201, 40):
			flow.graves.fell(middle + Vector2(-x * sea, y))
	var spot: Vector2 = flow.call(&"_portal_spot", hall)
	# What the hole covers, not its middle alone, is kept off each chest.
	var off: Array[Rect2] = flow.call(&"_kept_off_portal", hall)
	for chest: Vector2 in flow.call(&"_reward_spots", hall):
		for beside: Vector2 in [Vector2(46.0, -14.0), Vector2(-46.0, -14.0), Vector2(0.0, 26.0), Vector2(0.0, -54.0)]:
			check(not SpecialPlaces.clear_of(chest + beside, off), "%s from a chest is too near" % beside)
	check(not bool(flow.call(&"_is_washed", _to_global(spot))), "dry at %s of the middle" % (spot - middle))


## The Castaway falls while a wave it called, over the whole hall, still comes in: the gate opens as well as
## ever, dry of the hall's own waves and off what lies there.
func test_a_called_high_tide_does_not_misplace_it() -> void:
	_high_tide = (load("res://content/rooms/shore/boss_castaway/boss_castaway.tres") as RoomBase).tide.duplicate() as RoomTide
	_high_tide.reach = 864.0
	var hall: int = _fell_last(2, 1)
	if hall < 0:
		return
	var tide := root.get_node("Tide") as TideScript
	check(tide.run_of(hall).phase == TideRun.Phase.COMING and tide.run_of(hall).tide == _high_tide, "its wave still comes in")
	_check_gate(hall, "in a high tide")


## `boss` calls the high tide; true once a wave of it is on its way in.
func _high_tide_comes(boss: Actor) -> bool:
	var run: TideRun = (root.get_node("Tide") as TideScript).run_of(boss.room)
	if run.caller != boss.id:
		events.tides_called.emit(boss.id, [_high_tide] as Array[RoomTide])
	return run.phase == TideRun.Phase.COMING and run.tide == _high_tide


func _to_global(at: Vector2) -> Vector2:
	return flow.call(&"_world_global", at)


## What a machine that joins again late is sent: the gate where it is, told and marked at once.
func test_a_snapshot_keeps_it_and_the_map_marks_it() -> void:
	var hall: int = _fell_last(1, 4)
	if hall < 0:
		return
	var view: PartyMapViewScript = _map_view()
	await process_frame
	await process_frame
	check_equal(view.home_place(), hall, "the Y map marks the hall it is in")
	check(view.home_rows() > 0, "from the moment it opens")
	var area: Rect2 = flow.gates.portal_area
	var areas: Dictionary = tick.state_areas()
	var snapshot := Snapshot.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken")
	var played := PackedInt64Array()
	for at in SECOND:
		tick.run(DT)
		played.append(_hash())
	flow.gates.clear()
	_told.clear()
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored")
	check(flow.gates.portal_room == hall and flow.gates.portal_area == area, "the gate where it was")
	check(_told.has(area), "and told")
	for at in SECOND:
		tick.run(DT)
		if _hash() != played[at]:
			check(false, "tick %d after the restore: another state" % at)
			break
	await process_frame
	await process_frame
	check(view.home_place() == hall and view.home_rows() > 0, "and marked again")


func _hash() -> int:
	var walk := StateWalk.new()
	walk.with_paths = false
	return SimHash.whole(SimHash.areas(tick.state_areas(), walk))
