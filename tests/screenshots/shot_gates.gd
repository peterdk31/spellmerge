extends "res://tests/support/screenshot.gd"
## Screenshots of a biome's gates (open-world OW4, docs/milestones/open-world.md, "A. Come back with
## the right build: gates"): the split test map (tests/support/biome_maps.gd: the nave the start room,
## the antechamber west, the ossuary court east), the antechamber a treasure room behind a key door and
## the court a treasure room behind a frost rock in its own mouth, its bridge shown (gates placed by hand), played by the keyboard.
##
## Shots: each gate shut, seen from the nave, its need mark over it dimmed (gates_key_shut,
## gates_rock_shut, each with a 4x crop); the same with the wizard holding a key and the frost card,
## each mark lit (gates_key_lit, gates_rock_lit, crops);
## the Y map open, each room's need mark over its symbol, dimmed while nobody holds a key or frost
## (gates_map_dim, crop gates_map_dim_crop); the wizard holding a key and the frost card, both marks lit
## (gates_map_lit, crop); both gates passed, the key door opened and the rock broken (gates_key_passed,
## gates_rock_passed, crops); the Y map with the marks gone (gates_map_passed, crop).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const WEST: int = 1
const EAST: int = 2

## Where the east treasure room's rock stands (its middle, world pixels).
var _rock_at: Vector2 = Vector2.ZERO


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Projectiles"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var events: EventBus = EventBus.of(root)
	input.call("join", int(input.get("KEYBOARD")))
	var map: BiomeMap = BiomeMaps.split(registry)
	map.room_kinds[WEST] = &"treasure"
	map.room_kinds[EAST] = &"treasure"
	map.clear_gates()
	map.set_gate(WEST, GateRule.GATE_KEY, GateRule.NEED_KEY)
	map.set_gate(EAST, GateRule.GATE_ROCK, &"frost")
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	await settle()
	var wizard := flow.call("get_wizard", 0) as Actor
	var locks: LockDoors = flow.get("locks") as LockDoors
	var west_door: Vector2 = BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.WEST)
	var east_door: Vector2 = BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.EAST)
	_rock_at = east_door
	for door in locks.doors():
		if locks.door_rooms[door] == EAST:
			_rock_at = locks.rock_of(door).get_center()
	await _at_doors(wizard, west_door, east_door, "shut")
	Actor.set_place_of(wizard, (west_door + east_door) * 0.5 + Vector2(0.0, 150.0))
	await settle(20)
	var feel: Node = root.get_node("Feel")
	var party_map: Node = feel.call("party_map")
	party_map.set("peek_after", 0.0)
	_hold_map(input, true)
	await settle(30)
	var image: Image = await grab()
	save(image, "gates_map_dim")
	save_crop(image, _map_middle(party_map), "gates_map_dim_crop", Vector2i(140, 64), 3)
	wizard.inventory.add(ItemStack.of(ItemKinds.KEY, KeyBase.ID, 1))
	wizard.inventory.add(ItemStack.of(ItemKinds.CARD, &"frost", 1))
	await settle(30)
	image = await grab()
	save(image, "gates_map_lit")
	save_crop(image, _map_middle(party_map), "gates_map_lit_crop", Vector2i(140, 64), 3)
	_hold_map(input, false)
	await settle(10)
	await _at_doors(wizard, west_door, east_door, "lit")
	locks.open(WEST, root.get_node("Projectiles").call(&"grid") as RoomGrid)
	for door in locks.doors():
		if locks.door_rooms[door] == EAST:
			events.floor_touched.emit(wizard.id, &"frost", locks.rock_of(door).get_center(), 8.0, 0)
	await settle(40)
	if not (flow.get("passed_gates") as Gates).is_passed(WEST) or not (flow.get("passed_gates") as Gates).is_passed(EAST):
		fail("both gates were not passed")
		return
	await _at_doors(wizard, west_door, east_door, "passed")
	Actor.set_place_of(wizard, (west_door + east_door) * 0.5 + Vector2(0.0, 150.0))
	await settle(20)
	_hold_map(input, true)
	await settle(30)
	image = await grab()
	save(image, "gates_map_passed")
	save_crop(image, _map_middle(party_map), "gates_map_passed_crop", Vector2i(140, 64), 3)


## The wizard by the key door, then by the rock: each shot whole (gates_key_<how>, gates_rock_<how>)
## and cropped round its door (4x).
func _at_doors(wizard: Actor, west_door: Vector2, east_door: Vector2, how: String) -> void:
	# Holding a key, the wizard stands off the door (by it, a key opens it).
	Actor.set_place_of(wizard, west_door + (Vector2(-36.0, 90.0) if how == "lit" else Vector2(-36.0, 0.0)))
	await settle(30)
	var image: Image = await grab()
	save(image, "gates_key_%s" % how)
	save_crop(image, on_screen(west_door + Vector2(-64.0, 0.0)), "gates_key_%s_crop" % how, Vector2i(48, 40))
	Actor.set_place_of(wizard, east_door + Vector2(-96.0, 24.0))
	await settle(30)
	image = await grab()
	save(image, "gates_rock_%s" % how)
	# The treasure room's rock stands in its own mouth, at the end of its shown bridge.
	save_crop(image, on_screen(_rock_at), "gates_rock_%s_crop" % how, Vector2i(48, 40))


func _hold_map(input: Node, down: bool) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = KEY_M
	press.pressed = down
	input.call("handle_event", press)


## The middle of seat 0's open map frame, on the screen.
func _map_middle(party_map: Node) -> Vector2:
	var frame: Rect2i = party_map.call(&"frame_of", 0)
	var by: float = (party_map as CanvasLayer).transform.get_scale().x
	return Vector2(frame.get_center()) * by
