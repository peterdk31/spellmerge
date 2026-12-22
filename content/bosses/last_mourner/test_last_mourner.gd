extends "res://tests/support/suite.gd"
## The Last Mourner (docs/milestones/graveyard.md): the graveyard's boss, a broken staff's pieces
## floating in a shroud of light (the owner's pick D, 2026-12-22). So far its body and look (GY9): its
## data is sound, the registry finds it, it stands in no run yet, it is as tall as planned, and its
## shroud's shader hears everything its body tells it.
##
## This test is the Last Mourner's own: deleting its folder deletes it (decision 28).
const MOURNER: EnemyBase = preload("res://content/bosses/last_mourner/last_mourner.tres")
const SHROUD: Shader = preload("res://content/bosses/last_mourner/shroud.gdshader")
## How tall it is drawn, from its foot to its hood, and how far that may be out (px).
const TALL: float = 88.0
const TALL_WITHIN: float = 6.0


func test_it_is_sound() -> void:
	check_equal(MOURNER.problems(), PackedStringArray(), "its data")
	check_equal(MOURNER.id, &"last_mourner", "its id is its folder's")
	check(MOURNER.boss and MOURNER.stagger == &"boss", "a boss, with a boss's stagger")
	check(root.get_node("Registry").call("get_resource", &"bosses", &"last_mourner") == MOURNER, "the registry finds it")
	check(MOURNER.biomes.is_empty(), "in no run until its fight is made")


func test_its_body_is_the_staffs_pieces_in_a_shroud() -> void:
	var body := own(MOURNER.scene.instantiate()) as Actor
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(body.get_node("Sprite"), parts)
	check_equal(parts.size(), 5, "the shroud, the ring, two shafts and the foot")
	var shroud := parts[0] as SpiritBody
	check(shroud != null and shroud.lamp != null, "the shroud is a body of light and lights the ground")
	for part in parts.slice(1):
		check(part.show_behind_parent, "%s is seen through it" % part.name)


func test_it_is_as_tall_as_planned() -> void:
	var body := own(MOURNER.scene.instantiate()) as Actor
	var shroud := body.get_node("Sprite/Shroud") as SpiritBody
	var image: Image = shroud.texture.get_image()
	var used: Rect2i = image.get_used_rect()
	check(absf(used.size.y / 2.0 - TALL) <= TALL_WITHIN, "%.0f px tall" % (used.size.y / 2.0))


## The owner, 2026-12-22: "Go back to casting from the center of the boss".
func test_its_spells_leave_from_its_heart_under_its_shroud() -> void:
	var body := own(MOURNER.scene.instantiate()) as Actor
	check_equal(body.muzzle_position() - body.place(), body.body_offset, "from its middle")
	check_equal(body.reach(), 0.0, "whichever way it aims")
	var shroud := body.get_node("Sprite/Shroud") as SpiritBody
	check(shroud.over_beams and (shroud.get_node("Ring") as BodyPart).over_beams, "its shroud and its ring over its beams")
	check(not (shroud.get_node("ShaftUpper") as BodyPart).over_beams and not (shroud.get_node("ShaftLower") as BodyPart).over_beams, "its staff under them")


func test_its_shader_hears_all_its_body_tells() -> void:
	var heard: Array = SHROUD.get_shader_uniform_list().map(func(row: Dictionary) -> StringName: return row["name"])
	for told: StringName in [&"clock", &"hurry", &"trail", &"gaze", &"casting", &"state", &"parting", &"echo", &"layer", &"lets_through"]:
		check(heard.has(told), "'%s'" % told)
