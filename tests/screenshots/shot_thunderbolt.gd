extends "res://tests/support/screenshot.gd"
## The Thunderbolt's look (content/spells/carriers/thunderbolt/; the owner, 2026-12-20: "VFX is
## critical to get right (including infusion colors)!"; docs/milestones/thunderbolt.md, "The look"),
## in the crypt's first arena: player 1 calls bolts down on their own spot, an enemy winds one up.
## - `thunderbolt_strip`: a bare bolt's life as a strip, its growing down from the sky, its full
##   flash, its flickers and its fade (2x);
## - `thunderbolt_bare`: a bare bolt at full bright (3x);
## - `thunderbolt_elements`: one bolt for each element infused, Fire, Frost, Lightning, Void, Oil,
##   Water, Storm and Mend, a moment after the strike (2x);
## - `thunderbolt_braids`: a two- and a three-infusion braid, and +3 stacked (2x);
## - `thunderbolt_nova`: Nova's ring of eight strikes round the wizard (2x);
## - `thunderbolt_bigger`: four Bigger, the hit circle outlined in white over it (2x);
## - `thunderbolt_telegraph`: an enemy winding one up: the ring on the floor where it will strike (3x).

const ThunderboltLooksScript := preload("res://gameplay/feel/thunderbolt_looks.gd")
const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
const MANA: float = 1000.0
const SLOT: int = 3
## How far ahead of the wizard its staff's tip is.
const TIP: Vector2 = Vector2(14.0, -6.0)
## A cell of the sheets, world pixels round the strike (more above it: the bolt comes down).
const CELL: Vector2 = Vector2(110.0, 130.0)
const CELL_UP: float = 45.0
## The strip's frames after the cast leaves.
const STRIP: Array[int] = [0, 1, 2, 3, 5, 8, 10, 13, 16, 19]
## Frames after the strike the sheets are taken at (a flicker's shape, full of its flourishes).
const SHOWN: int = 4
const SPOT_APART: float = 130.0
const ELEMENTS: Array[StringName] = [&"fire", &"frost", &"lightning", &"void", &"oil", &"water", &"storm", &"mend"]

var _input: Node = null
var _spells: Node = null
var _shots: Node = null
var _wizard: Actor = null
var _at: Vector2 = Vector2.ZERO
## Open floor to cast each cell on, a fresh one each cast (what an infusion leaves on the floor, a
## puddle or a slick, stays behind), and the next one's index.
var _spots: Array[Vector2] = []
var _next_spot: int = 0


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
	var actors: Node = root.get_node("Actors")
	if not await wait_for(func() -> bool: return not _foes().is_empty(), 600):
		fail("the arena's foes did not come")
		return
	_spots = _open_spots(_wizard.global_position)
	if _spots.is_empty():
		fail("no open floor near the wizard")
		return
	_at = _spots[0]
	var health: Health = _wizard.get_node_or_null("Health") as Health
	if health != null:
		health.grow(100000.0)
	var foes: Array[Actor] = _foes()
	for n in foes.size():
		actors.call("set_asleep", foes[n].id, true)
		Actor.set_place_of(foes[n], _at + Vector2(-260.0, 40.0 * n))
	Actor.set_place_of(_wizard, _at)
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	# The bare bolt's life.
	if not await _cast([&"thunderbolt"]):
		return
	var strip := Image.create(_cell_px().x * STRIP.size(), _cell_px().y, false, Image.FORMAT_RGBA8)
	var bare: Image = null
	var start: int = Engine.get_physics_frames()
	for n in STRIP.size():
		while Engine.get_physics_frames() - start < STRIP[n]:
			await physics_frame
		var image: Image = await grab()
		strip.blit_rect(_cell(image, _at), Rect2i(Vector2i.ZERO, _cell_px()), Vector2i(_cell_px().x * n, 0))
		if STRIP[n] == 5:
			bare = image
	_save_scaled(strip, "thunderbolt_strip", 2)
	if bare != null:
		save_crop(bare, on_screen(_at + Vector2(0.0, -CELL_UP)), "thunderbolt_bare", Vector2i(70, 80), 3)
	# Each element.
	var cells: Array[Image] = []
	for element in ELEMENTS:
		cells.append(await _shot_of([element, &"thunderbolt"]))
	_save_sheet(cells, "thunderbolt_elements", 4)
	# Braids and a stack.
	cells = []
	cells.append(await _shot_of([&"plus_three", &"thunderbolt"]))
	cells.append(await _shot_of([&"fire", &"frost", &"thunderbolt"]))
	cells.append(await _shot_of([&"void", &"lightning", &"water", &"thunderbolt"]))
	_save_sheet(cells, "thunderbolt_braids", 3)
	# Nova.
	cells = [await _shot_of([&"nova", &"thunderbolt"], 2.2)]
	_save_sheet(cells, "thunderbolt_nova", 1)
	# Four Bigger, the hit circle outlined.
	var big: CompiledStaff = _spells.call("compile_staff", [&"bigger", &"bigger", &"bigger", &"bigger", &"thunderbolt"] as Array[StringName], STAFF)
	var radius: float = big.casts[0].group.spells[0].radius if not big.casts.is_empty() else 0.0
	if await _cast([&"bigger", &"bigger", &"bigger", &"bigger", &"thunderbolt"]):
		# Its ring run out to its whole circle.
		for frame in roundi(ThunderboltLooksScript.RING_TIME * 60.0):
			await physics_frame
		var whole: Image = await grab()
		whole.convert(Image.FORMAT_RGBA8)
		var to_image: float = float(whole.get_width()) / root.get_visible_rect().size.x
		var scale: float = (on_screen(_at + Vector2(1.0, 0.0)).x - on_screen(_at).x) * to_image
		_outline(whole, on_screen(_at) * to_image, radius * scale)
		save(whole, "thunderbolt_bigger")
	# An enemy's wind-up.
	await _telegraph(_foes())


## The size of a cell in picture pixels at `zoom` cells' worth of world.
func _cell_px(zoom: float = 1.0) -> Vector2i:
	var scale: float = on_screen(_at + Vector2(1.0, 0.0)).x - on_screen(_at).x
	return Vector2i(CELL * zoom * scale)


## Casts `cards` from the wizard on the next open spot (`_at`; healed first: it hurts its caster)
## and waits for the strike.
func _cast(cards: Array[StringName]) -> bool:
	_at = _spots[_next_spot % _spots.size()]
	_next_spot += 1
	var health: Health = _wizard.get_node_or_null("Health") as Health
	if health != null:
		health.heal(100000.0)
	Actor.set_place_of(_wizard, _at)
	_spells.call("install_staff", _wizard.id, SLOT, _spells.call("compile_staff", cards, STAFF))
	await settle(150)
	Actor.set_place_of(_wizard, _at)
	_spells.call("cast_staff", _wizard.id, SLOT, _at + TIP, Vector2.RIGHT, MANA)
	var bolts: CarrierThunderbolt = CarrierThunderbolt.of(_spells as SpellRuntime)
	if not await wait_for(func() -> bool: return bolts.bolt_count() > 0, 120):
		fail("the thunderbolt of %s did not strike" % [cards])
		return false
	return true


## A cell of a cast of `cards` SHOWN frames after it struck, `zoom` cells' worth of world wide.
func _shot_of(cards: Array[StringName], zoom: float = 1.0) -> Image:
	if not await _cast(cards):
		return Image.create(4, 4, false, Image.FORMAT_RGBA8)
	for frame in SHOWN:
		await physics_frame
	var image: Image = await grab()
	return _cell(image, _at, zoom)


## The cell round `at` (`CELL` x `zoom`, more above it) of `image`.
func _cell(image: Image, at: Vector2, zoom: float = 1.0) -> Image:
	image.convert(Image.FORMAT_RGBA8)
	var scale_to_image: Vector2 = Vector2(image.get_size()) / Vector2(root.get_visible_rect().size)
	var size := Vector2i(Vector2(_cell_px(zoom)) * scale_to_image)
	var middle := Vector2i(on_screen(at + Vector2(0.0, -CELL_UP * minf(zoom, 1.5))) * scale_to_image)
	var corner: Vector2i = (middle - size / 2).clamp(Vector2i.ZERO, image.get_size() - size)
	return image.get_region(Rect2i(corner, size))


## Draws a circle of radius `r` round `centre` (image pixels) in white over `cell`: the hit circle.
func _outline(cell: Image, centre: Vector2, r: float) -> void:
	for k in 1440:
		var a: float = TAU * float(k) / 1440.0
		var p := Vector2i((centre + Vector2(cos(a), sin(a)) * r).round())
		if Rect2i(Vector2i.ZERO, cell.get_size()).has_point(p):
			cell.set_pixelv(p, Color.WHITE)


## `cells` side by side, `across` to a row, saved as `name` at 2x.
func _save_sheet(cells: Array[Image], name: String, across: int) -> void:
	if cells.is_empty():
		return
	var w: int = cells[0].get_width()
	var h: int = cells[0].get_height()
	var rows: int = ceili(float(cells.size()) / float(across))
	var sheet := Image.create(w * mini(across, cells.size()), h * rows, false, Image.FORMAT_RGBA8)
	for n in cells.size():
		var cell: Image = cells[n]
		cell.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(cell, Rect2i(0, 0, mini(w, cell.get_width()), mini(h, cell.get_height())), Vector2i(w * (n % across), h * (n / across)))
	_save_scaled(sheet, name, 2 if sheet.get_width() <= 1400 else 1)


func _save_scaled(image: Image, name: String, times: int) -> void:
	if times > 1:
		image.resize(image.get_width() * times, image.get_height() * times, Image.INTERPOLATE_NEAREST)
	save(image, name)


## An enemy winds a thunderbolt up: the ring on the floor where it will strike.
func _telegraph(foes: Array[Actor]) -> void:
	if foes.is_empty():
		fail("no foe to wind up")
		return
	var foe: Actor = foes[0]
	var spot: Vector2 = _at + Vector2(60.0, 10.0)
	Actor.set_place_of(foe, spot)
	Actor.set_place_of(_wizard, _at + Vector2(-40.0, 0.0))
	_spells.call("install_staff", foe.id, SLOT, _spells.call("compile_staff", [&"thunderbolt"] as Array[StringName], STAFF))
	# The "Enemy attack warnings" setting is off by default (the owner, 2026-12-07).
	EventBus.of(root).emit_signal("enemy_telegraphs_changed", true)
	await settle(40)
	Actor.set_place_of(foe, spot)
	_spells.call("set_aim", foe.id, spot, Vector2.LEFT)
	_spells.call("cast_staff", foe.id, SLOT, spot + Vector2(-10.0, -6.0), Vector2.LEFT, MANA)
	for frame in 6:
		await grab()
	await snap(spot + Vector2(0.0, -8.0), "thunderbolt_telegraph", Vector2i(70, 50), 3)
	EventBus.of(root).emit_signal("enemy_telegraphs_changed", false)


## Places near `near` with open floor 60 px round each, at least SPOT_APART from one another,
## nearest first.
func _open_spots(near: Vector2) -> Array[Vector2]:
	var grid: RoomGrid = _shots.call("grid") as RoomGrid
	var found: Array[Vector2] = []
	var tried: Array[Vector2] = []
	for gy in range(-40, 41):
		for gx in range(-60, 61):
			tried.append(near + Vector2(gx, gy) * 8.0)
	tried.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(near) < b.distance_to(near))
	for at in tried:
		var apart: bool = true
		for other in found:
			if other.distance_to(at) < SPOT_APART:
				apart = false
				break
		if apart and _clear(grid, at, 60.0):
			found.append(at)
			if found.size() >= 16:
				break
	return found


## True when the floor within `wide` of `at` is clear (8 px apart).
func _clear(grid: RoomGrid, at: Vector2, wide: float) -> bool:
	var y: float = -wide
	while y <= wide:
		var x: float = -wide
		while x <= wide:
			if grid.circle_blocked(at + Vector2(x, y), 0.0, true):
				return false
			x += 8.0
		y += 8.0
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
