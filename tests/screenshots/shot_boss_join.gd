extends "res://tests/support/screenshot.gd"
## The way on out of a boss's room (the owner, 2026-12-15: "The barred doorway should be in the boss
## room"): a world of two crypt biomes (tests/support/world_walk.gd, seed SEED), whose main join leaves
## the start biome's boss room (gameplay/run/README.md, "The world map"), walked up to that room.
##
## Shots: `boss_join_barred`, the wizard in the boss room by its onward doorway, the Old Broom fought,
## the doorway barred while it lives; `boss_join_open`, the boss down (its room cleared), the doorway
## open; `boss_join_map`, the party's map (M) showing the join off the boss room.

const SEED: int = 1
const WorldWalk := preload("res://tests/support/world_walk.gd")
## How far from the boss room's mouth the wizard stands on the join, and inside the room.
const OUT: float = 72.0
## The start biome's boss.
const BOSS: StringName = &"old_broom"


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Feel", "Tick"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	input.call("join", int(input.get("KEYBOARD")))
	var walk := WorldWalk.new(root)
	var whole: BiomeMap = WorldWalk.world_of(root.get_node("Registry"), SEED).combined()
	var fight := RoomFight.new()
	fight.enemies = [BOSS] as Array[StringName]
	fight.scale = 1.0
	fight.level = 1.0
	walk.fights_of[whole.room_kinds.find(&"boss")] = fight
	if not walk.start(SEED):
		fail("no world for seed %d" % SEED)
		return
	var flow: Node = root.get_node("Flow")
	var biome := flow.get(&"biome") as BiomeWorld
	var map: BiomeMap = walk.map
	var boss: int = walk.boss_room(0)
	var join: int = walk.main_join()
	var boss_end: int = 0 if map.end_room(join, 0) == boss else 1
	if map.end_room(join, boss_end) != boss:
		fail("the main join does not leave the start biome's boss room")
		return
	var boss_rect: Rect2 = biome.room_rect(boss)
	# The walk up to the boss room's door (the rooms on the way entered, for the map).
	for at in walk.places.size():
		if boss_rect.grow(-8.0).has_point(walk.places[at]):
			break
		walk.play(at)
	var wizard := flow.call(&"get_wizard", 0) as Actor
	var mouth: Vector2 = biome.mouth_rect(join, boss_end).get_center()
	var out_way: Vector2 = (mouth - boss_rect.get_center())
	out_way = Vector2(signf(out_way.x), 0.0) if absf(out_way.x) / boss_rect.size.x > absf(out_way.y) / boss_rect.size.y else Vector2(0.0, signf(out_way.y))
	wizard.set_local_place(mouth - out_way * OUT)
	await settle(40)
	if not (flow.get(&"life") as RoomLife).has(boss, RoomLife.STARTED):
		fail("the boss's fight did not start")
		return
	var grid: RoomGrid = (flow.get(&"projectiles") as Object).call(&"grid")
	if not grid.is_shut_mouth(mouth):
		fail("the onward doorway is not barred before the boss falls")
		return
	await shot("boss_join_barred")
	for enemy: Node in (flow.get(&"_enemies") as Array).duplicate():
		var body := enemy as Actor
		if body != null and body.room == boss:
			body.health.take(body.health.health + 10000.0)
	await settle(120)
	if grid.is_shut_mouth(mouth):
		fail("the onward doorway is still barred after the boss fell")
		return
	await shot("boss_join_open")
	var press := InputEventKey.new()
	press.physical_keycode = KEY_M
	press.pressed = true
	input.call("handle_event", press)
	await shot("boss_join_map")
