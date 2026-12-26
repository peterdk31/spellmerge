extends "res://tests/screenshots/shot_castle_rooms.gd"
## The castle's lit rooms (CS4b, docs/milestones/wizards-castle.md), each entered from its trial run: `<room>_players_4`
## with four players in it (the two fights with their foes), `<room>_one` with one, and what lives in them: `hand_1` to
## `hand_4`, his hand coming out for the spoon; `cat_1` and `cat_2`, its ear as something blows up, and `cat_3` the eye it opens for that; `cloth_1`, the cloth swinging.
##
## CASTLE=<part of a name> takes only those.

const RoomCreaturesScript := preload("res://gameplay/feel/room_creatures.gd")
const HandScript := preload("res://gameplay/feel/reaching_hand.gd")
const CatScript := preload("res://gameplay/feel/sleeping_cat.gd")

const STAND: Dictionary[StringName, Array] = {
	&"table_trial": [Vector2(440, 330), Vector2(620, 340), Vector2(330, 380), Vector2(730, 400)],
	&"library_trial": [Vector2(570, 340), Vector2(716, 300), Vector2(400, 380), Vector2(760, 440)],
	&"cupboard_trial": [Vector2(170, 280), Vector2(330, 240), Vector2(190, 340), Vector2(350, 300)],
	&"stairs_trial": [Vector2(256, 740), Vector2(230, 640), Vector2(300, 590), Vector2(390, 500)],
}
## Where one alone stands: as many pictures as places.
const ALONE: Dictionary[StringName, Array] = {
	&"table_trial": [Vector2(180, 380), Vector2(860, 350), Vector2(640, 440)],
	&"library_trial": [Vector2(170, 340), Vector2(600, 240), Vector2(352, 480)],
	&"cupboard_trial": [Vector2(256, 300), Vector2(300, 212)],
	&"stairs_trial": [Vector2(256, 880), Vector2(256, 600), Vector2(300, 280)],
}


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Hud"]):
		return
	_flow = root.get_node("Flow")
	for room: StringName in STAND:
		_room = room
		if _wants(_named("one")) and await _enter(1):
			for i in ALONE[room].size():
				await _shoot("%s_%d" % [_named("one"), i + 1], [ALONE[room][i]])
	await _hand()
	await _cat()
	await _cloth()
	# The party last: its four pads stay plugged in.
	for room: StringName in STAND:
		_room = room
		if _wants(_named("players_4")) and await _enter(4):
			await _shoot(_named("players_4"), STAND[room])


func _shoot(shot_name: String, places: Array) -> void:
	for foe: Node in _flow.get("_enemies") as Array:
		(foe as Actor).health.invincible = true
	for seat in places.size():
		_wizard(seat).set_place(places[seat] as Vector2)
	await settle(100)
	await shot(shot_name)


func _movers() -> Array:
	return (root.get_node("Feel").get("_room_creatures") as RoomCreaturesScript).movers()


## No foe left in the room.
func _empty() -> void:
	for body: Variant in (_flow.get("contents").bodies as Array).duplicate():
		if is_instance_valid(body) and body is Actor and (body as Actor).data is EnemyBase:
			(body as Actor).queue_free()


func _hand() -> void:
	_room = &"table_trial"
	if not _wants("hand") or not await _enter(1):
		return
	_empty()
	_wizard(0).set_place(Vector2(430, 370))
	var hand: HandScript = null
	for mover: RefCounted in _movers():
		hand = mover as HandScript if mover is HandScript else hand
	await settle(60)
	hand.set_off()
	for i in 4:
		await wait_for(func() -> bool: return hand.stop == [0, 1, 3, 4][i] and hand.get("_on_way") > 1.3, 1200)
		await shot("hand_%d" % (i + 1))


## The cloth as something heavy has landed: at its widest to one side.
func _cloth() -> void:
	_room = &"table_trial"
	if not _wants("cloth") or not await _enter(1):
		return
	_empty()
	_wizard(0).set_place(Vector2(480, 260))
	await settle(60)
	root.get_node("Feel").get("_spectacle").call("blast", Vector2(480, 240), 40.0, root.get_node("Feel").get("_clock"))
	await settle(24)
	await shot("cloth_1")


func _cat() -> void:
	_room = &"library_trial"
	if not _wants("cat") or not await _enter(1):
		return
	_empty()
	_wizard(0).set_place(Vector2(700, 230))
	await settle(120)
	await shot("cat_1")
	root.get_node("Feel").get("_spectacle").call("blast", Vector2(700, 240), 40.0, root.get_node("Feel").get("_clock"))
	await settle(6)
	await shot("cat_2")
	await settle(50)
	await shot("cat_3")
