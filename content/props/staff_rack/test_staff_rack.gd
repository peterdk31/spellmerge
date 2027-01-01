extends "res://tests/support/suite.gd"
## The hub's rack (kept staffs KS4, content/props/staff_rack): a prop nobody bumps into and no hit lands on, known to
## Flow by its role and a hub place reached along all its length, standing once in the hub.
const PropNames := preload("res://tests/content/props/prop_names.gd")
const RACK: PropBase = preload("res://content/props/staff_rack/staff_rack.tres")
const HUB: RoomBase = preload("res://content/rooms/hub/hub.tres")


func test_it_is_sound() -> void:
	check_equal(RACK.problems(PropNames.known(root.get_node("Registry"))), PackedStringArray(), "its data")
	check_equal(RACK.look_problems(), PackedStringArray(), "its looks")
	check_equal([RACK.role, RACK.place], [StaffRack.ROLE, StaffRack.PLACE], "the rack to Flow, and its place")
	check(RACK.invincible and not RACK.states.list[0].blocks and not RACK.states.list[0].hittable, "nobody bumps into it, no hit lands")
	check(RACK.place_reach >= RackLooks.peg_x(RackLooks.PEGS - 1), "reached from before every hook")


func test_it_stands_once_in_the_hub() -> void:
	var places: RoomPlaces = HUB.places()
	check_equal(Array(places.of_kind(PropBase)).filter(func(at: int) -> bool: return places.placed[at] == RACK).size(), 1, "once")
