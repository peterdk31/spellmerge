extends "res://tests/support/screenshot.gd"
## Strips of how the Crutch and the Cane move (docs/milestones/boss-duo.md), filmed in the game as they are drawn in
## it, springs, cues and all: how the fight opens, each attack from its wind-up to its follow-through, what they
## do between, a hit on one that the other starts at, and one tied to the other. Their AI is off: they do what is
## asked of them. Named after the script (`-- opening shove`) only those strips are filmed.
##
##   godot --path . --fixed-fps 60 --script res://tests/screenshots/shot_crutch_moves.gd

const BotScript := preload("res://bench/bots/bot.gd")
const TWO: Array[StringName] = [&"crutch", &"cane"]
## How much of the world a picture of a strip shows (px each way from its middle), and how far over the feet that is.
const HALF: Vector2i = Vector2i(92, 86)
const UP: float = 44.0


## A driver that presses what it is told, and winds up and stands through a phase change as an AI does.
class Told extends ActorController:
	var winds: float = 0.0
	var winds_for: float = 0.0
	var staff: int = -1
	var stands: float = 0.0

	func press(body: Actor, at: int, way: Vector2) -> void:
		staff = at
		winds_for = maxf((body.caster.staff_of(at) as StaffBase).wind_up, 0.05)
		winds = winds_for
		body.intent.aim = way

	func think(body: Actor, delta: float) -> void:
		winds = maxf(winds - delta, 0.0)
		stands = maxf(stands - delta, 0.0)
		body.intent.pressed_bits = 1 << staff if staff >= 0 else 0
		body.intent.held_bits = body.intent.pressed_bits
		staff = -1

	func is_telegraphing() -> bool:
		return winds > 0.0

	func telegraph_progress() -> float:
		return 1.0 - winds / winds_for if winds > 0.0 else 0.0

	func is_transitioning() -> bool:
		return stands > 0.0

	func phase_started(_body: Actor, phase: EnemyPhase) -> void:
		stands = phase.transition


var _flow: Node = null
var _player: Actor = null
var _told: Array[Told] = []
var _middle: Vector2 = Vector2.ZERO


func take() -> void:
	if not need(["Registry", "Flow", "Events", "Combat"]):
		return
	_flow = root.get_node("Flow")
	var bot := BotScript.new()
	if not bot.join(0, BotScript.Mode.IDLER, root.get_node("PlayerInput"), _flow):
		fail("no player")
		return
	SessionRules.machine().boss_intros = 0
	_flow.call("start_run", 0)
	await settle(30)
	_player = _flow.call("get_wizard", 0) as Actor
	if _player == null:
		fail("no player")
		return
	_player.health.protect(10000.0)
	_middle = _player.place() + Vector2(120.0, -30.0)
	for left in 2:
		var two: Array[Actor] = await _stand()
		if two.is_empty():
			fail("they did not come")
			return
		if left == 0:
			await _strip("opening", _middle, 8, 9, Vector2i(120, 86))
			await settle(60)
			for one in 2:
				await _attacks(two, one, "%s_first" % TWO[one])
			await _strip("idle", _middle, 8, 26, Vector2i(120, 86))
			root.get_node("Combat").call("hit", _player.id, two[0], 5.0)
			await _strip("beside_hit", _middle, 8, 4, Vector2i(120, 86))
			await _pass(two)
			_place(two)
			await settle(30)
		two[0].set_place(_middle + Vector2(-40.0, 0.0))
		two[1].set_place(_middle + Vector2(40.0, 4.0))
		await settle(40)
		root.get_node("Combat").call("hit", -1, two[1 - left], 100000.0)
		await _strip("%s_takes_up" % TWO[left], _middle, 16, 15, Vector2i(120, 92))
		await settle(40)
		await _attacks(two, left, "%s_last" % TWO[left])
		root.get_node("Combat").call("hit", -1, two[left], 100000.0)
		await _strip("%s_ends" % TWO[left], two[left].place() if is_instance_valid(two[left]) else _middle, 8, 9, Vector2i(120, 86))
		await settle(160)


## Every staff of `two[one]`, one strip each, the other aside.
func _attacks(two: Array[Actor], one: int, called: String) -> void:
	var body: Actor = two[one]
	var other: Actor = two[1 - one] if is_instance_valid(two[1 - one]) and not two[1 - one].is_dying() else null
	var entries: Array[StaffCards] = body.staff_entries()
	for at in entries.size():
		if other != null:
			other.set_place(_middle + Vector2(-260.0, 0.0))
		body.set_place(_middle + Vector2(-30.0, 0.0))
		_player.set_place(_middle + Vector2(78.0, 0.0))
		await settle(50)
		# (Its hands are fewer than its staffs: each is taken up as its AI would.)
		body.inventory.take_up(entries[at], 0)
		await settle(2)
		var staff: StaffBase = entries[at].staff
		_told[one].press(body, 0, Vector2.RIGHT)
		var frames: int = ceili((staff.wind_up + 0.6) * 60.0 / 9.0)
		await _strip("%s_%d_%s" % [called, at, staff.display_name.to_snake_case().replace(",", "").replace(" ", "_")], _middle, 10, frames)
		await settle(150)
	if other != null:
		_place(two)
		await settle(40)


## The Cane goes by the Crutch.
func _pass(two: Array[Actor]) -> void:
	two[0].set_place(_middle)
	two[1].set_place(_middle + Vector2(-90.0, 10.0))
	await settle(400)
	two[1].intent.move = Vector2.RIGHT
	await _strip("passing", _middle, 10, 8, Vector2i(120, 86))
	two[1].intent.move = Vector2.ZERO


## `count` pictures round `at`, `apart` frames between them, side by side in rows of eight as the shot `called`.
func _strip(called: String, at: Vector2, count: int, apart: int, half: Vector2i = HALF) -> void:
	var asked: PackedStringArray = OS.get_cmdline_user_args()
	var wanted: bool = asked.is_empty()
	for word: String in asked:
		wanted = wanted or called.contains(word)
	if not wanted:
		await settle(count * apart)
		return
	var pictures: Array[Image] = []
	for i in count:
		pictures.append(crop_round(await grab(), on_screen(at + Vector2(0.0, -UP)), half))
		await settle(maxi(apart - 1, 1))
	var size: Vector2i = pictures[0].get_size()
	var across: int = mini(count, 5 if count % 5 == 0 else 4)
	var sheet := Image.create_empty((size.x + 4) * across, (size.y + 4) * ceili(float(count) / float(across)), false, pictures[0].get_format())
	for i in count:
		sheet.blit_rect(pictures[i], Rect2i(Vector2i.ZERO, size), Vector2i((i % across) * (size.x + 4), (i / across) * (size.y + 4)))
	save(sheet, "crutch_move_%s" % called)


## The two afresh in a room with nothing else in it.
func _stand() -> Array[Actor]:
	var combat: Node = root.get_node("Combat")
	for look in 6:
		for enemy: Variant in (_flow.get("_enemies") as Array).duplicate():
			if is_instance_valid(enemy):
				combat.call("hit", -1, enemy as Node, 100000.0)
		await settle(40)
	await _clear_floor()
	EventBus.of(root).dev_spawn_requested.emit(0, TWO[0])
	await settle(2)
	var two: Array[Actor] = [_find(TWO[0]), _find(TWO[1])]
	if two[0] == null or two[1] == null:
		return []
	_told.clear()
	for body in two:
		var told := Told.new()
		root.add_child(told)
		body.drive(told)
		_told.append(told)
	_place(two)
	await settle(2)
	return two


func _clear_floor() -> void:
	root.get_node("Items").call("clear")
	await settle(4)


func _place(two: Array[Actor]) -> void:
	_player.set_place(_middle + Vector2(0.0, 74.0))
	two[0].set_place(_middle + Vector2(-34.0, 0.0))
	two[1].set_place(_middle + Vector2(34.0, 0.0))


func _find(id: StringName) -> Actor:
	for enemy: Variant in _flow.get("_enemies"):
		var body: Actor = enemy as Actor if is_instance_valid(enemy) else null
		if body != null and body.data != null and body.data.id == id and not body.is_dying():
			return body
	return null
