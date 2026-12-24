extends RefCounted
## Chamber maps round a level's mini boss, made by hand for the tests and the screenshots: the start
## room, a shop, the mini boss's room (the Bound Three) and the two fights its doors lead to (`made`), and
## a start room with doors to a mini boss and to a boss, to see their signs apart (`with_a_boss_beside`).

const HandMade := preload("res://tests/support/hand_made_chambers.gd")
const SHOP: int = 1
const MINI: int = 2
const AFTER: int = 3
const KIND: StringName = &"chamber_mini_boss"


static func made() -> ChamberMap:
	return HandMade.made(
		[&"crypt_start", &"crypt_shop", &"crypt_lair", &"arena_05", &"arena_01"] as Array[StringName],
		[&"start", &"shop", KIND, &"chamber_cards", &"chamber_relic"] as Array[StringName],
		[Vector2i(0, SHOP), Vector2i(SHOP, MINI), Vector2i(MINI, AFTER), Vector2i(MINI, AFTER + 1)] as Array[Vector2i])


static func with_a_boss_beside() -> ChamberMap:
	return HandMade.made(
		[&"crypt_start", &"crypt_lair", &"boss_broom"] as Array[StringName],
		[&"start", KIND, &"boss"] as Array[StringName],
		[Vector2i(0, 1), Vector2i(0, 2)] as Array[Vector2i])


## The Bound Three in the mini boss's room, an imp in each fight.
static func fights(map: ChamberMap) -> Array[RoomFight]:
	var out: Array[RoomFight] = []
	for kind: StringName in map.room_kinds:
		if kind == KIND:
			out.append(RoomFight.of([&"bound_three"] as Array[StringName]))
		elif String(kind).begins_with("chamber_"):
			out.append(RoomFight.of([&"ember_imp"] as Array[StringName]))
		else:
			out.append(RoomFight.new())
	return out
