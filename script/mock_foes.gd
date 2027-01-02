extends "res://tests/support/relic_clip.gd"
## Throwaway: the crypt candidates at work. `-- <id>` one of them.
static var ROOM: RoomBase = load("res://content/rooms/crypt/%s.tres" % (OS.get_environment("ROOM") if OS.get_environment("ROOM") != "" else "arena_01"))
const DEV: StaffBase = preload("res://content/wizard/staffs/dev/dev.tres")
const VIEW := Vector2i(150, 96)
const SKIP: int = 4

class Pilot:
	extends FrameSource
	var move: Vector2 = Vector2.ZERO
	var aim: Vector2 = Vector2.LEFT
	var held: int = -1
	func fill_frame(frame: InputFrame, _delta: float) -> void:
		frame.set_move(move)
		frame.set_aim(aim)
		if held >= 0:
			frame.hold(held, true)

var _pilot := Pilot.new()
var _mid: Vector2
var _foe: Actor
var _foes: Array[Actor] = []
var _t: int = 0
var _hurt: Array = []
var _told_at: int = -1
var _opens: int = 0
var _phase: int = 0
var _mark: int = 0
var _was_open: bool = false
var _look: Vector2
var _dull: int = 0
var _gone_at: int = -1

func _init() -> void:
	pin_room = false
	warm_first = OS.get_environment("DRY") == ""

func take() -> void:
	var id: String = OS.get_cmdline_user_args()[0]
	if not need(["PlayerInput", "Flow", "Projectiles", "Frames", "Registry", "Hud"]):
		return
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Frames").call("set_source", 0, _pilot)
	(root.get_node("Hud") as CanvasLayer).visible = false
	root.get_node("Feel").call("set_spell_light", id == "sheet")
	var flow: Node = root.get_node("Flow")
	flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), ROOM, &"", RoomKind.FILL_NONE))
	flow.call("start_run", 0)
	await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null, 300)
	_one = flow.call("get_wizard", 0) as Actor
	_world = _one.get_parent() as Node2D
	_grid = _one.projectiles.grid()
	await settle(60)
	_one.health.max_health = 1000.0
	_one.health.health = 1000.0
	for half: Vector2 in [Vector2(150, 90), Vector2(144, 72), Vector2(128, 72), Vector2(120, 64), Vector2(112, 56), Vector2(96, 48)]:
		_mid = _clear_spot(half)
		if _mid.is_finite():
			print("CLEAR ", half)
			break
	print("MID ", _mid, " bounds ", _one.projectiles.bounds(), " speed ", _one.mover.speed)
	var spells: Node = root.get_node("Spells")
	spells.call("install_staff", _one.id, 0, spells.call("compile_staff", [&"bolt"] as Array[StringName], DEV))
	EventBus.of(root).damage_dealt.connect(_on_damage)
	if id != "probe":
		await call("film_" + id)

func _on_damage(a: Variant = null, b: Variant = null, c: Variant = null, d: Variant = null, e: Variant = null, f: Variant = null, g: Variant = null, h: Variant = null, i: Variant = null) -> void:
	_hurt.append([_t, a, b, c, d])

func _spawn(id: String, at: Vector2, mind: bool = true, hp: float = 0.0) -> Actor:
	var data := root.get_node("Registry").call("get_resource", &"enemies", StringName(id)) as EnemyBase
	var body := RoomContents.make_body(data, false) as Actor
	_stand(body, _mid + at)
	if hp > 0.0:
		body.health.max_health = hp
		body.health.health = hp
	if not mind:
		body.drive(null)
	_foes.append(body)
	return body

func _roll(clip: String, ticks: int, each: Callable) -> void:
	var dir: String = "%s/%s" % [SHOTS_DIR, clip]
	DirAccess.make_dir_recursive_absolute(dir)
	var n: int = 0
	var was: String = ""
	var dry: bool = OS.get_environment("DRY") != ""
	for tick in ticks:
		_t = tick
		each.call()
		var now: String = "gone" if not is_instance_valid(_foe) or _foe.is_down() else "open" if _foe.combat.open_left(_foe.id) > 0.0 else "winds" if _foe.seen.is_telegraphing() else "under" if _foe.is_gone() else "-"
		if now == "gone" and _gone_at < 0:
			_gone_at = tick
		if now != was:
			print("%5.2f %s  foe %s me %s" % [tick / 60.0, now, (_foe.place() - _mid).round() if is_instance_valid(_foe) else null, (_one.place() - _mid).round()])
			was = now
		_dull = _dull + 1 if now == "-" and _opens > 0 else 0
		if tick % SKIP == 0 and not dry and _dull < int({"root_stave": 36, "whirl_rod": 36, "twain_staff": 36, "glare_rod": 72}.get(clip, 100)) and tick > 16 and (_gone_at < 0 or tick < _gone_at + 40):
			var picture: Image = await grab()
			crop_round(picture, on_screen(_look), VIEW).save_png("%s/%04d.png" % [dir, n])
			n += 1
		await settle(1)
	for h: Array in _hurt:
		print("  hit %5.2f actor %s target %s %s %s" % [h[0] / 60.0, h[1], h[2], h[3], h[4]])
	print("ME lost ", 1000.0 - _one.health.health)

func _wound() -> float:
	return _foe.seen.telegraph_progress() if _state() == "winds" else 0.0

func _cards(cards: Array[StringName]) -> void:
	var spells: Node = root.get_node("Spells")
	spells.call("install_staff", _one.id, 0, spells.call("compile_staff", cards, DEV))

func _state() -> String:
	if not is_instance_valid(_foe) or _foe.is_down():
		return "gone"
	return "open" if _foe.combat.open_left(_foe.id) > 0.0 else "winds" if _foe.seen.is_telegraphing() else "under" if _foe.is_gone() else "-"

## Counts its openings, so a second pass plays otherwise.
func _count() -> void:
	var open: bool = _state() == "open"
	if open and not _was_open:
		_opens += 1
		_mark = _t
	_was_open = open
	if open and _opens == 2 and _t == _mark + (130 if _foe.data.id == &"hoar_stave" else 40):
		_foe.health.health = minf(_foe.health.health, 20.0)
	_pilot.move = Vector2.ZERO
	_pilot.held = -1
	if is_instance_valid(_foe):
		_pilot.aim = (_foe.place() + Vector2(0, -12) - _one.place() - Vector2(0, -12)).normalized()

func _go(to: Vector2) -> bool:
	var way: Vector2 = _mid + to - _one.place()
	_pilot.move = way.normalized() if way.length() > 4.0 else Vector2.ZERO
	return way.length() <= 4.0


func film_root_stave() -> void:
	_put(_one, _mid + Vector2(-56, 24))
	_look = _mid + Vector2(0, -6)
	_foe = _spawn("root_stave", Vector2(60, -10), true, 400.0)
	await _roll("root_stave", 860, func() -> void:
		_count()
		var s: String = _state()
		if s == "open" and _t > _mark + 20:
			_pilot.held = 0
		elif _opens == 1 and (s == "under" or _wound() > 0.9):
			var way: Array[Vector2] = [Vector2(-120, -40), Vector2(-96, -70), Vector2(40, -70)]
			if _go(way[mini(_phase, 2)]):
				_phase += 1)

func film_glare_rod() -> void:
	_put(_one, _mid + Vector2(74, 44))
	_look = _mid + Vector2(-8, -12)
	_foe = _spawn("glare_rod", Vector2(-95, 20), true, 400.0)
	_spawn("crypt_mite", Vector2(-4, 2), false)
	_spawn("crypt_mite", Vector2(34, -4), false)
	await _roll("glare_rod", 660, func() -> void:
		_count()
		var s: String = _state()
		if s == "open":
			_pilot.held = 0 if _t > _mark + 15 else -1
		elif _opens == 1 and s == "winds" and _wound() > 0.5 or _opens == 1 and _phase == 1:
			_phase = 1
			if _go(Vector2(74, -84)):
				_go(Vector2(20, -96)))

func film_rune_stave() -> void:
	_put(_one, _mid + Vector2(96, 10))
	_look = _mid + Vector2(0, -6)
	_foe = _spawn("rune_stave", Vector2(-106, 0), true, 400.0)
	var husk: Actor = null
	await _roll("rune_stave", 760, func() -> void:
		_count()
		if _opens == 1 and _t > _mark + 70 and _t < _mark + 135:
			# Walks back at it, over a rune that is ready.
			_go(Vector2(20, 2))
		elif _opens == 1 and _t > _mark + 135:
			_go(Vector2(100, 24))
		elif _opens == 2:
			# Between the runes that lie ready, up to it, and only then shoots.
			if _t > _mark + 45:
				if _go(Vector2(-34, 8)) or _one.place().x < _mid.x - 10.0:
					_pilot.held = 0)

func film_hush_staff() -> void:
	_put(_one, _mid + Vector2(104, 6))
	_look = _mid + Vector2(0, -6)
	_foe = _spawn("hush_staff", Vector2(-110, 0), true, 400.0)
	var fields: CarrierField = CarrierField.of(root.get_node("Spells") as SpellRuntime)
	await _roll("hush_staff", 900, func() -> void:
		_count()
		var s: String = _state()
		if fields.field_count() == 0 and _opens == 1 and _t > _mark + 10:
			_mark = -1
		if _opens == 1 and fields.field_count() > 0 and _mark == -1:
			# Its second field: shots of our own go into it, then a step out of the way.
			_phase += 1
			if _phase < 95:
				_pilot.held = 0
			else:
				_go(Vector2(70, -66))
		elif s == "open" and _opens == 2:
			_pilot.held = 0
		if _t % 40 == 0 and fields.field_count() > 0:
			print("    field %5.2f holds %d fields %d slots %s life %s" % [_t / 60.0, fields.held_count(), fields.field_count(), fields._fd_slot, _one.projectiles.get_life_of(fields._fd_slot[0]) if _one.projectiles.has_method("get_life_of") else -1]))

func film_whirl_rod() -> void:
	_put(_one, _mid + Vector2(70, 62))
	_look = _mid + Vector2(-12, 10)
	_foe = _spawn("whirl_rod", Vector2(-100, 20), true, 400.0)
	await _roll("whirl_rod", 660, func() -> void:
		_count()
		if _opens == 1 and _state() == "-":
			_go(Vector2(60, 10))
		if _state() == "open":
			if _opens == 2:
				_go(Vector2(30, 0))
			_pilot.held = 0)

func film_twain_staff() -> void:
	_put(_one, _mid + Vector2(84, 4))
	_look = _mid + Vector2(-4, -6)
	_foe = _spawn("twain_staff", Vector2(-70, 0), true, 400.0)
	var mites: Array[Actor] = []
	for at: Vector2 in [Vector2(-96, -34), Vector2(-112, 26), Vector2(-120, -6)]:
		mites.append(_spawn("crypt_mite", at, false))
	await _roll("twain_staff", 720, func() -> void:
		_count()
		var s: String = _state()
		if s == "open" and _opens == 1 and _t == _mark + 1:
			for mite in mites:
				if is_instance_valid(mite):
					mite.drive(mite.home_controller)
		var near: Actor = null
		for mite in mites:
			if is_instance_valid(mite) and not mite.is_down() and _opens >= 1:
				near = mite
		if near != null:
			_pilot.aim = (near.place() - _one.place()).normalized()
			_pilot.held = 0 if _t > _mark + 50 else -1
		elif s == "winds" and _opens == 1 and _wound() > 0.72:
			_go(Vector2(-60, -70))
		elif s == "open" and _opens == 2:
			_pilot.held = 0)

func film_room() -> void:
	await settle(20)
	_one.health.protect(1000.0)
	save(await grab(), "room")

func film_sheet() -> void:
	_put(_one, _mid + Vector2(0, 52))
	_pilot.aim = Vector2.UP
	var ids: PackedStringArray = ["ember_imp", "rime_crook", "storm_fork", "brand_stave", "tide_rod", "hoar_stave", "whirl_rod", "glare_rod", "twain_staff", "root_stave"]
	for n in ids.size():
		_spawn(ids[n], Vector2(-189 + 42 * n, -16), false)
	await settle(12)
	for k in 4:
		await settle(100)
		var picture: Image = await grab()
		print("ZERO ", on_screen(_mid), " one ", on_screen(_mid + Vector2(34, 0)))
		picture.save_png("%s/sheet%d.png" % [SHOTS_DIR, k])

## Two together, both with their own minds; the wizard walks a round and shoots whichever stands open.
func film_together() -> void:
	_put(_one, _mid + Vector2(40, 50))
	_look = _mid + Vector2(0, -2)
	_foe = _spawn("glare_rod", Vector2(-108, -30), true, 400.0)
	var whirl: Actor = _spawn("whirl_rod", Vector2(-70, 52), true, 400.0)
	var way: Array[Vector2] = [Vector2(70, 30), Vector2(96, -50), Vector2(40, -62), Vector2(60, 10), Vector2(96, 50)]
	await _roll("together", 480, func() -> void:
		_count()
		if _go(way[_phase % way.size()]):
			_phase += 1
		for foe: Variant in [_foe, whirl]:
			if is_instance_valid(foe) and foe.combat.open_left(foe.id) > 0.2:
				_pilot.aim = (foe.place() - _one.place()).normalized()
				_pilot.held = 0)

func film_brand_stave() -> void:
	_put(_one, _mid + Vector2(88, 4 if OS.get_environment("OVER") == "" else 30))
	_look = _mid + Vector2(0, -6)
	_foe = _spawn("brand_stave", Vector2(-100, 0), true, 400.0)
	_spawn("crypt_mite", Vector2(-6, 30), false)
	await _roll("brand_stave", 760, func() -> void:
		_count()
		var over: String = OS.get_environment("OVER")
		if over != "":
			if _opens == 0 or _t < _mark + 9:
				if _t > 98:
					_go(Vector2(88, 48))
				if _opens == 0:
					return
			if _t == _mark + 1:
				_cards([StringName(over)] as Array[StringName])
				print("me ", _one.place() - _mid)
			if _t >= _mark + 10:
				_pilot.move = Vector2.LEFT
			if _t >= _mark + int(OS.get_environment("AT")):
				_pilot.held = 0 if _t < _mark + int(OS.get_environment("AT")) + 4 else -1
				if _t % 6 == 0 and _t < _mark + 100:
					print("%5.2f me %s" % [_t / 60.0, (_one.place() - _mid).round()])
			return
		if OS.get_environment("WALL") != "":
			if _opens == 1 and _t == _mark + 100:
				_cards([&"wall"] as Array[StringName])
			if _opens == 1 and _state() != "winds" and _phase == 1:
				_pilot.held = 0
			elif _opens == 1 and _state() == "winds":
				_phase = 1
			return
		var s: String = _state()
		if s == "winds":
			_phase = maxi(_phase, _opens + 1)
		if _opens <= 1 and _phase == 1 and s != "winds":
			# Between two of its shots: through the line itself.
			_go(Vector2(90, -24))
		elif _opens == 1 and _phase == 2 and _wound() > 0.55 or _opens == 1 and _phase == 2 and s != "winds":
			_go(Vector2(64, -84))
		elif _opens == 2 and _t > _mark + 50:
			_pilot.held = 0 if _go(Vector2(10, -40)) or _t > _mark + 80 else -1)

func film_tide_rod() -> void:
	_put(_one, _mid + Vector2(40, 10))
	_look = _mid + Vector2(0, -6)
	_foe = _spawn("tide_rod", Vector2(-96, 0), true, 400.0)
	await _roll("tide_rod", 760, func() -> void:
		_count()
		if _opens == 1 and (_wound() > 0.85 or _phase == 1):
			_phase = 1
			_go(Vector2(48, -68))
		elif _opens == 2 and _go(Vector2(48, -68)):
			_pilot.held = 0)

func film_hoar_stave() -> void:
	_put(_one, _mid + Vector2(74, 20))
	_look = _mid + Vector2(0, -6)
	_foe = _spawn("hoar_stave", Vector2(-96, 0), true, 400.0)
	await _roll("hoar_stave", 700, func() -> void:
		_count()
		var totem: Actor = null
		for node: Node in root.find_children("Totem*", "Node2D", true, false):
			if node is Actor and not node.is_queued_for_deletion() and not (node as Actor).is_down():
				totem = node as Actor
		if _opens == 1:
			if _t > _mark + 95 and _t < _mark + 200:
				_go(Vector2(74, -40))
			elif _t >= _mark + 200:
				_go(Vector2(74, 20))
		if _opens == 2 or _opens == 1 and totem != null and _t > _mark + 270:
			if totem != null:
				_pilot.aim = (totem.place() - _one.place()).normalized()
			if _opens == 2:
				_pilot.held = 0
			if _t % 30 == 0:
				print("%5.2f totem %s" % [_t / 60.0, totem.place() - _mid if totem != null else "-"]))

## The line makes you leave the totem you want to break.
func film_pair() -> void:
	_put(_one, _mid + Vector2(70, 20))
	_look = _mid + Vector2(0, -6)
	_foe = _spawn("brand_stave", Vector2(-104, -34), true, 400.0)
	var hoar: Actor = _spawn("hoar_stave", Vector2(-84, 50), true, 400.0)
	await _roll("pair", 560, func() -> void:
		_count()
		var totem: Actor = null
		for node: Node in root.find_children("Totem*", "Node2D", true, false):
			if node is Actor and not node.is_queued_for_deletion() and not (node as Actor).is_down():
				totem = node as Actor
		var way: Array[Vector2] = [Vector2(76, 20), Vector2(70, 72), Vector2(96, 60), Vector2(84, -60), Vector2(70, -66)]
		if _go(way[_phase % way.size()]) and (_phase != 0 or _wound() > 0.5):
			_phase += 1
		var goal: Actor = totem if totem != null else hoar if is_instance_valid(hoar) and hoar.combat.open_left(hoar.id) > 0.2 else _foe
		if is_instance_valid(goal) and _t > 90:
			_pilot.aim = (goal.place() - _one.place()).normalized()
			_pilot.held = 0)
