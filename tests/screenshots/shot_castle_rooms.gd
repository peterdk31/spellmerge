extends "res://tests/support/screenshot.gd"
## The castle's dark fight rooms (CS2, CS4a, docs/milestones/wizards-castle.md), each entered from its trial run:
##
## - `<room>_black`: as the party comes in, the candle by the door lit and no other; `<room>_few`: a fight with a few candles lit;
##   `<room>_half`: with every other one;
##   `<room>_all`: with all; `<room>_players_4`: four players in it, all lit;
## - `post_wall` and `post_letter`: the wall of parcels, and a letter on its way down the slide; `post_own_place`: a player on the straw place like its staff;
## - `walk_1` to `walk_8`: the wizard going by, from the first of his steps.
##
## CASTLE=<part of a name> takes only those.

const PasserScript := preload("res://gameplay/feel/passer.gd")
const FOREVER: float = 1.0e9
const PLACES: Dictionary[StringName, Array] = {
	&"corridor_trial": [Vector2(590, 276), Vector2(420, 330), Vector2(700, 300), Vector2(840, 320)],
	&"kitchen_trial": [Vector2(420, 276), Vector2(500, 300), Vector2(300, 420), Vector2(660, 420)],
	&"wax_trial": [Vector2(640, 366), Vector2(520, 380), Vector2(400, 350), Vector2(700, 440)],
	&"post_trial": [Vector2(560, 330), Vector2(500, 460), Vector2(400, 330), Vector2(620, 430)],
}
## The candles lit first, by their order in the room.
const FEW: Dictionary[StringName, Array] = {&"corridor_trial": [2, 5], &"kitchen_trial": [1], &"wax_trial": [2], &"post_trial": [3]}

var _flow: Node = null
var _room: StringName = &""
var _wanted: String = OS.get_environment("CASTLE")


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Hud"]):
		return
	_flow = root.get_node("Flow")
	for room: StringName in PLACES:
		_room = room
		await _alone()
		await _party()


## `frames` of the game, only the last few drawn (nothing saved needs the others; it needs --fixed-fps, and what it
## shows may hold no GPU particles).
func _wait(frames: int) -> void:
	RenderingServer.render_loop_enabled = false
	await settle(maxi(frames - 5, 0))
	RenderingServer.render_loop_enabled = true
	await settle(5)


func _wants(shot_name: String) -> bool:
	return _wanted.is_empty() or shot_name.contains(_wanted)


func _named(what: String) -> String:
	return "%s_%s" % [String(_room).trim_suffix("_trial"), what]


func _enter(players: int) -> bool:
	_flow.call("stop_run")
	for seat in players:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	EventBus.of(root).hub_requested.emit(0)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", players - 1) != null, 300):
		fail("the hub did not start")
		return false
	await _wait(30)
	EventBus.of(root).apply_command(&"dev_run_requested", [0, _room])
	if not await wait_for(func() -> bool: return _is_in(), 900):
		fail("%s did not start" % _room)
		return false
	await _wait(150)
	for seat in players:
		_wizard(seat).health.invincible = true
	return true


func _is_in() -> bool:
	return _flow.get("mode") == &"run" and _flow.get("biome") != null and String(_flow.get("biome").map.room_templates[0]) == "castle_" + String(_room).trim_suffix("_trial") and _wizard(0) != null


func _wizard(seat: int) -> Actor:
	return _flow.call("get_wizard", seat) as Actor


## The foes in the room: its layout's, and those its fight brought in.
func _foes() -> Array[Actor]:
	var found: Array[Actor] = []
	for body: Variant in (_flow.get("contents").bodies as Array) + (_flow.get("_enemies") as Array):
		if is_instance_valid(body) and body is Actor and (body as Actor).data is EnemyBase:
			found.append(body as Actor)
	return found


func _alone() -> void:
	var names: Array[String] = [_named("black"), _named("few"), _named("half"), _named("all"), "walk", "post_wall", "post_letter", "post_own_place"]
	if not names.any(_wants) or not await _enter(1):
		return
	if _wants(_named("black")):
		await shot(_named("black"))
	for foe: Actor in _foes():
		foe.health.invincible = true
	_wizard(0).set_place(PLACES[_room][0] as Vector2)
	if _wants(_named("few")):
		_light(PackedInt32Array(FEW[_room]))
		await _wait(150)
		await shot(_named("few"))
	if _wants(_named("half")):
		_light(PackedInt32Array(range(0, 12, 2)))
		await _wait(150)
		await shot(_named("half"))
	_light([])
	await _wait(120)
	if _wants(_named("all")):
		await shot(_named("all"))
	for foe: Actor in _foes():
		foe.queue_free()
	await _wait(200)
	if _room == &"corridor_trial" and _wants("walk"):
		await _walk()
	if _room == &"post_trial" and (_wants("post_wall") or _wants("post_letter") or _wants("post_own_place")):
		await _post()


func _post() -> void:
	_wizard(0).set_place(Vector2(330, 230))
	await _wait(60)
	await shot("post_wall")
	_wizard(0).set_place(Vector2(470 - 109.5, 372))
	await _wait(18)
	save(await grab(), "post_own_place")
	_wizard(0).set_place(Vector2(700, 290))
	await _wait(30)
	var letter := root.find_child("Letter", true, false) as Node2D
	if letter == null:
		fail("no letter comes")
		return
	await wait_for(func() -> bool: return letter.modulate.a > 0.9 and letter.position.y > 60.0 and letter.position.y < 130.0, 1400)
	await shot("post_letter")


func _walk() -> void:
	var passers: Array = root.get_node("Feel").get("_passers").call("standing")
	if passers.is_empty():
		fail("he does not stand behind the arches")
		return
	var him := passers[0] as PasserScript
	_wizard(0).set_place(Vector2(640, 216))
	_light(PackedInt32Array([2]))
	await _wait(120)
	him.passing.set_off(-1.0)
	var at: PackedFloat32Array = [1390.0, 900.0, 800.0, 740.0, 650.0, 560.0, 470.0, 400.0]
	for i in at.size():
		await wait_for(func() -> bool: return him.passing.along <= at[i], 3000)
		await shot("walk_%d" % (i + 1))


func _party() -> void:
	if not _wants(_named("players_4")) or not await _enter(4):
		return
	_light([])
	for foe: Actor in _foes():
		foe.health.invincible = true
	for seat in 4:
		_wizard(seat).set_place(PLACES[_room][seat] as Vector2)
	await _wait(120)
	await shot(_named("players_4"))


## The candles of these places in the room lit (none named: all), the others out.
func _light(which: PackedInt32Array) -> void:
	var n: int = 0
	for body: Variant in _flow.get("contents").bodies:
		if is_instance_valid(body) and body is Actor and (body as Actor).prop != null and (body as Actor).prop.states != null and (body as Actor).prop.states.on_entry == &"lit":
			(body as Actor).state_triggers.enter(&"lit" if which.is_empty() or which.has(n) else &"unlit")
			n += 1
