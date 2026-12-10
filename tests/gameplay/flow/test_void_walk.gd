extends "res://tests/support/suite.gd"
## A Void Step's wearer in a biome (the owner, 2026-12-09: "complete freedom"; content/relics/void_step/),
## on the real autoloads, in CB3's split test map (tests/support/biome_maps.gd: the nave the start room
## 0, the antechamber west, room 1, the ossuary court east, room 2), walking across the dark between the
## rooms, never on a bridge:
## - entering a room from the void enters it as through its doorway (its fight starts and seals, the
##   party's map marks it, `room_entered`), and over the void inside a room's rectangle is not on its
##   floor;
## - a sealed fight left across the void stays sealed with its foes in it, the wearer stands in no
##   room there (and may teleport from the map), and the room still clears;
## - an unfound secret room entered from the void is entered (its rewards) and stays locked;
## - a gated room entered from the void opens, and nobody else is moved, unless a sealed fight holds it;
## - one carried in from the hub (its party's loadout wears it) walks the void from the run's first tick.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const DT: float = 1.0 / 60.0
const IMP: StringName = &"ember_imp"
const RELIC: StringName = &"void_step"
const WEST: int = 1
const EAST: int = 2
## The longest a walk across is let run, in ticks.
const MOST_TICKS: int = 1200

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var frames: Node
var registry: Node
var projectiles: Node
var due: Array = []
var entered: Array = []
var _sources: Array[Walk] = []


## A seat's frames: it walks `move`, nothing else.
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
	frames = root.get_node("Frames")
	registry = root.get_node("Registry")
	projectiles = root.get_node("Projectiles")
	due.clear()
	entered.clear()
	_sources.clear()
	events.connect("room_rewards_due", _on_due)
	events.connect("room_entered", _on_entered)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	events.disconnect("room_rewards_due", _on_due)
	events.disconnect("room_entered", _on_entered)
	flow.stop_run()
	flow.world_parent = null


func _on_due(room: int, table: StringName, _spots: PackedVector2Array) -> void:
	due.append([room, table])


func _on_entered(_room_id: StringName, number: int) -> void:
	entered.append(number)


## The split map, the antechamber of kind `west_kind` (fight `west`) and the court of `east_kind`
## (fight `east`), `players` seats, seat 0's wizard wearing Void Step (taken in the run, or, with
## `party`, as that party brings it in).
func _start(players: int, west_kind: StringName, east_kind: StringName, west: Array[StringName] = [], east: Array[StringName] = [], party: PartyLoadout = null) -> BiomeMap:
	var map: BiomeMap = BiomeMaps.split(registry)
	map.room_kinds[WEST] = west_kind
	map.room_kinds[EAST] = east_kind
	for seat in players:
		input.add_virtual_device(seat)
		var walk := Walk.new()
		_sources.append(walk)
		frames.call("set_source", seat, walk)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.of(west), RoomFight.of(east)]
	check(flow.start_biome(0, map, fights, party), "the biome starts")
	_ticks(1)
	if party == null:
		check(_wizard(0).inventory.add(ItemStack.of(ItemKinds.RELIC, RELIC, 1)), "seat 0 takes Void Step")
	check(_wizard(0).mover.walks_void, "and wears it")
	return map


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


func _grid() -> RoomGrid:
	return projectiles.call(&"grid") as RoomGrid


## A walk from room `from_room`'s floor to room `to_room`'s across the dark (the split map's rooms touch,
## so it goes out below the shorter one, where no piece is): down off `from_room`'s slab to a lane in no
## place, along it, and up onto `to_room`'s floor. Its four points; on the way no built wall, mouth,
## hole, prop's ground or bridge. Empty when there is none.
func _route(from_room: int, to_room: int) -> PackedVector2Array:
	var grid: RoomGrid = _grid()
	var a: Rect2 = flow.biome.room_rect(from_room)
	var b: Rect2 = flow.biome.room_rect(to_room)
	var lane: float = minf(a.end.y, b.end.y) + 16.0
	var downs: Array[Vector2] = _ups(grid, a, lane)
	var ups: Array[Vector2] = _ups(grid, b, lane)
	for down: Vector2 in downs:
		for up: Vector2 in ups:
			if _clear(grid, Vector2(down.x, lane), Vector2(up.x, lane)):
				return PackedVector2Array([down, Vector2(down.x, lane), Vector2(up.x, lane), up])
	return PackedVector2Array()


## The floor points of room rectangle `rect` from which a straight way down to `lane` is clear.
func _ups(grid: RoomGrid, rect: Rect2, lane: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var x: float = rect.position.x + 40.0
	while x < rect.end.x - 40.0:
		var floor_at := Vector2(x, rect.end.y - 120.0)
		if not grid.is_void(floor_at) and _clear(grid, floor_at, Vector2(x, lane)):
			out.append(floor_at)
		x += 16.0
	return out


func _clear(grid: RoomGrid, start: Vector2, end: Vector2) -> bool:
	if not grid.walk_clear(start, end):
		return false
	var steps: int = maxi(ceili(start.distance_to(end) / 2.0), 1)
	var across: Vector2 = (end - start).normalized().orthogonal() * 8.0
	for i in steps + 1:
		var at: Vector2 = start.lerp(end, float(i) / float(steps))
		for side in [-1.0, 0.0, 1.0]:
			var point: Vector2 = at + across * side
			var cell: int = grid.cell_at(point)
			if (cell & (RoomGrid.BUILT_CELL | RoomGrid.MOUTH_CELL | RoomGrid.SOLID_MOST)) != 0 or grid.is_hole(point) or grid.place_at(point) >= flow.life.rooms():
				return false
	return true


## Seat `seat`'s wizard put at `route`'s start and walked along it, point by point, until `done` holds
## (or MOST_TICKS); true when it held. `seen` is filled with where it first stood in no room (&"void").
func _walk_route(seat: int, route: PackedVector2Array, done: Callable, seen: Dictionary = {}) -> bool:
	var body: Actor = _wizard(seat)
	body.set_place(route[0])
	_ticks(2)
	var next: int = 1
	for _i in MOST_TICKS:
		while next < route.size() and body.place().distance_to(route[next]) < 3.0:
			next += 1
		_sources[seat].move = (route[mini(next, route.size() - 1)] - body.place()).normalized() if next < route.size() else Vector2.ZERO
		_ticks(1)
		if body.room == RoomGrid.NO_PLACE and not seen.has(&"void"):
			seen[&"void"] = body.place()
		if done.call():
			_sources[seat].move = Vector2.ZERO
			return true
	_sources[seat].move = Vector2.ZERO
	return false


func test_entering_a_fight_from_the_void_enters_it_as_through_its_doorway() -> void:
	_start(1, &"fight", &"fight", [IMP, IMP])
	var route: PackedVector2Array = _route(0, WEST)
	check(not route.is_empty(), "a way across the dark from the nave to the antechamber")
	if route.is_empty():
		return
	check(not flow.life.has(WEST, RoomLife.ENTERED), "the antechamber not entered yet")
	var seen: Dictionary = {}
	var body: Actor = _wizard(0)
	check(_walk_route(0, route, func() -> bool: return flow.life.has(WEST, RoomLife.ENTERED), seen), "walked across the dark, it enters the antechamber")
	check(seen.has(&"void") and _grid().is_void(seen.get(&"void", Vector2.ZERO)), "standing in no room over the void on the way (%s)" % [seen])
	check(body.room == WEST and not _grid().is_void(body.place()), "on its floor")
	check(flow.life.has(WEST, RoomLife.STARTED) and flow.life.has(WEST, RoomLife.SEALED), "its fight starts and seals")
	check(_grid().is_sealed(WEST), "the grid's seal too")
	check(entered.has(WEST), "`room_entered` for it")
	check(flow.party_map.level_of(WEST) > 0, "the party's map marks it")
	# Without the relic the same way stops at the nave's edge.
	body.inventory.take(ItemKinds.bag_of(ItemKinds.RELIC), RELIC)
	check(not body.mover.walks_void, "the relic let go")
	flow.life.set_flag(WEST, RoomLife.SEALED, false)
	_grid().set_sealed(WEST, false)
	body.set_place(route[0])
	_ticks(2)
	_sources[0].move = (route[1] - route[0]).normalized()
	_ticks(240)
	_sources[0].move = Vector2.ZERO
	check(body.room == 0 and not _grid().is_void(body.place()), "without it, held at the nave's edge (%s)" % body.place())


## The owner, 2026-12-09: "I could only walk out the edges in the hub, not in a run": a loadout's relics
## are worn as its wizard is set up, and nothing told its body's Mover, so it wore Void Step and stopped
## at every room's edge.
func test_one_carried_in_from_the_hub_walks_the_void() -> void:
	var loadout := PlayerLoadout.new()
	check(loadout.add_stack(ItemKinds.bag_of(ItemKinds.RELIC), RELIC, 1) and loadout.set_worn([RELIC] as Array[StringName]), "a loadout that wears Void Step")
	var party := PartyLoadout.new()
	party.put(0, loadout)
	_start(1, &"fight", &"fight", [IMP, IMP], [], party)
	var body: Actor = _wizard(0)
	check(body.inventory.worn_count(RELIC) == 1, "its wizard wears it")
	check((projectiles.call(&"crosses_void", body.id) as bool), "its spells cross the void")
	var route: PackedVector2Array = _route(0, WEST)
	check(not route.is_empty(), "a way across the dark from the nave to the antechamber")
	if route.is_empty():
		return
	var seen: Dictionary = {}
	check(_walk_route(0, route, func() -> bool: return flow.life.has(WEST, RoomLife.ENTERED), seen), "walked off the nave's edge and across the dark, it enters the antechamber")
	check(seen.has(&"void"), "standing over the void on the way (%s)" % [seen])


func test_over_the_void_inside_a_rooms_rectangle_is_not_its_floor() -> void:
	_start(1, &"fight", &"fight", [IMP])
	var rect: Rect2 = flow.biome.room_rect(WEST)
	var grid: RoomGrid = _grid()
	var edge := Vector2.INF
	var y: float = rect.position.y + 4.0
	while y < rect.end.y and edge == Vector2.INF:
		var x: float = rect.position.x + 4.0
		while x < rect.end.x:
			# A cell of the room's edge off its slab, the void round it so a body stands there clear.
			if grid.place_at(Vector2(x, y)) == WEST and grid.is_void(Vector2(x, y)) and grid.is_void(Vector2(x - 8.0, y)) and grid.is_void(Vector2(x + 8.0, y)) and grid.is_void(Vector2(x, y - 8.0)) and grid.is_void(Vector2(x, y + 8.0)):
				edge = Vector2(x, y)
				break
			x += 8.0
		y += 8.0
	check(edge != Vector2.INF, "the antechamber has void inside its rectangle, off its slab")
	if edge == Vector2.INF:
		return
	_wizard(0).set_place(edge)
	_ticks(4)
	check(_wizard(0).room == WEST and _wizard(0).mover.on_void, "the wearer stands there, in its place, over the void")
	check(not flow.life.has(WEST, RoomLife.ENTERED), "but not on its floor: it is not entered")


func test_a_sealed_fight_left_across_the_void_stays_sealed_and_still_clears() -> void:
	_start(1, &"fight", &"fight", [IMP, IMP])
	var route: PackedVector2Array = _route(0, WEST)
	if route.is_empty():
		check(false, "a way across the dark from the nave to the antechamber")
		return
	check(_walk_route(0, route, func() -> bool: return flow.life.has(WEST, RoomLife.SEALED)), "in, its fight sealed")
	_ticks(120)
	var foes: int = 0
	for enemy: Node in flow.get(&"_enemies"):
		foes += int(enemy is Actor and (enemy as Actor).room == WEST)
	check(foes > 0, "its foes stand in it")
	var body: Actor = _wizard(0)
	var back: PackedVector2Array = _route(WEST, 0)
	check(not back.is_empty(), "a way back across the dark")
	var on_void: Dictionary = {}
	var told_free: Array = []
	var out: bool = false
	if not back.is_empty():
		back[0] = body.place()
		out = _walk_route(0, back, func() -> bool:
			if body.room == RoomGrid.NO_PLACE and told_free.is_empty():
				told_free.append(MapTeleport.may_go(body, body, flow.life, flow.biome.map))
			return body.room == 0 and not _grid().is_void(body.place()), on_void)
	check(out, "it walked out of the sealed fight across the dark, back into the nave")
	check(not on_void.is_empty(), "standing in no room on the way")
	check_equal(told_free, [true], "where, in no fight, it may teleport from the map")
	check(flow.life.has(WEST, RoomLife.SEALED) and _grid().is_sealed(WEST), "the fight stays sealed for those inside")
	foes = 0
	for enemy: Node in flow.get(&"_enemies"):
		var foe := enemy as Actor
		foes += int(foe != null and foe.room == WEST)
		check(foe == null or foe.room == WEST, "every foe still in the antechamber (%s)" % [foe.room if foe != null else -9])
	check(foes > 0, "its foes sealed in")
	for enemy: Node in flow.get(&"_enemies").duplicate():
		var foe := enemy as Actor
		if foe != null and foe.room == WEST:
			events.emit_signal("enemy_died", 0, foe, foe.position, -1)
			foe.get_parent().remove_child(foe)
			foe.free()
	_ticks(240)
	check(flow.life.has(WEST, RoomLife.CLEARED), "its foes down, it clears with nobody in it")
	check(not flow.life.has(WEST, RoomLife.SEALED) and not _grid().is_sealed(WEST), "and unseals")


func test_an_unfound_secret_room_is_entered_from_the_void_and_stays_locked() -> void:
	var told: Array = []
	var on_opened := func(opened: PackedByteArray, again: bool) -> void: told.append([opened, again])
	events.connect("rooms_opened", on_opened)
	_start(1, &"secret", &"fight")
	check(not flow.locks.is_open(WEST), "the secret room is shut, unfound")
	var mouth: Rect2 = flow.locks.mouth_of(0)
	check(_grid().is_shut_mouth(mouth.get_center()), "its rock shuts the doorway")
	var route: PackedVector2Array = _route(0, WEST)
	if route.is_empty():
		check(false, "a way across the dark from the nave to the secret room")
		events.disconnect("rooms_opened", on_opened)
		return
	told.clear()
	check(_walk_route(0, route, func() -> bool: return flow.life.has(WEST, RoomLife.ENTERED)), "walked across the dark, the wearer enters the secret room")
	check(due.has([WEST, &"secret"]), "its rewards as it is entered")
	# The owner, 2026-12-09: "the door is still locked. So player without the relic can't enter".
	check(not flow.locks.is_open(WEST), "its door stays locked")
	check(_grid().is_shut_mouth(mouth.get_center()), "its rock still in the doorway")
	check(told.is_empty(), "no room told opened (%s)" % [told])
	events.disconnect("rooms_opened", on_opened)


func test_a_gated_room_entered_from_the_void_opens_and_nobody_else_is_moved() -> void:
	_start(2, &"fight", &"boss", [], [IMP])
	check(not flow.gates.is_open(EAST), "the boss's room is gated shut")
	var other: Actor = _wizard(1)
	var stays: Vector2 = other.place()
	var route: PackedVector2Array = _route(0, EAST)
	if route.is_empty():
		check(false, "a way across the dark from the nave to the court")
		return
	check(_walk_route(0, route, func() -> bool: return flow.life.has(EAST, RoomLife.ENTERED)), "walked across the dark, it enters the court")
	check(flow.gates.is_open(EAST), "its gate opens as it is entered")
	check(flow.life.has(EAST, RoomLife.STARTED) and flow.life.has(EAST, RoomLife.SEALED), "its fight starts and seals")
	check(other.room == 0 and other.place().distance_to(stays) < 1.0, "the other wizard is not moved (%s, was %s)" % [other.place(), stays])


func test_walking_the_void_survives_a_snapshot() -> void:
	_start(1, &"fight", &"fight")
	var route: PackedVector2Array = _route(0, WEST)
	if route.is_empty():
		check(false, "a way across the dark from the nave to the antechamber")
		return
	var body: Actor = _wizard(0)
	check(_walk_route(0, route, func() -> bool: return body.room == RoomGrid.NO_PLACE), "out over the void, in no room")
	var at: Vector2 = body.place()
	var snapshot := Snapshot.take(tick.state_areas(), root)
	body.inventory.take(ItemKinds.bag_of(ItemKinds.RELIC), RELIC)
	_ticks(2)
	check(snapshot.restore(tick.state_areas(), root).is_empty(), "restored to before")
	body = _wizard(0)
	check(body.mover.walks_void and body.mover.on_void and body.place() == at, "it walks the void again, over it where it stood")
	_ticks(30)
	check(not body.is_falling() and _grid().is_void(body.place()), "and stands there")


func test_the_gate_held_by_a_sealed_fight_opens_from_the_void_neither() -> void:
	_start(2, &"fight", &"boss", [IMP, IMP], [IMP])
	# Seat 1 steps into the antechamber: its fight seals, which holds the gate (decision 25).
	var inside: PackedVector2Array = _route(0, WEST)
	var route: PackedVector2Array = _route(0, EAST)
	if inside.is_empty() or route.is_empty():
		check(false, "ways across the dark from the nave")
		return
	_wizard(1).set_place(inside[3])
	_ticks(4)
	check(flow.life.has(WEST, RoomLife.SEALED), "the antechamber's fight sealed with seat 1 in it")
	_walk_route(0, route, func() -> bool: return _wizard(0).room == EAST and not _grid().is_void(_wizard(0).place()))
	_ticks(10)
	check(_wizard(0).room == EAST, "the wearer stands on the court's floor")
	check(not flow.gates.is_open(EAST) and not flow.life.has(EAST, RoomLife.ENTERED), "the held gate stays shut, the boss's room not entered")
	for enemy: Node in flow.get(&"_enemies").duplicate():
		var foe := enemy as Actor
		if foe != null and foe.room == WEST:
			events.emit_signal("enemy_died", 0, foe, foe.position, -1)
			foe.get_parent().remove_child(foe)
			foe.free()
	_ticks(240)
	check(flow.life.has(WEST, RoomLife.CLEARED), "the antechamber cleared")
	check(flow.gates.is_open(EAST) and flow.life.has(EAST, RoomLife.ENTERED), "no longer held: the wearer standing in it enters it")
