extends "res://tests/support/screenshot.gd"
## Screenshots of Void Step (content/relics/void_step/; the owner, 2026-12-09), on the split test map
## (the nave the start room, the antechamber west, the ossuary court east; tests/support/biome_maps.gd):
## P1 wears it and walks off the nave's slab, along the dark under the rooms and up onto another's floor.
##
## Shots: P1 out on the void between the nave and the antechamber on a tile of motes (void_step_crossing);
## stepping on into the next tile, cropped 4x: the new tile's motes rising to meet its feet
## (void_step_tile_rising) and the one behind coming apart, sinking and fading (void_step_tile_sinking); P1 walked back out of
## the antechamber's sealed fight across the void, the imps sealed in behind it (void_step_sealed); from
## there its spells flying back over the void at them (the owner: "Spells can also cross if a player
## has the relic"; void_step_spell); P1
## stepping onto an unfound secret room's floor from the void, its door still locked
## (void_step_secret).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const VoidTilesScript := preload("res://gameplay/feel/void_tiles.gd")
const WEST: int = 1


## Seat 0's frames: it walks `move`, nothing else.
class Walk:
	extends FrameSource
	var move: Vector2 = Vector2.ZERO
	var aim: Vector2 = Vector2.ZERO
	var fire: bool = false

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		frame.set_move(move)
		frame.set_aim(aim)
		if fire:
			frame.press(0)
		frame.hold(0, fire)


var _walk := Walk.new()


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Hud", "Frames", "Projectiles"]):
		return
	settle_frames = 30
	var flow: Node = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Frames").call("set_source", 0, _walk)
	if not await _crossing(flow):
		return
	flow.call("stop_run")
	await settle(10)
	if not await _secret(flow):
		return


## The crossing and the sealed fight left across the void.
func _crossing(flow: Node) -> bool:
	if not await _start(flow, &"fight", [&"ember_imp", &"ember_imp", &"ember_imp"]):
		return false
	var route: PackedVector2Array = _route(flow, 0, WEST)
	if route.is_empty():
		fail("no way across the dark from the nave to the antechamber")
		return false
	var wizard := flow.call("get_wizard", 0) as Actor
	Actor.set_place_of(wizard, route[0])
	await settle(10)
	# Down off the slab and along the dark, stopped halfway along the lane.
	var half := PackedVector2Array([route[0], route[1], route[1].lerp(route[2], 0.6)])
	await _walk_route(wizard, half)
	await settle(2)
	if not wizard.mover.on_void:
		fail("P1 is not on the void")
		return false
	await shot("void_step_crossing")
	# Along the lane into the next tile: the new one rising to meet its feet, the one behind sinking.
	var behind: Vector2 = _tile_middle(wizard.place())
	_walk.move = (route[2] - route[1]).normalized()
	for _i in 120:
		await settle(1)
		if _tile_middle(wizard.place()) != behind:
			break
	_walk.move = Vector2.ZERO
	var ahead: Vector2 = _tile_middle(wizard.place())
	await settle(6)
	save_crop(await grab(), on_screen(ahead), "void_step_tile_rising", Vector2i(40, 32))
	await settle(8)
	save_crop(await grab(), on_screen(behind), "void_step_tile_sinking", Vector2i(40, 32))
	# On into the antechamber: its fight starts and seals.
	await _walk_route(wizard, PackedVector2Array([wizard.place(), route[2], route[3]]))
	if not await wait_for(func() -> bool: return (flow.get("life") as RoomLife).has(WEST, RoomLife.SEALED), 120):
		fail("the antechamber's fight did not seal")
		return false
	await settle(90)
	# Back out the way it came, stopped on the dark below the sealed room.
	var back := PackedVector2Array([wizard.place(), route[3], route[2], route[2].lerp(route[1], 0.5)])
	await _walk_route(wizard, back)
	await settle(4)
	if wizard.room != RoomGrid.NO_PLACE or not (flow.get("life") as RoomLife).has(WEST, RoomLife.SEALED):
		fail("P1 did not stand on the void outside the sealed fight")
		return false
	await shot("void_step_sealed")
	# Its spells cross the void too: it casts up at the nearest imp in the sealed room.
	var target: Vector2 = Vector2.INF
	for enemy: Node in flow.get(&"_enemies"):
		var foe := enemy as Actor
		if foe != null and foe.room == WEST and (target == Vector2.INF or foe.place().distance_to(wizard.place()) < target.distance_to(wizard.place())):
			target = foe.place()
	if target == Vector2.INF:
		fail("no imp in the sealed room")
		return false
	# A bolt on its first staff (the starter's first card is a move), cast up at the imp.
	wizard.inventory.give_cards({&"bolt": 1})
	if wizard.inventory.set_cards(0, [&"bolt"] as Array[StringName]) != Inventory.Refusal.NONE:
		fail("no bolt on P1's staff")
		return false
	await settle(4)
	_walk.aim = target - wizard.place()
	_walk.fire = true
	await settle(24)
	await shot("void_step_spell")
	_walk.fire = false
	return true


## An unfound secret room entered from the void.
func _secret(flow: Node) -> bool:
	if not await _start(flow, &"secret", []):
		return false
	var route: PackedVector2Array = _route(flow, 0, WEST)
	if route.is_empty():
		fail("no way across the dark from the nave to the secret room")
		return false
	var wizard := flow.call("get_wizard", 0) as Actor
	Actor.set_place_of(wizard, route[0])
	await settle(10)
	await _walk_route(wizard, route)
	var life: RoomLife = flow.get("life") as RoomLife
	if not await wait_for(func() -> bool: return life.has(WEST, RoomLife.ENTERED), 120):
		fail("the secret room was not entered")
		return false
	await settle(40)
	if (flow.get("locks") as LockDoors).is_open(WEST):
		fail("the secret room's door opened: it stays locked (the owner, 2026-12-09)")
		return false
	await shot("void_step_secret")
	return true


func _start(flow: Node, west_kind: StringName, west: Array[StringName]) -> bool:
	var map: BiomeMap = BiomeMaps.split(root.get_node("Registry"))
	map.room_kinds[WEST] = west_kind
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.of(west), RoomFight.new()]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return false
	await settle()
	var wizard := flow.call("get_wizard", 0) as Actor
	if wizard == null or not wizard.inventory.add(ItemStack.of(ItemKinds.RELIC, &"void_step", 1)) or not wizard.mover.walks_void:
		fail("P1 does not wear Void Step")
		return false
	return true


## `wizard` walked along `points` (from where it stands), each in turn, then stopped.
func _walk_route(wizard: Actor, points: PackedVector2Array) -> void:
	var next: int = 1
	for _i in 900:
		while next < points.size() and wizard.place().distance_to(points[next]) < 3.0:
			next += 1
		if next >= points.size():
			break
		_walk.move = (points[next] - wizard.place()).normalized()
		await settle(1)
	_walk.move = Vector2.ZERO


## As tests/gameplay/flow/test_void_walk.gd's: down off `from_room`'s slab to a lane in no place below
## the shorter room, along it, and up onto `to_room`'s floor, clear of everything built.
func _route(flow: Node, from_room: int, to_room: int) -> PackedVector2Array:
	var grid: RoomGrid = root.get_node("Projectiles").call(&"grid") as RoomGrid
	var biome: BiomeWorld = flow.get("biome") as BiomeWorld
	var rooms: int = (flow.get("life") as RoomLife).rooms()
	var a: Rect2 = biome.room_rect(from_room)
	var b: Rect2 = biome.room_rect(to_room)
	var lane: float = minf(a.end.y, b.end.y) + 16.0
	var downs: Array[Vector2] = _ups(grid, a, lane, rooms)
	var ups: Array[Vector2] = _ups(grid, b, lane, rooms)
	for down: Vector2 in downs:
		for up: Vector2 in ups:
			if _clear(grid, Vector2(down.x, lane), Vector2(up.x, lane), rooms):
				return PackedVector2Array([down, Vector2(down.x, lane), Vector2(up.x, lane), up])
	return PackedVector2Array()


func _ups(grid: RoomGrid, rect: Rect2, lane: float, rooms: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var x: float = rect.position.x + 40.0
	while x < rect.end.x - 40.0:
		var floor_at := Vector2(x, rect.end.y - 120.0)
		if not grid.is_void(floor_at) and _clear(grid, floor_at, Vector2(x, lane), rooms):
			out.append(floor_at)
		x += 16.0
	return out


func _clear(grid: RoomGrid, start: Vector2, end: Vector2, rooms: int) -> bool:
	if not grid.walk_clear(start, end):
		return false
	var steps: int = maxi(ceili(start.distance_to(end) / 2.0), 1)
	var across: Vector2 = (end - start).normalized().orthogonal() * 8.0
	for i in steps + 1:
		var at: Vector2 = start.lerp(end, float(i) / float(steps))
		for side in [-1.0, 0.0, 1.0]:
			var point: Vector2 = at + across * side
			if (grid.cell_at(point) & (RoomGrid.BUILT_CELL | RoomGrid.MOUTH_CELL | RoomGrid.SOLID_MOST)) != 0 or grid.is_hole(point) or grid.place_at(point) >= rooms:
				return false
	return true


## The middle of the void tile holding `point` (`VoidTilesScript.TILE`).
func _tile_middle(point: Vector2) -> Vector2:
	return ((point / VoidTilesScript.TILE).floor() + Vector2(0.5, 0.5)) * VoidTilesScript.TILE
