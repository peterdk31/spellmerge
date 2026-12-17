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
	var fields: Array[String] = ["any", "not", "or_cards", "cards", "or_infused", "not_cards", "infused"]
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


func test_cards_that_did_nothing_silently_are_listed() -> void:
	# Cells the audit found silent (M2-rules.md findings 4, 5, 6, 9), now wasted with a reason.
	for cards: Array in [["spiral", "rune"], ["linger", "wall"], ["linger", "beam"], ["magnet", "swing"], ["growth", "slam"], ["siphon", "decoy"], ["pull", "decoy"], ["shield", "portal"], ["hold", "slam"], ["skyfall", "swing"], ["skyfall", "dash"]]:
		var staff: CompiledStaff = _staff(cards)
		check(staff.wasted.has(0), "%s is listed as wasted: %s" % [cards, staff.wasted])


func test_cards_that_work_are_not_listed() -> void:
	for cards: Array in [["heavy", "bolt"], ["bounce", "beam"], ["chain", "swing"], ["shield", "beam"], ["mirror", "swing"], ["mirror", "dash"], ["mirror", "teleport"], ["growth", "swap"], ["growth", "rune"], ["magnet", "rune"], ["zap", "wall"], ["shield", "dash"], ["hold", "swing"], ["ghost", "beam"], ["magnet", "beam"], ["spiral", "beam"], ["growth", "beam"], ["relay", "swing"], ["mirror", "swap"], ["pull", "bolt"], ["pull", "swing"], ["pull", "beam"], ["mirror", "wall"], ["mirror", "decoy"], ["sniper", "rune"], ["sniper", "decoy"], ["shield", "decoy"], ["deflect", "decoy"], ["heavy", "dash"], ["chain", "teleport"], ["deflect", "dash"], ["nova", "dash"], ["nova", "teleport"], ["nova", "swing"], ["nova", "wall"], ["nova", "decoy"], ["skyfall", "bolt"], ["skyfall", "beam"], ["skyfall", "rune"], ["skyfall", "wall"], ["skyfall", "decoy"]]:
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
	for carrier: String in ["dash", "teleport", "swing", "slam", "decoy", "portal"]:
		var staff: CompiledStaff = _staff(["orbit", carrier])
		check(staff.wasted.has(0), "orbit on a %s is listed as wasted: %s" % [carrier, staff.wasted])
	# A lone orbit lands on its caster and does nothing there.
	check(_staff(["orbit"]).wasted.has(0), "a lone orbit is wasted")


func test_a_decoy_hands_nothing_on() -> void:
	# Rules R4 F3: a decoy has no payload of its own; its hit cards are wasted as on any body
	# that hits nothing, and the carrier after it is the next carrier, not its payload.
	var staff: CompiledStaff = _staff(["heavy", "decoy", "bolt"])
	check(staff.wasted.has(0), "heavy on a decoy is wasted: %s" % staff.wasted)
	var decoy: CompiledSpell = staff.casts[0].group.spells[0]
	check(decoy.payload == null, "it has no payload without a trigger")
	check(staff.casts.size() == 2, "the bolt is the next cast: %d casts" % staff.casts.size())


func test_hit_cards_count_on_a_decoy_with_a_blast() -> void:
	# What the blast strikes is the decoy's hit (rules R4 F2): every hit card rides on it.
	var staff: CompiledStaff = _staff(["heavy", "blast", "decoy"])
	check(not staff.wasted.has(0), "heavy counts with a blast: %s" % staff.wasted)
	check(staff.casts[0].group.spells[0].hit.slam > 0, "the blast slams")
	for card: String in ["siphon", "chain", "possess", "relay"]:
		check(not _staff([card, "blast", "decoy"]).wasted.has(0), "%s counts with a blast too" % card)
	check(_staff(["siphon", "decoy"]).wasted.has(0), "and not without one")


func test_a_wasted_card_changes_nothing_else() -> void:
	# Heavy slows what it is on; wasted on a decoy, the decoy is as fast as a plain one.
	var plain: CompiledSpell = _staff(["decoy"]).casts[0].group.spells[0]
	var heavy: CompiledSpell = _staff(["heavy", "decoy"]).casts[0].group.spells[0]
	check_equal(heavy.speed, plain.speed, "the same speed")
	check_equal(heavy.behaviour(ModifierBase.Behaviour.HEAVY), 0.0, "no heavy strength")


func test_infusions_and_numbers_that_mean_nothing_are_listed() -> void:
	# Found by tests/core/test_card_rules.gd: silent on main before R2.
	for cards: Array in [["fire", "decoy"], ["frost", "decoy"], ["overcharge", "decoy"], ["pierce", "dash"], ["plus_two", "dash"], ["slow", "teleport"], ["pierce", "swing"]]:
		var staff: CompiledStaff = _staff(cards)
		check(staff.wasted.has(0), "%s is listed as wasted: %s" % [cards, staff.wasted])
	for cards: Array in [["fire", "blast", "dash"], ["overcharge", "blast", "teleport"], ["fire", "dash"], ["overcharge", "teleport"], ["mend", "teleport"], ["sniper", "bolt"], ["pierce", "rune"], ["timer", "bolt", "nova", "bolt"], ["zap", "bolt"], ["slow", "bolt"], ["timer", "swap", "nova", "bolt"], ["zap", "nova", "bolt"]]:
		var staff: CompiledStaff = _staff(cards)
		check(not staff.wasted.has(0), "%s counts: %s" % [cards, staff.wasted])
