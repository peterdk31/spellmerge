extends "res://tests/support/screenshot.gd"
## Screenshots of an unvisited room drawn dimmed (run loop RL10, the owner, 2026-12-02: "Yes, dimmed";
## foes, loot and secret rooms still hidden), on the split test map (the nave the start room, the
## antechamber west, the ossuary court east; tests/support/biome_maps.gd), played by the keyboard.
##
## Shots: the wizard on the nave's west bridge, the antechamber unvisited beside the lit nave, drawn
## a shade down Stone's ramp, an imp standing in it not drawn (unseen_dim, with a 4x crop over the
## room's edge, unseen_dim_crop); the dim frozen mid-way through its lift, the cells by the doorway
## lit, the far side still dim (unseen_lift_midway, its crop); the room lit (unseen_lifted, its crop);
## and on the same map with the antechamber a secret room not found, its bridge and the room the
## void, the court dimmed (unseen_secret_way, its crop).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const UnseenDarkScript := preload("res://gameplay/feel/unseen_dark.gd")
const WEST: int = 1


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Projectiles", "Tick"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var feel: Node = root.get_node("Feel")
	var registry: Node = root.get_node("Registry")
	input.call("join", int(input.get("KEYBOARD")))
	var map: BiomeMap = BiomeMaps.split(registry)
	if not flow.call("start_biome", 0, map, [RoomFight.new(), RoomFight.new(), RoomFight.new()] as Array[RoomFight]):
		fail("the biome did not start")
		return
	await settle()
	var wizard := flow.call("get_wizard", 0) as Node2D
	var grid := root.get_node("Projectiles").call("grid") as RoomGrid
	var west_mouth: Vector2 = BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.WEST)
	var edge: Vector2 = BiomeMaps.socket_point(registry, map, WEST, RoomSocket.Facing.EAST)
	var data: EnemyBase = registry.call("get_resource", &"enemies", &"ember_imp") as EnemyBase
	var imp := data.scene.instantiate() as Actor
	imp.data = data
	imp.position = grid.nearest_ground(edge + Vector2(-80.0, 0.0), 10.0)
	(flow.get("world") as Node2D).add_child(imp)
	Actor.set_place_of(wizard, west_mouth + Vector2(-40.0, 0.0))
	await settle(60)
	var dark := feel.call(&"unseen_dark") as UnseenDarkScript
	if not dark.is_dim(WEST) or dark.void_covers().has(grid.place_rect(WEST)):
		fail("the antechamber is not dimmed")
		return
	if imp.visible:
		fail("the imp in the dimmed antechamber is drawn")
		return
	var image: Image = await grab()
	save(image, "unseen_dim")
	save_crop(image, on_screen(edge + Vector2(-40.0, 0.0)), "unseen_dim_crop", Vector2i(80, 45))
	# Into the antechamber with Feel held, its dim stepped by hand to the middle of its lift.
	feel.process_mode = Node.PROCESS_MODE_DISABLED
	var door: Vector2 = edge + Vector2(-24.0, 0.0)
	Actor.set_place_of(wizard, door)
	await settle(4)
	var table: ActorsView = (feel.call(&"_actor_table") as Object).get(&"view") as ActorsView
	dark.step(0.0, grid, table)
	for i in 6:
		dark.advance()
	var far := Vector2(grid.place_rect(WEST).position.x + 4.0, grid.place_rect(WEST).get_center().y)
	if dark.dim_stage_at(WEST, door) != 0 or dark.dim_stage_at(WEST, far) == 0:
		fail("the lift is not mid-way (doorway %d, far side %d)" % [dark.dim_stage_at(WEST, door), dark.dim_stage_at(WEST, far)])
		return
	feel.call(&"step", 0.0)
	feel.call(&"step", 0.0)
	await settle(2)
	image = await grab()
	save(image, "unseen_lift_midway")
	save_crop(image, on_screen(door), "unseen_lift_midway_crop", Vector2i(80, 45))
	feel.process_mode = Node.PROCESS_MODE_INHERIT
	await settle(90)
	if dark.is_dim(WEST) or dark.lift_of(WEST) != dark.lift_at(WEST):
		fail("the antechamber is not lit")
		return
	image = await grab()
	save(image, "unseen_lifted")
	save_crop(image, on_screen(door), "unseen_lifted_crop", Vector2i(80, 45))
	# The antechamber a secret room not found: it and its bridge stay the void, the court dims.
	flow.call("stop_run")
	(root.get_node("Tick") as Object).call("begin_run")
	await settle(4)
	map = BiomeMaps.split(registry)
	map.room_kinds[WEST] = &"secret"
	if not flow.call("start_biome", 0, map, [RoomFight.new(), RoomFight.new(), RoomFight.new()] as Array[RoomFight]):
		fail("the second biome did not start")
		return
	await settle()
	wizard = flow.call("get_wizard", 0) as Node2D
	grid = root.get_node("Projectiles").call("grid") as RoomGrid
	Actor.set_place_of(wizard, west_mouth + Vector2(40.0, 0.0))
	await settle(60)
	if not dark.covers_whole(WEST) or not dark.void_covers().has(grid.place_rect(WEST)):
		fail("the secret antechamber is not the void")
		return
	image = await grab()
	save(image, "unseen_secret_way")
	save_crop(image, on_screen(west_mouth + Vector2(-40.0, 0.0)), "unseen_secret_way_crop", Vector2i(80, 45))
