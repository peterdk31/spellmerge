extends "res://tests/support/suite.gd"
## Every boss's hall gives the players' chests ground they are seen on (found 2026-12-25: a pillar of the
## Vaults' hall hid half of the second chest): in each of the hall's four mirrorings none of the four lies
## behind a standing prop's body, where its `reward` zone, else its middle, puts them
## (`SpecialPlaces.reward_spots`). They keep off its rune and its middle, where the portal home opens.
const RegistryScript := preload("res://core/registry/registry.gd")
## A chest as drawn, from its spot (`LootLooks`: 28 px wide, its foot on the spot).
const CHEST: Rect2 = Rect2(-14.0, -28.0, 28.0, 28.0)
## The least a chest keeps from the hall's middle, where the way home opens if nothing else lies there.
const RING: float = 20.0

var _registry: RegistryScript = null


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


func test_no_chest_of_a_boss_s_hall_lies_behind_a_prop() -> void:
	var halls: int = 0
	for item: Resource in _registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room == null or not room.kinds.has(&"boss") or room.places().socket_at.is_empty():
			continue
		halls += 1
		var extent: Vector2 = PieceShape.of_room(room).size
		for mirror: int in PieceShape.MIRRORINGS:
			var places: RoomPlaces = room.places().placed_in(Vector2.ZERO, mirror, extent)
			for problem: String in problems_of(places, extent * 0.5):
				check(false, "%s mirrored %d: %s" % [room.id, mirror, problem])
	check(halls >= 4, "the halls are found: %d" % halls)


## What is wrong with where the chests lie in a hall of `places` whose middle is `middle`.
static func problems_of(places: RoomPlaces, middle: Vector2) -> PackedStringArray:
	var found := PackedStringArray()
	var home := Rect2(middle - GatherDoors.PORTAL_SIZE * 0.5, GatherDoors.PORTAL_SIZE).grow(14.0)
	for spot: Vector2 in SpecialPlaces.reward_spots(places, middle):
		var chest := Rect2(CHEST.position + spot, CHEST.size)
		for at in places.placed.size():
			var prop := places.placed[at] as PropBase
			if prop == null:
				continue
			var body := Rect2(prop.body_rect().position + places.placed_at[at], prop.body_rect().size)
			if places.placed_at[at].y > spot.y - 8.0 and body.intersects(chest):
				found.append("the chest at %s is behind %s at %s" % [spot, prop.id, places.placed_at[at]])
		if home.has_point(spot) or middle.clamp(chest.position, chest.end).distance_to(middle) < RING:
			found.append("the chest at %s lies where the portal home opens" % spot)
	return found
