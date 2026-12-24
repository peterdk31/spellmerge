extends "res://tests/screenshots/shot_flyers.gd"
## The Rake, the gardens' first mini boss (content/bosses/rake), in a garden room:
##
## - `rake_lies`: it falls flat toward the wizard and lies; `rake_hits`: a foot on it: it creaks, whips over and throws
##   who stood there; `rake_misses`: nobody is left on it, and it trembles to its tines;
## - `rake_left`, `rake_up`, `rake_down`: the smack those ways;
## - `rake_lying`: as a player sees it lie.
##
## `SHOTS_PART=smack` or `ways`: those alone.

const RAKE: EnemyBase = preload("res://content/bosses/rake/rake.tres")
const OPEN: Vector2 = Vector2(545.0, 410.0)
const WIDE: Vector2i = Vector2i(236, 176)
const OVER: Vector2 = Vector2(30.0, -46.0)

var _rake: Actor = null


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Combat"]):
		return
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	if not await _start(preload("res://content/rooms/gardens/gardens_trial/gardens_trial.tres")):
		return
	_rake = _foe(RAKE, OPEN)
	await settle(140)
	var part: String = OS.get_environment("SHOTS_PART")
	if part != "ways":
		save(_sheet_of(await _lies(Vector2.RIGHT)), "rake_lies")
		await shot("rake_lying")
		save(_sheet_of(await _smack(Vector2.RIGHT, true)), "rake_hits")
		await _lies(Vector2.RIGHT)
		save(_sheet_of(await _smack(Vector2.RIGHT, false)), "rake_misses")
	if part != "smack":
		for one: Array in [["rake_left", Vector2(-1.0, 0.25)], ["rake_up", Vector2(0.1, -1.0)], ["rake_down", Vector2(-0.05, 1.0)]]:
			var way: Vector2 = (one[1] as Vector2).normalized()
			await _lies(way)
			save(_sheet_of(await _smack(way, false)), one[0])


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
