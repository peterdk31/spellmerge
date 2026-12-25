extends "res://core/loading/load_task.gd"
## The templates' shapes of a run (`Registry.shape_of`) read behind the loading screen, ROOMS_A_UNIT a
## frame: each builds its room's scene once a session. Without it the first run's are read as the party
## departs, in the one tick that hears of it (gameplay/run/run.gd, `run_foreseen`), and the rise begins
## with a hitch.

const RegistryScript := preload("res://core/registry/registry.gd")
const ROOMS_A_UNIT: int = 6

var _registry: RegistryScript = null
var _rooms: Array[RoomBase] = []
var _at: int = 0


## The shapes of the rooms `definition`'s maps may be made of, those `registry` has not read yet.
func _init(registry: RegistryScript, definition: RunDefinition) -> void:
	_registry = registry
	_rooms = registry.rooms_unread(definition)


func units() -> int:
	return maxi(ceili(float(_rooms.size()) / float(ROOMS_A_UNIT)), 1)


func units_done() -> int:
	return units() if is_done() else floori(float(_at) / float(ROOMS_A_UNIT))


func step() -> void:
	for room in mini(ROOMS_A_UNIT, _rooms.size() - _at):
		_registry.shape_of(_rooms[_at])
		_at += 1


func is_done() -> bool:
	return _at >= _rooms.size()
