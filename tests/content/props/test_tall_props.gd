extends "res://tests/support/suite.gd"
## What hits meet of every prop (the owner, 2026-12-24: "tall props like the pillars should not be hit,
## when hit at the top. Bullets should go through the top, like a player can walk through"): a tall one
## only its foot, about where feet are stopped (`PropBase.hurt_rect`), and every other one its whole body.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")

## The props whose top is passed behind. A prop that joins or leaves this list was changed on purpose.
const TALL: Array[StringName] = [
	&"bare_tree", &"bush_balls", &"bush_cone", &"castle_apple", &"castle_book_tent", &"castle_books", &"castle_boots", &"castle_bucket", &"castle_bundles", &"castle_case", &"castle_cork", &"castle_cup",
	&"castle_lamp", &"castle_man_bishop", &"castle_man_knight", &"castle_man_queen", &"castle_man_rook", &"castle_parcel_open", &"castle_parcel_wide", &"castle_plates", &"castle_slipper", &"castle_stick_low", &"castle_stick_mid", &"castle_stick_tall",
	&"castle_table_leg", &"castle_wax_ledge", &"castle_wax_pile_a", &"castle_wax_pile_b", &"castle_wax_pillar", &"copper_rod", &"cracked_pillar", &"crypt_pillar", &"folk_cage_archivist", &"folk_cage_binder", &"folk_cage_scribe", &"folk_cage_steward", &"folk_cage_wright", &"garden_lamp", &"garden_lamp_dead", &"garden_spout",
	&"garden_statue", &"giant_crook", &"giant_moon", &"giant_ring", &"giant_star", &"great_trunk", &"hall_candle", &"iron_fence", &"iron_fence_bent", &"iron_lantern", &"palm", &"roof_chimney",
	&"runekeeper", &"sendoff_sling", &"tombstone_leaning", &"tombstone_mourner", &"tombstone_ring", &"tombstone_round", &"tombstone_slab", &"tombstone_tilted",
	&"wizards_old_staffs", &"wizards_shelf", &"wizards_stand", &"wizards_window",
]
## Props that stop what flies with all of themselves by the owner's design (docs/milestones/castle-gardens.md:
## "A tall hedge is a wall"), and low ones.
const WHOLE: Array[StringName] = [&"hedge", &"hedge_ladder", &"hedge_long", &"hedge_wide", &"thicket", &"crate", &"exploding_barrel", &"burial_jar", &"beach_rock", &"driftwood"]
## How high over its feet a body holds its staff, so how high a shot flies (`Actor.hand_offset`).
const HAND: float = 12.0

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


func _props() -> Array[PropBase]:
	var found: Array[PropBase] = []
	for resource: Resource in _world.registry.get_all(&"props"):
		if resource is PropBase:
			found.append(resource as PropBase)
	return found


func test_the_tall_props_are_these() -> void:
	var tall: Array[StringName] = []
	for prop in _props():
		if prop.is_tall():
			tall.append(prop.id)
		if prop.id in WHOLE:
			check_equal(prop.hurt_rect(), prop.body_rect(), "%s is met whole" % prop.id)
	tall.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	check_equal(tall, TALL, "the tall ones")


func test_a_tall_prop_covers_who_stands_level_with_its_ground_and_no_one_farther_up() -> void:
	for prop in _props():
		if not prop.is_tall():
			continue
		var ground: Rect2 = prop.ground_rect()
		var hurt: Rect2 = prop.hurt_rect()
		for feet: float in [ground.position.y, ground.get_center().y]:
			check(hurt.position.y < feet - HAND and hurt.end.y > feet - HAND, "%s stops a shot of who stands at %s" % [prop.id, feet])
		check(hurt.position.y >= ground.position.y - HAND - 4.0, "%s lets one by behind it" % prop.id)
		check_equal([hurt.position.x, hurt.size.x, hurt.end.y], [prop.body_rect().position.x, prop.size.x, prop.body_rect().end.y], "%s: as wide, on the same foot" % prop.id)


func test_no_tall_box_is_without_a_ground() -> void:
	# Its ground says where its foot is: with none it would be met whole, its top too.
	for prop in _props():
		if prop.is_box() and not prop.has_footprint():
			check(prop.size.y <= 24.0, "%s, %s px tall, needs a ground of its own (footprint_size)" % [prop.id, prop.size.y])


func test_the_body_made_of_it_has_that_shape_and_its_ground_is_unchanged() -> void:
	for prop in _props():
		var body: Actor = _world.add(PropBody.make(prop), Vector2(200.0, 200.0))
		var hurt: Rect2 = prop.hurt_rect()
		check_equal(body.hurtbox.offset, hurt.get_center(), "%s: its middle" % prop.id)
		check_equal(body.body_offset, hurt.get_center(), "%s: what an aim at it goes for" % prop.id)
		if prop.is_box():
			check_equal(body.hurtbox.size, hurt.size, "%s: its size" % prop.id)
		if prop.has_footprint():
			check_equal(body.footprint.offset, prop.footprint_offset, "%s: its ground" % prop.id)


func test_a_props_own_height_wins() -> void:
	var prop := (load("res://content/props/crypt_pillar/crypt_pillar.tres") as PropBase).duplicate() as PropBase
	prop.hit_height = 128.0
	check_equal(prop.hurt_rect(), prop.body_rect(), "high enough: met whole")
	prop.hit_height = 0.0
	check_equal(prop.hurt_rect().position.y, prop.ground_rect().position.y, "0: its ground's height alone")


func test_a_number_goes_over_a_tall_props_whole_body() -> void:
	var prop := load("res://content/props/crypt_pillar/crypt_pillar.tres") as PropBase
	var body: Actor = _world.add(PropBody.make(prop), Vector2(200.0, 200.0))
	check_equal(body.seen.top(), -prop.body_rect().position.y, "its top is its capital")
