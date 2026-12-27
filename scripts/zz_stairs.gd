extends "res://tests/screenshots/shot_whole_castle.gd"
## Scratch: the way over the roof in the whole castle, a wizard and foes on it.
func take() -> void:
	_flow = root.get_node("Flow")
	SessionRules.machine().boss_intros = 0
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	seed(5)
	_flow.set("run_id_to_play", RUN)
	_flow.call("start_run", 0)
	await settle(60)
	var biome := _flow.get("biome") as BiomeWorld
	var life := _flow.get("life") as RoomLife
	var last: int = biome.map.room_templates.find(&"wizards_room")
	for room in biome.map.rooms():
		if room != last:
			life.set_flag(room, RoomLife.ENTERED, true)
			life.set_flag(room, RoomLife.CLEARED, true)
		(_flow.get("party_map") as PartyMap).seen[room] = PartyMap.ENTERED
	_flow.call("_tell_seen", false)
	_flow.call("_follow_joins")
	(root.get_node("Hud") as CanvasLayer).visible = false
	var roof: int = biome.map.room_templates.find(&"castle_roof")
	for bridge in biome.map.bridges():
		var r: Rect2 = biome.bridge_rect(bridge)
		if r.size != Vector2(128, 256) or (biome.map.end_room(bridge, 0) != roof and biome.map.end_room(bridge, 1) != roof):
			continue
		print("WAY ", biome.map.bridge_templates[bridge], " ", r, " roof ", biome.room_rect(roof))
		var wizard := _flow.call("get_wizard", 0) as Actor
		wizard.health.invincible = true
		wizard.set_place(r.position + Vector2(64, 74))
		await settle(60)
		for spot: Array in [[&"latchkey", Vector2(44, 82)], [&"torch", Vector2(78, 88)]]:
			var data := (_flow.call("_enemy_data_of", spot[0]) as EnemyBase).duplicate() as EnemyBase
			data.max_health = 100000.0
			_flow.call("_stand_enemy", wizard.get_parent(), data, r.position + spot[1])
		await settle(4)
		wizard.set_place(r.position + Vector2(62, 74))
		await settle(30)
		print("AT ", wizard.global_position - r.position)
		for n in biome.map.rooms():
			if biome.room_rect(n).intersects(r):
				print("OVER ", biome.map.room_templates[n], biome.room_rect(n))
		await shot("roof_way")
		wizard.set_place(r.position + Vector2(64, 400))
		await settle(80)
		await shot("stairs_wall")
