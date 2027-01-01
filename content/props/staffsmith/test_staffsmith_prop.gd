extends "res://tests/support/suite.gd"
## The Staffsmith's forge (content/props/staffsmith): a prop nobody bumps into and no hit lands on, his hub place, standing
## once in the hub.
const PropNames := preload("res://tests/content/props/prop_names.gd")
const FORGE: PropBase = preload("res://content/props/staffsmith/staffsmith.tres")
const HUB: RoomBase = preload("res://content/rooms/hub/hub.tres")


func test_it_is_sound() -> void:
	check_equal(FORGE.problems(PropNames.known(root.get_node("Registry"))), PackedStringArray(), "its data")
	check_equal(FORGE.look_problems(), PackedStringArray(), "its looks")
	check_equal(FORGE.place, Staffsmith.PLACE, "his place")
	check(FORGE.invincible and not FORGE.states.list[0].blocks and not FORGE.states.list[0].hittable, "nobody bumps into it, no hit lands")


func test_it_stands_once_in_the_hub() -> void:
	var places: RoomPlaces = HUB.places()
	check_equal(Array(places.of_kind(PropBase)).filter(func(at: int) -> bool: return places.placed[at] == FORGE).size(), 1, "once")
