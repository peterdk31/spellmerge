extends "res://tests/screenshots/shot_flyers.gd"
## The Rake, the gardens' first mini boss (content/bosses/rake), in a garden room:
##
## - `rake_lies`: it falls flat toward the wizard and lies; `rake_hits`: a foot on it: it creaks, whips over and throws
##   who stood there; `rake_misses`: nobody is left on it, and it trembles to its tines;
## - `rake_left`, `rake_up`, `rake_down`: the smack those ways;
## - `rake_lying`: as a player sees it lie.
##
## - `rake_combs`: its tines scratch the furrows, and its shots fly along them; `rake_combed`: as a player sees them;
## - `rake_wakes`: half its health is gone; `rake_drags`: lying, it drags itself after the wizard; `rake_dies`.
##
## `SHOTS_PART=smack`, `ways`, `comb` or `half`: those alone.

const RAKE: EnemyBase = preload("res://content/bosses/rake/rake.tres")
const OPEN: Vector2 = Vector2(450.0, 290.0)
const WIDE: Vector2i = Vector2i(236, 176)
const OVER: Vector2 = Vector2(30.0, -46.0)

var _rake: Actor = null


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Combat"]):
		return
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	if not await _start(preload("res://content/rooms/gardens/rake_lawn/rake_lawn.tres")):
		return
	_rake = _foe(RAKE, OPEN)
	await settle(140)
	var part: String = OS.get_environment("SHOTS_PART")
	if part in ["", "smack"]:
		save(_sheet_of(await _lies(Vector2.RIGHT)), "rake_lies")
		await shot("rake_lying")
		save(_sheet_of(await _smack(Vector2.RIGHT, true)), "rake_hits")
		await _lies(Vector2.RIGHT)
		save(_sheet_of(await _smack(Vector2.RIGHT, false)), "rake_misses")
	if part in ["", "ways"]:
		for one: Array in [["rake_left", Vector2(-1.0, 0.25)], ["rake_up", Vector2(0.1, -1.0)], ["rake_down", Vector2(-0.05, 1.0)]]:
			var way: Vector2 = (one[1] as Vector2).normalized()
			await _lies(way)
			save(_sheet_of(await _smack(way, false)), one[0])
	if part in ["", "comb"]:
		await _comb()
	if part in ["", "half"]:
		await _half()


## It combs toward the wizard, who stands well off.
func _comb() -> void:
	await wait_for(func() -> bool:
		_rake.set_place(OPEN)
		_wizard.set_place(OPEN + Vector2(-190.0, 40.0))
		return _rake.caster.is_winding(1), 3000)
	var found: Array[Image] = await _wides(4, 19)
	await wait_for(func() -> bool: return not _rake.caster.is_winding(1), 120)
	await settle(5)
	found.append_array(await _wides(2, 5))
	await shot("rake_combed")
	found.append_array(await _wides(2, 5))
	save(_sheet_of(found), "rake_combs")


## Its second half, up to its death.
func _half() -> void:
	_wizard.health.invincible = true
	_rake.health.health = _rake.health.max_health * 0.45
	await wait_for(func() -> bool: return _rake.phases.current >= 0, 600)
	save(_sheet_of(await _wides(8, 8)), "rake_wakes")
	await wait_for(func() -> bool:
		_rake.set_place(OPEN)
		_wizard.set_place(OPEN + Vector2(190.0, 60.0))
		return _rake.ambush.stage == Ambush.Stage.LIES, 3000)
	_wizard.set_place(OPEN + Vector2(60.0, 210.0))
	save(_sheet_of(await _wides(8, 20)), "rake_drags")
	await shot("rake_dragged")
	await wait_for(func() -> bool: return _rake.ambush.stage == Ambush.Stage.NONE, 600)
	await settle(60)
	var fell: Vector2 = _rake.global_position + OVER
	_rake.combat.hit(_wizard.id, _rake, 100000.0)
	var found: Array[Image] = []
	for n in 16:
		found.append(crop_round(await grab(), on_screen(fell), WIDE))
		await settle(13 if n < 5 else (5 if n < 9 else 24))
	save(_sheet_of(found), "rake_dies")


## It falls toward the wizard, who stands `way` of it past its tines.
func _lies(way: Vector2) -> Array[Image]:
	await wait_for(func() -> bool:
		_rake.set_place(OPEN)
		_wizard.set_place(OPEN + way * 165.0)
		return _rake.ambush.stage == Ambush.Stage.DOWN, 900)
	var found: Array[Image] = await _wides(6, 7)
	await wait_for(func() -> bool: return _rake.ambush.stage == Ambush.Stage.LIES, 120)
	found.append_array(await _wides(2, 12))
	return found


## The wizard treads on its head, and stays or steps aside.
func _smack(way: Vector2, stays: bool) -> Array[Image]:
	_wizard.set_place(OPEN + way * 92.0)
	await wait_for(func() -> bool: return _rake.ambush.stage == Ambush.Stage.SPRUNG, 60)
	var found: Array[Image] = await _wides(1, 14)
	if not stays:
		_wizard.set_place(OPEN + way * 96.0 + way.orthogonal() * 62.0)
	found.append_array(await _wides(1, 14))
	await wait_for(func() -> bool: return _rake.ambush.stage == Ambush.Stage.WHIPS, 120)
	found.append_array(await _wides(4, 4))
	found.append_array(await _wides(2, 10))
	return found


func _wides(count: int, every: int) -> Array[Image]:
	var found: Array[Image] = []
	for n in count:
		found.append(crop_round(await grab(), on_screen(_rake.global_position + OVER), WIDE))
		await settle(every - 1)
	return found


## The pictures at the game's own size, four in a row.
func _sheet_of(cells: Array[Image]) -> Image:
	var cell: Vector2i = WIDE * 2 + Vector2i(2, 2)
	var sheet := Image.create_empty(cell.x * 4, cell.y * ceili(cells.size() / 4.0), false, Image.FORMAT_RGB8)
	for n in cells.size():
		cells[n].convert(Image.FORMAT_RGB8)
		cells[n].resize(cells[n].get_width() / 2, cells[n].get_height() / 2, Image.INTERPOLATE_NEAREST)
		sheet.blit_rect(cells[n], Rect2i(Vector2i.ZERO, cells[n].get_size()), Vector2i(n % 4, n / 4) * cell)
	return sheet
