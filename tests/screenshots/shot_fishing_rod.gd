extends "res://tests/screenshots/shot_flyers.gd"
## The Fishing Rod, the beach's mini boss (content/bosses/fishing_rod), on the beach's sand:
##
## - `fishing_rod`: strips from left to right: at rest; its cast, the bite and the pull; its whirl; its hook stuck in
##   driftwood; both hooks of its second half.
## - `fishing_rod_pull`, `fishing_rod_stuck`: as a player sees them.

const ROD: EnemyBase = preload("res://content/bosses/fishing_rod/fishing_rod.tres")
const DRIFT: PropBase = preload("res://content/props/driftwood/driftwood.tres")
const OPEN: Vector2 = Vector2(420.0, 330.0)
const WIDE: Vector2i = Vector2i(124, 100)
const OVER: Vector2 = Vector2(52.0, -44.0)

var _rows: Array = []


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Combat", "Tide"]):
		return
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Feel").call("set_spell_light", true)
	if not await _start(preload("res://content/rooms/shore/shore_trial/shore_trial.tres")):
		return
	var rod: Actor = _foe(ROD, OPEN)
	await settle(150)
	await _far(rod)
	_rows.append(await _frames(rod, 7, 9))
	await _cast(rod, 0)
	_rows.append(await _windup_of(rod, 0, 3) + await _frames(rod, 5, 4))
	_wizard.set_place(rod.place() + Vector2(40.0, 6.0))
	await wait_for(func() -> bool: return rod.caster.is_winding(1), 600)
	await shot("fishing_rod_pull")
	_rows.append(await _windup_of(rod, 1, 2) + await _frames(rod, 6, 7))
	var log: Actor = PropBody.make(DRIFT)
	_wizard.get_parent().add_child(log)
	log.set_place(rod.place() + Vector2(104.0, 8.0))
	await _far(rod)
	await _cast(rod, 0)
	await wait_for(func() -> bool: return rod.seen.hook_state(0) == Hooks.State.STUCK, 240)
	_rows.append(await _frames(rod, 8, 6))
	await shot("fishing_rod_stuck")
	log.queue_free()
	await wait_for(func() -> bool: return not rod.hooks.is_busy(), 300)
	rod.health.health = rod.health.max_health * 0.4
	await _far(rod)
	await _cast(rod, 2)
	_rows.append(await _frames(rod, 8, 8))
	save(_wide_sheet(), "fishing_rod")


func _far(rod: Actor) -> void:
	rod.set_place(OPEN)
	_wizard.set_place(rod.place() + Vector2(118.0, 6.0))
	await settle(50)


## The wizard stands off, and it in the open, till it winds up its hand `hand`.
func _cast(rod: Actor, hand: int) -> void:
	await wait_for(func() -> bool:
		if not rod.caster.is_winding(hand):
			rod.set_place(OPEN)
		_wizard.set_place(rod.place() + Vector2(118.0, 6.0))
		return rod.caster.is_winding(hand), 900)


func _windup_of(rod: Actor, hand: int, count: int) -> Array[Image]:
	var found: Array[Image] = []
	for n in count:
		await wait_for(func() -> bool: return not rod.caster.is_winding(hand) or rod.seen.telegraph_progress() >= (n + 0.7) / count, 120)
		found.append(await _wide(rod))
	await wait_for(func() -> bool: return not rod.caster.is_winding(hand), 120)
	return found


func _frames(rod: Actor, count: int, every: int) -> Array[Image]:
	var found: Array[Image] = []
	for n in count:
		found.append(await _wide(rod))
		await settle(every - 1)
	return found


func _wide(rod: Actor) -> Image:
	return crop_round(await grab(), on_screen(rod.global_position + OVER), WIDE)


func _wide_sheet() -> Image:
	var cell: Vector2i = (_rows[0] as Array[Image])[0].get_size()
	var most: int = 0
	for row: Array[Image] in _rows:
		most = maxi(most, row.size())
	var sheet := Image.create_empty((cell.x + 2) * most, (cell.y + 2) * _rows.size(), false, (_rows[0] as Array[Image])[0].get_format())
	for r in _rows.size():
		var row: Array[Image] = _rows[r]
		for i in row.size():
			sheet.blit_rect(row[i], Rect2i(Vector2i.ZERO, cell), Vector2i((cell.x + 2) * i, (cell.y + 2) * r))
	return sheet
