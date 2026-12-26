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

func _picture(me: Actor, look: String, _lit: String) -> void:
	me.set_place(Vector2(400.0, 285.0))
	await settle(60)
	for i in NAMES.size():
		var data: EnemyBase = load("res://content/enemies/%s/%s.tres" % [NAMES[i], NAMES[i]])
		var foe: Actor = RoomContents.make_body(data) as Actor
		me.get_parent().add_child(foe)
		foe.set_place(Vector2(140.0 + 90.0 * i + (60.0 if i > 2 else 0.0), 230.0))
	for i in 40:
		await settle(1)
		if i in [1, 3, 6, 10, 16, 24, 32]:
			save(await grab(), "%s_%d" % [look, i])
