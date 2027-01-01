extends "res://tests/support/screenshot.gd"
## The Outbreak card in the game: a bolt of frost at the burning foe in the middle of a crowd, with the card (upper row:
## the thaw strikes every foe near) and without (lower row: only those in its circle), frame by frame (`outbreak_crypt`;
## `outbreak_sand` with SHOTS_ROOM=sand).

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const ROOMS: Dictionary = {
	"crypt": preload("res://content/rooms/crypt/arena_01.tres"),
	"sand": preload("res://content/rooms/shore/shore_trial/shore_trial.tres"),
}
const FOE: EnemyBase = preload("res://content/enemies/tomb_cudgel/tomb_cudgel.tres")
## Frames after the hit of each picture.
const AT: Array[int] = [1, 5, 10, 18]
const HALF: Vector2i = Vector2i(104, 84)

var _flow: Node = null
var _wizard: Actor = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Combat", "Entities"]):
		return
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var room: String = OS.get_environment("SHOTS_ROOM")
	if not ROOMS.has(room):
		room = "crypt"
	_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), ROOMS[room], &"", RoomKind.FILL_NONE))
	if not _flow.call("start_run", 0) or not await wait_for(func() -> bool: return _flow.call("get_wizard", 0) != null, 600):
		fail("the room did not start")
		return
	await settle(120)
	(root.get_node("Hud") as CanvasLayer).visible = false
	_clear_room()
	_wizard = _flow.call("get_wizard", 0) as Actor
	_wizard.health.invincible = true
	if room == "sand":
		_wizard.set_place(Vector2(420.0, 225.0))
	# The trial room's own foes come in later: gone too.
	await settle(200)
	_clear_room()
	await settle(60)
	var pictures: Array[Image] = []
	for cards: Array[StringName] in [[&"outbreak", &"frost", &"bolt"] as Array[StringName], [&"frost", &"bolt"] as Array[StringName]]:
		pictures.append_array(await _row(cards))
	_strip(pictures, "outbreak_%s" % room)


func _clear_room() -> void:
	for body: Variant in (_flow.get("_enemies") as Array).duplicate():
		if is_instance_valid(body):
			(body as Node).queue_free()


func _row(cards: Array[StringName]) -> Array[Image]:
	var spells: Node = root.get_node("Spells")
	var from: Vector2 = Actor.place_of(_wizard)
	root.get_node("PlayerInput").call("send_virtual_aim", 0, Vector2.RIGHT)
	var foe: Actor = await _foe(FOE, from + Vector2(95.0, 0.0))
	var crowd: Array[Actor] = [foe]
	# A way in is left on the wizard's side.
	for n in [0, 1, 2, 3, 6, 7, 8]:
		crowd.append(await _foe(FOE, foe.place() + Vector2.from_angle(TAU * n / 9.0) * (50.0 if n % 2 == 0 else 74.0)))
	for body in crowd:
		body.health.max_health = 400.0
		body.health.reset(400.0)
		root.get_node("Combat").call("daze", body, 5.0)
	root.get_node("Combat").call("apply_status", _wizard.id, foe, &"burn", 5.0, 0.01)
	spells.call("install_staff", _wizard.id, 0, spells.call("compile_staff", cards, STAFF))
	await settle(30)
	var hit: Array[bool] = [false]
	foe.damaged.connect(func(_by: int, _amount: float, _element: StringName) -> void: hit[0] = true)
	spells.call("cast_staff", _wizard.id, 0, from + Vector2(14.0, -12.0), Vector2.RIGHT, 100.0)
	if not await wait_for(func() -> bool: return hit[0], 200):
		fail("the bolt did not hit")
	var pictures: Array[Image] = []
	var waited: int = 0
	for at in AT:
		await settle(at - waited)
		waited = at
		pictures.append(crop_round(await grab(), on_screen(from + Vector2(85.0, -10.0)), HALF))
	for body in crowd:
		if is_instance_valid(body):
			body.queue_free()
	await settle(90)
	return pictures


func _foe(data: EnemyBase, at: Vector2) -> Actor:
	var foe: Actor = RoomContents.make_body(data) as Actor
	_wizard.get_parent().add_child(foe)
	foe.set_place(at)
	await settle(2)
	return foe


func _strip(pictures: Array[Image], shot_name: String) -> void:
	var size: Vector2i = pictures[0].get_size()
	var columns: int = AT.size()
	var sheet := Image.create(size.x * columns, size.y * ceili(pictures.size() / float(columns)), false, Image.FORMAT_RGBA8)
	for n in pictures.size():
		pictures[n].convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(pictures[n], Rect2i(Vector2i.ZERO, size), Vector2i(size.x * (n % columns), size.y * (n / columns)))
	save(sheet, shot_name)
