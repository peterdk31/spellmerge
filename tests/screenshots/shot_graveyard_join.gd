extends "res://tests/screenshots/shot_room_lights.gd"
## The crypt's run at its join into the graveyard (docs/milestones/graveyard.md, GY8), staged as the
## room lights' pictures are:
##
## - `graveyard_join_vaults`, `graveyard_join`: the join's end in the Vaults and its end in the
##   graveyard, one wizard at it;
## - `graveyard_join_split`: two wizards, one in the Vaults and one in the graveyard, the screen split;
## - `graveyard_borrowed`: a room the graveyard borrows from the crypt, in the crypt's light;
## - `graveyard_run_fight`, `graveyard_run_hall`: a fight room and the boss's hall as the run shows them,
##   their light leaning toward their kind's (`RoomKind.light_tint`), which a room of its own has not.

const PICTURES: String = "graveyard_"
## How far inside the graveyard its end of the join is shown from, so its room is the one stood in.
const INSIDE: float = 90.0


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Feel", "Tick"]):
		return
	var input: Node = root.get_node("PlayerInput")
	input.call("add_virtual_device", 0)
	_walk = WorldWalk.new(root)
	var run: RunDefinition = WorldWalk.crypt_holding(root.get_node("Registry"), 2)
	if not _begin(run):
		return
	_place(0, _room_middle(_join_room(0)))
	await settle(60)
	await _at(_join_at(0), "join_vaults")
	await _at(_join_at(1).move_toward(_room_middle(_far_room()), INSIDE), "join")
	await _at(_room_middle(_borrowed()), "borrowed")
	await _at(_room_middle(_graves_room(&"fight")), "run_fight")
	await _at(_room_middle(_graves_room(&"boss")), "run_hall")
	input.call("add_virtual_device", 1)
	_walk.flow.call(&"stop_run")
	if not _begin(run):
		return
	_place(1, _room_middle(_far_room()))
	await _at(_room_middle(0), "join_split")


func _at(place: Vector2, named: String) -> void:
	_place(0, place)
	await settle(150)
	await shot(PICTURES + named)


## The first room of `kind` that is the graveyard's own.
func _graves_room(kind: StringName) -> int:
	for room in range(_walk.map.first_room(1), _walk.map.rooms()):
		var template := _walk.registry.call(&"get_resource", &"rooms", _walk.map.room_templates[room]) as RoomBase
		if template.biome == &"graveyard" and _walk.map.room_kinds[room] == kind:
			return room
	return 0
