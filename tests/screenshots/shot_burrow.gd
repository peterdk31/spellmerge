extends "res://tests/support/relic_clip.gd"
## The Burrow card in play (content/spells/carriers/burrow/; the owner, 2026-12-24), on a floor laid in slabs (`crypt`)
## and a loose one (`shore`): player one drills in, is steered round under the ground and bursts up under two husks,
## player two looking on. A clip each, a sheet of its moments, and a close-up of the drilling in and the bursting out.
##
## `-- <clip>` takes that one alone.

const ROOMS: Dictionary[String, RoomBase] = {
	"crypt": preload("res://content/rooms/crypt/arena_04.tres"),
	"shore": preload("res://content/rooms/shore/shore_trial/shore_trial.tres"),
}
const STAFF: StaffBase = preload("res://content/wizard/staffs/dev/dev.tres")
const CARDS: Array[StringName] = [&"burrow"]
const CLOSE := Vector2i(36, 32)
const TICKS: int = 141
const CAST_AT: int = 12


func take() -> void:
	var only: PackedStringArray = OS.get_cmdline_user_args()
	if not _seat_two():
		return
	for clip in ROOMS:
		if not only.is_empty() and not only.has(clip):
			continue
		if not await _start(ROOMS[clip], [] as Array[StringName]) or not await _burrow(clip):
			return


func _burrow(clip: String) -> bool:
	var middle: Vector2 = _clear_spot(Vector2(128.0, 48.0))
	if not middle.is_finite():
		fail("no clear floor in %s" % clip)
		return false
	_put(_one, middle + Vector2(-96.0, 16.0))
	_put(_two, middle + Vector2(-110.0, -34.0))
	var foes: Array[Actor] = []
	for at: Vector2 in [Vector2(84.0, 4.0), Vector2(112.0, -12.0)]:
		var foe := (HUSK as EnemyBase).scene.instantiate() as Actor
		foe.data = HUSK
		_stand(foe, middle + at)
		foe.drive(null)
		foes.append(foe)
	var spells: Node = root.get_node("Spells")
	spells.call("install_staff", _one.id, 0, spells.call("compile_staff", CARDS, STAFF))
	await settle(20)
	var health: float = foes[0].health.health + foes[1].health.health
	var frames: Array[Image] = []
	var near: Array[Image] = []
	for tick in TICKS:
		if tick == CAST_AT:
			_walks[0].held = 0
			_walks[0].move = Vector2(0.75, 0.55)
		elif tick == 48:
			_walks[0].move = Vector2(0.95, -0.3)
		elif tick == 85:
			_walks[0].move = Vector2(0.8, -0.35)
		if _walks[0].held == 0 and _one.is_gone() and _one.place().x > middle.x + 88.0:
			_walks[0].held = -1
			_walks[0].move = Vector2.ZERO
		if tick % EVERY == 0:
			var picture: Image = await grab()
			frames.append(crop_round(picture, on_screen(middle), HALF))
			near.append(crop_round(picture, on_screen(_one.place() + Vector2(0.0, -12.0)), CLOSE))
		await settle(1)
	if foes[0].health.health + foes[1].health.health >= health:
		fail("it did not strike the two in %s: it is at %s, they at %s" % [clip, _one.place(), foes[0].place()])
	_keep(frames, "burrow_%s" % clip)
	_strip(near, "burrow_%s_close" % clip)
	for foe in foes:
		if is_instance_valid(foe):
			foe.queue_free()
	return true


## The first moments of `near` and the ones round its coming up, a row each, three times as large.
func _strip(near: Array[Image], shot: String) -> void:
	var size: Vector2i = near[0].get_size()
	var sheet := Image.create((size.x + 2) * 10 - 2, (size.y + 2) * 3 - 2, false, near[0].get_format())
	for i in 30:
		var from: Image = near[mini(CAST_AT / EVERY + i + (0 if i < 10 else 4 if i < 20 else 11), near.size() - 1)]
		sheet.blit_rect(from, Rect2i(Vector2i.ZERO, size), Vector2i((i % 10) * (size.x + 2), (i / 10) * (size.y + 2)))
	sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	save(sheet, shot)
