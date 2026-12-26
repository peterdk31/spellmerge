extends "res://tests/support/screenshot.gd"
## The Second Chance card in the game: a wizard's bolt fells a foe, which gets up as a ghost, fights another and
## leaves. A strip of crops by moment, left to right and top to bottom, on a dark floor
## (`second_chance_crypt`, `_graveyard`) and on the bright sand (`second_chance_sand`); `<room>_kinds`: ghosts of
## several kinds of foe standing beside the living ones; `<room>_fight`: two ghosts among eight foes at play size.
##
## SHOTS_SEATS=1: in place of those, `<room>_seats`, a ghost of each of four players' in their colours.
## SHOTS_ROOM=crypt, graveyard or sand: that one alone.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const ROOMS: Dictionary = {
	"crypt": preload("res://content/rooms/crypt/arena_01.tres"),
	"graveyard": preload("res://content/rooms/graveyard/grave_open/grave_open.tres"),
	"sand": preload("res://content/rooms/shore/shore_trial/shore_trial.tres"),
}
const KINDS: Array[EnemyBase] = [
	preload("res://content/enemies/ember_imp/ember_imp.tres"), preload("res://content/enemies/paddle/paddle.tres"),
	preload("res://content/enemies/tomb_cudgel/tomb_cudgel.tres"), preload("res://content/enemies/bone_husk/bone_husk.tres"),
]
## The one that dies and the one it fights.
const FALLEN: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")
const FOE: EnemyBase = preload("res://content/enemies/tomb_cudgel/tomb_cudgel.tres")
## Frames after the kill of each picture (the last ones after the ghost starts to leave).
const AT: Array[int] = [0, 10, 20, 32, 42, 54, 74, 130]
const LEAVING: Array[int] = [8, 22, 36, 50]
const COLUMNS: int = 4
const HALF: Vector2i = Vector2i(100, 64)

var _flow: Node = null
var _wizard: Actor = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Combat", "Entities"]):
		return
	_flow = root.get_node("Flow")
	for seat in _party():
		root.get_node("PlayerInput").call("add_virtual_device", seat)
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
	if _party() > 1:
		await _seats(room)
		return
	await _story(room)
	await _kinds(room)
	await _fight(room)


## How many play: one, or four for the picture of their colours.
func _party() -> int:
	return 4 if OS.get_environment("SHOTS_SEATS") != "" else 1


func _clear_room() -> void:
	for body: Variant in (_flow.get("_enemies") as Array).duplicate():
		if is_instance_valid(body):
			(body as Node).queue_free()


func _story(room: String) -> void:
	var spells: Node = root.get_node("Spells")
	var from: Vector2 = Actor.place_of(_wizard)
	root.get_node("PlayerInput").call("send_virtual_aim", 0, Vector2.RIGHT)
	var fallen: Actor = await _foe(FALLEN, from + Vector2(70.0, 0.0))
	root.get_node("Combat").call("daze", fallen, 5.0)
	fallen.health.reset(1.0)
	var foe: Actor = await _foe(FOE, from + Vector2(170.0, 10.0))
	foe.health.invincible = true
	root.get_node("Combat").call("daze", foe, 2.5)
	var cards: Array[StringName] = [&"second_chance", &"bolt"]
	spells.call("install_staff", _wizard.id, 0, spells.call("compile_staff", cards, STAFF))
	spells.call("cast_staff", _wizard.id, 0, from + Vector2(14.0, -12.0), Vector2.RIGHT, 100.0)
	var key: int = fallen.get_instance_id()
	if not await wait_for(func() -> bool: return not is_instance_id_valid(key) or (instance_from_id(key) as Actor).is_dying(), 200):
		fail("the foe did not die")
		return
	var pictures: Array[Image] = []
	var middle: Vector2 = from + Vector2(80.0, -10.0)
	var waited: int = 0
	for at in AT:
		await settle(at - waited)
		waited = at
		pictures.append(crop_round(await grab(), on_screen(middle), HALF))
	var ghosts: Array[Actor] = root.get_node("Entities").call("ghosts_of", _wizard.id)
	if ghosts.is_empty():
		fail("no ghost stands")
		return
	ghosts[0].ghost.left = 0.0
	waited = 0
	for at in LEAVING:
		await settle(at - waited)
		waited = at
		pictures.append(crop_round(await grab(), on_screen(middle), HALF))
	foe.queue_free()
	_strip(pictures, "second_chance_%s" % room)


## Ghosts of several foes in the upper row, two at a time as a wizard may have, the living ones under them.
func _kinds(room: String) -> void:
	var entities: Node = root.get_node("Entities")
	var from: Vector2 = Actor.place_of(_wizard)
	var pictures: Array[Image] = []
	for n in range(0, KINDS.size(), 2):
		entities.call("clear")
		await settle(4)
		var alive: Array[Actor] = []
		for k in 2:
			var fallen: Actor = await _foe(KINDS[n + k], from + Vector2(50.0 + 60.0 * k, -30.0))
			(root.get_node("Events").get("bus") as Object).emit_signal(&"ghost_requested", _wizard.id, fallen, fallen.place(), 30.0)
			fallen.queue_free()
			alive.append(await _foe(KINDS[n + k], from + Vector2(50.0 + 60.0 * k, 30.0)))
			root.get_node("Combat").call("daze", alive[-1], 5.0)
		await settle(70)
		pictures.append(crop_round(await grab(), on_screen(from + Vector2(80.0, -10.0)), HALF))
		for body in alive:
			body.queue_free()
	_strip(pictures, "second_chance_%s_kinds" % room)


## A ghost of each of four players' side by side, the same foe, at play size and in their own colours.
func _seats(room: String) -> void:
	var from: Vector2 = Actor.place_of(_wizard)
	for seat in 4:
		var fallen: Actor = await _foe(FALLEN, from + Vector2(-75.0 + 50.0 * seat, -50.0))
		(root.get_node("Events").get("bus") as Object).emit_signal(&"ghost_requested", (_flow.call("get_wizard", seat) as Actor).id, fallen, fallen.place(), 30.0)
		fallen.queue_free()
	await settle(85)
	save(crop_round(await grab(), on_screen(from + Vector2(0.0, -40.0)), Vector2i(160, 90)), "second_chance_%s_seats" % room)


## Two ghosts and their wizard in a fight with eight foes, the whole picture, at a few moments.
func _fight(room: String) -> void:
	var entities: Node = root.get_node("Entities")
	entities.call("clear")
	_clear_room()
	var from: Vector2 = Actor.place_of(_wizard)
	for n in 2:
		var fallen: Actor = await _foe(KINDS[n * 2], from + Vector2(60.0, -30.0 + 60.0 * n))
		(root.get_node("Events").get("bus") as Object).emit_signal(&"ghost_requested", _wizard.id, fallen, fallen.place(), 30.0)
		fallen.queue_free()
	for n in 8:
		var foe: Actor = await _foe(KINDS[n % KINDS.size()], from + Vector2(130.0, 0.0) + Vector2.from_angle(TAU * n / 8.0) * Vector2(80.0, 70.0))
		foe.health.max_health = 500.0
		foe.health.reset(500.0)
	for ghost: Actor in entities.call("ghosts_of", _wizard.id):
		ghost.health.max_health = 500.0
		ghost.health.reset(500.0)
	for n in 3:
		await settle(110 if n == 0 else 40)
		save(await grab(), "second_chance_%s_fight%d" % [room, n])


func _foe(data: EnemyBase, at: Vector2) -> Actor:
	var foe: Actor = RoomContents.make_body(data) as Actor
	_wizard.get_parent().add_child(foe)
	foe.set_place(at)
	await settle(2)
	return foe


func _strip(pictures: Array[Image], shot_name: String) -> void:
	var size: Vector2i = pictures[0].get_size()
	var columns: int = mini(COLUMNS, pictures.size())
	var sheet := Image.create(size.x * columns, size.y * ceili(pictures.size() / float(columns)), false, Image.FORMAT_RGBA8)
	for n in pictures.size():
		pictures[n].convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(pictures[n], Rect2i(Vector2i.ZERO, size), Vector2i(size.x * (n % columns), size.y * (n / columns)))
	save(sheet, shot_name)
