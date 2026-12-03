extends "res://tests/support/relic_rig.gd"
## Splitting Seed (content/relics/splitting_seed/): its holder's projectiles split in two once, as they
## end (a graft: `on_expire` on every projectile, its payload a copy of the carrier, smaller, split in
## two; docs/milestones/run-loop.md, "Relics").
const ID: StringName = &"splitting_seed"


func test_it_is_valid_content() -> void:
	var relic: RelicBase = _check_relic(ID)
	check(relic != null and relic.tier == LootTier.VERY_RARE, "very rare")


func test_a_bolt_splits_in_two_smaller_shots_as_it_ends() -> void:
	var plain: Array = _shots_of_cast(_wizard([&"bolt"]))
	check_equal(plain[0], 1, "a plain bolt is one shot")
	_world.free_all()
	_world = Fixture.new(root)
	var split: Array = _shots_of_cast(_wizard([&"bolt"], ID))
	check_equal(split[0], 3, "with the seed: the bolt, then two as it ends")
	var radii: Array = split[1]
	if radii.size() == 3:
		check(float(radii[1]) < float(radii[0]) and float(radii[2]) < float(radii[0]), "the two are smaller (%s)" % [radii])


func test_two_seeds_split_the_split_shots_again() -> void:
	# Copies stack (the owner, 2026-12-03): the bolt, its two, and their two each.
	var body: Actor = _wizard([&"bolt"], ID)
	body.inventory.add(ItemStack.of(ItemKinds.RELIC, ID, 1))
	var shots: Array = _shots_of_cast(body)
	check_equal(shots[0], 7, "1 + 2 + 4 shots")


func test_the_split_shots_split_no_more_and_cost_nothing() -> void:
	var body: Actor = _wizard([&"bolt"], ID)
	var compiled: CompiledStaff = _installed(body)
	var bolt: CompiledSpell = compiled.casts[0].group.spells[0]
	check_equal(bolt.grafts, [&"on_expire"] as Array[StringName], "the bolt's graft")
	var copy: CompiledSpell = bolt.triggers[0].payload.spells[0]
	check(copy.triggers.is_empty(), "its copy has none")
	var plain: CompiledStaff = _world.spells.compile_staff([&"bolt"] as Array[StringName], compiled.staff)
	check(is_equal_approx(compiled.casts[0].mana, plain.casts[0].mana), "the split costs no mana")


func test_it_does_nothing_on_what_is_no_projectile() -> void:
	var body: Actor = _wizard([&"beam"], ID)
	check(_installed(body).casts[0].group.spells[0].grafts.is_empty(), "a beam does not split")
