extends "res://tests/support/screenshot.gd"
## The Lob with Return, and with Return and Bounce (content/spells/carriers/lob/; the owner,
## 2026-12-17: ""return, lob" does not seem to work. And "return, bounce, lob" should also work"),
## in the crypt's first arena: player 1 stands on open floor, a foe asleep where the lob first lands.
## - `lob_return`: `return · lob` as frames on a grid, every RETURN_EVERY frames from its throw: out,
##   its burst, thrown home in an arc and its burst by the wizard;
## - `lob_return_bounce`: `return · bounce · lob` the same, every BOUNCE_EVERY frames: out, its hops on
##   (each smaller), then the long arc home.

const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
const MANA: float = 1000.0
const SLOT: int = 3
## How far ahead of the wizard its staff's tip is.
const TIP: Vector2 = Vector2(14.0, -6.0)
## The open floor wanted ahead of the wizard (its throw, its hops), layout pixels.
const OPEN: float = 280.0
## Where the first lob lands: its card's throw from the tip.
const LAND: float = 126.0
## Each cell: `HALF` layout pixels each way round the middle of the floor it uses; COLUMNS a row.
const HALF: Vector2i = Vector2i(150, 50)
const COLUMNS: int = 4
const RETURN_EVERY: int = 7
const BOUNCE_EVERY: int = 14

var _input: Node = null
var _spells: Node = null
var _shots: Node = null
var _wizard: Actor = null
var _at: Vector2 = Vector2.INF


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
	_at = _open_floor(_wizard.global_position)
	if not _at.is_finite():
		fail("no open floor near the wizard")
		return
	if not await wait_for(func() -> bool: return not _foes().is_empty(), 600):
		fail("the arena's foes did not come")
		return
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	if not await _strip([&"return", &"lob"] as Array[StringName], RETURN_EVERY, "lob_return", LAND):
		return
	await _strip([&"return", &"bounce", &"lob"] as Array[StringName], BOUNCE_EVERY, "lob_return_bounce", LAND * (1.0 + CarrierLob.HOP_SHARE))


## Casts `cards` from the open floor, a foe asleep `foe` ahead (the rest far off), and saves its
## lob's whole flight, a cell every `every` frames until it is over, as the shot `shot_name`. False
## when it failed.
func _strip(cards: Array[StringName], every: int, shot_name: String, foe: float) -> bool:
	var actors: Node = root.get_node("Actors")
	var foes: Array[Actor] = _foes()
	for n in foes.size():
		actors.call("set_asleep", foes[n].id, true)
		Actor.set_place_of(foes[n], _at + (Vector2(foe + 4.0, 10.0) if n == 0 else Vector2(-260.0, 30.0 * n)))
	_spells.call("install_staff", _wizard.id, SLOT, _spells.call("compile_staff", cards, STAFF))
	Actor.set_place_of(_wizard, _at)
	await settle(30)
	Actor.set_place_of(_wizard, _at)
	_spells.call("cast_staff", _wizard.id, SLOT, _at + TIP, Vector2.RIGHT, MANA)
	var lobs: CarrierLob = CarrierLob.of(_spells as SpellRuntime)
	if not await wait_for(func() -> bool: return lobs.lob_count() > 0, 120):
		fail("the lob of %s was not thrown" % [cards])
		return false
	var middle: Vector2 = _at + Vector2(OPEN * 0.5 - 10.0, -10.0)
	var cells: Array[Image] = []
	var frame: int = 0
	# Its flight, and a few frames of its last burst.
	var after: int = 0
	while after < every and frame < 600:
		if frame % every == 0:
			cells.append(crop_round(await grab(), on_screen(middle), HALF))
		else:
			await physics_frame
		frame += 1
		if lobs.lob_count() == 0:
			after += 1
	if lobs.lob_count() != 0:
		fail("the lob of %s did not come down" % [cards])
		return false
	var size: Vector2i = cells[0].get_size()
	var rows: int = ceili(float(cells.size()) / float(COLUMNS))
	var sheet := Image.create(size.x * COLUMNS, size.y * rows, false, Image.FORMAT_RGBA8)
	for n in cells.size():
		cells[n].convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(cells[n], Rect2i(Vector2i.ZERO, size), Vector2i(size.x * (n % COLUMNS), size.y * (n / COLUMNS)))
	return save(sheet, shot_name)


## A place near `near` with open floor OPEN ahead of it to the right and a little behind it, 16
## pixels either side: searched over the room's grid, nearest first.
func _open_floor(near: Vector2) -> Vector2:
	var grid: RoomGrid = _shots.call("grid") as RoomGrid
	var best: Vector2 = Vector2.INF
	for gy in range(-40, 41):
		for gx in range(-60, 61):
			var at: Vector2 = near + Vector2(gx, gy) * 8.0
			if best.is_finite() and at.distance_to(near) >= best.distance_to(near):
				continue
			if _clear(grid, at, -24.0, OPEN + 24.0):
				best = at
	return best


## True when the floor along +x from `at` + `from`, `length` px, is clear (8 px apart), and 16 px
## either side.
func _clear(grid: RoomGrid, at: Vector2, from: float, length: float) -> bool:
	var x: float = from
	while x <= from + length:
		for y: float in [-16.0, 0.0, 16.0]:
			if grid.circle_blocked(at + Vector2(x, y), 0.0, true):
				return false
		x += 8.0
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
