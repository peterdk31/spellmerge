extends "res://tests/support/screenshot.gd"
## Throwaway: the castle's look round. LOOK=wax|floor, LIT=few|all.
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const FOREVER: float = 1.0e9
const NAMES: PackedStringArray = ["grave_lantern", "ember_imp", "rime_crook", "bone_scepter", "tomb_cudgel", "storm_fork"]
var _flow: Node
var _spells: Node
var _mine: Array[Node] = []

func _init() -> void:
	pin_room = false

func take() -> void:
	_flow = root.get_node("Flow")
	_spells = root.get_node("Spells")
	var look: String = OS.get_environment("LOOK")
	var room: RoomBase = load(("res://content/rooms/castle/look_%s/look_%s.tres" if look != "trial" else "res://content/rooms/castle/castle_%s/castle_%s.tres") % [look, look])
	_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), room, &"castle", RoomKind.FILL_NONE))
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	_flow.call("start_run", 0)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 0) != null, 900):
		fail("no run")
		return
	await settle(150)
	var me: Actor = _flow.call("get_wizard", 0)
	me.health.invincible = true
	me.set_place({"kitchen": Vector2(392.0, 232.0), "post": Vector2(420.0, 246.0), "door": Vector2(384.0, 252.0)}.get(look, Vector2(400.0, 250.0)))
	for word: String in OS.get_environment("SEES").split(",", false):
		await _picture(me, look, word)

func _picture(me: Actor, look: String, lit: String) -> void:
	for body: Node in _mine:
		body.queue_free()
	_mine.clear()
	await settle(30)
	_light(lit, look)
	await settle(130)
	var at: Array = [Vector2(206, 262), Vector2(486, 252), Vector2(318, 312), Vector2(520, 330), Vector2(646, 290), Vector2(410, 346)]
	if look != "wax":
		at = [Vector2(226, 300), Vector2(500, 262), Vector2(316, 344), Vector2(560, 356), Vector2(660, 330), Vector2(420, 360)]
	if look == "door":
		at = [Vector2(250, 330), Vector2(520, 350)]
	elif look == "kitchen":
		at = [Vector2(206, 300), Vector2(500, 262), Vector2(300, 356), Vector2(520, 330), Vector2(664, 330), Vector2(410, 360)]
	elif look == "post":
		at = [Vector2(300, 320), Vector2(500, 262), Vector2(216, 312), Vector2(612, 372), Vector2(664, 320), Vector2(226, 380)]
	for i in at.size():
		var data: EnemyBase = load("res://content/enemies/%s/%s.tres" % [NAMES[i], NAMES[i]])
		var foe: Actor = RoomContents.make_body(data) as Actor
		me.get_parent().add_child(foe)
		_mine.append(foe)
		foe.set_place(at[i])
		foe.health.max_health = FOREVER
		foe.health.health = FOREVER
	_spells.call("install_staff", me.id, 2, _spells.call("compile_staff", [&"plus_two", &"bolt"] as Array[StringName], STAFF))
	for i in 100:
		if i % 22 == 6:
			_spells.call("cast_staff", me.id, 2, Actor.place_of(me) + Vector2(0.0, -14.0), Vector2.from_angle([0.35, 2.6, -0.5, 0.1, 2.9][i / 22]), 100.0)
		await settle(1)
		if i in [54, 57, 60, 63, 66, 69, 78, 96]:
			save(await grab(), "%s_%s_%d" % [look, lit, i])

func _light(lit: String, look: String) -> void:
	var few: Array = {"wax": [0, 6], "floor": [3], "kitchen": [6], "post": [4, 5]}.get(look, [])
	var n: int = 0
	for body: Variant in _flow.get("contents").bodies:
		if is_instance_valid(body) and body is Actor and (body as Actor).prop != null:
			var id: String = (body as Actor).prop.id
			if id == "hall_candle" or id.begins_with("la_") or id.begins_with("lb_stick"):
				(body as Actor).state_triggers.enter(&"lit" if lit == "all" or n in few else &"unlit")
			n += 1
