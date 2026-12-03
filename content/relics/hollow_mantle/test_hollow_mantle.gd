extends "res://tests/support/relic_rig.gd"
## Hollow Mantle (content/relics/hollow_mantle/): nothing its holder casts can touch them (a self ward,
## `RelicBase.passes` `self`; run loop RL7c, docs/milestones/run-loop.md, "Relics"). Its holder is no
## target of their own spells at all: no damage, status, push or hit, and their triggers never fire on
## them; unlike an element ward, whose hit still lands. The whole carrier by element sweep is
## tests/gameplay/combat/test_pass_through.gd.
const ID: StringName = &"hollow_mantle"
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")


func test_it_is_a_rare_self_ward() -> void:
	var relic: RelicBase = _check_relic(ID)
	check(relic != null and relic.passes == &"self" and relic.ward == &"" and relic.tier == LootTier.RARE, "a rare relic whose spells pass through its holder")
	check(relic != null and not relic.shapes_spells(), "it changes no card")


func test_a_shot_that_comes_back_passes_through_its_holder() -> void:
	# `return · fire · bolt` flies out and back through its caster: without the mantle it burns them.
	var plain: Actor = _wizard([&"fire", &"return", &"bolt"])
	var bare: Dictionary = _watch(plain)
	_cast_out(plain)
	check(not _untouched(bare), "without it the bolt comes back and hurts its caster: %s" % [_landed_on(bare)])
	_world.free_all()
	_world = Fixture.new(root)
	var body: Actor = _wizard([&"fire", &"return", &"bolt"], ID)
	var seen: Dictionary = _watch(body)
	_cast_out(body)
	check_equal(_landed_on(seen), [0, 0, 0.0], "with it nothing lands: no hit, no burn, no damage")


func test_its_holders_spells_still_hurt_a_foe() -> void:
	var body: Actor = _wizard([&"fire", &"bolt"], ID)
	var foe: Node2D = _foe(Vector2(0.0, 80.0))
	var seen: Dictionary = _watch(foe)
	_cast_out(body, 1.0)
	check(int(_landed_on(seen)[0]) > 0 and float(_landed_on(seen)[2]) > 0.0, "the bolt hits and hurts the foe: %s" % [_landed_on(seen)])


func test_two_copies_pass_as_one_and_dropping_it_ends_it() -> void:
	var body: Actor = _wizard([&"bolt"], ID)
	var own: int = ManagerScript.seat_layer(0)
	check_equal(_world.projectiles.passed_by(body.id), own, "its spells pass through its own seat's layer")
	body.inventory.add(ItemStack.of(ItemKinds.RELIC, ID, 1))
	check_equal(_world.projectiles.passed_by(body.id), own, "two copies: the same")
	check(body.inventory.take(ItemKinds.bag_of(ItemKinds.RELIC), ID), "one let go")
	check_equal(_world.projectiles.passed_by(body.id), own, "one left: still")
	check(body.inventory.take(ItemKinds.bag_of(ItemKinds.RELIC), ID), "the other let go")
	check_equal(_world.projectiles.passed_by(body.id), 0, "none: its spells hit it again")
