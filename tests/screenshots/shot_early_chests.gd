extends "res://tests/support/screenshot.gd"
## Screenshots of a new run's early finds (docs/milestones/first-playthrough.md, "What there is to find"): the first place's
## fight for a relic just won, its chest and the early chest of cards beside it, a pair a player. `SHOTS_PLAYERS=4`, say: that
## many wizards (1 by default). With one, also the line that says what a save got back (`paid_back`).

const HandMade := preload("res://tests/support/hand_made_chambers.gd")
const ROOM: int = 1
## Between two wizards beside the chests, and how far below the first chests they stand.
const APART: float = 40.0
const BELOW: float = 110.0


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Run", "Events"]):
		return
	settle_frames = 30
	var players: int = maxi(OS.get_environment("SHOTS_PLAYERS").to_int(), 1)
	for seat in players:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	var flow: Node = root.get_node("Flow")
	var map: ChamberMap = HandMade.made(
		[&"crypt_start", &"arena_05", &"arena_01", &"arena_06"] as Array[StringName],
		[&"start", &"chamber_relic", &"chamber_cards", &"chamber_fire"] as Array[StringName],
		[Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 3)] as Array[Vector2i])
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.of([&"splinter", &"splinter"] as Array[StringName]) if room == ROOM else RoomFight.new())
	flow.set("run_id_to_play", &"chambers")
	if not flow.call("start_biome", 0, map, fights):
		fail("the chamber run did not start: %s" % [HandMade.problems(root.get_node("Registry"), map)])
		return
	await settle()
	var doors: ChamberDoors = flow.get("chamber_doors") as ChamberDoors
	for seat in players:
		(flow.call("get_wizard", seat) as Actor).set_place(doors.zone_of(0).get_center())
	if not await wait_for(func() -> bool: return doors.room == ROOM, 300):
		fail("the party did not come to the fight")
		return
	await settle(60)
	for _i in 60:
		if (flow.get("life") as RoomLife).has(ROOM, RoomLife.CLEARED):
			break
		for enemy: Node in (flow.get("_enemies") as Array).duplicate():
			var body := enemy as Actor
			if body != null and is_instance_valid(body) and not body.is_dying():
				body.health.empty(0)
		await settle(10)
	var spots: PackedVector2Array = flow.call("_reward_spots", ROOM)
	_stand(flow, players, (spots[0] + spots[players - 1]) * 0.5 + Vector2(0.0, BELOW))
	await settle(150)
	await shot("early_chests_%d" % players)
	if players == 1:
		root.get_node("Hud").get("_save_keeper").emit_signal("paid_back", 14)
		await settle(30)
		await shot("paid_back")
	flow.call("stop_run")
	await settle(4)


func _stand(flow: Node, players: int, at: Vector2) -> void:
	for seat in players:
		(flow.call("get_wizard", seat) as Actor).set_place(at + Vector2(float(seat) * APART - APART * 0.5 * float(players - 1), 0.0))
