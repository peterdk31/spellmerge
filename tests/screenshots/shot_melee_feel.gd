extends "res://tests/support/screenshot.gd"
## Melee's feel (the owner, 2026-12-08: "Melee feels a little underwhelming"): a wizard's Swing to
## the right in a run, frame by frame from the press (`melee_swing_strip`: every second frame from
## the wind-up through the strike to the settle, left to right and down, 3x), and at its strike
## (`melee_swing_strike`, 4x); then a soul of the Warden's Haunt staff (the Staff Souls sigil), its
## cards made a Hammer, slamming a foe of the arena: the hammer on its head coming down on the impact
## (`melee_soul_slam`, 4x, the frame of the impact; `melee_soul_slam_after`, a few frames on).

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
## Frames of the strip (every second one from the press), cells a row, and the crop round the
## wizard (half its size, in layout pixels) and its zoom.
const STRIP_FRAMES: int = 32
const STRIP_ROW: int = 8
const STRIP_HALF: Vector2i = Vector2i(64, 48)
const STRIP_ZOOM: int = 3
## The frame of the strike (60 a second: the card's 0.12 s wind-up, then the middle of its sweep).
const STRIKE_AT: int = 9


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Entities", "Registry", "Events"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var spells: Node = root.get_node("Spells")
	var entities: Node = root.get_node("Entities")
	var registry: Node = root.get_node("Registry")
	root.get_node("Feel").set("drive_engine", false)
	input.call("add_virtual_device", 0)
	var warden: StarterBuild = registry.call("get_resource", StarterBuild.FOLDER, &"warden") as StarterBuild
	var party := PartyLoadout.new()
	party.put(0, warden.loadout(registry))
	flow.call("start_run", 0, party)
	await settle()
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	if wizard == null:
		fail("no wizard in the run")
		return
	wizard.health.invincible = true
	# The swing, on a staff of its own (the fourth hand), cast to the right.
	var swing_cards: Array[StringName] = [&"katana"]
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", swing_cards, STAFF))
	input.call("send_virtual_aim", 0, Vector2.RIGHT)
	await settle(10)
	var centre: Vector2 = wizard.global_position + Vector2(24.0, -8.0)
	spells.call("cast_staff", wizard.id, 3, wizard.global_position, Vector2.RIGHT, 100.0)
	var cells: Array[Image] = []
	for n in STRIP_FRAMES:
		var image: Image = await grab()
		if n % 2 == 1:
			var crop: Image = crop_round(image, on_screen(centre), STRIP_HALF)
			cells.append(crop)
		if n == STRIKE_AT:
			save_crop(image, on_screen(centre), "melee_swing_strike", STRIP_HALF, 4)
	save(_strip(cells), "melee_swing_strip")
	# A soul's slam: the Haunt staff (the one with the sigil) made a Hammer; its souls cast it at the
	# arena's foes.
	var haunt: int = -1
	for hand in 4:
		if wizard.inventory.sigils_of(hand).has(&"staff_souls"):
			haunt = hand
	if haunt < 0:
		fail("the Warden has no Haunt staff")
		return
	var slam_cards: Array[StringName] = [&"hammer"]
	wizard.caster.set_staff(haunt, slam_cards)
	var slammed: Array = []
	((root.get_node("Events") as Node).get("bus") as Object).connect(&"carrier_shown", func(caster: int, card: StringName, at: Vector2, _d: Vector2, _l: float, _t: Color, _k: int) -> void:
		if card == &"hammer" and slammed.is_empty() and caster != wizard.id:
			slammed.append(caster)
			slammed.append(at))
	var keep: Callable = func() -> bool:
		for soul: Actor in entities.call("souls_of", wizard.id) as Array:
			soul.health.invincible = true
		return not slammed.is_empty()
	if not await wait_for(keep, 1800):
		fail("no soul slammed")
		return
	var impact: Vector2 = slammed[1]
	await snap(impact + Vector2(-12.0, -14.0), "melee_soul_slam", Vector2i(48, 32), 4)
	for i in 4:
		await physics_frame
	await snap(impact + Vector2(-12.0, -14.0), "melee_soul_slam_after", Vector2i(48, 32), 4)
	flow.call("stop_run")
	await create_timer(0.3).timeout


## The cells laid STRIP_ROW a row, left to right and down, STRIP_ZOOM times bigger, a pixel apart.
func _strip(cells: Array[Image]) -> Image:
	var size: Vector2i = cells[0].get_size()
	var rows: int = ceili(float(cells.size()) / STRIP_ROW)
	var sheet: Image = Image.create((size.x + 1) * STRIP_ROW, (size.y + 1) * rows, false, cells[0].get_format())
	sheet.fill(Color(0.05, 0.05, 0.08))
	for n in cells.size():
		sheet.blit_rect(cells[n], Rect2i(Vector2i.ZERO, size), Vector2i((n % STRIP_ROW) * (size.x + 1), (n / STRIP_ROW) * (size.y + 1)))
	sheet.resize(sheet.get_width() * STRIP_ZOOM, sheet.get_height() * STRIP_ZOOM, Image.INTERPOLATE_NEAREST)
	return sheet
