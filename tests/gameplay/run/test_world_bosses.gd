extends "res://tests/support/suite.gd"
## A world's bosses (the wizard's castle CS8b; `WorldBosses`), on a made-up map of three places: one boss
## in the first, three in a fixed order in the last, a boss's kind in a pocket world that is no place's.

const FIRST: int = 1
const PAIR: int = 3
const ROOF: int = 4
const TOP: int = 5
const POCKET: int = 7

var map: BiomeMap = null
var life: RoomLife = null
var bosses: WorldBosses = null


func before_each() -> void:
	super.before_each()
	map = BiomeMap.new()
	# The roof stands before the pair in the rows, so the order is the depths' and not the rows'.
	for row: Array in [[0, 0], [0, 4], [1, 0], [1, 1], [1, 5], [1, 9], [2, 0], [2, 1]]:
		map.add_room(&"", Vector2.ZERO)
		map.room_biomes.append(row[0])
		map.depths.append(row[1])
	map.pocket_first = 2
	map.last_place = 1
	life = RoomLife.new()
	life.begin(map.rooms(), map.rooms(), [] as Array[RoomFight])
	bosses = WorldBosses.new()
	bosses.begin(map, func(room: int) -> bool: return [FIRST, PAIR, ROOF, TOP, POCKET].has(room))


func _down(room: int) -> void:
	life.set_flag(room, RoomLife.CLEARED, true)


func test_a_place_s_bosses_stand_in_the_order_of_their_depth() -> void:
	map.depths[PAIR] = 9
	map.depths[TOP] = 1
	bosses.begin(map, func(room: int) -> bool: return [FIRST, PAIR, ROOF, TOP].has(room))
	check_equal(bosses.rooms, PackedInt32Array([FIRST, TOP, ROOF, PAIR]), "by depth")
	check_equal(bosses.places, PackedInt32Array([0, 1, 1, 1]), "each its place's")


func test_a_pocket_s_boss_is_no_place_s() -> void:
	check_equal(bosses.rooms, PackedInt32Array([FIRST, PAIR, ROOF, TOP]), "the pocket's is left out")
	check(not bosses.is_boss(POCKET) and bosses.is_boss(ROOF), "and no boss of the world")


func test_each_waits_for_the_one_before_it() -> void:
	check(not bosses.waits(FIRST, life) and not bosses.waits(PAIR, life), "the first of each place waits for none")
	check(bosses.waits(ROOF, life) and bosses.waits(TOP, life), "the later ones do")
	_down(PAIR)
	check(not bosses.waits(ROOF, life) and bosses.waits(TOP, life), "the second's turn")
	_down(ROOF)
	check(not bosses.waits(TOP, life), "then the third's")
	check(not bosses.waits(0, life), "a room that is no boss's never waits")


func test_a_place_counts_once_when_every_boss_of_it_is_down() -> void:
	check_equal(bosses.places_done(life), 0, "none down")
	_down(PAIR)
	_down(ROOF)
	check_equal(bosses.places_done(life), 0, "two of three are no place done")
	check(not bosses.place_done(1, life) and not bosses.all_down(life), "nor the world")
	_down(TOP)
	check(bosses.place_done(1, life) and bosses.places_done(life) == 1, "all three: one place")
	_down(FIRST)
	check(bosses.places_done(life) == 2 and bosses.all_down(life), "both places, and the world")


func test_the_last_place_opens_once_every_boss_outside_is_down() -> void:
	check(not bosses.last_opens(life), "shut")
	_down(FIRST)
	check(bosses.last_opens(life), "open, its own three standing")


func test_the_door_s_bosses_are_those_outside_in_their_places_order() -> void:
	map.last_place = 0
	bosses.begin(map, func(room: int) -> bool: return [FIRST, PAIR, ROOF, TOP, POCKET].has(room))
	_down(ROOF)
	_down(FIRST)
	check_equal(bosses.outside_down(life), PackedByteArray([0, 1, 0]), "three outside, the second down, the last place's own left out")
	bosses.last = WorldBosses.NONE
	check(bosses.outside_down(life).is_empty(), "no last place: no door")


func test_no_world_has_no_bosses() -> void:
	bosses.begin(null, func(_room: int) -> bool: return true)
	check(bosses.rooms.is_empty() and bosses.last == WorldBosses.NONE, "cleared")
