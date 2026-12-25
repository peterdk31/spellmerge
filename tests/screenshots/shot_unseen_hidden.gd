extends "res://tests/support/screenshot.gd"
## Screenshots of unvisited rooms holding foes and pickups (the owner, 2026-11-21, on #899: what
## stands in an unvisited room is hidden one by one, no cover over it; since run loop RL10 the room
## itself is drawn dimmed, what stands and lies there still hidden), on the split test map (the nave
## the start room, the antechamber west, the ossuary court east; tests/support/biome_maps.gd), played
## by the keyboard. Three imps, a card and a coin stand in the antechamber by its mouth, an imp in the
## court.
##
## Shots: the wizard on the nave's west bridge, the antechamber unvisited with all of it in it: only
## its dimmed room shows (unseen_hidden, a 4x crop over the room's edge, unseen_hidden_crop; it fails
## when a foe there is drawn); the wizard on the bridge's end inside the antechamber's rectangle, not
## yet in it, drawn dimmed with its lip (unseen_hidden_wizard, its crop); frozen mid-way through its
## lift, the foes and the pickups coming in under the lifting dim (unseen_hidden_reveal, its crop);
## and the room lit (unseen_hidden_revealed, its crop).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const UnseenDarkScript := preload("res://gameplay/feel/unseen_dark.gd")
const WEST: int = 1
const EAST: int = 2


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Projectiles", "Items", "Rewards"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var feel: Node = root.get_node("Feel")
	var registry: Node = root.get_node("Registry")
	input.call("join", int(input.get("KEYBOARD")))
	var map: BiomeMap = BiomeMaps.split(registry)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	await settle()
	var wizard := flow.call("get_wizard", 0) as Node2D
	var grid := root.get_node("Projectiles").call("grid") as RoomGrid
	var west_mouth: Vector2 = BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.WEST)
	var edge: Vector2 = BiomeMaps.socket_point(registry, map, WEST, RoomSocket.Facing.EAST)
	var world := flow.get("world") as Node2D
	var imp: EnemyBase = registry.call("get_resource", &"enemies", &"ember_imp") as EnemyBase
	var foes: Array[Actor] = []
	for i in 3:
		foes.append(_stand(world, imp, grid.nearest_ground(edge + Vector2(-60.0 - 30.0 * i, -20.0 + 20.0 * i), 10.0)))
	_stand(world, imp, grid.nearest_ground(grid.place_rect(EAST).get_center(), 10.0))
	root.get_node("Items").call("lay", ItemStack.card(&"heavy"), grid.nearest_ground(edge + Vector2(-50.0, 30.0), 6.0))
	root.get_node("Rewards").call("lay_coin", grid.nearest_ground(edge + Vector2(-70.0, 40.0), 6.0))
	# On the nave's west bridge, by the antechamber's mouth.
	Actor.set_place_of(wizard, west_mouth + Vector2(-40.0, 0.0))
	await settle(120)
	var dark := feel.call(&"unseen_dark") as UnseenDarkScript
	var image: Image = await grab()
	for foe in foes:
		if foe.visible:
			save(image, "unseen_hidden_failed")
			fail("a foe in the dimmed antechamber is drawn")
			return
	save(image, "unseen_hidden")
	save_crop(image, on_screen(edge + Vector2(-40.0, 0.0)), "unseen_hidden_crop", Vector2i(80, 45))
	# The wizard on the bridge's end inside the antechamber's rectangle (the bridge's place, the room
	# not entered): drawn, dimmed with the room's lip (RL10).
	var bridge_end: Rect2 = grid.place_rect(WEST).intersection(grid.place_rect(map.rooms()))
	Actor.set_place_of(wizard, grid.nearest_ground(bridge_end.get_center(), 4.0))
	await settle(10)
	if not dark.is_dim(WEST):
		fail("the antechamber was entered from the bridge's end")
		return
	image = await grab()
	save(image, "unseen_hidden_wizard")
	save_crop(image, on_screen(bridge_end.get_center()), "unseen_hidden_wizard_crop", Vector2i(80, 45))
	Actor.set_place_of(wizard, west_mouth + Vector2(-40.0, 0.0))
	await settle(10)
	# Into the antechamber with Feel held, its dim stepped by hand to the middle of its lift.
	feel.process_mode = Node.PROCESS_MODE_DISABLED
	Actor.set_place_of(wizard, edge + Vector2(-24.0, 0.0))
	await settle(4)
	var table: ActorsView = (feel.call(&"_actor_table") as Object).get(&"view") as ActorsView
	dark.step(0.0, grid, table)
	Actor.set_place_of(wizard, west_mouth + Vector2(-40.0, 0.0))
	dark.advance()
	dark.advance()
	if dark.is_dim(WEST) or dark.lift_of(WEST) >= dark.lift_at(WEST):
		fail("the antechamber's dim is not lifting")
		return
	# Feel's frame by hand, twice and with no time (the lift stays), so what stands there is shown as
	# the lift has begun.
	feel.call(&"step", 0.0)
	feel.call(&"step", 0.0)
	await settle(2)
	image = await grab()
	save(image, "unseen_hidden_reveal")
	save_crop(image, on_screen(edge + Vector2(-40.0, 0.0)), "unseen_hidden_reveal_crop", Vector2i(80, 45))
	feel.process_mode = Node.PROCESS_MODE_INHERIT
	await settle(60)
	if dark.lift_of(WEST) != dark.lift_at(WEST):
		fail("the antechamber is not lit")
		return
	image = await grab()
	save(image, "unseen_hidden_revealed")
	save_crop(image, on_screen(edge + Vector2(-40.0, 0.0)), "unseen_hidden_revealed_crop", Vector2i(80, 45))


func _stand(world: Node2D, data: EnemyBase, at: Vector2) -> Actor:
	var enemy := data.scene.instantiate() as Actor
	enemy.data = data
	enemy.position = at
	world.add_child(enemy)
	return enemy

