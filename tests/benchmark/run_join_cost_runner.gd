extends Node
## Plays run_join_cost.gd (its head says how).

const BotScript := preload("res://bench/bots/bot.gd")
const FreshGame := preload("res://tests/support/fresh_game.gd")
const DT: float = 1.0 / 60.0

var run_id: StringName = &"chambers"
var minutes: PackedFloat32Array = PackedFloat32Array([5.0, 20.0, 60.0])
var run_seed: int = 11
var players: int = 4
var told: Array[PackedByteArray] = []
var rooms: int = 0
var take_usec: int = 0


## A prototype of the wire's writer: sizes and times only.
class Writer:
	extends RefCounted
	var out: PackedByteArray = PackedByteArray()
	var texts: Dictionary[String, int] = {}
	var frozen: Dictionary[int, int] = {}
	var objects: int = 0
	var frozen_objects: int = 0
	var by_area: Dictionary[String, int] = {}
	var by_script: Dictionary[String, int] = {}

	func text(of: String) -> void:
		if not texts.has(of):
			texts[of] = texts.size()
		num(texts[of])

	func num(value: int) -> void:
		while value >= 0x80:
			out.append((value & 0x7f) | 0x80)
			value >>= 7
		out.append(value)

	func snapshot(of: Snapshot) -> void:
		num(of.bodies.size())
		for body: Snapshot.Body in of.bodies:
			text(body.area)
			num(body.id)
			text(body.scene)
			text(script_name(body.of))
			text(String(body.name))
			text(String(body.parent))
			num(body.added.size())
			for entry: Array in body.added:
				text(String(entry[0]))
				text(String(entry[1]))
				text(script_name(entry[2]))
		for name: String in of.areas:
			var before: int = out.size()
			text(name)
			value(of.areas[name])
			by_area[name] = out.size() - before
		for name: String in texts:
			out.append_array(name.to_utf8_buffer())
			out.append(0)

	func script_name(script: Script) -> String:
		if script == null:
			return ""
		if script.resource_path != "":
			return script.resource_path
		return "inner %d" % script.get_instance_id()

	func value(of: Variant) -> void:
		if typeof(of) != TYPE_OBJECT or of == null:
			if typeof(of) == TYPE_INT:
				out.append(1)
				num((of << 1) ^ (of >> 63) if absi(of) < (1 << 60) else 0)
				if absi(of) >= (1 << 60):
					out.append_array(PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0]))
			elif typeof(of) == TYPE_BOOL:
				out.append(2 if of else 3)
			elif typeof(of) == TYPE_FLOAT:
				if of == 0.0:
					out.append(4)
				else:
					out.append(5)
					var at: int = out.size()
					out.resize(at + 8)
					out.encode_double(at, of)
			elif typeof(of) == TYPE_STRING_NAME or typeof(of) == TYPE_STRING:
				out.append(6)
				text(String(of))
			elif typeof(of) == TYPE_NIL or of == null:
				out.append(0)
			else:
				out.append(7)
				out.append_array(var_to_bytes(of))
			return
		if of is Snapshot.Obj:
			var record: Snapshot.Obj = of
			out.append(8)
			var name: String = script_name(record.of)
			text(name)
			objects += 1
			by_script[name] = int(by_script.get(name, 0)) + 1
			if record.is_node:
				text(String(record.path))
				out.resize(out.size() + 8)
			for member: Variant in record.values:
				value(member)
			for added: Variant in record.added:
				value(added)
		elif of is Snapshot.List:
			var list: Snapshot.List = of
			out.append(9)
			num(list.items.size())
			num(maxi(list.spares, 0))
			for item: Variant in list.items:
				value(item)
		elif of is Snapshot.Table:
			var table: Snapshot.Table = of
			out.append(10)
			num(table.keys.size())
			for i in table.keys.size():
				value(table.keys[i])
				value(table.values[i])
		elif of is Snapshot.Ref:
			out.append(11)
			num((of as Snapshot.Ref).id)
			text(String((of as Snapshot.Ref).path))
		elif of is Snapshot.ObjectRef:
			out.append(12)
			num(maxi((of as Snapshot.ObjectRef).number, 0))
		elif of is Snapshot.Seen:
			out.append(13)
			num((of as Snapshot.Seen).number)
		elif of is Snapshot.Idle:
			out.append(14)
			text(script_name((of as Snapshot.Idle).of))
		elif of is Snapshot.Keep:
			still((of as Snapshot.Keep).object)
		elif of is Resource and (of as Resource).resource_path != "":
			out.append(15)
			text((of as Resource).resource_path)
		else:
			print("PROTO: what is this: ", of)

	## A FROZEN object, its members each.
	func still(object: Object) -> void:
		var id: int = object.get_instance_id()
		out.append(16)
		if frozen.has(id):
			num(frozen[id])
			return
		frozen[id] = frozen.size()
		num(frozen[id])
		frozen_objects += 1
		text(script_name(object.get_script() as Script))
		for info: Dictionary in object.get_script().get_script_property_list():
			if int(info["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				still_value(object.get(info["name"]))

	func still_value(of: Variant) -> void:
		if typeof(of) == TYPE_OBJECT and of != null and is_instance_valid(of):
			if of is Resource and (of as Resource).resource_path != "":
				out.append(15)
				text((of as Resource).resource_path)
			elif (of as Object).get_script() != null and not of is Node:
				still(of)
			else:
				out.append(0)
		elif typeof(of) == TYPE_ARRAY and not (of as Array).is_empty() and typeof(of[0]) == TYPE_OBJECT:
			out.append(9)
			num((of as Array).size())
			for item: Variant in of:
				still_value(item)
		elif typeof(of) == TYPE_DICTIONARY:
			out.append(10)
			for key: Variant in of:
				still_value(key)
				still_value(of[key])
		elif typeof(of) == TYPE_CALLABLE or typeof(of) == TYPE_SIGNAL or typeof(of) == TYPE_RID:
			out.append(0)
		else:
			value(of)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--run="):
			run_id = StringName(arg.trim_prefix("--run="))
		elif arg.begins_with("--minutes="):
			minutes = PackedFloat32Array()
			for word in arg.trim_prefix("--minutes=").split(","):
				minutes.append(word.to_float())
		elif arg.begins_with("--seed="):
			run_seed = arg.trim_prefix("--seed=").to_int()
		elif arg.begins_with("--players="):
			players = arg.trim_prefix("--players=").to_int()
	_play()


func _node(named: String) -> Node:
	return get_tree().root.get_node(named)


func _play() -> void:
	var tree: SceneTree = get_tree()
	var frames: Node = _node("Frames")
	var flow: Node = _node("Flow")
	var tick: Node = _node("Tick")
	tick.set_physics_process(false)
	frames.set(&"auto_tick", true)
	flow.set(&"loading_enabled", false)
	flow.set(&"intro_enabled", false)
	flow.set(&"run_id_to_play", run_id)
	EventBus.of(tree.root).run_checkpoint_told.connect(func(checkpoint: RunCheckpoint) -> void:
		told.append(checkpoint.encode()))
	EventBus.of(tree.root).room_entered.connect(func(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void: rooms += 1)
	var bots: Array[BotScript] = []
	for seat in players:
		var bot := BotScript.new()
		if not bot.join(seat, BotScript.Mode.FIGHTER, _node("PlayerInput"), flow):
			print("JOIN: bot %d did not join" % seat)
		bots.append(bot)
	var replay: Replay = frames.call(&"record", &"play_requested", 0, run_seed)
	var count: int = 0
	var usec: int = 0
	var worst: int = 0
	var parts: PackedFloat32Array = PackedFloat32Array()
	var window: int = 0
	var slow: PackedInt64Array = PackedInt64Array()
	var next: int = 0
	while next < minutes.size():
		var began: int = Time.get_ticks_usec()
		frames.call(&"begin_step", DT)
		tick.call(&"run", DT)
		var took: int = Time.get_ticks_usec() - began
		usec += took
		window += took
		worst = maxi(worst, took)
		count += 1
		for seat in players:
			var wizard: Node = flow.call(&"get_wizard", seat)
			if wizard != null:
				wizard.get(&"health").set(&"invincible", true)
		if count % 20 == 0:
			await tree.process_frame
		if count % 3600 == 0:
			print("JOIN: %s minute %d: %.3f ms a tick, room entries %d, saves %d, state %s, kbytes of frames %d" % [run_id, count / 3600, window / 3600000.0, rooms, told.size(), flow.get(&"state"), replay.to_bytes().size() / 1024])
			window = 0
		if count >= int(minutes[next] * 3600.0):
			print("JOIN: %s at %.1f min: %d ticks in %.1f s (%.3f ms a tick, worst %.1f), frames %d bytes, last save %d bytes" % [run_id, minutes[next], count, usec / 1e6, usec / 1000.0 / count, worst / 1000.0, replay.to_bytes().size(), told.back().size() if not told.is_empty() else 0])
			_measure()
			next += 1
			if next == minutes.size():
				await _hand_over(bots, replay)
	tree.quit()


func _measure() -> void:
	var tick: Node = _node("Tick")
	var root: Window = get_tree().root
	var areas: Dictionary = tick.call(&"state_areas")
	var walk := StateWalk.new()
	walk.with_paths = false
	var best_hash: int = 1 << 40
	for _i in 3:
		var at: int = Time.get_ticks_usec()
		SimHash.areas(areas, walk)
		best_hash = mini(best_hash, Time.get_ticks_usec() - at)
	var takes := PackedFloat32Array()
	var snapshot: Snapshot = null
	for _i in 3:
		var at: int = Time.get_ticks_usec()
		snapshot = Snapshot.take(areas, root)
		takes.append((Time.get_ticks_usec() - at) / 1000.0)
	print("JOIN:   problems %s" % [snapshot.problems])
	# Each area's own share.
	var shares: Array = []
	for name: String in areas:
		var from: int = Time.get_ticks_usec()
		Snapshot.take({"Actors": areas["Actors"], name: areas[name]}, root)
		shares.append([(Time.get_ticks_usec() - from) / 1000.0, name])
	shares.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("JOIN:   ms by area (each with the table's %.1f): %s" % [shares[shares.size() - 1][0], shares.slice(0, 8)])
	for name: String in ["Spells", "Projectiles", "Cover", "Flow", "Combat"]:
		var script: Script = areas[name].get_script()
		var plan: Array = StateWalk.plan(script)
		var taker := Snapshot.Taker.new(Snapshot.new(), {"Actors": areas["Actors"], name: areas[name]}, root)
		var each: Array = []
		for i in plan[0].size():
			if plan[1][i] == StateWalk.REF:
				continue
			var from: int = Time.get_ticks_usec()
			taker._value(name, areas[name].get(plan[0][i]), areas[name])
			each.append([(Time.get_ticks_usec() - from) / 1000.0, plan[0][i]])
		each.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		print("JOIN:   %s: %s" % [name, each.slice(0, 6)])
	var began: int = Time.get_ticks_usec()
	var writer := Writer.new()
	writer.snapshot(snapshot)
	var wrote: float = (Time.get_ticks_usec() - began) / 1000.0
	began = Time.get_ticks_usec()
	var packed: PackedByteArray = writer.out.compress(FileAccess.COMPRESSION_ZSTD)
	var packing: float = (Time.get_ticks_usec() - began) / 1000.0
	print("JOIN:   areas %d, bodies %d, hash %.1f ms, take %s ms, write %.1f ms, %d bytes, zstd %d bytes in %.1f ms, objects %d, frozen %d, texts %d" % [areas.size(), snapshot.bodies.size(), best_hash / 1000.0, takes, wrote, writer.out.size(), packed.size(), packing, writer.objects, writer.frozen_objects, writer.texts.size()])
	var names: Array = writer.by_area.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return writer.by_area[a] > writer.by_area[b])
	var said := PackedStringArray()
	for name: String in names.slice(0, 10):
		said.append("%s %d" % [name, writer.by_area[name]])
	print("JOIN:   biggest: %s" % ", ".join(said))
	began = Time.get_ticks_usec()
	var problems: PackedStringArray = snapshot.restore(areas, root)
	print("JOIN:   restored in the same game in %.1f ms %s" % [(Time.get_ticks_usec() - began) / 1000.0, problems])


## A player that reads nothing of the game.
class Scripted:
	extends FrameSource
	var at: int = 0
	var seat: int = 0

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		at += 1
		frame.set_move(([Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP][(at / 30 + seat) % 4] as Vector2) * 0.7)
		frame.aim = posmod(at * 300 + seat * 1000, InputFrame.AIM_STEPS)
		if at % 40 == 5:
			frame.press(1)
		frame.hold(1, at % 90 >= 60)


## The bots gone, scripted players in their seats; the state taken; the run played on, then the same from the
## state in a game made fresh, in its hub.
func _hand_over(bots: Array[BotScript], replay: Replay) -> void:
	var root: Window = get_tree().root
	for seat in bots.size():
		var player := Scripted.new()
		player.seat = seat
		_node("Frames").call(&"set_source", seat, player)
	for _i in 120:
		_node("Frames").call(&"begin_step", DT)
		_node("Tick").call(&"run", DT)
	await get_tree().process_frame
	var areas: Dictionary = _node("Tick").call(&"state_areas")
	var snapshot := Snapshot.take(areas, root)
	var from: int = replay.tick_count()
	var walk := StateWalk.new()
	walk.with_paths = false
	var before: Dictionary[String, int] = SimHash.areas(areas, walk)
	var hashes: Array[Dictionary] = []
	for i in 600:
		_node("Frames").call(&"begin_step", DT)
		_node("Tick").call(&"run", DT)
		if i % 60 == 59:
			hashes.append(SimHash.areas(_node("Tick").call(&"state_areas"), walk))
	var header: PackedByteArray = replay.header_bytes()
	_node("Frames").call(&"stop_recording")
	_node("Flow").call(&"stop_run")
	await get_tree().process_frame
	FreshGame.restart(root)
	await get_tree().process_frame
	_node("Tick").set_physics_process(false)
	var flow: Node = _node("Flow")
	flow.set(&"loading_enabled", false)
	flow.set(&"intro_enabled", false)
	var took: int = Time.get_ticks_usec()
	EventBus.of(root).hub_requested.emit(0)
	print("JOIN:   fresh game's hub in %.1f ms" % ((Time.get_ticks_usec() - took) / 1000.0))
	for _i in 5:
		_node("Frames").call(&"begin_step", DT)
		_node("Tick").call(&"run", DT)
	var late: Replay = Replay.from_bytes(header)
	for tick in range(from, replay.tick_count()):
		late.add_tick_bytes(replay.tick_bytes(tick))
	late.seats = replay.seats_at(1)
	print("JOIN:   seats %d, start %s" % [late.seats, late.start])
	var tape: ReplayTape = ReplayTape.playing(late)
	_node("Frames").set(&"_tape", tape)
	_node("Frames").call(&"_mirror_devices", late.seats)
	tape.seated = late.seats
	for again in 1:
		took = Time.get_ticks_usec()
		var problems: PackedStringArray = snapshot.restore(_node("Tick").call(&"state_areas"), root)
		print("JOIN:   restored in a fresh game in %.1f ms %s" % [(Time.get_ticks_usec() - took) / 1000.0, problems])
	_compare(before, SimHash.areas(_node("Tick").call(&"state_areas"), walk), 0)
	var played: int = 0
	for i in 600:
		took = Time.get_ticks_usec()
		_node("Frames").call(&"begin_step", DT)
		_node("Tick").call(&"run", DT)
		played += Time.get_ticks_usec() - took
		if i % 60 == 59:
			if not _compare(hashes[i / 60], SimHash.areas(_node("Tick").call(&"state_areas"), walk), i + 1):
				return
	print("JOIN:   the same for 600 ticks, %.3f ms each with no bots" % (played / 600000.0))


func _compare(a: Dictionary, b: Dictionary, at: int) -> bool:
	var apart := PackedStringArray()
	for name: String in a:
		if not b.has(name) or a[name] != b[name]:
			apart.append(name)
	for name: String in b:
		if not a.has(name):
			apart.append("+" + name)
	print("JOIN:   %d ticks after: %s" % [at, "the same" if apart.is_empty() else "PARTED in %s" % ", ".join(apart)])
	return apart.is_empty()
