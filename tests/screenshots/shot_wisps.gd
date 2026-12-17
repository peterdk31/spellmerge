extends "res://tests/support/screenshot.gd"
## The Wisp Swarm's look (content/spells/carriers/wisps/; the owner, 2026-12-16: "a loose cloud of
## many tiny, weak motes that drift and flock toward nearby enemies"), in the crypt's first arena:
## player 1 lets a cloud go at a group of sleeping foes ahead.
## - `wisps_strip`: the cloud leaving the staff and spreading over the group, every 8 frames (2x);
## - `wisps_cloud`: a close-up of the cloud as it swirls out, before it seeks (4x);
## - `wisps_icon`: the card's icon, its 2x and 1x side by side (8x).

const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
const CARD := preload("res://content/spells/carriers/wisps/wisps.tres")
const MANA: float = 1000.0
const SLOT: int = 3
## How far ahead of the wizard its staff's tip is.
const TIP: Vector2 = Vector2(14.0, -6.0)
## The group of foes, from where the wizard stands.
const FOES: Array[Vector2] = [Vector2(96.0, -34.0), Vector2(118.0, 4.0), Vector2(92.0, 36.0), Vector2(140.0, -14.0), Vector2(140.0, 30.0)]
## The strip's cells, in picture pixels each way, and its frames.
const CELL_W: int = 330
const CELL_H: int = 200
const STRIP: Array[int] = [2, 10, 18, 26, 34, 42, 54, 70]
## The frame of the close-up.
const CLOSE: int = 14

var _input: Node = null
var _spells: Node = null
var _shots: Node = null
var _wizard: Actor = null


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Projectiles", "Actors"]):
		return
	_input = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	_spells = root.get_node("Spells")
	_shots = root.get_node("Projectiles")
	root.get_node("Feel").set("drive_engine", false)
	_input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle(30)
	_wizard = flow.call("get_wizard", 0) as Actor
	if _wizard == null:
		fail("there is no wizard for player 1")
		return
	var at: Vector2 = _open_floor(_wizard.global_position)
	if not at.is_finite():
		fail("no open floor near the wizard")
		return
	var actors: Node = root.get_node("Actors")
	if not await wait_for(func() -> bool: return not _foes().is_empty(), 600):
		fail("the arena's foes did not come")
		return
	var foes: Array[Actor] = _foes()
	for n in foes.size():
		actors.call("set_asleep", foes[n].id, true)
		Actor.set_place_of(foes[n], at + (FOES[n] if n < FOES.size() else Vector2(-260.0, 30.0 * n)))
	Actor.set_place_of(_wizard, at)
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	_spells.call("install_staff", _wizard.id, SLOT, _spells.call("compile_staff", [&"wisps"] as Array[StringName], STAFF))
	await settle(20)
	Actor.set_place_of(_wizard, at)
	_spells.call("cast_staff", _wizard.id, SLOT, at + TIP, Vector2.RIGHT, MANA)
	var wisps: CarrierWisps = CarrierWisps.of(_spells as SpellRuntime)
	if not await wait_for(func() -> bool: return wisps.wisp_count() > 0, 120):
		fail("no wisp was let go")
		return
	var middle: Vector2 = at + Vector2(66.0, 0.0)
	var strip := Image.create(CELL_W * 4, CELL_H * 2, false, Image.FORMAT_RGBA8)
	var start: int = Engine.get_physics_frames()
	var cell: int = 0
	var close_taken: bool = false
	while cell < STRIP.size() and Engine.get_physics_frames() - start <= STRIP.back() + 2:
		var frame: int = Engine.get_physics_frames() - start
		if frame < STRIP[cell] and (close_taken or frame < CLOSE):
			await physics_frame
			continue
		var image: Image = await grab()
		if not close_taken and frame >= CLOSE:
			close_taken = true
			save_crop(image, on_screen(at + Vector2(44.0, -4.0)), "wisps_cloud", Vector2i(60, 40), 4)
		if frame >= STRIP[cell]:
			strip.blit_rect(_cell(image, middle), Rect2i(0, 0, CELL_W, CELL_H), Vector2i(CELL_W * (cell % 4), CELL_H * (cell / 4)))
			cell += 1
	strip.resize(strip.get_width() * 2, strip.get_height() * 2, Image.INTERPOLATE_NEAREST)
	save(strip, "wisps_strip")
	_icon()


## The card's icon at 8x: its 2x picture and its 1x one beside it, on a dark cell.
func _icon() -> void:
	var big: Image = CARD.icon.get_image()
	var small: Image = CARD.icon_small.get_image()
	if big == null or small == null:
		fail("the icon has no picture")
		return
	big.convert(Image.FORMAT_RGBA8)
	small.convert(Image.FORMAT_RGBA8)
	big.resize(big.get_width() * 8, big.get_height() * 8, Image.INTERPOLATE_NEAREST)
	small.resize(small.get_width() * 16, small.get_height() * 16, Image.INTERPOLATE_NEAREST)
	var pad: int = 16
	var sheet := Image.create(big.get_width() + small.get_width() + pad * 3, maxi(big.get_height(), small.get_height()) + pad * 2, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("2a2838"))
	sheet.blend_rect(big, Rect2i(Vector2i.ZERO, big.get_size()), Vector2i(pad, pad))
	sheet.blend_rect(small, Rect2i(Vector2i.ZERO, small.get_size()), Vector2i(pad * 2 + big.get_width(), pad))
	save(sheet, "wisps_icon")


## A place near `near` with open floor 170 px ahead and 60 px either side (8 px apart), nearest first.
func _open_floor(near: Vector2) -> Vector2:
	var grid: RoomGrid = _shots.call("grid") as RoomGrid
	var best: Vector2 = Vector2.INF
	for gy in range(-40, 41):
		for gx in range(-60, 61):
			var at: Vector2 = near + Vector2(gx, gy) * 8.0
			if best.is_finite() and at.distance_to(near) >= best.distance_to(near):
				continue
			if _clear(grid, at):
				best = at
	return best


## True when the floor from `at` to 170 px ahead, 60 px either side, is clear.
func _clear(grid: RoomGrid, at: Vector2) -> bool:
	for y in range(-60, 61, 12):
		for x in range(-10, 171, 10):
			if grid.circle_blocked(at + Vector2(x, y), 0.0, true):
				return false
	return true


func _foes() -> Array[Actor]:
	var found: Array[Actor] = []
	var actors: Node = root.get_node("Actors")
	var ids := PackedInt32Array()
	ids.resize(256)
	var count: int = int(actors.call("open_ids", ids))
	var team: int = int(actors.call("team_of", _wizard.id))
	for n in count:
		var body := actors.call("node_of", ids[n]) as Actor
		if body != null and int(actors.call("team_of", ids[n])) != team and body.get("prop") == null:
			found.append(body)
	return found


## The CELL_W x CELL_H picture pixels round `at`.
func _cell(image: Image, at: Vector2) -> Image:
	image.convert(Image.FORMAT_RGBA8)
	var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
	var middle := Vector2i(on_screen(at) * scale_to_image)
	var half := Vector2i(CELL_W / 2, CELL_H / 2)
	var corner: Vector2i = (middle - half).clamp(Vector2i.ZERO, image.get_size() - half * 2)
	return image.get_region(Rect2i(corner, half * 2))
