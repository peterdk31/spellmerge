extends "res://tests/support/relic_clip.gd"
## The two relics that hover, in play (the owner, 2026-12-22), in a crypt arena with a pit:
##
## - `thistledown`: player one uses Thistledown and walks over a pillar's ground and the pit, turns back
##   and lets it end over the pit: it dips, the ring closes, and it falls and comes back on the lip.
## - `trailing_hem`: a husk that wears Trailing Hem by its data comes for player one over the pit, straight
##   from its far side, and player one, who wears it too, walks out to meet it and hangs over the pit.

const USED: StringName = &"thistledown"
const WORN: StringName = &"trailing_hem"

var _lip: Vector2 = Vector2.ZERO
var _far: float = 0.0


func take() -> void:
	if not _seat_two():
		return
	for clip: Array in [[USED, _for_a_while], [WORN, _for_good]]:
		if not await _start(PIT_ROOM, [clip[0]] as Array[StringName]):
			return
		var pit: Array = _pit()
		if pit.is_empty():
			fail("no pit to float over")
			return
		_lip = pit[0]
		_far = pit[1]
		if not await (clip[1] as Callable).call():
			return


func _middle() -> Vector2:
	return Vector2((_lip.x + _far) * 0.5 - 24.0, _lip.y)


func _for_a_while() -> bool:
	_stand(PropBody.make(STONE), _lip + Vector2(-46.0, 6.0))
	_put(_one, _lip + Vector2(-90.0, 0.0))
	_put(_two, _lip + Vector2(-90.0, 14.0))
	await settle(60)
	var health: float = _one.health.health
	var frames: Array[Image] = []
	var fell: bool = false
	for tick in 330:
		if tick == 12:
			_use(USED)
		elif tick == 24:
			_walks[0].move = Vector2.RIGHT
		if _one.place().x > _far + 12.0:
			_walks[0].move = Vector2.LEFT
		elif _walks[0].move == Vector2.LEFT and _one.place().x < lerpf(_lip.x, _far, 0.5):
			_walks[0].move = Vector2.ZERO
		fell = fell or _one.is_falling()
		if tick % EVERY == 0:
			frames.append(crop_round(await grab(), on_screen(_middle()), HALF))
		await settle(1)
	if not fell or _one.is_falling() or _one.health.health >= health:
		fail("it did not fall as its hover ended over the pit, and come back: %s" % _one.place())
		return false
	_keep(frames, "thistledown")
	return true


func _for_good() -> bool:
	_put(_one, _lip + Vector2(-70.0, 0.0))
	_put(_two, _lip + Vector2(-90.0, 24.0))
	var data := HUSK.duplicate() as EnemyBase
	data.relics = [WORN] as Array[StringName]
	data.staffs = [] as Array[StaffCards]
	data.contact_damage = 0
	var foe := data.scene.instantiate() as Actor
	foe.data = data
	_stand(foe, Vector2(_far + 30.0, _lip.y))
	await settle(50)
	var frames: Array[Image] = []
	var over: bool = false
	for tick in 210:
		if tick == 10:
			_walks[0].move = Vector2.RIGHT
		if _one.place().x > lerpf(_lip.x, _far, 0.35):
			_walks[0].move = Vector2.ZERO
		over = over or _grid.is_hole(foe.place())
		if _one.is_falling() or foe.is_falling():
			fail("one of them fell")
			return false
		if tick % EVERY == 0:
			frames.append(crop_round(await grab(), on_screen(_middle()), HALF))
		await settle(1)
	if not over or not _grid.is_hole(_one.place()):
		fail("they did not meet over the pit: %s and %s" % [_one.place(), foe.place()])
		return false
	_keep(frames, "trailing_hem")
	return true
