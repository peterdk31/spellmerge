extends "res://tests/support/screenshot.gd"
## Screenshots of a fountain's pool (gameplay/feel/fountain_pool.gd; the owner's redesign of
## 2026-12-08): the crypt's Well of mending (content/rooms/crypt/crypt_fountain) east of the nave on
## the split test map (tests/support/biome_maps.gd), at play zoom, with a close-up of each: full
## (fountain_full, fountain_full_close), drawn on to about half (fountain_half, fountain_half_close)
## and drawn dry (fountain_dry, fountain_dry_close), each once its look has settled.

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const EAST: int = 2
## The pool's middle in the room (its `fountain` zone, content/rooms/crypt/crypt_fountain).
const POOL_MIDDLE := Vector2(224.0, 184.0)

var flow: Node
var rewards: Node
var wizard: Actor


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Rewards"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	flow = root.get_node("Flow")
	rewards = root.get_node("Rewards")
	var registry: Node = root.get_node("Registry")
	input.call("join", int(input.get("KEYBOARD")))
	var templates: Array[StringName] = [BiomeMaps.FIRST, BiomeMaps.MIDDLE, &"crypt_fountain"]
	var map: BiomeMap = BiomeMaps.split(registry, [0, 0, 0] as Array[int], templates, [&"fight", &"start", &"fountain"] as Array[StringName])
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	await settle()
	wizard = flow.call("get_wizard", 0) as Actor
	var room: Rect2 = flow.get(&"biome").call(&"room_rect", EAST)
	var middle: Vector2 = room.position + POOL_MIDDLE
	var beside: Vector2 = middle + Vector2(0.0, 60.0)
	Actor.set_place_of(wizard, beside)
	await settle(90)
	var most: float = float(rewards.call(&"pool_left", EAST))
	if most <= 0.0:
		fail("no pool in the fountain room")
		return
	await _shots(middle, "fountain_full")
	await _draw_to(middle, beside, most * 0.5)
	await _shots(middle, "fountain_half")
	await _draw_to(middle, beside, 0.0)
	await _shots(middle, "fountain_dry")


## The wizard stands in the pool, hurt, until it holds `left` or less, then steps out and the look settles.
func _draw_to(middle: Vector2, beside: Vector2, left: float) -> void:
	Actor.set_place_of(wizard, middle + Vector2(30.0, 0.0))
	for i in 1200:
		if float(rewards.call(&"pool_left", EAST)) <= left:
			break
		wizard.health.health = 1.0
		await settle(1)
	Actor.set_place_of(wizard, beside)
	wizard.health.health = wizard.health.max_health
	await settle(150)


func _shots(middle: Vector2, shot_name: String) -> void:
	var image: Image = await grab()
	save(image, shot_name)
	save_crop(image, on_screen(middle), shot_name + "_close", Vector2i(72, 56), 3)
