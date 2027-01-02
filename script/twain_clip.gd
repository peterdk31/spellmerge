extends "res://tests/support/relic_clip.gd"
## Throwaway: the real Twain Staff among today's crypt enemies, against a wizard that walks and shoots.
const ROOM: RoomBase = preload("res://content/rooms/crypt/arena_12/arena_12.tres")
const DEV: StaffBase = preload("res://content/wizard/staffs/dev/dev.tres")
const VIEW := Vector2i(150, 96)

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

func _init() -> void:
	pin_room = false
	warm_first = OS.get_environment("DRY") == ""

func take() -> void:
	if not need(["PlayerInput", "Flow", "Projectiles", "Frames", "Registry", "Hud"]):
		return
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Frames").call("set_source", 0, _pilot)
	(root.get_node("Hud") as CanvasLayer).visible = false
	root.get_node("Feel").call("set_spell_light", false)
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
	var mid: Vector2 = Vector2.INF
	for half: Vector2 in [Vector2(150, 90), Vector2(144, 72), Vector2(128, 72), Vector2(112, 56)]:
		mid = _clear_spot(half)
		if mid.is_finite():
			print("CLEAR ", half)
			break
	var spells: Node = root.get_node("Spells")
	spells.call("install_staff", _one.id, 0, spells.call("compile_staff", [&"bolt"] as Array[StringName], DEV))
	_put(_one, mid + Vector2(96, 10))
	var foes: Array[Actor] = []
	for row: Array in [["twain_staff", Vector2(-20, -66)], ["ember_imp", Vector2(-70, -22)], ["rime_crook", Vector2(-84, 34)], ["spitter", Vector2(-120, 4)]]:
		var body := RoomContents.make_body(root.get_node("Registry").call("get_resource", &"enemies", StringName(row[0])) as EnemyBase, false) as Actor
		foes.append(_stand(body, mid + row[1]) as Actor)
	var twain: Actor = foes[0]
	var trades: Array = []
	EventBus.of(root).target_move_requested.connect(func(actor: int, target: Node, to: Vector2) -> void: trades.append([actor, target.name, (to - mid).round()]))
	var dir: String = "%s/twain" % SHOTS_DIR
	DirAccess.make_dir_recursive_absolute(dir)
	var way: Array[Vector2] = [Vector2(96, -30), Vector2(100, 34), Vector2(70, 50), Vector2(90, -10)]
	var step: int = 0
	var n: int = 0
	var was: String = ""
	var opens: int = 0
	var mark: int = 0
	var gone: int = -1
	var was_open: bool = false
	var dry: bool = OS.get_environment("DRY") != ""
	for tick in int(OS.get_environment("TICKS")) if OS.get_environment("TICKS") != "" else 660:
		var alive: bool = is_instance_valid(twain) and not twain.is_down()
		var brain: AIBrain = (twain.home_controller as AIController).brain if alive else null
		var open: bool = alive and brain.state == AIBrain.State.OPEN
		var now: String = "gone" if not alive else AIBrain.State.find_key(brain.state) + "/" + (brain.behaviour.name() if brain.behaviour != null else "-")
		if now != was:
			print("%5.2f %s twain %s me %s friends %s" % [tick / 60.0, now, (twain.place() - mid).round() if alive else null, (_one.place() - mid).round(), foes.slice(1).map(func(f: Variant) -> Variant: return (f.place() - mid).round() if is_instance_valid(f) else null)])
			was = now
		# First it walks, and the spark misses; then it stops to shoot one of the friends, and is traded in among them:
		# it runs out again and shoots the staff while that whirls.
		if open and not was_open:
			opens += 1
			mark = tick
		was_open = open
		_pilot.held = -1
		_pilot.move = Vector2.ZERO
		var friend: Actor = null
		for f: Variant in [foes[2], foes[1], foes[3]]:
			if is_instance_valid(f) and not f.is_down():
				friend = f
		if opens <= 1 and not (opens == 1 and tick > mark + 100):
			var to: Vector2 = mid + way[step % way.size()]
			if _one.place().distance_to(to) < 6.0:
				step += 1
			_pilot.move = (to - _one.place()).normalized()
			if friend != null:
				_pilot.aim = (friend.place() - _one.place()).normalized()
		elif opens <= 1:
			_pilot.aim = (friend.place() - _one.place()).normalized() if friend != null else Vector2.LEFT
			_pilot.held = 0 if tick % 90 < 30 else -1
		else:
			var out: Vector2 = mid + Vector2(-10, 60)
			if tick > mark + 12 and _one.place().distance_to(out) > 6.0:
				_pilot.move = (out - _one.place()).normalized()
			if alive:
				_pilot.aim = (twain.place() - _one.place()).normalized()
				_pilot.held = 0 if open and tick > mark + 45 else -1
		if not alive and gone < 0:
			gone = tick
		if gone >= 0 and tick > gone + 40:
			break
		if tick % 4 == 0 and not dry and tick > 16:
			crop_round(await grab(), on_screen(mid + Vector2(-8, -30)), VIEW).save_png("%s/%04d.png" % [dir, n])
			n += 1
		await settle(1)
	for t: Array in trades:
		print("TRADE ", t, " twain ", foes[0].id if is_instance_valid(foes[0]) else -1)
	print("ME lost ", 1000.0 - _one.health.health)
