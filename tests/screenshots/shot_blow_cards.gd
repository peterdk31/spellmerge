extends "res://tests/support/screenshot.gd"
## Homing, Bounce, Chain and Pierce on melee weapons (core/spells/blow.gd; docs/CARRIERS.md, "A blow goes
## on"), each cast once to the right in a run's first room at bone husks that stand still, a crop taken every
## `FRAME_STEP` frames into a strip of its own: on a Katana Homing turns the swing to the husk above, Bounce
## sends the blow on to the wall and back, Chain jumps to the two others, Pierce goes on to the one behind;
## then Chain on a Whip, and Homing on the two that go all the way round, whose rings lean to the husk.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DUMMY := preload("res://content/enemies/bone_husk/bone_husk.tres")

## Each strip: its cards, where its husks stand from the wizard, how far from the wizard a wall is on the
## right (0: none near), and its frames.
const STRIPS: Array[Dictionary] = [
	{"name": "blow_katana_homing", "cards": [&"homing", &"katana"], "husks": [Vector2(-6.0, -44.0)]},
	{"name": "blow_katana_bounce", "cards": [&"bounce", &"katana"], "husks": [Vector2(40.0, 0.0)], "wall": 104.0},
	{"name": "blow_katana_chain", "cards": [&"chain", &"katana"], "husks": [Vector2(36.0, 0.0), Vector2(74.0, 56.0), Vector2(20.0, 80.0)]},
	{"name": "blow_katana_pierce", "cards": [&"pierce", &"katana"], "husks": [Vector2(46.0, 0.0), Vector2(94.0, 0.0)]},
	{"name": "blow_whip_chain", "cards": [&"chain", &"whip"], "husks": [Vector2(80.0, 0.0), Vector2(112.0, 56.0), Vector2(56.0, 80.0)], "frames": 12},
	{"name": "blow_scythe_homing", "cards": [&"homing", &"scythe"], "husks": [Vector2(56.0, 0.0)], "frames": 12},
	{"name": "blow_flail_homing", "cards": [&"homing", &"flail"], "husks": [Vector2(58.0, 0.0)], "frames": 18},
]
## How far from the room's right wall the wizard stands otherwise, and how far above where it came in: clear
## floor all round.
const ROOM: float = 230.0
const UP: float = 40.0
const FRAMES: int = 12
const FRAME_STEP: int = 3
const ROW: int = 6
const MARGIN: float = 34.0
const LIFT: float = 10.0


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Projectiles"]):
		return
	var flow: Node = root.get_node("Flow")
	root.get_node("Feel").set("drive_engine", false)
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle(30)
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	if wizard == null:
		fail("there is no wizard for player 1")
		return
	Downed.of(wizard).protect(600.0)
	root.get_node("PlayerInput").call("send_virtual_aim", 0, Vector2.RIGHT)
	var home: Vector2 = Actor.place_of(wizard)
	var wall: Vector2 = (root.get_node("Projectiles").call("grid") as Object).call("clip_to_walls", home, home + Vector2.RIGHT * 600.0)
	for strip in STRIPS:
		await _take_strip(wizard, wall, strip)
	flow.call("stop_run")
	await create_timer(0.3).timeout


func _take_strip(wizard: Actor, room_wall: Vector2, strip: Dictionary) -> void:
	var wall: float = strip.get("wall", 0.0)
	var at: Vector2 = room_wall + (Vector2.LEFT * wall if wall > 0.0 else Vector2(-ROOM, -UP))
	var spells: Node = root.get_node("Spells")
	var cards: Array[StringName] = []
	cards.assign(strip["cards"] as Array)
	spells.call("install_staff", wizard.id, 0, spells.call("compile_staff", cards, STAFF))
	var husks: Array[Actor] = []
	var box := Rect2(Vector2.ZERO, Vector2(wall, 0.0))
	for place: Vector2 in strip["husks"]:
		var husk := DUMMY.scene.instantiate() as Actor
		husk.data = DUMMY
		var mind: Node = husk.get_node_or_null(^"AIController")
		if mind != null:
			mind.queue_free()
		root.add_child(husk)
		husk.set_place(at + place)
		husks.append(husk)
		box = box.expand(place)
	box = box.grow_individual(MARGIN, MARGIN + LIFT, MARGIN, MARGIN)
	Actor.set_place_of(wizard, at)
	_calm(husks)
	await settle(60)
	_calm(husks)
	var frames: int = strip.get("frames", FRAMES)
	var sheet: Image = null
	var half := Vector2i.ZERO
	spells.call("cast_staff", wizard.id, 0, at, Vector2.RIGHT, 100.0)
	for frame in FRAME_STEP * frames:
		if frame % FRAME_STEP != 0:
			await process_frame
			continue
		var image: Image = await grab()
		image.convert(Image.FORMAT_RGBA8)
		var to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
		if sheet == null:
			half = Vector2i(on_screen(at + box.end) * to_image - on_screen(at + box.position) * to_image) / 2
			sheet = Image.create(half.x * 2 * ROW, half.y * 2 * ceili(float(frames) / ROW), false, Image.FORMAT_RGBA8)
		var middle := Vector2i(on_screen(at + box.get_center()) * to_image)
		var corner: Vector2i = (middle - half).clamp(Vector2i.ZERO, image.get_size() - half * 2)
		var n: int = floori(float(frame) / FRAME_STEP)
		sheet.blit_rect(image, Rect2i(corner, half * 2), Vector2i(half.x * 2 * (n % ROW), half.y * 2 * floori(float(n) / ROW)))
	save(sheet, strip["name"])
	for husk in husks:
		if is_instance_valid(husk):
			husk.queue_free()
	await settle(30)


## Every enemy of the room but `husks` stands still far away (its mind gone), so only the husks are struck.
func _calm(husks: Array[Actor]) -> void:
	for node: Node in root.find_children("*", "Actor", true, false):
		var other := node as Actor
		if other.data is EnemyBase and not husks.has(other):
			var mind: Node = other.get_node_or_null(^"AIController")
			if mind != null:
				mind.queue_free()
				other.set_place(other.place() + Vector2(0.0, 2000.0))
