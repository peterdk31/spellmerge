extends "res://tests/screenshots/shot_room_lights.gd"
## A tinted room late in a world of three biomes (past the tints the shader holds at once,
## `SpellLight.MAX_TINTS`): `room_tint_late_room`, the last room of the world whose kind tints it
## strongly, one wizard in its middle.

## How far a kind leans its room's light at least, for the tint to be plain in the picture.
const PLAIN: float = 0.3


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Feel", "Tick"]):
		return
	root.get_node("Feel").call("set_spell_light", true)
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	_walk = WorldWalk.new(root)
	if not _walk.begin(SEED, 3):
		fail("no world of three biomes for seed %d" % SEED)
		return
	var last: int = _last_plain()
	print("Tinted room %d of %d (%s)" % [last, _walk.map.rooms(), _walk.map.room_kinds[last]])
	_place(0, _room_middle(last))
	await settle(150)
	await shot("room_tint_late_room")


## The last room of the world whose tint is plain to see (not a boss's: its intro would cover it).
func _last_plain() -> int:
	for room in range(_walk.map.rooms() - 1, -1, -1):
		var template := _walk.registry.call(&"get_resource", &"rooms", _walk.map.room_templates[room]) as RoomBase
		var kind := _walk.registry.call(&"get_resource", &"room_kinds", _walk.map.room_kinds[room]) as RoomKind
		if kind.id != &"boss" and kind.light_tint * template.kind_tint >= PLAIN:
			return room
	return 0
