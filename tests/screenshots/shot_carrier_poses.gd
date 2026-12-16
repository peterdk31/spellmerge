extends "res://tests/support/screenshot.gd"
## The ranged carriers' cast poses (each card's `staff_pose`, no `staff_form`): one contact sheet,
## `carrier_poses`, a row a carrier in CARRIERS' order and a column a moment of its pose (SAMPLES,
## frames after its strike), each cell a crop round a wizard aiming right. Four wizards cast at
## once, a carrier each, round by round.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
## The carriers shown, one row each.
const CARRIERS: Array[StringName] = [
	&"bolt", &"atom", &"spray", &"beam", &"black_hole", &"pulse", &"rune", &"pool",
	&"field", &"portal", &"wall", &"swap", &"decoy", &"teleport",
]
## The frames after the strike each column shows.
const SAMPLES: Array[int] = [0, 2, 4, 6, 9, 12, 16, 22]
## Half a cell in layout pixels, and how many times bigger a cell is drawn.
const HALF := Vector2i(20, 20)
const ZOOM: int = 2
const SPACING: float = 60.0


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Registry"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var spells: Node = root.get_node("Spells")
	var registry: Node = root.get_node("Registry")
	root.get_node("Feel").set("drive_engine", false)
	for p in 4:
		input.call("add_virtual_device", p)
	flow.call("start_run", 0)
	await settle(30)
	var row: Array[Actor] = []
	for p in 4:
		var wizard: Actor = flow.call("get_wizard", p) as Actor
		if wizard == null:
			fail("there is no wizard for player %d" % (p + 1))
			return
		row.append(wizard)
	var start: Vector2 = row[0].global_position + Vector2(-60.0, 30.0)
	var cell: int = HALF.x * 2 * sheet_scale() * ZOOM
	var sheet: Image = null
	for first in range(0, CARRIERS.size(), 4):
		for p in 4:
			Actor.set_place_of(row[p], start + Vector2(SPACING * p, 0.0))
			input.call("send_virtual_aim", p, Vector2.RIGHT)
		await settle(40)
		var offsets: Array[int] = []
		for p in 4:
			var at: int = first + p
			offsets.append(0)
			if at >= CARRIERS.size():
				continue
			var card: CarrierCard = registry.call("get_resource", &"spells", CARRIERS[at]) as CarrierCard
			offsets[p] = roundi(card.wind_up * 60.0) + 1
			var cards: Array[StringName] = [CARRIERS[at]]
			spells.call("install_staff", row[p].id, 3, spells.call("compile_staff", cards, STAFF))
			spells.call("cast_staff", row[p].id, 3, row[p].global_position, Vector2.RIGHT, 100.0)
		var latest: int = offsets.max()
		for frame in SAMPLES[-1] + latest + 1:
			var image: Image = null
			for p in 4:
				var at: int = first + p
				var column: int = SAMPLES.find(frame - offsets[p])
				if at >= CARRIERS.size() or column < 0:
					continue
				if image == null:
					image = await grab()
				if sheet == null:
					sheet = Image.create_empty(cell * SAMPLES.size(), cell * CARRIERS.size(), false, image.get_format())
				var crop: Image = crop_round(image, on_screen(row[p].global_position + Vector2(4.0, -16.0)), HALF)
				crop.resize(cell, cell, Image.INTERPOLATE_NEAREST)
				sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, crop.get_size()), Vector2i(column * cell, at * cell))
			if image == null:
				await physics_frame
		await settle(60)
	save(sheet, "carrier_poses")
