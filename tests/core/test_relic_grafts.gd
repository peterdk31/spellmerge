extends "res://tests/support/suite.gd"
## Relics' cards in the compiler (docs/milestones/run-loop.md, RL7a, "Relics"; core/base/card_graft.gd,
## card_change.gd): a graft adds its card to the carriers it fits, as if it stood in the staff, free of
## mana and wasted where its card is; a trigger's graft fires its payload and a copy of its carrier, and
## only its next generation grafts onto that (copies stack, the owner 2026-12-03); a card change changes only the cards it names, after their level; Spells
## keeps each caster's relics (`sense_relics`), the Caster builds its staffs again when they change, and
## a snapshot keeps them. (Every graft on every carrier: tests/core/test_card_rules.gd; each relic: its
## folder's test.)

const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")


func _spells() -> Node:
	return root.get_node("Spells")


func _staff(slots: int = 6) -> StaffBase:
	var made := StaffBase.new()
	made.slots = slots
	return made


func _compiled(cards: Array[StringName], relics: Array[RelicBase] = [], levels: PackedInt32Array = PackedInt32Array()) -> CompiledStaff:
	return _spells().call(&"compile_staff", cards, _staff(), 1.0, -1, levels, relics) as CompiledStaff


func _first(cards: Array[StringName], relics: Array[RelicBase] = []) -> CompiledSpell:
	return _compiled(cards, relics).casts[0].group.spells[0]


## A relic of one graft.
static func _graft_relic(card: StringName, traits: int = 0, where: CardGraft.Where = CardGraft.Where.EVERY, copy_shots: int = 0, copy_size: float = 1.0) -> RelicBase:
	var graft := CardGraft.new()
	graft.card = card
	graft.on_traits = traits
	graft.where = where
	graft.copy_shots = copy_shots
	graft.copy_size = copy_size
	var relic := RelicBase.new()
	relic.id = StringName("graft_%s" % card)
	relic.grafts.append(graft)
	return relic


## A relic of one card change.
static func _change_relic(number: StringName, amount: float, kinds: Array[StringName] = [], ids: Array[StringName] = [], how: StatChange.How = StatChange.How.TIMES) -> RelicBase:
	var change := CardChange.new()
	change.number = number
	change.amount = amount
	change.kinds = kinds
	change.ids = ids
	change.how = how
	var relic := RelicBase.new()
	relic.id = &"change"
	relic.card_changes.append(change)
	return relic


func test_the_graft_s_tag_names_are_the_carriers_tags() -> void:
	var hint: String = ""
	for property: Dictionary in CardGraft.new().get_property_list():
		if property["name"] == "on_traits":
			hint = property["hint_string"]
	var names: PackedStringArray = hint.split(",")
	var constants: Dictionary = (load("res://core/spells/carriers/carrier_traits.gd") as Script).get_script_constant_map()
	var tags: int = 0
	var all: int = int(constants.get("ALL", 0))
	while all > 0:
		tags += all & 1
		all >>= 1
	check_equal(names.size(), tags, "a name for every tag (%s): a new tag needs its name in CardGraft.on_traits" % hint)
	for bit in names.size():
		var named: String = names[bit].get_slice(":", 0).to_upper()
		check_equal(int(constants.get(named, -1)), 1 << bit, "the tag %s is bit %d" % [named, bit])


func test_a_modifier_graft_rides_on_the_carriers_it_fits_free_of_mana() -> void:
	var plain: CompiledStaff = _compiled([&"bolt"])
	var relics: Array[RelicBase] = [_graft_relic(&"echo", CarrierTraits.PROJECTILE)]
	var grafted: CompiledStaff = _compiled([&"bolt"], relics)
	var spell: CompiledSpell = grafted.casts[0].group.spells[0]
	check(spell.modifier_ids.has(&"echo"), "the bolt is echoed (%s)" % [spell.modifier_ids])
	check(spell.behaviour(ModifierBase.Behaviour.ECHO) > 0.0, "and echoes")
	check_equal(spell.grafts, [&"echo"] as Array[StringName], "the graft is on its spell")
	check_equal(spell.graft_relics, [&"graft_echo"] as Array[StringName], "with its relic")
	check(is_equal_approx(grafted.casts[0].mana, plain.casts[0].mana), "free of mana")
	check(grafted.wasted.is_empty(), "and nothing in a slot is wasted")
	check_equal(grafted.relics, [&"graft_echo"] as Array[StringName], "the staff knows its relics")
	var beam: CompiledSpell = _first([&"beam"], relics)
	check(beam.grafts.is_empty(), "a beam is no projectile: nothing grafted")


func test_a_staff_s_own_card_stays_apart_from_a_graft_of_it() -> void:
	# Echo in the staff before the payload's bolt, and Echoing Bell's echo grafted there too: the staff's
	# own echo still costs its mana and is no graft.
	var cards: Array[StringName] = [&"on_hit", &"bolt", &"echo", &"bolt"]
	var payload_echo: Array[RelicBase] = [_graft_relic(&"echo", 0, CardGraft.Where.PAYLOAD)]
	var plain: CompiledStaff = _compiled(cards)
	var grafted: CompiledStaff = _compiled(cards, payload_echo)
	check(is_equal_approx(grafted.casts[0].mana, plain.casts[0].mana), "the staff's echo costs what it did (%s, %s)" % [grafted.casts[0].mana, plain.casts[0].mana])
	var payload: CompiledSpell = grafted.casts[0].group.spells[0].triggers[0].payload.spells[0]
	check_equal(payload.grafts, [&"echo"] as Array[StringName], "the graft is listed once")
	check_equal(payload.modifier_ids.count(&"echo"), 2, "and both echoes ride on the payload's bolt")
	var cast_echo: Array[RelicBase] = [_graft_relic(&"echo", 0, CardGraft.Where.CAST)]
	var lone: Array[StringName] = [&"echo", &"bolt"]
	check(is_equal_approx(_compiled(lone, cast_echo).casts[0].mana, _compiled(lone).casts[0].mana), "nor does a cast's own echo with a cast's graft of it go free")


func test_a_graft_is_wasted_where_its_card_is() -> void:
	# Homing does nothing on a swing: grafted there, it is simply not there.
	var relics: Array[RelicBase] = [_graft_relic(&"homing")]
	check(not StaffCompiler.card_works(load("res://content/spells/modifiers/homing/homing.tres") as SpellComponent, &"swing"), "homing is wasted on a swing")
	check(_first([&"katana"], relics).grafts.is_empty(), "so its graft is too")
	check_equal(_first([&"bolt"], relics).grafts, [&"homing"] as Array[StringName], "and kept on a bolt")


func test_where_parts_a_cast_s_carriers_from_a_payload_s() -> void:
	var on_payload: Array[RelicBase] = [_graft_relic(&"echo", 0, CardGraft.Where.PAYLOAD)]
	var on_cast: Array[RelicBase] = [_graft_relic(&"echo", 0, CardGraft.Where.CAST)]
	var cards: Array[StringName] = [&"on_hit", &"bolt", &"bolt"]
	var payload_only: CompiledSpell = _first(cards, on_payload)
	check(payload_only.grafts.is_empty(), "a payload's graft is not on the cast's own bolt")
	check_equal(payload_only.triggers[0].payload.spells[0].grafts, [&"echo"] as Array[StringName], "but on its payload's")
	var cast_only: CompiledSpell = _first(cards, on_cast)
	check_equal(cast_only.grafts, [&"echo"] as Array[StringName], "a cast's graft is on the cast's own bolt")
	check(cast_only.triggers[0].payload.spells[0].grafts.is_empty(), "and not on its payload's")


func test_a_trigger_graft_fires_a_smaller_split_copy_and_nothing_grafts_onto_it() -> void:
	var seed: RelicBase = _graft_relic(&"on_expire", CarrierTraits.PROJECTILE, CardGraft.Where.EVERY, 2, 0.5)
	var relics: Array[RelicBase] = [seed]
	var plain: CompiledStaff = _compiled([&"bolt"])
	var grafted: CompiledStaff = _compiled([&"bolt"], relics)
	var bolt: CompiledSpell = grafted.casts[0].group.spells[0]
	check_equal(bolt.triggers.size(), 1, "the bolt has one trigger")
	if bolt.triggers.size() != 1:
		return
	var fires: CompiledSpell.Trigger = bolt.triggers[0]
	check_equal(fires.event, TriggerBase.Event.EXPIRE, "when it ends")
	check_equal(fires.relic, seed.id, "the relic's")
	check_equal(fires.slot, -1, "in no slot")
	check_equal(bolt.grafts, [&"on_expire"] as Array[StringName], "listed on the bolt")
	var copy: CompiledSpell = fires.payload.spells[0]
	var own: CompiledSpell = plain.casts[0].group.spells[0]
	check_equal(copy.carrier_card_id, own.carrier_card_id, "a copy of the bolt")
	check_equal(copy.shots, 2, "split in two")
	check(copy.spread > 0.0, "fanned")
	check(is_equal_approx(copy.damage, maxf(own.damage * 0.5, SpellLimits.MIN_DAMAGE)), "at half its damage (%s, %s)" % [copy.damage, own.damage])
	check(is_equal_approx(copy.radius, own.radius * 0.5), "and half its size")
	check(copy.triggers.is_empty(), "the copy splits no more")
	check_equal(copy.slot, -1, "the copy has no slot")
	check(is_equal_approx(grafted.casts[0].mana, plain.casts[0].mana), "free of mana")
	check_equal(grafted.casts[0].slots, plain.casts[0].slots, "the cast reads the same slots")
	check(grafted.nodes.has(copy), "the copy is a node of the staff (its shots carry it)")
	var beam: CompiledSpell = _first([&"beam"], relics)
	check(beam.triggers.is_empty(), "a beam is no projectile")


## The depth of trigger grafts under `spell`: 0 with none, 1 for a payload with none of its own, ...
static func _generations(spell: CompiledSpell) -> int:
	var deepest: int = 0
	for fires: CompiledSpell.Trigger in spell.triggers:
		deepest = maxi(deepest, 1 + _generations(fires.payload.spells[0]))
	return deepest


func test_copies_of_a_relic_stack_and_stay_bounded() -> void:
	# Copies stack (the owner, 2026-12-03): a trigger's graft one generation deeper a copy, at most
	# SpellLimits.GRAFT_COPIES; an echo's one more echo a copy; a card change once a copy.
	var seed: RelicBase = _graft_relic(&"on_expire", CarrierTraits.PROJECTILE, CardGraft.Where.EVERY, 2, 0.5)
	for copies in [1, 2, 3, SpellLimits.GRAFT_COPIES, SpellLimits.GRAFT_COPIES + 3]:
		var relics: Array[RelicBase] = []
		for n in copies:
			relics.append(seed)
		check_equal(_generations(_first([&"bolt"], relics)), mini(copies, SpellLimits.GRAFT_COPIES), "%d seeds: that many generations of splits, at most %d" % [copies, SpellLimits.GRAFT_COPIES])
	var two_seeds: CompiledSpell = _first([&"bolt"], [seed, seed] as Array[RelicBase])
	var first: CompiledSpell = two_seeds.triggers[0].payload.spells[0]
	var second: CompiledSpell = first.triggers[0].payload.spells[0]
	check(second.radius < first.radius, "each generation smaller again")
	check(second.triggers.is_empty(), "and two seeds split twice, no more")
	var bell: RelicBase = _graft_relic(&"echo", 0, CardGraft.Where.PAYLOAD)
	var payload_of: Callable = func(relics: Array[RelicBase]) -> CompiledSpell: return _first([&"on_hit", &"bolt", &"bolt"], relics).triggers[0].payload.spells[0]
	var one_bell: CompiledSpell = payload_of.call([bell] as Array[RelicBase])
	var two_bells: CompiledSpell = payload_of.call([bell, bell] as Array[RelicBase])
	check_equal(one_bell.echoes, 1, "one bell: one echo")
	check_equal(two_bells.echoes, 2, "two bells: two echoes")
	check(is_equal_approx(two_bells.behaviour(ModifierBase.Behaviour.ECHO), one_bell.behaviour(ModifierBase.Behaviour.ECHO)), "each after the same wait")
	check_equal(two_bells.grafts, [&"echo", &"echo"] as Array[StringName], "both copies listed")
	var many: Array[RelicBase] = []
	for n in SpellLimits.GRAFT_COPIES + 5:
		many.append(bell)
	check_equal((payload_of.call(many) as CompiledSpell).echoes, SpellLimits.GRAFT_COPIES, "echoes bounded too")
	var bolt: float = _first([&"bolt"]).damage
	var double: RelicBase = _change_relic(&"base_damage", 2.0, [], [&"bolt"])
	check(is_equal_approx(_first([&"bolt"], [double, double] as Array[RelicBase]).damage, bolt * 4.0), "a card change twice: x2 x2")
	var plus: RelicBase = _change_relic(&"base_damage", 3.0, [], [&"bolt"], StatChange.How.ADD)
	check(is_equal_approx(_first([&"bolt"], [plus, plus] as Array[RelicBase]).damage, bolt + 6.0), "+3 twice: +6")


func test_a_trigger_graft_that_never_fires_there_is_not_there() -> void:
	# On hit on a portal never fires (it hits nothing itself).
	var graft: RelicBase = _graft_relic(&"on_hit", 0, CardGraft.Where.EVERY, 1)
	var relics: Array[RelicBase] = [graft]
	check(_first([&"portal"], relics).triggers.is_empty(), "wasted on a portal")
	check_equal(_first([&"bolt"], relics).triggers.size(), 1, "kept on a bolt")


func test_a_card_change_applies_only_to_the_cards_it_names() -> void:
	var bolt: float = _first([&"bolt"]).damage
	var spray: float = _first([&"spray"]).damage
	var by_id: Array[RelicBase] = [_change_relic(&"base_damage", 2.0, [], [&"bolt"])]
	check(is_equal_approx(_first([&"bolt"], by_id).damage, bolt * 2.0), "the bolt it names x2")
	check(is_equal_approx(_first([&"spray"], by_id).damage, spray), "a spray it does not name as it was")
	var by_kind: Array[RelicBase] = [_change_relic(&"base_damage", 3.0, [&"carrier"] as Array[StringName], [], StatChange.How.ADD)]
	check(is_equal_approx(_first([&"bolt"], by_kind).damage, (load("res://content/spells/carriers/bolt/bolt.tres") as CarrierCard).base_damage + 3.0), "every carrier +3")
	var bounce: int = ModifierBase.Behaviour.BOUNCE
	var strength: float = _first([&"bounce", &"bolt"]).behaviour(bounce)
	var modifiers: Array[RelicBase] = [_change_relic(&"behaviour_strength", 2.0, [&"modifier"] as Array[StringName])]
	check(is_equal_approx(_first([&"bounce", &"bolt"], modifiers).behaviour(bounce), strength * 2.0), "a modifier's strength x2")
	check(is_equal_approx(_first([&"bounce", &"bolt"], modifiers).damage, bolt), "and the carrier, of another kind, as it was")
	check(is_equal_approx((load("res://content/spells/carriers/bolt/bolt.tres") as CarrierCard).base_damage, _first([&"bolt"]).damage), "the card itself is never changed")


func test_a_card_change_applies_after_the_card_s_level() -> void:
	var bolt: float = _first([&"bolt"]).damage
	var relics: Array[RelicBase] = [_change_relic(&"base_damage", 2.0, [], [], StatChange.How.ADD)]
	var leveled: CompiledSpell = _compiled([&"bolt"], relics, PackedInt32Array([2])).casts[0].group.spells[0]
	check(is_equal_approx(leveled.damage, bolt * 1.3 + 2.0), "level 2 first, then +2 (%s)" % leveled.damage)


func test_a_card_change_s_problems() -> void:
	check(_change_relic(&"base_damage", 2.0).problems().is_empty(), "a carrier's number")
	check(not _change_relic(&"no_such_number", 2.0).problems().is_empty(), "a number no card has")
	check(not _change_relic(&"base_damage", 2.0, [&"no_kind"] as Array[StringName]).problems().is_empty(), "a kind no card is")
	check(not _change_relic(&"base_damage", NAN).problems().is_empty(), "an amount that is no number")
	var known: Dictionary = {&"echo": &"modifier", &"on_expire": &"trigger", &"bolt": &"carrier"}
	check(_graft_relic(&"echo").graft_problems(known).is_empty(), "a modifier's graft")
	check(_graft_relic(&"on_expire", 0, CardGraft.Where.EVERY, 1).graft_problems(known).is_empty(), "a trigger's with a copy")
	check(not _graft_relic(&"on_expire").graft_problems(known).is_empty(), "a trigger's that fires nothing")
	check(not _graft_relic(&"bolt").graft_problems(known).is_empty(), "a carrier is no graft")
	check(not _graft_relic(&"nothing").graft_problems(known).is_empty(), "an unknown card")


func test_spells_keeps_each_caster_s_relics_that_shape_spells() -> void:
	var spells: SpellRuntime = own(SpellRuntime.new()) as SpellRuntime
	var echo: RelicBase = _graft_relic(&"echo")
	var plain := RelicBase.new()
	plain.id = &"plain"
	check(spells.sense_relics(3, [plain, echo] as Array[RelicBase]), "a change")
	check_equal(spells.relics_of(3), [echo] as Array[RelicBase], "only the one that shapes spells")
	check(spells.relics_of(4).is_empty(), "another caster has none")
	check(not spells.sense_relics(3, [echo, plain] as Array[RelicBase]), "the same again is no change")
	check(spells.sense_relics(3, [] as Array[RelicBase]), "none any more is a change")
	check(spells.relics_of(3).is_empty(), "and none")
	spells.sense_relics(3, [echo] as Array[RelicBase])
	spells.close_caster(3)
	check(spells.relics_of(3).is_empty(), "a closed caster has none")


## A wizard of the fixture, its RB staff a bolt, holding the relics of the real content `ids`.
func _wizard(world: Fixture) -> Actor:
	var staff := StaffBase.new()
	staff.id = &"test"
	staff.slots = 3
	var hands: Array[StaffBase] = [staff, null, null, null]
	var body: Actor = world.wizard(0, Vector2.ZERO, [[&"bolt"], [], [], []], null, false, hands)
	world.add(body)
	body.inventory.registry = world.registry
	return body


func _bolt_triggers(world: Fixture, body: Actor) -> int:
	var compiled: CompiledStaff = world.spells._installed[body.caster.number * SpellLimits.STAFFS] as CompiledStaff
	return compiled.casts[0].group.spells[0].triggers.size() if compiled != null and not compiled.is_empty() else -1


func test_a_relic_taken_or_dropped_builds_its_holder_s_staffs_again() -> void:
	var world := Fixture.new(root)
	var body: Actor = _wizard(world)
	var built: Array[int] = []
	body.caster.staff_built.connect(func(at: int) -> void: built.append(at))
	check_equal(_bolt_triggers(world, body), 0, "a plain bolt")
	body.inventory.add(ItemStack.of(ItemKinds.RELIC, &"splitting_seed", 1))
	check_equal(_bolt_triggers(world, body), 1, "taken: the bolt splits at once")
	check(built.has(0), "and the staff was built again (%s)" % [built])
	check_equal(world.spells.relics_of(body.caster.number).size(), 1, "Spells knows it")
	var plan: Dictionary = body.caster.plan_of(0)
	var rows: Array = (plan["casts"] as Array)[0]["tree"]
	check_equal(((rows[0] as Dictionary)["grafts"] as Array).size(), 1, "the builder's row shows the graft")
	check((plan["relic_icons"] as Dictionary).has(&"splitting_seed"), "with its relic's icon")
	built.clear()
	body.inventory.add(ItemStack.of(ItemKinds.RELIC, &"splitting_seed", 1))
	check(built.has(0), "a second copy stacks: the staff is built again")
	check_equal(world.spells.relics_of(body.caster.number).size(), 2, "Spells knows both copies")
	body.inventory.take(ItemKinds.bag_of(ItemKinds.RELIC), &"splitting_seed", 2)
	check_equal(_bolt_triggers(world, body), 0, "dropped: a plain bolt again")
	check(world.spells.relics_of(body.caster.number).is_empty(), "and Spells knows none")
	world.free_all()


func test_a_snapshot_keeps_spells_relic_changes() -> void:
	var world := Fixture.new(root)
	var body: Actor = _wizard(world)
	body.inventory.add(ItemStack.of(ItemKinds.RELIC, &"splitting_seed", 1))
	var areas: Dictionary = {"caster": body.caster, "inventory": body.inventory, "spells": world.spells}
	var snapshot: Snapshot = Snapshot.take(areas)
	var hash_before: int = SimHash.of(world.spells)
	body.inventory.take(ItemKinds.bag_of(ItemKinds.RELIC), &"splitting_seed", 1)
	check(world.spells.relics_of(body.caster.number).is_empty(), "dropped: none")
	var problems: PackedStringArray = snapshot.restore(areas)
	check(problems.is_empty(), "restored: %s" % [problems])
	check_equal(world.spells.relics_of(body.caster.number).size(), 1, "restored: Spells knows the relic again")
	check_equal(_bolt_triggers(world, body), 1, "and the bolt splits")
	check_equal(SimHash.of(world.spells), hash_before, "Spells as it was")
	world.free_all()
