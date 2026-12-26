extends "res://tests/support/screenshot.gd"
## How well shots read on bright ground (docs/milestones/third-place.md, "Bright sand"): every element's
## bolts, beam and slam, on the crypt's floor, dry sand (a dune's pale ripples), damp sand, the sea and moss, the gardens' raked gravel and lawn, on the sand
## with the ground's glare handed to the shots' looks and without it.
##
## Prints `CONTRAST: <ground> <element> <shot>` with how far the shot's pixels are from the bare ground's
## (OKLab distance): the mean over the tenth farthest, and how much of it there is (the sum over the
## picture). Saves `contrast_<shot>`: a row an element, the crypt, dry sand without and with, damp sand, the sea, moss, gravel, lawn.

const TRIAL: RoomBase = preload("res://content/rooms/shore/shore_trial/shore_trial.tres")
const GARDENS: RoomBase = preload("res://content/rooms/gardens/gardens_crossing/gardens_crossing.tres")
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DUMMY: EnemyBase = preload("res://content/enemies/shooting_dummy/shooting_dummy.tres")
const ELEMENTS: Array[StringName] = [&"", &"fire", &"frost", &"lightning", &"storm", &"void", &"mend", &"water", &"oil"]
const SHOTS: Array[StringName] = [&"bolt", &"beam", &"hammer"]
const HALF := Vector2i(66, 34)
const GAP: int = 4
const DRY: Vector2 = Vector2(470.0, 118.0)
const WET: Vector2 = Vector2(125.0, 330.0)
const SEA: Vector2 = Vector2(60.0, 300.0)
const MOSS: Vector2 = Vector2(720.0, 330.0)
const GRAVEL: Vector2 = Vector2(350.0, 236.0)
const LAWN: Vector2 = Vector2(480.0, 324.0)
## The least change of a pixel that is the shot's (a drifting mote, a blade of grass is under it).
const LEAST: float = 0.04

var _flow: Node = null
var _spells: Node = null
var _wizard: Actor = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Tide"]):
		return
	_flow = root.get_node("Flow")
	_spells = root.get_node("Spells")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	(root.get_node("Hud") as CanvasLayer).visible = false
	var crypt: Dictionary = {}
	if not await _enter(PINNED_ROOM):
		return
	crypt = await _shots("crypt", Actor.place_of(_wizard) + Vector2(-60.0, -40.0))
	_flow.call("stop_run")
	await settle(10)
	if not await _enter(TRIAL):
		return
	(root.get_node("Tide").call("run_of", 0) as TideRun).wait = 1.0e9
	var glare: Vector4 = _glare().map_at()
	RenderingServer.global_shader_parameter_set(&"ground_glare_at", Vector4.ZERO)
	var plain: Dictionary = await _shots("sand_without", DRY)
	RenderingServer.global_shader_parameter_set(&"ground_glare_at", glare)
	var sand: Dictionary = await _shots("sand", DRY)
	var wet: Dictionary = await _shots("wet_sand", WET)
	var sea: Dictionary = await _shots("sea", SEA)
	var moss: Dictionary = await _shots("moss", MOSS)
	_flow.call("stop_run")
	await settle(10)
	if not await _enter(GARDENS):
		return
	var gravel: Dictionary = await _shots("gravel", GRAVEL)
	var lawn: Dictionary = await _shots("lawn", LAWN)
	for shot_id in SHOTS:
		var images: Array[Image] = []
		for element in ELEMENTS:
			for from: Dictionary in [crypt, plain, sand, wet, sea, moss, gravel, lawn]:
				images.append(from["%s %s" % [element, shot_id]])
		save(_sheet(images, 8), "contrast_%s" % shot_id)


func _glare() -> GroundGlare:
	return root.get_node("Feel").find_child("Ground", true, false).get("glare") as GroundGlare


func _enter(room: RoomBase) -> bool:
	_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), room, &"", RoomKind.FILL_NONE))
	if not _flow.call("start_run", 0) or not await wait_for(func() -> bool: return _flow.call("get_wizard", 0) != null, 300):
		fail("%s did not start" % room.id)
		return false
	_wizard = _flow.call("get_wizard", 0) as Actor
	await settle(150)
	for body: Variant in (_flow.get("_enemies") as Array) + (_flow.call("dummies") as Array):
		if is_instance_valid(body):
			(body as Node).queue_free()
	await settle(30)
	return true


## Every element's every shot thrown at `at` to the right, its picture by "<element> <shot>".
func _shots(ground: String, at: Vector2) -> Dictionary:
	var found: Dictionary = {}
	for element in ELEMENTS:
		for shot_id in SHOTS:
			_wizard.set_place(at)
			await settle(150)
			var middle: Vector2 = at + (Vector2(75.0, 0.0) if shot_id != &"hammer" else Vector2(40.0, 0.0))
			var bare: Image = crop_round(await grab(), on_screen(middle), HALF)
			var cards: Array[StringName] = [shot_id]
			if element != &"":
				cards.push_front(element)
			_spells.call("install_staff", _wizard.id, 1, _spells.call("compile_staff", cards, STAFF))
			await settle(4)
			for n in (3 if shot_id == &"bolt" else 1):
				_spells.call("cast_staff", _wizard.id, 1, at, Vector2.RIGHT, 100.0)
				await settle(7 if shot_id == &"bolt" else 6)
			var image: Image = crop_round(await grab(), on_screen(middle), HALF)
			found["%s %s" % [element, shot_id]] = image
			_measure("%s %s %s" % [ground, element if element != &"" else &"plain", shot_id], bare, image)
	return found


func _measure(named: String, bare: Image, image: Image) -> void:
	var far := PackedFloat32Array()
	var whole: float = 0.0
	for y in image.get_height():
		for x in image.get_width():
			var by: float = _oklab(image.get_pixel(x, y)).distance_to(_oklab(bare.get_pixel(x, y)))
			if by >= LEAST:
				far.append(by)
				whole += by
	far.sort()
	var tenth: int = maxi(1, far.size() / 10)
	var top: float = 0.0
	for i in range(maxi(0, far.size() - tenth), far.size()):
		top += far[i] / float(tenth)
	print("CONTRAST: %s: farthest tenth %.2f, whole %.0f" % [named, top, whole])


static func _oklab(colour: Color) -> Vector3:
	var c: Color = colour.srgb_to_linear()
	var l: float = pow(0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b, 1.0 / 3.0)
	var m: float = pow(0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b, 1.0 / 3.0)
	var s: float = pow(0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b, 1.0 / 3.0)
	return Vector3(0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s)


func _sheet(images: Array[Image], columns: int) -> Image:
	var cell: Vector2i = images[0].get_size()
	var rows: int = ceili(float(images.size()) / float(columns))
	var sheet := Image.create((cell.x + GAP) * columns, (cell.y + GAP) * rows, false, images[0].get_format())
	sheet.fill(Color(0.05, 0.05, 0.07))
	for at in images.size():
		sheet.blit_rect(images[at], Rect2i(Vector2i.ZERO, cell), Vector2i((at % columns) * (cell.x + GAP), (at / columns) * (cell.y + GAP)))
	return sheet
