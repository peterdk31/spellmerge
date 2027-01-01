extends "res://tests/support/suite.gd"
## A rolled staff's numbers grow with the place of the run it is found in (core/items/staff_growth.gd; the owner,
## 2026-12-29: "they should increase in stats progressively. And more than 12 slots should be ok later in a run"):
## the first place's are the rules' own, each later one's at least as good at both ends, twelve slots at most in the
## first two places, fourteen in the third and sixteen from the fourth; the same dice make the same staff, better.
const ROLLS: int = 300
const TIERS: Array[StringName] = [&"common", &"uncommon", &"rare", &"very_rare", &"fabled", &"boss"]
const MOST_SLOTS: PackedInt32Array = [12, 12, 14, 16, 16]
const MOST_DAMAGE: PackedFloat32Array = [2.0, 2.1, 2.2, 2.4, 2.6]


func _rules(id: StringName) -> StaffRollRules:
	return root.get_node("Registry").get_resource(StaffRoll.FOLDER, id) as StaffRollRules


static func _dice(rng: RandomNumberGenerator) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for die in StaffRoll.DICE:
		out.append(rng.randf())
	return out


func test_the_growth_is_sound() -> void:
	check_equal(StaffRoll.GROWTH.problems(), PackedStringArray(), "its ranges, one a place, none worse than the one before")
	for id: StringName in TIERS:
		for field: String in StaffRoll.GROWTH.ranges:
			var own: Vector2 = _rules(id).range_of(StringName(field))
			var next: Vector2 = StaffRoll.GROWTH.range_at(StringName(field), 2, own)
			check(next.x >= own.x and next.y >= own.y, "%s: %s in the second place is no worse than the first's (%s, %s)" % [id, field, next, own])


func test_unsound_growth_says_so() -> void:
	var growth := StaffGrowth.new()
	growth.ranges = {"luck": PackedVector2Array([Vector2(2, 1)])}
	var said: String = " ".join(growth.problems())
	for words: String in ["no number", "1 ranges", "worst before best"]:
		check(said.contains(words), "it says '%s': %s" % [words, said])


func test_the_same_dice_make_a_better_staff_in_a_later_place() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 29
	for id: StringName in TIERS:
		var most := PackedInt32Array([0, 0, 0, 0, 0])
		var damage := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
		var worse: int = 0
		for _roll in ROLLS:
			var dice: PackedFloat64Array = _dice(rng)
			var before: StaffNumbers = StaffRoll.roll(_rules(id), dice).rolled
			check(StaffRoll.roll(_rules(id), dice, null, 1).rolled.same_as(before), "the first place's is the rules' own")
			for place in range(1, StaffGrowth.LAST + 1):
				var stack: ItemStack = StaffRoll.roll(_rules(id), dice, null, place)
				var numbers: StaffNumbers = stack.rolled
				most[place - 1] = maxi(most[place - 1], numbers.slots)
				damage[place - 1] = maxf(damage[place - 1], numbers.damage_mult)
				if not numbers.problems().is_empty() or stack.cards.size() != numbers.slots:
					worse += 1
				for field: StringName in [&"slots", &"max_mana", &"mana_regen", &"damage_mult"]:
					if numbers.value_of(field) < before.value_of(field):
						worse += 1
				if numbers.cooldown != before.cooldown or numbers.wind_up != before.wind_up or numbers.spread != before.spread:
					worse += 1
				before = numbers
		check_equal(worse, 0, "%s: no number worse in a later place, those that do not grow the same" % id)
		for place in StaffGrowth.LAST:
			check(most[place] <= MOST_SLOTS[place] and damage[place] <= MOST_DAMAGE[place] + 0.0001, "%s, place %d: %d slots and x%.2f at most" % [id, place + 1, most[place], damage[place]])
	check(StaffRoll.roll(_rules(&"rare"), _dice(rng), null, 9) != null, "a place past the last rolls as the last")


## The numbers reach a loadout, a message and a save as they are: a staff of sixteen slots, all filled.
func test_a_staff_of_sixteen_slots_is_carried_whole() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var stack: ItemStack = null
	while stack == null or stack.slots() < 16:
		stack = StaffRoll.roll(_rules(&"fabled"), _dice(rng), null, 5)
	for slot in stack.cards.size():
		stack.cards[slot] = &"bolt"
	var back: ItemStack = StaffRow.stack_of(StaffRow.of(stack), root.get_node("Registry"))
	check(back.rolled.same_as(stack.rolled), "its numbers")
	check_equal(back.cards, stack.cards, "its sixteen cards")


## The colour stays special: in the last places a staff off a shop's or a staff door's lines still seldom looks
## fabled, and a boss's hardly ever.
func test_late_staffs_seldom_look_fabled() -> void:
	var most: Dictionary[StringName, float] = {&"common": 0.1, &"uncommon": 0.2, &"rare": 0.3, &"boss": 0.1}
	for tier: StringName in most:
		var rules := root.get_node("Registry").call("get_resource", StaffRoll.FOLDER, tier) as StaffRollRules
		var fabled: int = 0
		for at in 1000:
			var stack: ItemStack = StaffRoll.roll(rules, StaffRoll.dice_of(Sim.seeded(5), &"late", 0, at), null, StaffGrowth.LAST)
			fabled += 1 if StaffRoll.tier_of(stack.rolled, not stack.sigils.is_empty()) == LootTier.FABLED else 0
		check(float(fabled) / 1000.0 <= most[tier], "%s: %d of 1000 look fabled" % [tier, fabled])


## The Wellspring's twenty-four, every slot filled, as it is saved and sent.
func test_a_wellspring_is_carried_whole() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var stack: ItemStack = StaffRoll.roll(_rules(&"wellspring"), _dice(rng))
	while stack.slots() < 24:
		stack = StaffRoll.roll(_rules(&"wellspring"), _dice(rng))
	stack.cards.fill(&"bolt")
	var back: ItemStack = StaffRow.stack_of(StaffRow.of(stack), root.get_node("Registry"))
	check(back.rolled.same_as(stack.rolled) and back.staff == stack.staff, "its numbers and its head")
	check_equal(back.cards, stack.cards, "and its cards")
	var loadout := PlayerLoadout.new()
	check(loadout.add_staff(0, stack.id, stack.cards) and loadout.set_staff_rolled(0, stack.rolled), "a loadout takes it")
	var bytes := PackedByteArray()
	loadout.encode_into(bytes)
	var read := PlayerLoadout.new()
	check_equal(read.decode_at(bytes, 0), "", "and its bytes are read")
	check(loadout.equals(read), "as it was sent")
