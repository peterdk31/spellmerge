extends RefCounted
## Hand-made chamber maps for the tests (docs/milestones/chamber-runs.md, CH1d): crypt rooms joined by
## doors alone, far enough apart that only the party's room and the next are laid.

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
## How far apart the rooms' corners stand (a multiple of the placement grid).
const APART: float = 3200.0
## `forked`'s rooms.
const START: int = 0
const FIGHT: int = 1
const SHOP: int = 2
const BOSS: int = 3
## `forked`'s doors: the start room's two, then the fight's and the shop's to the boss's room.
const TO_FIGHT: int = 0
const TO_SHOP: int = 1
const FIGHT_ON: int = 2
const SHOP_ON: int = 3


## A chamber map of rooms of `templates` and `kinds`, each arrived at by its socket 0, and doors `ways` (from
## room, to room): a room's doors take its sockets from 1 on (the first room's from 0).
static func made(templates: Array[StringName], kinds: Array[StringName], ways: Array[Vector2i]) -> ChamberMap:
	var map := ChamberMap.new()
	map.biome = &"crypt"
	map.biome_ids = [&"crypt"] as Array[StringName]
	for room in templates.size():
		map.add_chamber(templates[room], Vector2(APART * float(room), 0.0), 0, kinds[room], ChamberMap.NONE if room == 0 else 0)
	for way: Vector2i in ways:
		map.add_door(way.x, map.doors_from(way.x).size() + (0 if way.x == 0 else 1), way.y)
	map.work_out_depths()
	return map


## The start room with two doors, to a fight and to a shop, both leading on to the boss's room, the end.
static func forked() -> ChamberMap:
	return made(
		[&"crypt_start", &"arena_05", &"crypt_shop", &"boss_broom"] as Array[StringName],
		[&"start", &"fight", &"shop", &"boss"] as Array[StringName],
		[Vector2i(START, FIGHT), Vector2i(START, SHOP), Vector2i(FIGHT, BOSS), Vector2i(SHOP, BOSS)] as Array[Vector2i])


## A fight a room for `map`: `foes` in each room whose kind is a fight or the boss's.
static func fights(map: ChamberMap, foes: Array[StringName]) -> Array[RoomFight]:
	var out: Array[RoomFight] = []
	for kind: StringName in map.room_kinds:
		out.append(RoomFight.of(foes) if kind == &"fight" or kind == &"boss" else RoomFight.new())
	return out


## What is wrong with `map` (its rooms' shapes read from `registry`).
static func problems(registry: Object, map: ChamberMap) -> PackedStringArray:
	return map.problems(BiomeMaps.shapes(registry, map))
