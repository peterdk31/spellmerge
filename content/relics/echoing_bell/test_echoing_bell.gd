extends "res://tests/support/relic_rig.gd"
## Echoing Bell (content/relics/echoing_bell/): every payload its holder's spells fire is cast a second
## time, a moment later (a graft: `echo` on every payload's carrier; docs/milestones/run-loop.md,
## "Relics").
const ID: StringName = &"echoing_bell"
## A bolt that fires a bolt as it ends.
const CARDS: Array[StringName] = [&"on_expire", &"bolt", &"bolt"]


func test_it_is_valid_content() -> void:
	var relic: RelicBase = _check_relic(ID)
	check(relic != null and relic.tier == LootTier.VERY_RARE, "very rare")


func test_the_payload_is_cast_a_second_time() -> void:
	var plain: Array = _shots_of_cast(_wizard(CARDS))
	check_equal(plain[0], 2, "a bolt and its payload's")
	_world.free_all()
	_world = Fixture.new(root)
	var rung: Array = _shots_of_cast(_wizard(CARDS, ID))
	check_equal(rung[0], 3, "with the bell: the payload's bolt and its echo")


func test_two_bells_echo_twice() -> void:
	# Copies stack (the owner, 2026-12-03): the payload's bolt and two echoes.
	var body: Actor = _wizard(CARDS, ID)
	body.inventory.add(ItemStack.of(ItemKinds.RELIC, ID, 1))
	check_equal(_shots_of_cast(body)[0], 4, "the bolt, its payload's and two echoes")


func test_only_payloads_are_echoed_free_of_mana() -> void:
	var body: Actor = _wizard(CARDS, ID)
	var compiled: CompiledStaff = _installed(body)
	var bolt: CompiledSpell = compiled.casts[0].group.spells[0]
	check(bolt.grafts.is_empty(), "the cast's own bolt is not echoed")
	check_equal(bolt.triggers[0].payload.spells[0].grafts, [&"echo"] as Array[StringName], "its payload's is")
	var plain: CompiledStaff = _world.spells.compile_staff(CARDS, compiled.staff)
	check(is_equal_approx(compiled.casts[0].mana, plain.casts[0].mana), "free of mana")
	var lone: Actor = _wizard([&"bolt"], ID)
	check(_installed(lone).casts[0].group.spells[0].grafts.is_empty(), "a staff with no payload is as it was")
