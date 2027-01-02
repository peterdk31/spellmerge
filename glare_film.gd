extends "res://tests/support/relic_clip.gd"
## The Glare Rod in a crypt room against a wizard who walks. `-- clip`, or `-- lines` beside the Whirl Rod.
const DEV: StaffBase = preload("res://content/wizard/staffs/dev/dev.tres")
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

func _init() -> void:
	pin_room = false

func take() -> void:
	var what: String = OS.get_cmdline_user_args()[0]
	if not need(["PlayerInput", "Flow", "Projectiles", "Frames", "Registry", "Hud"]):
		return
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Frames").call("set_source", 0, _pilot)
	(root.get_node("Hud") as CanvasLayer).visible = false
	if what == "clip":
		root.get_node("Feel").call("set_spell_light", false)
	var flow: Node = root.get_node("Flow")
	flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), load("res://content/rooms/crypt/arena_12/arena_12.tres"), &"", RoomKind.FILL_NONE))
	flow.call("start_run", 0)
	await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null, 300)
	_one = flow.call("get_wizard", 0) as Actor
	_world = _one.get_parent() as Node2D
	_grid = _one.projectiles.grid()
	await settle(60)
	for half: Vector2 in [Vector2(150, 90), Vector2(144, 72), Vector2(128, 72), Vector2(120, 64), Vector2(112, 56), Vector2(96, 48)]:
		_mid = _clear_spot(half)
		if _mid.is_finite():
			break
	var spells: Node = root.get_node("Spells")
	spells.call("install_staff", _one.id, 0, spells.call("compile_staff", [&"bolt"] as Array[StringName], DEV))
	EventBus.of(root).damage_dealt.connect(func(_by: int, to: Node, amount: float, _at: Vector2) -> void: print("  hit ", to.name, " ", amount))
	await call("film_" + what)

func _spawn(id: StringName, at: Vector2, mind: bool = true) -> Actor:
	var body := RoomContents.make_body(root.get_node("Registry").call("get_resource", &"enemies", id) as EnemyBase, false) as Actor
	_stand(body, _mid + at)
	if not mind:
		body.drive(null)
	return body

func _go(to: Vector2) -> bool:
	var way: Vector2 = _mid + to - _one.place()
	_pilot.move = way.normalized() if way.length() > 4.0 else Vector2.ZERO
	return way.length() <= 4.0

func _state() -> String:
	if not is_instance_valid(_foe) or _foe.is_down():
		return "gone"
	return "open" if _foe.combat.open_left(_foe.id) > 0.0 else "winds" if _foe.seen.is_telegraphing() else "-"

func film_clip() -> void:
	_put(_one, _mid + Vector2(64, 62))
	_foe = _spawn(&"glare_rod", Vector2(-95, 10))
	var mites: Array[Actor] = [_spawn(&"crypt_mite", Vector2(-8, 4), false), _spawn(&"crypt_mite", Vector2(36, -6), false)]
	var dir: String = "%s/clip" % SHOTS_DIR
	DirAccess.make_dir_recursive_absolute(dir)
	var n: int = 0
	var opens: int = 0
	var was: String = ""
	var since: int = 0
	var gone: int = -1
	for tick in 900:
		var now: String = _state()
		since += 1
		if now != was:
			print("%5.2f %s me %s %.1f mites %s" % [tick / 60.0, now, (_one.place() - _mid).round(), _one.health.health, mites.map(func(m: Variant) -> Variant: return m.health.health if is_instance_valid(m) else null)])
			since = 0
			opens += int(now == "open")
			was = now
		_pilot.held = -1
		_pilot.move = Vector2.ZERO
		if is_instance_valid(_foe):
			_pilot.aim = (_foe.place() - _one.place()).normalized()
		if gone < 0 and now == "gone":
			gone = tick
		if gone >= 0 and tick > gone + 45:
			break
		match opens:
			0:
				# Up, one way, behind its friends, from the moment its line stands still.
				if now == "winds" and _foe.seen.telegraph_progress() > 0.6 or now == "-" and was == "-" and tick > 90:
					_go(Vector2(84, -84))
			1:
				if now == "open" and since > 20 and since < 30:
					_pilot.held = 0
				elif now == "winds" and _foe.seen.telegraph_progress() > 0.6:
					_go(Vector2(64, 0))
				elif now == "-" and since < 60 and since >= 0 and _one.place().y < _mid.y + 70.0 and _one.place().y > _mid.y - 78.0:
					_go(Vector2(64, 74))
			2:
				if now == "open" and since > 20:
					_pilot.held = 0
		if tick % SKIP == 0 and tick > 16:
			crop_round(await grab(), on_screen(_mid + Vector2(-8, -24)), Vector2i(150, 96)).save_png("%s/%04d.png" % [dir, n])
			n += 1
		await settle(1)

func film_lines() -> void:
	_put(_one, _mid + Vector2(90, 6))
	_foe = _spawn(&"glare_rod", Vector2(-100, -42))
	var other: Actor = _spawn(&"whirl_rod", Vector2(-100, 50))
	var shots: int = 0
	for tick in 900:
		if _foe.seen.is_telegraphing() and other.seen.is_telegraphing() and _foe.seen.telegraph_progress() > 0.35 and other.seen.telegraph_progress() > 0.35:
			save(crop_round(await grab(), on_screen(_mid + Vector2(-4, -10)), Vector2i(150, 96)), "lines%d" % shots)
			shots += 1
			await settle(8)
			if shots >= 4:
				return
		await settle(1)
	print("none together")
