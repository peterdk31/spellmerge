extends "res://tests/support/suite.gd"
## The last place's door by its joins alone (`WorldJoins`, the wizard's castle CS8a and CS8b), on a made-up world of two
## places in a row: the last one's door is the join into it, or, where its first room is a doorstep
## (`BiomeMap.room_behind`), that room's way on.

const BOSS: int = 1
const STEP: int = 2
const HALL: int = 3
const END: int = 4
## The bridges: in the first place, between the two, from the doorstep to the hall, past it.
const JOIN: int = 1
const FLAP: int = 2
const PAST: int = 3

var map: BiomeMap = null
var life: RoomLife = null
var joins: WorldJoins = null


func before_each() -> void:
	super.before_each()
	map = BiomeMap.new()
	for biome: int in [0, 0, 1, 1, 1]:
		map.add_room(&"", Vector2.ZERO)
		map.room_biomes.append(biome)
	for bridge in END:
		map.add_bridge(&"", Vector2.ZERO, 0, bridge, 0, bridge + 1, 1)
		map.bridge_joins.append(BiomeMap.JOIN_MAIN if bridge == JOIN else BiomeMap.JOIN_NONE)
	map.work_out_depths()
	map.last_place = 1
	life = RoomLife.new()
	life.begin(map.rooms(), map.rooms(), [] as Array[RoomFight])


func _begin(behind: int) -> void:
	joins = WorldJoins.new()
	joins.begin(map, func(room: int) -> bool: return room == BOSS or room == END, behind)


func _held() -> Array:
	return Array(joins.held_pieces(map, map.rooms() + map.bridges()))


func test_without_a_doorstep_the_door_is_the_join() -> void:
	_begin(STEP)
	check(not joins.has_doorstep() and joins.is_last_door(0), "the join")
	check_equal(joins.last_room_shut(), STEP, "before its first room")
	check_equal(_held(), [0, 0, 1, 1, 1, 0, 1, 1, 1], "all of the place held, and the bridge to it")
	life.set_flag(STEP, RoomLife.ENTERED, true)
	check(not joins.follow(life, null, null) and not joins.is_open(0), "reached: still shut")
	life.set_flag(BOSS, RoomLife.CLEARED, true)
	check(joins.follow(life, null, null) and joins.is_open(0) and joins.last_room_shut() == WorldJoins.NONE, "open with the bosses down")
	check_equal(_held(), [0, 0, 0, 0, 0, 0, 0, 0, 0], "nothing held")


func test_with_a_doorstep_the_door_is_its_way_on() -> void:
	_begin(HALL)
	check(joins.has_doorstep() and not joins.is_last_door(0), "not the join")
	check_equal(joins.last_room_shut(), HALL, "before the hall")
	check_equal(_held(), [0, 0, 0, 1, 1, 0, 0, 1, 1], "the doorstep and the bridge to it are there")
	life.set_flag(STEP, RoomLife.ENTERED, true)
	check(joins.follow(life, null, null) and joins.is_open(0), "reached: the join is open as any is")
	check_equal(joins.last_room_shut(), HALL, "the door is not")
	life.set_flag(BOSS, RoomLife.CLEARED, true)
	check(joins.follow(life, null, null) and joins.last_room_shut() == WorldJoins.NONE, "open with the bosses down")
	check_equal(_held(), [0, 0, 0, 0, 0, 0, 0, 0, 0], "nothing held")
	check(not joins.follow(life, null, null), "once")


func test_no_last_place_has_no_door() -> void:
	map.last_place = -1
	_begin(-1)
	check(not joins.has_doorstep() and joins.last_room_shut() == WorldJoins.NONE and not joins.is_last_door(0), "none")
	check(not _held().has(1), "nothing held")
