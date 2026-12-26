extends "res://tests/support/suite.gd"
## The look of the last place's door (`last_door.gd`, the wizard's castle CS8a) on the castle's doorstep: shut and now
## and then looked out of while the bosses stand, opened before whoever comes to see it, and as it stands after a restore.

const LastDoorScript := preload("res://gameplay/feel/last_door.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const GATES: Array[StringName] = [&"", GateRule.GATE_BOSSES]
const NEEDS: Array[StringName] = [&"", &""]


## Somebody in sight of the door, or nobody: what the look asks of the bodies.
class Seen extends LastDoorScript:
	var near: bool = false

	func _is_seen(_bodies: ActorsView) -> bool:
		return near


var _door: Seen = null
var _step: Node2D = null
var _plays: AnimationPlayer = null


func before_each() -> void:
	super.before_each()
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	_step = own((registry.get_resource(&"rooms", &"castle_doorstep") as RoomBase).scene.instantiate()) as Node2D
	root.add_child(_step)
	_door = Seen.new()
	_told(false)
	check(_door.lay(_step), "the doorstep has one")
	_plays = _door.door.get_node(LastDoorScript.PLAYS) as AnimationPlayer


func _told(passed: bool) -> void:
	_door._on_gates_shown(GATES, NEEDS, PackedByteArray([0, int(passed)]), true)


func _flap_height() -> float:
	return (_door.door.get_node(^"Flap") as Node2D).scale.y


func test_it_has_every_animation() -> void:
	for named: StringName in [LastDoorScript.OPENS, LastDoorScript.OPEN, LastDoorScript.SHUTS, LastDoorScript.PEEKS]:
		check(_plays.has_animation(named), "'%s'" % named)
	check(not _plays.get_animation(LastDoorScript.OPENS).loop_mode and _plays.get_animation(LastDoorScript.OPEN).loop_mode == Animation.LOOP_LINEAR, "opened once, open from then on")


func test_shut_it_is_looked_out_of_now_and_then() -> void:
	var heard: Array[StringName] = []
	_door.say = func(id: StringName, _at: Vector2) -> bool:
		heard.append(id)
		return true
	_door.near = true
	_door.step(0.01)
	check(not _door.shown_open and _plays.current_animation != LastDoorScript.OPENS, "it stays shut, whoever comes")
	check_equal(_flap_height(), 0.5, "the flap down")
	for at in ceili(LastDoorScript.PEEKS_EVERY.y):
		_door.step(1.0)
		if _plays.current_animation == LastDoorScript.PEEKS:
			break
	check_equal(StringName(_plays.current_animation), LastDoorScript.PEEKS, "somebody looks out")
	check_equal(heard, [LastDoorScript.PEEKS_SOUND] as Array[StringName], "and the flap claps to")


func test_it_opens_once_somebody_comes_to_see_it() -> void:
	_door._on_gate_passed(1, GateRule.GATE_BOSSES)
	_door.step(0.1)
	check(_door.is_open and not _door.shown_open, "open, and nobody saw it yet")
	check(_plays.current_animation != LastDoorScript.OPENS, "so it waits")
	var heard: Array[StringName] = []
	_door.sound = func(id: StringName, _at: Vector2) -> void: heard.append(id)
	_door.near = true
	_door.step(0.1)
	check_equal(StringName(_plays.current_animation), LastDoorScript.OPENS, "it opens before them")
	check_equal(heard, [LastDoorScript.OPENS_SOUND] as Array[StringName], "heard once, as it is seen")
	_plays.advance(_plays.get_animation(LastDoorScript.OPENS).length + 0.1)
	check_equal(StringName(_plays.current_animation), LastDoorScript.OPEN, "and stays open")
	check(_flap_height() < 0.1, "the flap up")
	_door.step(0.1)
	check(float((_door.door.get_node(LastDoorScript.GLOW)).get_meta(LightSpot.STRENGTH)) > 0.8, "its light on the step")


func test_another_gate_does_not_open_it() -> void:
	_door._on_gate_passed(0, GateRule.GATE_KEY)
	check(not _door.is_open, "still shut")


func test_with_its_place_alone_it_is_open_and_with_its_room_alone_shut() -> void:
	var rooms: Array[StringName] = [&"", &"", &""]
	_door._on_gates_shown(rooms, rooms, PackedByteArray([0, 0, 0]), false)
	check(_door.is_open and _door.shown_open, "nobody outside to wait for: the way in is open")
	var alone: Array[StringName] = [&""]
	_door._on_gates_shown(alone, alone, PackedByteArray([0]), false)
	check(not _door.is_open and not _door.shown_open, "the doorstep to look at: shut")
	var none: Array[StringName] = []
	_door._on_gates_shown(none, none, PackedByteArray(), false)
	check(not _door.is_open, "nothing laid: shut")


func test_told_again_it_stands_as_it_is() -> void:
	_told(true)
	_door.step(0.1)
	check_equal(StringName(_plays.current_animation), LastDoorScript.OPEN, "open, nothing played")
	_told(false)
	check_equal(_flap_height(), 0.5, "a restore to before: shut")
	_plays.advance(0.1)
	_door.step(0.1)
	check(not _door.shown_open, "and shut it stays")


func test_a_room_without_one_is_left() -> void:
	check(not _door.lay(own(Node2D.new())) and _door.door != null, "none in it")


func test_who_waits_in_it_is_counted_at_its_foot() -> void:
	var foot: Vector2 = _door.door.global_position
	var out := Rect2(foot + Vector2(-32, -288), Vector2(64, 8))
	check_equal(_door.lamps_of(out), Rect2(foot - Vector2(32, 0), Vector2(64, 0)), "the hall's doorway, past the way through it")
	for other: Rect2 in [Rect2(out.position + Vector2(200, 0), out.size), Rect2(out.position + Vector2(0, 600), out.size), Rect2(out.position - Vector2(0, 600), out.size)]:
		check_equal(_door.lamps_of(other), other, "another doorway's stay by it")
