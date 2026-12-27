extends "res://tests/screenshots/shot_chamber_gardens.gd"
## The wizard's castle as the last level of a chamber run (docs/milestones/wizards-castle.md, "In the chamber runs"),
## walked as the gardens are: the Shears's hall, its door on (chamber_castle_door); the doorstep
## (chamber_castle_arrival); each room of the level (chamber_castle_<row>_<room>); the doors on of the rooms with a way of
## their own and of one with two (chamber_castle_doors_<room>); the held map in the hall and in the shop
## (chamber_castle_map_<row>); and the ending as it begins in the wizard's room (chamber_castle_ending).

const DOORS: Array[StringName] = [&"castle_doorstep", &"castle_hall", &"castle_round", &"castle_stairs", &"castle_roof", &"castle_cupboard"]
const MAPS: Array[int] = [1, 5]


func _level() -> int:
	return 4


func _named() -> String:
	return "chamber_castle"


func _at_the_end() -> void:
	await settle(240)
	await shot("chamber_castle_ending")


func _won(doors: ChamberDoors, way: int, row: int, room: StringName) -> void:
	if DOORS.has(room):
		await _at_the_door(doors, way, "doors_%s" % room)
	if not MAPS.has(row):
		return
	# Only a seat played on this machine opens its map: the first holds the keyboard for it.
	var input: Node = root.get_node("PlayerInput")
	var devices := input.get("_devices") as Array
	var was: int = devices[0]
	devices[0] = int(input.get("KEYBOARD"))
	_hold_map(true)
	await settle(40)
	await shot("chamber_castle_map_%02d" % row)
	_hold_map(false)
	devices[0] = was
	await settle(20)


## In the wizard's room clear of the hole in its middle.
func _stand(at: Vector2) -> void:
	var map := (_flow.get("biome") as BiomeWorld).map as ChamberMap
	super._stand(at + (Vector2(0.0, 90.0) if map.is_end((_flow.get("chamber_doors") as ChamberDoors).room) else Vector2.ZERO))


func _hold_map(down: bool) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = KEY_M
	press.pressed = down
	root.get_node("PlayerInput").call("handle_event", press)
