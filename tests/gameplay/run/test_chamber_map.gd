extends "res://tests/support/suite.gd"
## A chamber run's map as data (docs/milestones/chamber-runs.md, CH1a; `ChamberMap`): its doors are read
## as joins wherever a map's joins are, and one way where a door's way is asked; it is copied, compared
## and hashed with its own rows; and its rules name what a broken one breaks.

const RegistryScript := preload("res://core/registry/registry.gd")
const ChamberMaps := preload("res://tests/support/chamber_maps.gd")

var _registry: RegistryScript = null
var _map: ChamberMap = null
var _shapes: Dictionary = {}


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()
	_map = ChamberMaps.three(_registry)
	_shapes = _registry.piece_shapes(&"crypt")


func test_its_doors_are_joins_and_lead_one_way() -> void:
	check_equal(_map.problems(_shapes), PackedStringArray(), "three rooms and two doors are a sound map")
	check_equal(_map.doors(), 2, "two doors")
	check_equal([_map.door_room(1), _map.door_to(1)], [0, 2], "the second leads from the start room to room 2")
	check_equal(_map.doors_from(0), PackedInt32Array([0, 1]), "both stand in the start room")
	check_equal(_map.leads_to(0), PackedInt32Array([1, 2]), "and lead to the two arenas")
	check_equal(_map.leads_to(1), PackedInt32Array(), "none leads back")
	check_equal(_map.door_at(0, _map.door_socket(1)), 1, "a door is found by its socket")
	check_equal(_map.door_at(1, _map.entrance_of(1)), ChamberMap.NONE, "an entrance is no door")
	check(_map.is_end(1) and not _map.is_end(0), "a room with no door on is an end")
	check_equal(_map.neighbours(0), PackedInt32Array([1, 2]), "a door joins its room to where it leads")
	check_equal(_map.neighbours(2), PackedInt32Array([0]), "and back, as a bridge does")
	check_equal(_map.joins_of(0), 2, "so it counts as a join")
	check_equal(_map.depths, PackedInt32Array([0, 1, 1]), "and the depths are the rows")
	check_equal([_map.row_of(0), _map.row_of(2)], [0, 1], "a room's row in its level")


func test_a_copy_keeps_its_doors() -> void:
	var copied: BiomeMap = _map.copy()
	check(copied is ChamberMap, "a copy is a chamber map")
	check(_map.same_as(copied) and copied.same_as(_map), "the same, row for row")
	check_equal(SimHash.of(copied), SimHash.of(_map), "and hashed the same")
	(copied as ChamberMap).door_ends[2] = 2
	check(not _map.same_as(copied), "another door is another map")
	check(SimHash.of(copied) != SimHash.of(_map), "and another hash: its doors are state")
	check_equal(_map.door_to(0), 1, "the copy's rows are its own")
	var entered := _map.copy() as ChamberMap
	entered.room_entrances[1] += 1
	check(not _map.same_as(entered) and SimHash.of(entered) != SimHash.of(_map), "and so are its entrances")
	var bridged := BiomeMap.new()
	_map.copied_into(bridged)
	check(not _map.same_as(bridged), "a biome's map is never a chamber map")


func test_what_breaks_it_is_named() -> void:
	_broken("taken by", func(map: ChamberMap) -> void: map.door_ends[4] = map.door_ends[1])
	_broken("taken by the entrance", func(map: ChamberMap) -> void:
		map.add_chamber(&"arena_07", Vector2(9600.0, 9600.0), 0, &"chamber_cards", 0)
		map.add_door(1, map.entrance_of(1), 3))
	_broken("which is not there", func(map: ChamberMap) -> void: map.door_ends[1] = 9)
	_broken("which are not both there", func(map: ChamberMap) -> void: map.door_ends[2] = 7)
	_broken("cannot be reached", func(map: ChamberMap) -> void: map.door_ends[5] = 1)
	_broken("leads one row on", func(map: ChamberMap) -> void: map.add_door(1, 1, 2))
	_broken("every room but the first has one", func(map: ChamberMap) -> void: map.room_entrances[1] = ChamberMap.NONE)
	_broken("not whole", func(map: ChamberMap) -> void: map.door_ends.append(1))


## `_map` with `harm` done to it names a problem holding `words`.
func _broken(words: String, harm: Callable) -> void:
	var map := _map.copy() as ChamberMap
	harm.call(map)
	map.work_out_depths()
	var problems: PackedStringArray = map.problems(_shapes)
	check("\n".join(problems).contains(words), "'%s' is named: %s" % [words, problems])
