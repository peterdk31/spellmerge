extends "res://tests/support/suite.gd"
## The compiler's one table of behaviour x carrier (phase R, R2a, docs/milestones/M2-rules.md,
## rule 1: works or wasted): every behaviour on every carrier either runs or is wasted with a
## reason a player can read, and a wasted card changes nothing else. The real cards are played on
## every carrier by tests/core/test_card_rules.gd; here the table itself and a few real cells.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")


func _staff(cards: Array) -> CompiledStaff:
	var arena := ArenaScript.new(root)
	var staff: CompiledStaff = arena.install_cards(0, 0, cards)
	arena.free_all()
	return staff


func test_every_behaviour_has_one_row_of_known_rules() -> void:
	# A behaviour is described in one place: a row of ModifierBase.RULES each, no other keys.
	for behaviour: int in ModifierBase.Behaviour.values():
		check(ModifierBase.RULES.has(behaviour), "%s has a row" % ModifierBase.Behaviour.keys()[behaviour])
	check_equal(ModifierBase.RULES.size(), ModifierBase.Behaviour.size(), "and only they do")
	for behaviour: int in ModifierBase.RULES:
		for rule: String in ModifierBase.RULES[behaviour]:
			check(["needs", "stacks"].has(rule), "%s is a rule a behaviour has" % rule)


func test_cards_name_their_behaviour() -> void:
	for behaviour: int in ModifierBase.Behaviour.values():
		check_equal(ModifierBase.behaviour_of(ModifierBase.name_of(behaviour)), behaviour, "%s goes by its name" % ModifierBase.Behaviour.keys()[behaviour])
	check_equal(ModifierBase.behaviour_of(&"no_such_thing"), ModifierBase.Behaviour.NONE, "an unknown name is none")
	var card := ModifierBase.new()
	card.behaviour = ModifierBase.Behaviour.RETURN
	check_equal(card.behaviour_id, &"return", "setting the behaviour sets the name")
	check(card.range_problems().is_empty(), "a known name is fine")
	card.behaviour_id = &"boomerang"
	check_equal(card.range_problems().size(), 1, "an unknown name is a problem")


func test_every_need_names_known_behaviours_traits_and_fields() -> void:
	# A typo in a needs row would quietly make a card work or waste everywhere.
	var fields: Array[String] = ["any", "not", "or_cards", "cards", "not_cards", "infused", "fanned"]
	var all_traits: int = CarrierTraits.ALL
	var modifier_needs: Dictionary = {}
	for behaviour: int in ModifierBase.RULES:
		modifier_needs[behaviour] = ModifierBase.needs(behaviour)
	for table: Dictionary in [modifier_needs, TriggerBase.NEEDS]:
		var size: int = ModifierBase.Behaviour.size() if table == modifier_needs else TriggerBase.Event.size()
		for key: int in table:
			check(key >= 0 and key < size, "%d is a row the table can have" % key)
			var need: Dictionary = table[key]
			for field: String in need:
				check(fields.has(field), "%s is a field a need has" % field)
			check_equal(int(need.get("any", 0)) & ~all_traits, 0, "row %d asks only for known traits" % key)
			check_equal(int(need.get("not", 0)) & ~all_traits, 0, "row %d rules out only known traits" % key)
			for list: String in ["or_cards", "cards", "not_cards"]:
				for behaviour: int in need.get(list, []):
					check(behaviour > 0 and behaviour < ModifierBase.Behaviour.size(), "row %d's %s are behaviours" % [key, list])


func test_a_bolt_runs_every_behaviour() -> void:
	for behaviour: int in ModifierBase.Behaviour.values():
		# Taunt needs what stays behind (a rune, a totem): a bolt flies on.
		if behaviour == ModifierBase.Behaviour.TAUNT:
			check(not Carriers.of(&"atom").works(behaviour), "taunt does nothing on a bolt alone")
			check(Carriers.of(&"atom").works(behaviour, false, true, true), "taunt works on a bolt with a totem")
			continue
		check(Carriers.of(&"atom").works(behaviour), "%s runs on a bolt" % ModifierBase.Behaviour.keys()[behaviour])


func test_chain_is_wasted_where_nothing_flies() -> void:
	# The owner, 2026-12-18: Chain flies on the thing that hit; a carrier with nothing that flies (and
	# a blast, whose hits fly nowhere) has nothing to chain, and the builder says so. A weapon's blow
	# jumps on from who it struck (tests/core/test_blow.gd).
	for carrier: String in ["spray", "pulse", "pool", "field", "rune", "wall", "black_hole", "portal", "dash", "teleport", "leap", "burrow"]:
		check(_staff(["chain", carrier]).wasted.has(0), "chain on a %s is listed as wasted" % carrier)
	check(_staff(["chain", "blast", "field"]).wasted.has(0), "and on a field with a blast")
	for carrier: String in ["bolt", "atom", "swap", "rocket", "saw", "wisps", "chakram", "lob", "beam", "katana", "hammer", "claws", "whip", "flail", "scythe", "javelin"]:
		check(not _staff(["chain", carrier]).wasted.has(0), "chain counts on a %s" % carrier)


func test_cards_that_did_nothing_silently_are_listed() -> void:
	# Cells the audit found silent (M2-rules.md findings 4, 5, 6, 9), now wasted with a reason.
	for cards: Array in [["spiral", "rune"], ["linger", "wall"], ["linger", "beam"], ["magnet", "katana"], ["growth", "hammer"], ["siphon", "field"], ["pull", "field"], ["shield", "portal"], ["hold", "hammer"], ["skyfall", "katana"], ["skyfall", "dash"]]:
		var staff: CompiledStaff = _staff(cards)
		check(staff.wasted.has(0), "%s is listed as wasted: %s" % [cards, staff.wasted])


func test_cards_that_work_are_not_listed() -> void:
	for cards: Array in [["heavy", "bolt"], ["bounce", "beam"], ["shield", "beam"], ["mirror", "katana"], ["mirror", "dash"], ["mirror", "teleport"], ["growth", "swap"], ["growth", "rune"], ["magnet", "rune"], ["zap", "wall"], ["shield", "dash"], ["hold", "katana"], ["ghost", "beam"], ["magnet", "beam"], ["spiral", "beam"], ["growth", "beam"], ["chain", "chakram"], ["chain", "lob"], ["chain", "saw"], ["chain", "wisps"], ["chain", "rocket"], ["chain", "beam"], ["mirror", "swap"], ["pull", "bolt"], ["pull", "katana"], ["pull", "beam"], ["mirror", "wall"], ["mirror", "portal"], ["sniper", "rune"], ["heavy", "dash"], ["deflect", "dash"], ["nova", "dash"], ["nova", "teleport"], ["nova", "katana"], ["nova", "wall"], ["nova", "portal"], ["skyfall", "bolt"], ["skyfall", "beam"], ["skyfall", "rune"], ["skyfall", "wall"], ["skyfall", "portal"]]:
		var staff: CompiledStaff = _staff(cards)
		check(not staff.wasted.has(0), "%s counts: %s" % [cards, staff.wasted])


func test_orbit_circles_what_flies_stays_or_is_a_line() -> void:
	# Orbit (docs/milestones/carrier-modifiers.md Part 5) needs a carrier that flies, stays (a rune, a
	# pool, a wall: 5B) or is a line, and not one that moves its caster or strikes from the hand;
	# nothing makes actors or gates circle.
	for carrier: String in ["bolt", "atom", "swap", "beam", "rune", "pool", "wall"]:
		var staff: CompiledStaff = _staff(["orbit", carrier])
		check(not staff.wasted.has(0), "orbit counts on a %s: %s" % [carrier, staff.wasted])
		check(staff.casts[0].group.spells[0].behaviour(ModifierBase.Behaviour.ORBIT) > 0.0, "and rides on it")
	for carrier: String in ["dash", "teleport", "katana", "hammer", "portal"]:
		var staff: CompiledStaff = _staff(["orbit", carrier])
		check(staff.wasted.has(0), "orbit on a %s is listed as wasted: %s" % [carrier, staff.wasted])
	# A lone orbit lands on its caster and does nothing there.
	check(_staff(["orbit"]).wasted.has(0), "a lone orbit is wasted")


func test_a_carrier_that_hits_nothing_hands_nothing_on() -> void:
	# Rules R4 F3: a field has no payload of its own; its hit cards are wasted as on any carrier
	# that hits nothing, and the carrier after it is the next carrier, not its payload.
	var staff: CompiledStaff = _staff(["heavy", "field", "bolt"])
	check(staff.wasted.has(0), "heavy on a field is wasted: %s" % staff.wasted)
	var field: CompiledSpell = staff.casts[0].group.spells[0]
	check(field.payload == null, "it has no payload without a trigger")
	check(staff.casts.size() == 2, "the bolt is the next cast: %d casts" % staff.casts.size())


func test_hit_cards_count_on_a_field_with_a_blast() -> void:
	# What the blast strikes is the field's hit (rules R4 F2): every hit card rides on it.
	var staff: CompiledStaff = _staff(["heavy", "blast", "field"])
	check(not staff.wasted.has(0), "heavy counts with a blast: %s" % staff.wasted)
	for card: String in ["siphon", "possess"]:
		check(not _staff([card, "blast", "field"]).wasted.has(0), "%s counts with a blast too" % card)
	check(_staff(["siphon", "field"]).wasted.has(0), "and not without one")


func test_a_wasted_card_changes_nothing_else() -> void:
	# Heavy slows what it is on; wasted on a field, the field is as fast as a plain one.
	var plain: CompiledSpell = _staff(["field"]).casts[0].group.spells[0]
	var heavy: CompiledSpell = _staff(["heavy", "field"]).casts[0].group.spells[0]
	check_equal(heavy.speed, plain.speed, "the same speed")
	check_equal(heavy.behaviour(ModifierBase.Behaviour.HEAVY), 0.0, "no heavy strength")


func test_infusions_and_numbers_that_mean_nothing_are_listed() -> void:
	# Found by tests/core/test_card_rules.gd: silent on main before R2.
	for cards: Array in [["pierce", "dash"], ["plus_two", "dash"], ["slow", "teleport"]]:
		var staff: CompiledStaff = _staff(cards)
		check(staff.wasted.has(0), "%s is listed as wasted: %s" % [cards, staff.wasted])
	for cards: Array in [["fire", "blast", "dash"], ["overcharge", "blast", "teleport"], ["fire", "dash"], ["overcharge", "teleport"], ["mend", "teleport"], ["sniper", "bolt"], ["pierce", "rune"], ["pierce", "katana"], ["timer", "bolt", "nova", "bolt"], ["zap", "bolt"], ["slow", "bolt"], ["timer", "swap", "nova", "bolt"], ["zap", "nova", "bolt"]]:
		var staff: CompiledStaff = _staff(cards)
		check(not staff.wasted.has(0), "%s counts: %s" % [cards, staff.wasted])
