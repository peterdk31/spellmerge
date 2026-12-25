extends "res://tests/support/card_rig.gd"
## Tests for what a foe's staff makes of a spell it copied (core/spells/copy_rules.gd): every card says whether a foe
## may copy it, and whatever a player casts, the copy is fair or passed over.

const MOST: float = 14.0


## A copying staff's own numbers.
func _staff() -> StaffBase:
	var staff := StaffBase.new()
	staff.id = &"copier"
	staff.slots = 1
	staff.wind_up = 1.0
	staff.max_mana = 400.0
	staff.mana_regen = 200.0
	staff.copies_at_most = MOST
	return staff


func _ids(line: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: String in line.split(" ", false):
		out.append(StringName(id))
	return out


## What the copier makes of a player's `line` of cards.
func _copy(line: String, power: float = 1.0) -> CompiledStaff:
	var cards: Array[StringName] = _ids(line)
	var base := StaffBase.new()
	base.id = &"player"
	base.slots = cards.size()
	base.max_mana = 1000.0
	var read: CompiledStaff = _spells.compile_staff(cards, base)
	check(not read.is_empty(), "%s is a spell" % line)
	return CopyRules.fit(_spells, read.casts[0], _staff(), 1.0, [] as Array[RelicBase], power)


func _cards(made: CompiledStaff) -> String:
	return " ".join(PackedStringArray(made.cards)) if made != null else "nothing"


func test_every_card_says_whether_a_foe_may_copy_it() -> void:
	var silent := PackedStringArray()
	for id: StringName in _registry.call("get_ids", &"spells"):
		var card: SpellComponent = _card(id)
		if card != null and card.foes_copy == 0:
			silent.append(String(id))
	check_equal(silent, PackedStringArray(), "each spell card sets foes_copy: 1 (yes) or 2 (no, it only makes sense in its own wizard's hand)")


func test_a_plain_spell_is_copied_as_it_is() -> void:
	check_equal(_cards(_copy("fire bolt")), "fire bolt", "its cards")
	check_equal(_cards(_copy("on_hit bolt pulse")), "on_hit bolt pulse", "and a trigger's payload")


func test_what_is_no_foes_to_cast_is_left_out() -> void:
	check_equal(_cards(_copy("siphon fire bolt")), "fire bolt", "no mana for it")
	check_equal(_cards(_copy("ghost bolt")), "bolt", "walls stop it")
	check_equal(_cards(_copy("on_kill bolt nova atom")), "bolt", "a payload that lost its trigger goes with it")


func test_what_hurts_nobody_is_passed_over() -> void:
	for line: String in ["wall", "portal", "teleport", "swap", "field", "bell"]:
		check(_copy(line) == null, "%s: %s" % [line, _cards(_copy(line))])


func test_what_only_hurts_its_caster_is_passed_over() -> void:
	check(_copy("thunderbolt") == null, "a thunderbolt on itself")


func test_a_storm_of_shots_is_thinned() -> void:
	for line: String in ["plus_three plus_three nova bolt", "nova on_hit bolt nova bolt", "burst nova bolt", "mirror nova atom", "penta nova bolt", "echo nova plus_two bolt", "on_hit wisps wisps", "on_hit wisps on_hit wisps wisps"]:
		var made: CompiledStaff = _copy(line)
		check(made != null, "%s is still a spell" % line)
		if made != null:
			check(CopyRules.shots_of(made.casts[0].group) <= CopyRules.MOST_SHOTS, "%s: %d shots of %s" % [line, CopyRules.shots_of(made.casts[0].group), _cards(made)])


func test_one_cast_takes_as_much_as_the_staff_says() -> void:
	for line: String in ["charge overcharge rocket", "beam", "pool", "lumber hammer", "bolt", "black_hole", "echo blast bolt", "atom"]:
		for power: float in [1.0, 2.0]:
			var made: CompiledStaff = _copy(line, power)
			check(made != null, "%s is copied" % line)
			if made == null:
				continue
			var takes: float = BuildCheck.taken_by_one(made.casts[0].group, CopyRules.STANDS) * power
			check(takes <= MOST * 1.35 + 1.0, "%s at power %s takes %.1f, about %d at most" % [line, power, takes, MOST])
			check(takes > 0.5, "%s at power %s still hurts (%.1f)" % [line, power, takes])


func test_none_flies_too_fast() -> void:
	var made: CompiledStaff = _copy("faster faster faster atom")
	check(made != null, "it is copied")
	if made != null:
		var shot: CompiledSpell = made.casts[0].group.spells[0]
		check(shot.speed * maxf(1.0, maxf(shot.speed_start, shot.speed_end)) <= CopyRules.MOST_SPEED + 0.1, "slowed to %.0f" % shot.speed)


## Every carrier with every one card on it: read without a fault, and what is copied is fair.
func test_every_card_on_every_carrier_is_fair_or_passed_over() -> void:
	var carriers: Array[StringName] = []
	var others: Array[StringName] = []
	for id: StringName in _registry.call("get_ids", &"spells"):
		var card: SpellComponent = _card(id)
		if card == null:
			continue
		if card.kind() == &"carrier":
			carriers.append(id)
		elif card.kind() == &"modifier" or card.kind() == &"element":
			others.append(id)
	var copied: int = 0
	for carrier: StringName in carriers:
		for other: StringName in others:
			var made: CompiledStaff = _copy("%s %s" % [other, carrier])
			if made == null:
				continue
			copied += 1
			var line: String = "%s %s" % [other, carrier]
			for id: StringName in made.cards:
				check_equal(_card(id).foes_copy, SpellComponent.FOES_COPY_YES, line)
			check(made.wasted.is_empty(), "%s: nothing in it is wasted" % line)
			var takes: float = BuildCheck.taken_by_one(made.casts[0].group, CopyRules.STANDS)
			check(takes <= MOST * 1.35 + 1.0, "%s takes %.1f" % [line, takes])
	check(copied > 500, "most are copied (%d)" % copied)
