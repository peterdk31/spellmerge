extends "res://tests/support/relic_rig.gd"
## Echoing Bell (content/relics/echoing_bell/): every payload its holder's spells fire is cast a second
## time, a moment later (a graft: `echo` on every payload's carrier; docs/milestones/run-loop.md,
## "Relics").
const ID: StringName = &"echoing_bell"
## A bolt that fires a bolt as it ends.
const CARDS: Array[StringName] = [&"on_expire", &"bolt", &"bolt"]
const EntitiesScript := preload("res://gameplay/ai/entities.gd")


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


## What a decoy queued ends with it (the owner, 2026-12-04): the echo of its last Leap, due after the
## decoy is gone, never leaves. Regression: cast as a point, it leapt the wizard (a move cast by a
## point moves the wizard, rules R4c), toward where the decoy had been.
func test_a_gone_decoys_echoed_leap_never_moves_its_wizard() -> void:
	var body: Actor = _wizard([&"timer", &"decoy", &"leap"] as Array[StringName], ID)
	var entities := EntitiesScript.new()
	entities.events = _world.bus
	entities.projectiles = _world.projectiles
	entities.spells = _world.spells
	entities.actors = _world.table
	entities.combat = _world.combat
	root.add_child(entities)
	var decoy_leaps: Array[int] = [0]
	var wizard_moves: Array[int] = [0]
	_world.bus.caster_move_requested.connect(func(moved: int, _mode: StringName, _move: Vector2, _seconds: float, _tag: int) -> void:
		if moved == body.id:
			wizard_moves[0] += 1
		else:
			decoy_leaps[0] += 1)
	var ended: Array[int] = [-1]
	_world.bus.entity_ended.connect(func(_owner: int, kind: StringName, _at: Vector2, _tag: int) -> void:
		if kind == &"decoy":
			ended[0] = decoy_leaps[0])
	var start: Vector2 = body.place()
	check(body.caster.cast(0), "it casts")
	var airborne: bool = false
	for step in roundi(6.0 / Fixture.STEP):
		_world.run(1, false)
		entities.step(Fixture.STEP)
		airborne = airborne or body.is_airborne()
	entities.free()
	check(ended[0] > 0, "the decoy leapt before it ended (%d leaps)" % ended[0])
	check_equal(wizard_moves[0], 0, "nothing asked the wizard to move")
	check(not airborne, "the wizard never left the floor")
	check(body.place().is_equal_approx(start), "the wizard stands where it cast (%s)" % [body.place()])
