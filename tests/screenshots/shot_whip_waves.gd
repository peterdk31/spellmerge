extends "res://tests/support/screenshot.gd"
## The Spiral card on a Whip (the owner, 2026-12-31, of the moving mockup "waves down a rope": "that is just how the whip
## should work with the spiral card") as frames: player 1 holds the button with six foes on both sides of its rope. Its
## rope pays out with the first wave, then waves run down it from the hand to its end, one after another with no seam,
## each throwing whom it passes to the side it moves to. Each picture is SHOWN frames, FRAME_STEP apart, in two columns:
## `whip_waves` as the two cards are, `whip_waves_fire` with fire and `whip_waves_plus_two` with +2 shots (three ropes).

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const IMP := preload("res://content/enemies/ember_imp/ember_imp.tres")
const HUSK := preload("res://content/enemies/bone_husk/bone_husk.tres")
const FRAME_STEP: int = 12
const SHOWN: int = 10
const COLUMNS: int = 2
## Where the wizard stands short of the wall to its right, and the foes from the wizard, in pixels.
const WIZARD_BACK: float = 230.0
const FOES: Array[Vector2] = [Vector2(92.0, -10.0), Vector2(104.0, -42.0), Vector2(118.0, 22.0), Vector2(142.0, -46.0), Vector2(150.0, 16.0), Vector2(160.0, -14.0)]
## The crop, half its size each way in the picture's pixels (two a world unit), and where it is from the wizard.
const HALF: Vector2i = Vector2i(224, 124)
const OFFSET: Vector2 = Vector2(84.0, -22.0)

var _wizard: Actor = null
var _spells: Node = null


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Projectiles"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	_spells = root.get_node("Spells")
	root.get_node("Feel").set("drive_engine", false)
	input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle(30)
	_wizard = flow.call("get_wizard", 0) as Actor
	if _wizard == null:
		fail("there is no wizard for player 1")
		return
	var from: Vector2 = _wizard.global_position
	var wall: Vector2 = (root.get_node("Projectiles").call("grid") as Object).call("clip_to_walls", from, from + Vector2.RIGHT * 600.0)
	var at: Vector2 = wall - Vector2(WIZARD_BACK, 0.0)
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	await _film(at, [&"spiral", &"whip"], "whip_waves")
	await _film(at, [&"fire", &"spiral", &"whip"], "whip_waves_fire")
	await _film(at, [&"plus_two", &"spiral", &"whip"], "whip_waves_plus_two")


## The button held with `cards` on the staff, from its first press.
func _film(at: Vector2, cards: Array[StringName], name: String) -> void:
	_clear_the_room()
	_spells.call("clear")
	Actor.set_place_of(_wizard, at)
	_spells.call("install_staff", _wizard.id, 3, _spells.call("compile_staff", cards, STAFF))
	# The camera follows the group: let it come round.
	await settle(40)
	Actor.set_place_of(_wizard, at)
	var foes: Array[Actor] = []
	for n in FOES.size():
		foes.append(_foe(IMP if n % 2 == 0 else HUSK, at + FOES[n]))
	var rows: int = ceili(float(SHOWN) / COLUMNS)
	var strip := Image.create(HALF.x * 2 * COLUMNS, HALF.y * 2 * rows, false, Image.FORMAT_RGBA8)
	for frame in FRAME_STEP * SHOWN:
		_spells.call("cast_staff", _wizard.id, 3, _wizard.muzzle_position(), Vector2.RIGHT, 100.0)
		if frame % FRAME_STEP != FRAME_STEP - 1:
			await process_frame
			continue
		var image: Image = await grab()
		image.convert(Image.FORMAT_RGBA8)
		var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
		var middle := Vector2i(on_screen(at + OFFSET) * scale_to_image)
		var corner: Vector2i = (middle - HALF).clamp(Vector2i.ZERO, image.get_size() - HALF * 2)
		var n: int = frame / FRAME_STEP
		strip.blit_rect(image, Rect2i(corner, HALF * 2), Vector2i(HALF.x * 2 * (n % COLUMNS), HALF.y * 2 * (n / COLUMNS)))
	save(strip, name)
	for foe in foes:
		if is_instance_valid(foe):
			foe.queue_free()


## A foe that stands where it is put, with no mind.
func _foe(data: EnemyBase, place: Vector2) -> Actor:
	var foe := data.scene.instantiate() as Actor
	foe.data = data
	var mind: Node = foe.get_node_or_null(^"AIController")
	if mind != null:
		mind.queue_free()
	root.add_child(foe)
	foe.set_place(place)
	return foe


## The room's own enemies gone, so the film shows only its own.
func _clear_the_room() -> void:
	for node: Node in root.find_children("*", "Actor", true, false):
		if node != _wizard and (node as Actor).data is EnemyBase:
			node.queue_free()
