extends "res://tests/support/suite.gd"
## The HUD's wards (run loop RL7b, docs/milestones/run-loop.md, "Relics"): the corner panel's ward
## icons (`hud/widgets/ward_icons.gd`) slide in and out by whole pixels over their poses (Smooth), and
## the builder's tree (`hud/builder/tree_view.gd`) shows a cast that can hit its own caster with the
## element's warning sign, struck through while a ward covers it, rising from its foot in stages.
## What a cast can hit its caster with is `CastSense.caster_wards` (a return, an orbit, a nova, a
## blast on its caster).
const WardMarks := preload("res://hud/widgets/ward_marks.gd")
const WardIconsScript := preload("res://hud/widgets/ward_icons.gd")
const TreeViewScript := preload("res://hud/builder/tree_view.gd")
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")

const FIRE: int = 1
const FROST: int = 2

var _world: WizardFixture = null


func after_each() -> void:
	if _world != null:
		_world.free_all()
		_world = null


func test_every_picture_is_whole() -> void:
	for element: StringName in RelicBase.WARD_ELEMENTS:
		check(WardMarks.shades_of(element).size() == 3, "%s has its shades" % element)
		_check_size(WardMarks.SHIELDS[element], WardMarks.SHIELD_SIZE, "%s's shield" % element)
		_check_size(WardMarks.WARNINGS[element], WardMarks.WARNING_SIZE, "%s's sign" % element)
	check(WardMarks.SHIELDS[&"fire"] != WardMarks.SHIELDS[&"frost"] and WardMarks.SHIELDS[&"frost"] != WardMarks.SHIELDS[&"lightning"], "each shield's mark its own (never colour alone)")
	check(WardMarks.WARNINGS[&"fire"] != WardMarks.WARNINGS[&"frost"] and WardMarks.WARNINGS[&"frost"] != WardMarks.WARNINGS[&"lightning"], "each sign's mark its own")


func _check_size(picture: PackedStringArray, size: Vector2i, what: String) -> void:
	check_equal(picture.size(), size.y, "%s: as tall as its size" % what)
	for row: String in picture:
		check_equal(row.length(), size.x, "%s: each row as wide as its size" % what)


func test_a_ward_slides_in_and_out_by_whole_pixels() -> void:
	var icons := own(WardIconsScript.new()) as WardIconsScript
	root.add_child(icons)
	icons.set_wards(FIRE, false)
	check(icons.is_playing(), "a ward taken plays in")
	var widths: Array[float] = [icons.custom_minimum_size.x]
	for i in WardIconsScript.POSE_COUNT:
		icons.advance(WardIconsScript.POSE_TIME)
		widths.append(icons.custom_minimum_size.x)
	check(not icons.is_playing(), "at rest after its poses")
	check(widths[0] > 0.0 and widths[0] < widths[widths.size() - 1], "its room grows in steps: %s" % [widths])
	for w: float in widths:
		check_equal(w, roundf(w), "whole pixels")
	check_equal(icons.shown_wards(), FIRE, "the fire ward shows")
	icons.set_wards(0, false)
	check_equal(icons.shown_wards(), FIRE, "it sinks out before it is gone")
	for i in WardIconsScript.POSE_COUNT:
		icons.advance(WardIconsScript.POSE_TIME)
	check_equal(icons.shown_wards(), 0, "gone")
	check(not icons.visible, "and the widget hides")
	icons.set_wards(FIRE | FROST, true)
	check(not icons.is_playing() and icons.shown_wards() == FIRE | FROST, "at once: drawn as they stand")


func test_a_cast_that_hits_its_caster_names_its_element() -> void:
	_world = WizardFixture.new(root)
	var staff: StaffBase = _world.registry.get_resource(&"wizard", &"dev") as StaffBase
	var back: Dictionary = _world.spells.staff_view([&"fire", &"return", &"bolt"] as Array[StringName], staff)
	check_equal(int((back["casts"] as Array)[0]["caster_wards"]), FIRE, "a returning fire bolt comes back through its caster")
	var plain: Dictionary = _world.spells.staff_view([&"fire", &"bolt"] as Array[StringName], staff)
	check_equal(int((plain["casts"] as Array)[0]["caster_wards"]), 0, "a fire bolt flown away does not")
	var circling: Dictionary = _world.spells.staff_view([&"frost", &"orbit", &"bolt"] as Array[StringName], staff)
	check_equal(int((circling["casts"] as Array)[0]["caster_wards"]), FROST, "a frost orbit circles its caster")
	var ward: RelicBase = ItemKinds.content(ItemKinds.RELIC, &"ember_ward", _world.registry) as RelicBase
	var warded: Dictionary = _world.spells.staff_view([&"fire", &"return", &"bolt"] as Array[StringName], staff, PackedInt32Array(), [ward] as Array[RelicBase])
	check_equal(int(warded["wards"]), FIRE, "the plan says the wards held")
	check(ward in (warded["relics"] as Array), "and keeps every relic held, for a preview")


func test_the_tree_shows_the_sign_struck_while_warded_and_rising() -> void:
	_world = WizardFixture.new(root)
	var staff: StaffBase = _world.registry.get_resource(&"wizard", &"dev") as StaffBase
	var tree := own(TreeViewScript.new()) as TreeViewScript
	tree.size = Vector2(200.0, 120.0)
	root.add_child(tree)
	tree.set_plan(_world.spells.staff_view([&"fire", &"return", &"bolt"] as Array[StringName], staff), 100.0)
	check_equal(tree.signs_shown(), [[&"fire", false]], "the fire sign, not struck")
	check_equal(tree.graft_stage(), 1, "rising from its foot")
	for i in TreeViewScript.GRAFT_STAGES:
		tree.step(TreeViewScript.GRAFT_BEAT, 0.0)
	check_equal(tree.graft_stage(), TreeViewScript.GRAFT_STAGES, "then whole")
	var ward: RelicBase = ItemKinds.content(ItemKinds.RELIC, &"ember_ward", _world.registry) as RelicBase
	tree.set_plan(_world.spells.staff_view([&"fire", &"return", &"bolt"] as Array[StringName], staff, PackedInt32Array(), [ward] as Array[RelicBase]), 100.0)
	check_equal(tree.signs_shown(), [[&"fire", true]], "struck through once warded")
	check_equal(tree.graft_stage(), 1, "the struck sign plays its stages anew")


func test_the_self_and_team_wards_have_shields_of_their_own() -> void:
	# The self and team wards (run loop RL7c): a slot each on the corner panel, after the elements.
	for sign_name: StringName in RelicBase.SIGNS:
		check(WardMarks.shades_of(sign_name).size() == 3, "%s has its shades" % sign_name)
		_check_size(WardMarks.SHIELDS[sign_name], WardMarks.SHIELD_SIZE, "%s's shield" % sign_name)
	check(WardMarks.SHIELDS[&"self"] != WardMarks.SHIELDS[&"team"], "each its own mark")
	_world = WizardFixture.new(root)
	var mantle := ItemKinds.content(ItemKinds.RELIC, &"hollow_mantle", _world.registry) as RelicBase
	var braid := ItemKinds.content(ItemKinds.RELIC, &"kindred_braid", _world.registry) as RelicBase
	var both: int = RelicEffects.of([mantle, braid] as Array[RelicBase]).sign_bits()
	check_equal(both, 8 | 16, "their slots follow the elements'")
	var icons := own(WardIconsScript.new()) as WardIconsScript
	root.add_child(icons)
	icons.set_wards(both | FIRE, false)
	for i in WardIconsScript.POSE_COUNT:
		icons.advance(WardIconsScript.POSE_TIME)
	check_equal(icons.shown_wards(), both | FIRE, "all three show")
	var three: float = float((WardMarks.SHIELD_SIZE.x + WardIconsScript.EDGE * 2 + WardIconsScript.GAP) * 3)
	check_equal(icons.custom_minimum_size.x, three, "side by side")


func test_a_self_ward_strikes_every_sign() -> void:
	_world = WizardFixture.new(root)
	var staff: StaffBase = _world.registry.get_resource(&"wizard", &"dev") as StaffBase
	var mantle := ItemKinds.content(ItemKinds.RELIC, &"hollow_mantle", _world.registry) as RelicBase
	var braid := ItemKinds.content(ItemKinds.RELIC, &"kindred_braid", _world.registry) as RelicBase
	var tree := own(TreeViewScript.new()) as TreeViewScript
	tree.size = Vector2(200.0, 120.0)
	root.add_child(tree)
	var plan: Dictionary = _world.spells.staff_view([&"frost", &"return", &"bolt"] as Array[StringName], staff, PackedInt32Array(), [mantle] as Array[RelicBase])
	check_equal(int(plan["passes"]), RelicBase.PASS_SELF, "the plan says what its spells pass through")
	tree.set_plan(plan, 100.0)
	check_equal(tree.signs_shown(), [[&"frost", true]], "the frost sign struck: nothing it casts touches it")
	tree.set_plan(_world.spells.staff_view([&"frost", &"return", &"bolt"] as Array[StringName], staff, PackedInt32Array(), [braid] as Array[RelicBase]), 100.0)
	check_equal(tree.signs_shown(), [[&"frost", false]], "a team ward strikes none: its holder is still hit")
