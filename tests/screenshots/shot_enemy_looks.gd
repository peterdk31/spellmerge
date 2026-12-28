extends "res://tests/support/screenshot.gd"
## How the ordinary enemies move (docs/milestones/enemy-looks.md), each a sheet of strips, a state a
## row, its frames from left to right: standing, walking, winding up and casting, hurt from the right,
## dazed, dying, arriving. And a crowd of them in the crypt and in the graveyard.
##
## - `enemy_looks_<id>`: an enemy's sheet, at 2x.
## - `enemy_looks_crowd_crypt`, `enemy_looks_crowd_graveyard`: a crowd round the wizard.
##
## `-- --enemies=splinter,rime_crook` takes those alone (default: DONE, the ones done to the full),
## `--no-crowd` leaves the crowds out, `--tag=old` puts a tag on each name (old beside new).

const DONE: PackedStringArray = ["splinter", "rime_crook", "ember_imp", "storm_fork", "spitter", "tomb_cudgel", "bone_husk", "bone_scepter", "crypt_mite", "fallen_fire", "fallen_frost", "fallen_storm", "grave_lantern", "pallbearer", "shepherd", "paddle", "blowpipe", "rain_stick", "moth_rod", "parasol", "palm_crook", "torch"]
const Motion := preload("res://gameplay/feel/spawn_motions/spawn_motion.gd")
## How high a leaping body is seen from as it comes down (px).
const LEAP_SEEN: float = 70.0
## Stands and does nothing, on its team's board.
const POST: AIProfile = preload("res://content/enemies/profiles/post.tres")
const DAZE_LEFT: int = 60
const COLUMNS: int = 10
const HALF: Vector2i = Vector2i(24, 24)
const MIDDLE: Vector2 = Vector2(0.0, -14.0)
## The frame of one half a cell taller, and how tall one is at least that takes it (px, its margin with it).
const TALL_HALF: Vector2i = Vector2i(32, 32)
const TALL_MIDDLE: Vector2 = Vector2(0.0, -22.0)
const TALL_FROM: float = 42.0
const ZOOM: int = 2
## The crowds' kinds, by biome, and how many stand in each.
const CROWDS: Dictionary = {
	&"crypt": ["splinter", "rime_crook", "ember_imp", "crypt_mite", "bone_husk", "storm_fork", "splinter", "crypt_mite", "spitter", "bone_scepter", "tomb_cudgel", "splinter"],
	&"graveyard": ["rime_crook", "bone_husk", "fallen_fire", "fallen_frost", "fallen_storm", "grave_lantern", "pallbearer", "tomb_cudgel", "rime_crook", "crypt_mite", "moth_rod"],
}
const CROWD: int = 24

var _flow: Node = null
var _tag: String = ""
## The frame cut out round a body.
var _half: Vector2i = HALF
var _middle: Vector2 = MIDDLE


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Combat"]):
		return
	var ids: PackedStringArray = DONE
	var crowds: bool = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--enemies="):
			ids = arg.trim_prefix("--enemies=").split(",", false)
		elif arg.begins_with("--tag="):
			_tag = "_" + arg.trim_prefix("--tag=")
		elif arg == "--no-crowd":
			crowds = false
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Feel").call("set_spell_light", true)
	if not ids.is_empty():
		var wizard: Actor = await _start(&"crypt")
		if wizard == null:
			return
		for id in ids:
			await _sheet_of(id, wizard)
	if crowds:
		for biome: StringName in CROWDS:
			await _crowd(biome)


## A run of one room of `biome` with nobody else in it; its wizard, unhurt for good.
func _start(biome: StringName) -> Actor:
	for item: Resource in root.get_node("Registry").call("get_all", &"rooms"):
		var room := item as RoomBase
		if room == null or room.biome != biome or not room.hosts(&"fight"):
			continue
		_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), room, &"", RoomKind.FILL_NONE))
		if not _flow.call("start_run", 0):
			break
		await settle(90)
		var wizard := _flow.call("get_wizard", 0) as Actor
		wizard.health.protect(100000.0)
		return wizard
	fail("no %s room to stand in" % biome)
	return null


func _data(id: String) -> EnemyBase:
	return root.get_node("Registry").call("get_resource", &"enemies", StringName(id)) as EnemyBase


func _sheet_of(id: String, wizard: Actor) -> void:
	var data: EnemyBase = _data(id)
	if data == null:
		fail("no enemy %s" % id)
		return
	var side: Vector2 = wizard.global_position + Vector2(-96.0, -30.0)
	var rows: Array = []
	# Standing.
	var body: Actor = _foe(data, side, true)
	var tall: bool = Motion.body_height(body) >= TALL_FROM
	_half = TALL_HALF if tall else HALF
	_middle = TALL_MIDDLE if tall else MIDDLE
	await settle(30)
	rows.append(await _strip(body, 9))
	# Hurt, from the right: a blow of a tenth of its health.
	root.get_node("Combat").call("hit", wizard.id, body, data.max_health * 0.1, Vector2.LEFT, 40.0)
	var hurt: Array[Image] = await _strip(body, 3)
	# Dazed: how a broken wind-up reels it too.
	await settle(20)
	root.get_node("Combat").call("daze", body.id, 1.5)
	await settle(12)
	var dazed: Array[Image] = await _strip(body, 7)
	# Dying of a blow from the right.
	await settle(DAZE_LEFT)
	var at: Vector2 = body.global_position
	root.get_node("Combat").call("hit", wizard.id, body, data.max_health * 10.0, Vector2.LEFT, 40.0)
	var dying: Array[Image] = await _strip_at(at, 5)
	# Until its pieces are gone.
	await settle(170)
	# Walking to the right, then its first wind-up and cast.
	body = _foe(data, side + Vector2(-20.0, 0.0), true)
	if data.move_speed > 0.0:
		var walker := Walker.new()
		body.add_child(walker)
		body.drive(walker)
		await settle(12)
		rows.append(await _strip(body, 4))
	body.queue_free()
	await settle(40)
	body = _foe(data, side)
	# One that only mends casts at a hurt one of its own.
	var hurt_one: Actor = _foe(_data("bone_husk"), side + Vector2(-70.0, 0.0), false, POST) if not data.staffs.is_empty() and data.staffs[0].uses == ([StaffUses.HEAL_ALLY] as Array[StringName]) else null
	if hurt_one != null:
		body.mover.speed = 0.0
		await settle(40)
		hurt_one.health.take(hurt_one.health.max_health * 0.7)
	if await wait_for(func() -> bool: return body.seen.is_telegraphing(), 900):
		rows.append(await _windup(body))
		if data.move_speed <= 0.0 and not (body.get_node(^"CreatureLook") as CreatureLook).planted:
			# What gets about by leaping: its way up and down, the picture going with it.
			rows.append(await _leap(body))
	else:
		print("SHOT: %s wound nothing up" % id)
	if hurt_one != null:
		hurt_one.queue_free()
	rows.append_array([hurt, dazed, dying])
	body.queue_free()
	await settle(60)
	# Arriving, in the style its room gives it.
	var style: SpawnStyle = _flow.call("spawn_style_for", data)
	body = RoomContents.make_body(data) as Actor
	body.get_node(^"AIController").free()
	body.position = side
	body.spawn(style.seconds, style.id)
	wizard.get_parent().add_child(body)
	await wait_for(func() -> bool: return body.spawn_share() >= style.mark_end, 240)
	var left: int = roundi(style.seconds * (1.0 - style.mark_end) * 60.0)
	rows.append(await _strip(body, maxi((left + 24) / COLUMNS, 1)))
	body.queue_free()
	await settle(60)
	save(_sheet(rows), "enemy_looks_%s%s" % [id, _tag])


## COLUMNS frames of `body`, one every `every` frames.
func _strip(body: Actor, every: int) -> Array[Image]:
	var frames: Array[Image] = []
	for i in COLUMNS:
		if is_instance_valid(body):
			frames.append(crop_round(await grab(), on_screen(body.global_position + _middle), _half))
		await settle(maxi(every - 1, 1))
	return frames


func _strip_at(at: Vector2, every: int) -> Array[Image]:
	var frames: Array[Image] = []
	for i in COLUMNS:
		frames.append(crop_round(await grab(), on_screen(at + _middle), _half))
		await settle(maxi(every - 1, 1))
	return frames


## The wind-up `body` is in, in six frames, and the four after its cast.
func _windup(body: Actor) -> Array[Image]:
	var frames: Array[Image] = []
	for i in 6:
		var share: float = [0.05, 0.25, 0.45, 0.65, 0.82, 0.95][i]
		await wait_for(func() -> bool: return not body.seen.is_telegraphing() or body.seen.telegraph_progress() >= share, 90)
		frames.append(crop_round(await grab(), on_screen(body.global_position + _middle), _half))
	await wait_for(func() -> bool: return not body.seen.is_telegraphing(), 90)
	for i in 4:
		frames.append(crop_round(await grab(), on_screen(body.global_position + _middle), _half))
		await settle(3)
	return frames


## The next leap `body` makes: three frames up, and seven down onto the floor (its top is over the screen).
func _leap(body: Actor) -> Array[Image]:
	var frames: Array[Image] = []
	await wait_for(func() -> bool: return not body.seen.is_airborne(), 240)
	await wait_for(func() -> bool: return body.seen.is_airborne(), 900)
	for i in COLUMNS:
		if i == 3:
			var last: Array[float] = [body.seen.air_height()]
			await wait_for(func() -> bool:
				var was: float = last[0]
				last[0] = body.seen.air_height()
				return last[0] < was and last[0] < LEAP_SEEN, 240)
		frames.append(crop_round(await grab(), on_screen(body.global_position + Vector2(0.0, -14.0 - body.seen.air_height())), HALF))
		await settle(3)
	return frames


## The strips under each other, at ZOOM.
func _sheet(rows: Array) -> Image:
	var cell: Vector2i = (rows[0] as Array[Image])[0].get_size()
	var sheet := Image.create_empty((cell.x + 2) * COLUMNS, (cell.y + 2) * rows.size(), false, (rows[0] as Array[Image])[0].get_format())
	for r in rows.size():
		var row: Array[Image] = rows[r]
		for i in row.size():
			sheet.blit_rect(row[i], Rect2i(Vector2i.ZERO, cell), Vector2i((cell.x + 2) * i, (cell.y + 2) * r))
	sheet.resize(sheet.get_width() * ZOOM, sheet.get_height() * ZOOM, Image.INTERPOLATE_NEAREST)
	return sheet


## A crowd of `biome`'s round the wizard, fighting.
func _crowd(biome: StringName) -> void:
	var wizard: Actor = await _start(biome)
	if wizard == null:
		return
	var kinds: Array = CROWDS[biome]
	var foes: Array[Actor] = []
	for i in CROWD:
		var way: Vector2 = Vector2.from_angle(TAU * float(i) / float(CROWD) + 0.2)
		foes.append(_foe(_data(kinds[i % kinds.size()]), wizard.global_position + way * Vector2(90.0 + 35.0 * float(i % 4), 60.0 + 24.0 * float(i % 4))))
	await settle(75)
	save(await grab(), "enemy_looks_crowd_%s%s" % [biome, _tag])
	for foe in foes:
		if is_instance_valid(foe):
			foe.queue_free()
	await settle(30)


## The enemy `data` at `at`; `idle`: nobody plays it, so it only stands; `profile`: it plays by that.
func _foe(data: EnemyBase, at: Vector2, idle: bool = false, profile: AIProfile = null) -> Actor:
	var body := data.scene.instantiate() as Actor
	body.data = data
	if idle:
		body.get_node(^"AIController").free()
	elif profile != null:
		(body.get_node(^"AIController") as AIController).profile = profile
	root.add_child(body)
	body.set_place(at)
	return body


## Walks its body to the right, and does nothing else.
class Walker:
	extends ActorController

	func think(actor: Actor, _delta: float) -> void:
		actor.intent.move = Vector2.RIGHT
