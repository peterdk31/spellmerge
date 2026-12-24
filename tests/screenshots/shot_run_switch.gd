extends "res://tests/support/screenshot.gd"
## The hub's run switch (chamber runs CH1c, gameplay/flow/run_switch.gd; deleted after the trial), beside
## the rune circle, with a second run made up when the game has one only. Each shot a close crop and the
## whole screen: `run_switch_world` (the world run chosen), `run_switch_turning_1` to `_3` (struck, the
## runes and the words crossing over), `run_switch_other` (the other run chosen).

const InputManagerScript := preload("res://core/input/input_manager.gd")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")

var _flow: Node = null
var _at: Vector2 = Vector2.ZERO


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Combat", "Registry"]):
		return
	_flow = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	_flow.set("run_id_to_play", RunKinds.DEFAULT)
	if RunSwitch.choices(registry as RunSwitch.RegistryScript).size() < 2:
		var id: StringName = PinnedRun.pin(registry, ARENA)
		var other: RunDefinition = registry.call("get_resource", RunKinds.FOLDER, id) as RunDefinition
		other.display_name = "The Chambers"
	root.get_node("PlayerInput").call("join", InputManagerScript.KEYBOARD)
	EventBus.of(root).emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	var found: Array[Node2D] = (_flow.get("contents") as RoomContents).with_role(RunSwitch.ROLE)
	if found.is_empty():
		fail("no run switch in the hub")
		return
	var stone := found[0] as Actor
	_at = Actor.place_of(stone)
	Actor.set_place_of(_flow.call("get_wizard", 0) as Node2D, _at + Vector2(34.0, 6.0))
	await settle(90)
	await _both("run_switch_world")
	root.get_node("Combat").call("hit", -1, stone, 1.0)
	for i in 3:
		await settle(8)
		await _both("run_switch_turning_%d" % (i + 1), false)
	await settle(90)
	await _both("run_switch_other")


func _both(shot_name: String, whole: bool = true) -> void:
	var image: Image = await grab()
	save_crop(image, on_screen(_at + Vector2(0.0, -20.0)), shot_name, Vector2i(150, 96), 4)
	if whole:
		save(image, shot_name + "_screen")
