extends "res://tests/support/suite.gd"
## The builder's line on a staff's sigils (`RadialBuilder.sigil_line`, staff-language L4): "By itself"
## and the words of each sigil that casts its staff by itself, and a sigil that summons (Staff Souls)
## saying its own whole line, never "By itself".

const RadialScript := preload("res://hud/builder/radial_builder.gd")


func _line(ids: Array[StringName]) -> String:
	var builder: Control = own(RadialScript.new()) as Control
	root.add_child(builder)
	return builder.call(&"sigil_line", {"sigils": ids})


func test_a_staff_with_no_sigil_says_nothing() -> void:
	check_equal(_line([] as Array[StringName]), "", "no line")


func test_sigils_that_cast_by_themselves_share_one_line() -> void:
	check_equal(_line([&"cast_when_hurt", &"cast_every_beat"] as Array[StringName]), "By itself when hurt, every 3 seconds", "one line")


func test_a_summoning_sigil_says_its_own_line() -> void:
	check_equal(_line([&"staff_souls"] as Array[StringName]), "Only its ghosts can cast it", "its own words")
	check_equal(_line([&"staff_souls", &"cast_when_hurt"] as Array[StringName]), "Only its ghosts can cast it; By itself when hurt", "beside another's")
	check_equal(_line([&"travel_light"] as Array[StringName]), "25% more damage for every empty slot", "and one that shapes its spells")
