extends "res://tests/support/suite.gd"
## Tests for rolled staffs (docs/milestones/run-loop.md, RL5a; core/items/staff_roll.gd,
## staff_numbers.gd): every rolled number within its range and on its steps and the budget held over
## many seeds; the roll a pure function of its rules and dice; the common rules' tiers in the plan's
## shares; a staff's tier from its value (a premade's too) and a sigil's step; every roll tier's rules
## sound; a rolled staff casts with its numbers; a snapshot and a loadout keep them; Items' view of a
## lying one shows them; the balance check (RL5b): no tier best at everything, the tiers rising.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")

const TIERS: Array[StringName] = [&"common", &"uncommon", &"rare", &"very_rare", &"fabled"]
## Rolls a test makes of each rules (and of the common rules for the shares).
const ROLLS: int = 2000
const SHARE_ROLLS: int = 6000
## The plan's shares of the common rules' rolls by tier: half common, the top fifth rare or better,
## the top twentieth very rare or better, the top two hundredth fabled.
const COMMON_SHARES: PackedFloat64Array = [0.5, 0.3, 0.15, 0.045, 0.005]

var _world: Fixture = null


func after_each() -> void:
	if _world != null:
		_world.free_all()
		_world = null


func _rules(id: StringName) -> StaffRollRules:
	return root.get_node("Registry").get_resource(StaffRoll.FOLDER, id) as StaffRollRules


## Dice from a generator seeded `seed`, one roll's worth.
static func _dice(rng: RandomNumberGenerator) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for die in StaffRoll.DICE:
		out.append(rng.randf())
	return out


func test_every_roll_tier_has_sound_rules() -> void:
	var registry: Node = root.get_node("Registry")
	var found: Array = registry.get_ids(StaffRoll.FOLDER)
	for id: StringName in TIERS:
		check(found.has(id), "content/staff_rolls has %s" % id)
	for id: Variant in found:
		var rules: StaffRollRules = _rules(StringName(id))
		check(rules != null, "%s is a StaffRollRules" % id)
		if rules == null:
			continue
		check(rules.problems().is_empty(), "%s: %s" % [id, rules.problems()])
		for card: StringName in rules.cards:
			check(registry.get_resource(&"spells", card) != null, "%s's card %s is a card" % [id, card])
		for sigil: StringName in rules.sigils:
			check(ItemKinds.content(ItemKinds.SIGIL, sigil, registry) != null, "%s's sigil %s is a sigil" % [id, sigil])


## The one card a rolled staff may come with (chests, shops, altars) works on it by itself, whatever
## numbers the tier rolls: never a card that needs another, as a lone Totem did (the owner, 2026-12-23,
## of the elites': "often having unusable card combinations"; `BuildCheck`).
func test_the_card_a_roll_carries_works_by_itself() -> void:
	var registry: Node = root.get_node("Registry")
	var builder := StaffBuilder.new((registry.call(&"run_content") as RunContent).cards, [] as Array[StaffRecipe])
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for id: StringName in TIERS:
		var rules: StaffRollRules = _rules(id)
		for card: StringName in rules.cards:
			for _roll in 20:
				var stack: ItemStack = StaffRoll.roll(rules, _dice(rng))
				check(builder.works([card] as Array[StringName], stack), "%s: a lone %s works (%s)" % [id, card, BuildCheck.problems(builder.compiled([card] as Array[StringName], stack), stack.numbers())])


## The Staff Souls sigil (the owner, 2026-12-04: "Yes, staffs and elites too") is a rare: a rare, very
## rare or fabled roll may carry it, a common or uncommon one never; it is one of the tier's sigils,
## picked as the others are.
func test_a_rolled_staff_can_carry_staff_souls_from_rare_up() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	check_equal(TIERS.find(&"rare"), LootTier.RARE, "TIERS in LootTier's order")
	for id: StringName in TIERS:
		var rules: StaffRollRules = _rules(id)
		var rare: bool = TIERS.find(id) >= LootTier.RARE
		check_equal(rules.sigils.has(&"staff_souls"), rare, "%s's sigils %s Staff Souls" % [id, "hold" if rare else "leave out"])
		var with_souls: int = 0
		for roll in ROLLS:
			var stack: ItemStack = StaffRoll.roll(rules, _dice(rng))
			if stack != null and stack.sigils.has(&"staff_souls"):
				with_souls += 1
		if not rare:
			check_equal(with_souls, 0, "no %s staff carries Staff Souls" % id)
			continue
		# Its share: the tier's sigil chance over its sigils, within a loose band over ROLLS rolls.
		var want: float = rules.sigil_chance / float(rules.sigils.size()) * ROLLS
		check(with_souls > 0 and absf(float(with_souls) - want) < want * 0.5 + 6.0, "%s: %d of %d staffs carry Staff Souls (about %.0f)" % [id, with_souls, ROLLS, want])


func test_rules_with_a_problem_say_so() -> void:
	var rules := StaffRollRules.new()
	rules.id = &"bad"
	rules.ranges = {"cooldown": Vector2(0.05, 1.5), "slots": Vector2(2, 99), "nothing": Vector2(0, 1)}
	rules.weights = {"spread": 1.0}
	rules.card_chance = 0.5
	var problems: PackedStringArray = rules.problems()
	for words: String in ["no heads", "best to worst", "passes the scale", "nothing", "weight of spread", "card_chance"]:
		check(" ".join(problems).contains(words), "it says '%s': %s" % [words, problems])


## A kind with ranges of its own may pass the scale, never what a staff may have, and grows with no place.
func test_a_kind_of_its_own_ranges_keeps_them_in_every_place() -> void:
	var rules: StaffRollRules = (_rules(&"wellspring") as StaffRollRules).duplicate() as StaffRollRules
	check(rules.own_ranges, "the Wellspring's are its own")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var seen: Dictionary = {}
	for _roll in 200:
		var dice: PackedFloat64Array = _dice(rng)
		var early: StaffNumbers = StaffRoll.roll(rules, dice).rolled
		check(StaffRoll.roll(rules, dice, null, StaffGrowth.LAST).rolled.same_as(early), "the same in the last place")
		check(early.problems().is_empty() and early.slots >= 20 and early.slots <= 24 and early.mana_regen >= 300.0 and early.damage_mult <= 0.5, "within its ranges: %s" % early)
		seen[str(early)] = true
	check(seen.size() > 190, "no two alike (%d of 200)" % seen.size())
	rules.ranges = {"slots": Vector2(20, 99), "cooldown": Vector2(0.05, 0.2)}
	rules.boss_from = 0
	rules.boss_of = &"old_broom"
	var said: String = " ".join(rules.problems())
	for words: String in ["passes the scale", "best to worst", "boss_of"]:
		check(said.contains(words), "it says '%s': %s" % [words, said])


## Rare in itself, and told by the number that sets it apart.
func test_a_wellspring_is_fabled_and_says_its_mana() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var all: Array[StaffRollRules] = []
	all.assign(root.get_node("Registry").get_all(StaffRoll.FOLDER))
	for _roll in 50:
		var stack: ItemStack = StaffRoll.roll(_rules(&"wellspring"), _dice(rng))
		check_equal(LootTier.of(stack, root.get_node("Registry"), root.get_node("Spells")), LootTier.FABLED, "fabled: %s" % stack.rolled)
		check_equal(stack.shown_name(), "Wellspring staff", "its name")
		check_equal(StaffRoll.strongest(stack.rolled, all), &"mana_regen", "its mana a second first")


func test_a_rolled_wellspring_is_unique_and_no_other_staff_is() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	check(StaffRoll.roll(_rules(&"wellspring"), _dice(rng)).as_staff().unique, "a wellspring cannot be upgraded")
	check(not StaffRoll.roll(_rules(&"fabled"), _dice(rng)).as_staff().unique, "a fabled one can")


## No other tier rolls its head: it comes from its own rules alone.
func test_no_other_tier_rolls_a_wellspring() -> void:
	for id: StringName in root.get_node("Registry").get_ids(StaffRoll.FOLDER):
		var heads: Array = _rules(id).heads.map(func(head: StaffBase) -> StringName: return head.id)
		check_equal(heads.has(&"wellspring"), id == &"wellspring", "%s's heads" % id)


func test_every_rolled_number_is_in_range_on_its_steps_and_the_budget_holds() -> void:
	var rng := RandomNumberGenerator.new()
	for id: StringName in TIERS:
		var rules: StaffRollRules = _rules(id)
		if rules == null:
			check(false, "no %s rules" % id)
			continue
		rng.seed = 11
		var whole: float = 0.0
		for field: StringName in StaffNumbers.FIELDS:
			if rules.rolls(field):
				whole += rules.weight_of(field)
		# What the steps may shift the spend by: half a step of each number (a step either end, too).
		var slack: float = 0.000001
		for field: StringName in StaffNumbers.FIELDS:
			if rules.rolls(field):
				slack += rules.weight_of(field) * float(StaffRoll.STEPS[field]) / span_of(rules, field)
		var bad: int = 0
		for roll in ROLLS:
			var stack: ItemStack = StaffRoll.roll(rules, _dice(rng))
			var numbers: StaffNumbers = stack.rolled
			var spent: float = 0.0
			for field: StringName in StaffNumbers.FIELDS:
				var span: Vector2 = rules.range_of(field)
				var value: float = numbers.value_of(field)
				var step: float = StaffRoll.STEPS[field]
				var in_range: bool = value >= snappedf(minf(span.x, span.y), step) - 0.000001 and value <= snappedf(maxf(span.x, span.y), step) + 0.000001
				var on_step: bool = is_equal_approx(value, snappedf(value, step))
				if not in_range or not on_step:
					bad += 1
					if bad < 5:
						check(false, "%s roll %d: %s %s is out of %s or off its step %s" % [id, roll, field, value, span, step])
				spent += rules.weight_of(field) * StaffRoll.quality_on(value, span)
			# The budget: what the numbers are worth is the spend, give or take the steps.
			if spent > rules.spend_high * whole + slack or spent < rules.spend_low * whole - slack:
				bad += 1
				if bad < 5:
					check(false, "%s roll %d spends %s of %s, past [%s, %s]" % [id, roll, spent, whole, rules.spend_low * whole, rules.spend_high * whole])
			if not numbers.problems().is_empty() or stack.cards.size() != numbers.slots:
				bad += 1
				if bad < 5:
					check(false, "%s roll %d: %s, %d cards for %d slots" % [id, roll, numbers.problems(), stack.cards.size(), numbers.slots])
		check_equal(bad, 0, "every %s roll in range, on its steps, within its budget" % id)


## The balance check (docs/milestones/run-loop.md, RL5b: "no tier's staffs are best at everything and
## the budget holds"): over many seeds, no tier's staff (an elite's are these tiers' too) has every
## number at BEST_AT_ALL or better on the one scale (`StaffRoll.SCALE`), so each has a weak side to
## trade for; no tier spends past MOST_SPEND; and each richer tier is worth more on average
## (`StaffRoll.value`) than the one below, by at least TIER_STEP, so a rarer line is a better staff.
const BEST_AT_ALL: float = 0.9
const MOST_SPEND: float = 0.94
const TIER_STEP: float = 0.05


func test_no_tier_s_staffs_are_best_at_everything_and_the_tiers_rise() -> void:
	var rng := RandomNumberGenerator.new()
	var worth_before: float = -1.0
	for id: StringName in TIERS:
		var rules: StaffRollRules = _rules(id)
		if rules == null:
			check(false, "no %s rules" % id)
			continue
		check(rules.spend_high <= MOST_SPEND, "%s spends at most %s of the whole (%s)" % [id, MOST_SPEND, rules.spend_high])
		rng.seed = 17
		var best_at_all: int = 0
		var worth: float = 0.0
		for roll in ROLLS:
			var numbers: StaffNumbers = StaffRoll.roll(rules, _dice(rng)).rolled
			var weakest: float = 1.0
			for field: StringName in StaffNumbers.FIELDS:
				weakest = minf(weakest, StaffRoll.quality_on(numbers.value_of(field), StaffRoll.SCALE[field]))
			if weakest >= BEST_AT_ALL:
				best_at_all += 1
			worth += StaffRoll.value(numbers)
		worth /= float(ROLLS)
		check_equal(best_at_all, 0, "no %s staff is best at everything" % id)
		check(worth >= worth_before + TIER_STEP, "%s staffs are worth more than the tier below's: %s after %s" % [id, worth, worth_before])
		worth_before = worth


static func span_of(rules: StaffRollRules, field: StringName) -> float:
	var span: Vector2 = rules.range_of(field)
	return maxf(absf(span.y - span.x), 0.000001)


func test_a_roll_is_its_rules_and_dice_alone() -> void:
	var rules: StaffRollRules = _rules(&"rare")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for roll in 50:
		var dice: PackedFloat64Array = _dice(rng)
		var first: ItemStack = StaffRoll.roll(rules, dice)
		var again: ItemStack = StaffRoll.roll(rules, dice)
		check(first.rolled.same_as(again.rolled), "roll %d: the same numbers and name" % roll)
		check_equal(again.staff, first.staff, "roll %d: the same head" % roll)
		check_equal(again.cards, first.cards, "roll %d: the same cards" % roll)
		check_equal(again.sigils, first.sigils, "roll %d: the same sigils" % roll)
	check(StaffRoll.roll(rules, PackedFloat64Array([0.5])) == null, "too few dice roll nothing")
	check(StaffRoll.roll(StaffRollRules.new(), _dice(rng)) == null, "rules with no head roll nothing")


func test_the_run_s_dice_are_keyed_and_counted() -> void:
	var sim := Sim.new()
	sim.run_seed = 1234
	var a: PackedFloat64Array = StaffRoll.dice_of(sim, &"staff_roll_chest", 0, 0)
	check_equal(a.size(), StaffRoll.DICE, "one roll's dice")
	check_equal(StaffRoll.dice_of(sim, &"staff_roll_chest", 0, 0), a, "the same purpose, key and count: the same dice")
	check(StaffRoll.dice_of(sim, &"staff_roll_chest", 0, 1) != a, "the next count: other dice")
	check(StaffRoll.dice_of(sim, &"staff_roll_chest", 1, 0) != a, "another key: other dice")
	check(StaffRoll.dice_of(sim, &"staff_roll_shop", 0, 0) != a, "another purpose: other dice")


func test_the_common_rules_roll_the_plan_s_tiers() -> void:
	var rules: StaffRollRules = _rules(&"common")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var counts := PackedInt32Array([0, 0, 0, 0, 0])
	var words: Dictionary = {}
	var heads: Dictionary = {}
	for roll in SHARE_ROLLS:
		var stack: ItemStack = StaffRoll.roll(rules, _dice(rng))
		counts[StaffRoll.tier_of(stack.rolled)] += 1
		words[stack.shown_name().get_slice(" ", 0)] = true
		heads[stack.staff.id] = true
	for tier in counts.size():
		var share: float = float(counts[tier]) / float(SHARE_ROLLS)
		# Within a third of each share (and a few rolls for the rarest).
		var room: float = maxf(COMMON_SHARES[tier] / 3.0, 0.004)
		check(absf(share - COMMON_SHARES[tier]) <= room, "%s: %s of the rolls, near %s (%s)" % [LootTier.name_of(tier), share, COMMON_SHARES[tier], counts])
	check(words.size() >= 5, "named by several numbers: %s" % [words.keys()])
	check_equal(heads.size(), rules.heads.size(), "every head is rolled")


func test_a_staff_s_tier_is_its_value_a_sigil_one_up() -> void:
	var registry: Node = root.get_node("Registry")
	var dev: StaffBase = registry.get_resource(&"wizard", &"dev") as StaffBase
	var curl: StaffBase = registry.get_resource(&"wizard", &"curl") as StaffBase
	# The dev staff is the best on every number but its damage, the cards' own (1): never a common drop
	# (the owner, 2026-12-03), very rare by its numbers.
	var dev_numbers := StaffNumbers.of_base(dev)
	check_equal(dev_numbers.damage_mult, 1.0, "the dev staff deals as its cards say")
	dev_numbers.damage_mult = StaffRoll.SCALE[&"damage_mult"].y
	check_equal(StaffRoll.value(dev_numbers), 1.0, "the dev staff is the best on every other number")
	check(LootTier.of(ItemStack.of_staff(dev), registry, root.get_node("Spells")) >= LootTier.VERY_RARE, "the premade dev-staff builds are very rare or better (the owner, 2026-12-03)")
	var premade: StaffBase = curl.duplicate() as StaffBase
	premade.cooldown = 0.05
	premade.slots = 12
	premade.max_mana = 300.0
	premade.mana_regen = 40.0
	premade.spread = 0.0
	premade.damage_mult = 2.0
	check_equal(LootTier.of(ItemStack.of_staff(premade), registry, root.get_node("Spells")), LootTier.FABLED, "a premade staff has a tier by its numbers")
	check_equal(LootTier.of(ItemStack.of_staff(curl), registry, root.get_node("Spells")), LootTier.UNCOMMON, "a starter staff is uncommon")
	var worst := StaffNumbers.new()
	worst.slots = 1
	worst.max_mana = 10.0
	worst.mana_regen = 1.0
	worst.cooldown = 5.0
	worst.wind_up = 1.0
	worst.first_wait = 5.0
	worst.spread = 30.0
	worst.damage_mult = 0.1
	check_equal(StaffRoll.value(worst), 0.0, "past the worst ends counts as the worst")
	var stack := ItemStack.of_rolled(curl, worst)
	check_equal(LootTier.of(stack, registry, root.get_node("Spells")), LootTier.COMMON, "a worst staff is common")
	stack.sigils.append(&"cast_when_hurt")
	check_equal(LootTier.of(stack, registry, root.get_node("Spells")), LootTier.UNCOMMON, "a sigil on it, one up")
	# Every number at one quality: the value is that quality, and its tier where TIER_AT cuts.
	for quality: float in [0.0, 0.3, 0.5, 0.8, 1.0]:
		var even := StaffNumbers.new()
		for field: StringName in StaffNumbers.FIELDS:
			var scale: Vector2 = StaffRoll.SCALE[field]
			even.set(field, roundi(lerpf(scale.x, scale.y, quality)) if field == &"slots" else lerpf(scale.x, scale.y, quality))
		check(absf(StaffRoll.value(even) - quality) < 0.0001, "every number at %s is worth %s (%s)" % [quality, quality, StaffRoll.value(even)])
	var expected: Dictionary = {0.3: LootTier.COMMON, 0.6: LootTier.UNCOMMON, 0.75: LootTier.RARE, 0.87: LootTier.VERY_RARE, 1.0: LootTier.FABLED}
	for quality: float in expected:
		var even := StaffNumbers.new()
		for field: StringName in StaffNumbers.FIELDS:
			var scale: Vector2 = StaffRoll.SCALE[field]
			even.set(field, roundi(lerpf(scale.x, scale.y, quality)) if field == &"slots" else lerpf(scale.x, scale.y, quality))
		check_equal(StaffRoll.tier_of(even), expected[quality], "a staff worth %s is %s" % [quality, LootTier.name_of(expected[quality])])


func test_a_staff_s_numbers_are_read_through_its_stack() -> void:
	var curl: StaffBase = root.get_node("Registry").get_resource(&"wizard", &"curl") as StaffBase
	var plain := ItemStack.of_staff(curl, [&"bolt"] as Array[StringName])
	check(plain.numbers().same_as(StaffNumbers.of_base(curl)), "a premade staff's numbers are its staff's")
	check_equal(plain.as_staff(), curl, "a premade staff casts as its staff")
	check_equal(plain.shown_name(), curl.shown_name(), "and is named as it")
	var numbers := StaffNumbers.of_base(curl)
	numbers.slots = 9
	numbers.max_mana = 220.0
	numbers.cooldown = 0.65
	numbers.name = "Heavy Curl staff"
	var rolled := ItemStack.of_rolled(curl, numbers, [&"bolt"] as Array[StringName])
	check_equal(rolled.slots(), 9, "its slots are the roll's")
	check_equal(rolled.cards.size(), 9, "its cards fit them")
	check_equal(rolled.mana, 220.0, "its pool full")
	check_equal(rolled.id, curl.id, "its id is its look's")
	var cast: StaffBase = rolled.as_staff()
	check(cast != curl and cast.slots == 9 and cast.max_mana == 220.0 and cast.cooldown == 0.65, "it casts as a staff of its numbers")
	check_equal(cast.head, curl.head, "with its look's head")
	check_equal(cast.shown_name(), "Heavy Curl staff", "named by its roll")
	check_equal(rolled.as_staff(), cast, "made once and kept")
	check_equal(curl.slots, 6, "its look is never changed")
	var copied: ItemStack = rolled.copy()
	check_equal(copied.rolled, numbers, "a copy keeps its numbers")
	check_equal(ItemStack.card(&"bolt").numbers(), null, "a card has no numbers")


func test_a_rolled_staff_casts_with_its_numbers_and_a_snapshot_keeps_them() -> void:
	_world = Fixture.new(root)
	var plain := StaffBase.new()
	plain.id = &"test"
	plain.slots = 3
	plain.cooldown = 0.0
	var hands: Array[StaffBase] = [plain, null, null, null]
	var body: Actor = _world.wizard(0, Vector2.ZERO, [[&"bolt"], [], [], []], null, false, hands)
	_world.add(body)
	var numbers := StaffNumbers.of_base(plain)
	numbers.slots = 2
	numbers.max_mana = 10.0
	numbers.mana_regen = 0.0
	numbers.cooldown = 0.0
	numbers.name = "Thin Test staff"
	check(body.inventory.put_on_hand(ItemStack.of_rolled(plain, numbers, [&"bolt"] as Array[StringName]), 1), "the rolled staff goes on RT")
	check_equal(body.caster.slot_count(1), 2, "the Caster's RT has its slots")
	check_equal(body.caster.max_mana_of(1), 10.0, "and its pool")
	check_equal(body.caster.mana_of(1), 10.0, "full")
	check_equal(body.caster.slot_count(0), 3, "RB keeps its own")
	var number: int = body.inventory.hands()[1]
	check_equal(body.inventory.plan_of(number).get("name"), "Thin Test staff", "the builder's view names it by its roll")
	check_equal((body.inventory.plan_of(number).get("staff") as StaffBase).max_mana, 10.0, "and holds its numbers")
	var areas: Dictionary = {"inventory": body.inventory, "caster": body.caster, "spells": _world.spells}
	var snapshot: Snapshot = Snapshot.take(areas)
	var first_hash: int = SimHash.of(body.caster)
	# Its pool of 10 pays for two bolts (5 each) and gets nothing back.
	var casts: int = 0
	for press in 4:
		if body.caster.cast(1):
			casts += 1
		_world.run(16, false)
	check_equal(casts, 2, "two bolts from its pool of 10, none more")
	check_equal(body.inventory.set_hand(number, Inventory.NO_HAND), Inventory.Refusal.NONE, "put in the bag")
	var problems: PackedStringArray = snapshot.restore(areas)
	check(problems.is_empty(), "restored: %s" % [problems])
	var held: ItemStack = body.inventory.staff(body.inventory.hands()[1])
	check(held != null and held.rolled != null and held.rolled.same_as(numbers), "the hand holds the rolled staff again")
	check_equal(body.caster.max_mana_of(1), 10.0, "the Caster's pool is its again")
	check_equal(body.caster.mana_of(1), 10.0, "full again")
	check_equal(SimHash.of(body.caster), first_hash, "the same caster after the snapshot")


func test_a_loadout_carries_a_rolled_staff_s_numbers() -> void:
	var numbers := StaffNumbers.new()
	numbers.slots = 7
	numbers.max_mana = 145.0
	numbers.mana_regen = 17.5
	numbers.cooldown = 0.35
	numbers.wind_up = 0.15
	numbers.first_wait = 0.4
	numbers.spread = 2.5
	numbers.damage_mult = 1.35
	numbers.name = "Quick Moon staff"
	var made := PlayerLoadout.new()
	check(made.add_staff(0, &"moon", [&"bolt"] as Array[StringName]), "a staff")
	check(made.add_staff(1, &"curl", [] as Array[StringName]), "a premade staff")
	check(made.set_staff_rolled(0, numbers), "its numbers")
	check(not made.set_staff_rolled(0, numbers), "never twice")
	check(not made.set_staff_rolled(5, numbers), "never for a staff it does not own")
	var bytes := PackedByteArray()
	made.encode_into(bytes)
	check_equal(bytes.size(), made.size(), "its size is its bytes")
	var read := PlayerLoadout.new()
	check_equal(read.decode_at(bytes, 0), "", "read back")
	check(read.staff_rolled(0) != null and read.staff_rolled(0).same_as(numbers), "the numbers, exactly")
	check_equal(read.staff_rolled(1), null, "a premade staff has none")
	# Out of range, or a name that is not one, is refused, as by the writer.
	var bad: PackedByteArray = bytes.duplicate()
	var name_at: int = bad.size() - numbers.name.length()
	bad[name_at] = 0x2f
	check(PlayerLoadout.new().decode_at(bad, 0) != "", "a name with a '/' is refused")
	var wide := StaffNumbers.new()
	wide.max_mana = -1.0
	check(not PlayerLoadout.new().set_staff_rolled(0, wide), "numbers out of range are never written")
	var none := StaffNumbers.new()
	none.damage_mult = 0.0
	var owner := PlayerLoadout.new()
	owner.add_staff(0, &"moon", [] as Array[StringName])
	check(not owner.set_staff_rolled(0, none), "a damage of 0 is never written")


## The damage factor came after ROLLED (its own section, DAMAGE): a loadout from before it reads every
## rolled staff's as 1, and a staff whose factor is 1 writes nothing there.
func test_a_loadout_from_before_the_damage_factor_reads_it_as_one() -> void:
	var numbers := StaffNumbers.new()
	numbers.slots = 5
	numbers.cooldown = 0.4
	numbers.name = "Quick Moon staff"
	var made := PlayerLoadout.new()
	made.add_staff(0, &"moon", [&"bolt"] as Array[StringName])
	check(made.set_staff_rolled(0, numbers), "a rolled staff at the cards' damage")
	var bytes := PackedByteArray()
	made.encode_into(bytes)
	check_equal(bytes.size(), made.size(), "its size is its bytes")
	# The same loadout as written before the damage factor: eight sections, DAMAGE (empty: 4 bytes) gone.
	var old: PackedByteArray = bytes.slice(0, bytes.size() - 4)
	old[0] = 8
	var read := PlayerLoadout.new()
	check_equal(read.decode_at(old, 0), "", "an eight-section loadout is read")
	check(read.staff_rolled(0) != null and read.staff_rolled(0).same_as(numbers), "its numbers, exactly")
	check_equal(read.staff_rolled(0).damage_mult, 1.0, "its damage the cards' own")
	# A factor in DAMAGE for a staff that is not rolled, or one of 1, is refused.
	var dealt := PlayerLoadout.new()
	dealt.add_staff(0, &"moon", [] as Array[StringName])
	dealt.add_staff(1, &"curl", [] as Array[StringName])
	var strong: StaffNumbers = numbers.with_damage(1.8)
	check(dealt.set_staff_rolled(0, strong), "a rolled staff that deals more")
	var strong_bytes := PackedByteArray()
	dealt.encode_into(strong_bytes)
	check_equal(strong_bytes.size(), dealt.size(), "its size is its bytes, the factor too")
	var back := PlayerLoadout.new()
	check_equal(back.decode_at(strong_bytes, 0), "", "read back")
	check_equal(back.staff_rolled(0).damage_mult, 1.8, "its factor, exactly")
	# DAMAGE's payload is its last 11 bytes: a count of 1, the number (16 bits), the factor.
	var stray: PackedByteArray = strong_bytes.duplicate()
	stray.encode_u16(stray.size() - 10, 1)
	check(PlayerLoadout.new().decode_at(stray, 0) != "", "the factor of a premade staff is refused")
	var plain: PackedByteArray = strong_bytes.duplicate()
	plain.encode_double(plain.size() - 8, 1.0)
	check(PlayerLoadout.new().decode_at(plain, 0) != "", "a factor of 1 written is refused")
	var zero: PackedByteArray = strong_bytes.duplicate()
	zero.encode_double(zero.size() - 8, 0.0)
	check(PlayerLoadout.new().decode_at(zero, 0) != "", "a factor of 0 is refused")


## A roll's damage lies in its rules' range on its steps (as every number, above), and pays from the
## budget: a staff rolled with its damage die high has less for the rest than one with it low.
func test_a_roll_s_damage_pays_from_its_budget() -> void:
	var rules: StaffRollRules = _rules(&"common")
	var span: Vector2 = rules.range_of(&"damage_mult")
	check_equal(span, Vector2(0.5, 2.0), "biome 1's rolls deal half to twice the cards' damage")
	var damage_die: int = StaffRoll.DIE_FIELDS + StaffNumbers.FIELDS.find(&"damage_mult")
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var richer: int = 0
	for roll in 200:
		var dice: PackedFloat64Array = _dice(rng)
		dice[damage_die] = 0.95
		var high: StaffNumbers = StaffRoll.roll(rules, dice).rolled
		dice[damage_die] = 0.05
		var low: StaffNumbers = StaffRoll.roll(rules, dice).rolled
		check(high.damage_mult >= low.damage_mult, "roll %d: the higher die deals more (%s, %s)" % [roll, high.damage_mult, low.damage_mult])
		var rest_high: float = 0.0
		var rest_low: float = 0.0
		for field: StringName in StaffNumbers.FIELDS:
			if field != &"damage_mult":
				rest_high += rules.weight_of(field) * StaffRoll.quality_on(high.value_of(field), rules.range_of(field))
				rest_low += rules.weight_of(field) * StaffRoll.quality_on(low.value_of(field), rules.range_of(field))
		if rest_high <= rest_low + 0.0001:
			richer += 1
	check_equal(richer, 200, "a high damage always leaves the rest less, or no more")


func test_a_loadout_from_before_rolled_staffs_reads_as_premade() -> void:
	var made := PlayerLoadout.new()
	made.add_staff(0, &"moon", [&"bolt"] as Array[StringName])
	var bytes := PackedByteArray()
	made.encode_into(bytes)
	# The same loadout as written before RL5a: five sections, the last (ROLLED, empty: 4 bytes) gone.
	var old: PackedByteArray = bytes.slice(0, bytes.size() - 4)
	old[0] = 5
	var read := PlayerLoadout.new()
	check_equal(read.decode_at(old, 0), "", "a five-section loadout is read")
	check_equal(read.staff_id(0), &"moon", "with its staff")
	check_equal(read.staff_rolled(0), null, "premade")


func test_a_wizard_s_loadout_brings_its_rolled_staff_back() -> void:
	_world = Fixture.new(root)
	var curl: StaffBase = _world.registry.get_resource(&"wizard", &"curl") as StaffBase
	var hands: Array[StaffBase] = [curl, null, null, null]
	var body: Actor = _world.wizard(0, Vector2.ZERO, [[&"bolt"], [], [], []], null, false, hands)
	_world.add(body)
	var rolled: ItemStack = StaffRoll.roll(_rules(&"rare"), PackedFloat64Array([0.7, 0.3, 0.2, 0.9, 0.4, 0.6, 0.1, 0.5, 0.8, 0.6, 0.9, 0.1, 0.9, 0.1]))
	check(body.inventory.put_on_hand(rolled, 1), "a rolled staff on RT")
	var loadout: PlayerLoadout = body.inventory.loadout()
	var again: Actor = Fixture.WizardScene.instantiate() as Actor
	PlayerController.seat_loadout(again, 1, loadout, _world.registry)
	PlayerController.of(again).frames = _world.frames
	PlayerController.of(again).registry = _world.registry
	_world.add(again)
	var held: ItemStack = again.inventory.staff(again.inventory.hands()[1])
	check(held != null and held.rolled != null and held.rolled.same_as(rolled.rolled), "it comes back with its numbers")
	check_equal(again.caster.slot_count(1), rolled.rolled.slots, "its Caster casts by them")
	check(again.inventory.staff(again.inventory.hands()[0]).rolled == null, "the premade staff stays premade")


func test_items_view_of_a_lying_rolled_staff_shows_its_numbers() -> void:
	var items: Node = root.get_node("Items")
	var curl: StaffBase = root.get_node("Registry").get_resource(&"wizard", &"curl") as StaffBase
	var numbers := StaffNumbers.of_base(curl)
	numbers.slots = 10
	numbers.max_mana = 250.0
	numbers.cooldown = 0.9
	numbers.damage_mult = 1.25
	numbers.name = "Heavy Curl staff"
	var row := GroundItem.make(1, Vector2.ZERO, ItemStack.of_rolled(curl, numbers), "")
	var view: Dictionary = items.view_of(row)
	check_equal(view["name"], "Heavy Curl staff", "named by its roll")
	check_equal(view["slots"], 10, "its slots")
	check_equal(view["max_mana"], 250.0, "its pool")
	check_equal(view["cooldown"], 0.9, "its cooldown")
	check_equal(view["damage_mult"], 1.25, "its damage")
	check_equal(view["tier"], StaffRoll.tier_of(numbers), "its tier by its value")


func test_the_split_spends_exactly_what_fits() -> void:
	var rules: StaffRollRules = _rules(&"common")
	var whole: float = 0.0
	for field: StringName in StaffNumbers.FIELDS:
		whole += rules.weight_of(field)
	# A high spend with lopsided dice: several numbers held at 1, what they could not take given on.
	var dice := PackedFloat64Array([0.99, 0.0, 1.0, 0.9, 0.95, 0.02, 0.03, 0.04, 0.01, 0.9, 0.0, 0.9, 0.0])
	var quality: Dictionary = StaffRoll._split(rules, dice)
	var spend: float = (rules.spend_low + (rules.spend_high - rules.spend_low) * DMath.pow(0.99, rules.spend_ease)) * whole
	var spent: float = 0.0
	var held: int = 0
	for field: StringName in quality:
		check(float(quality[field]) <= 1.0, "%s at most 1" % field)
		spent += rules.weight_of(field) * float(quality[field])
		held += 1 if float(quality[field]) >= 1.0 else 0
	check(held >= 2, "several numbers held at the top (%d)" % held)
	check(absf(spent - spend) < 0.000001, "the qualities add up to the spend: %s of %s" % [spent, spend])


func test_a_head_with_no_staff_name_leaves_the_roll_unnamed() -> void:
	var head: StaffBase = (root.get_node("Registry").get_resource(&"wizard", &"curl") as StaffBase).duplicate() as StaffBase
	head.display_name = "Sun's staff"
	var rules: StaffRollRules = _rules(&"common").duplicate() as StaffRollRules
	rules.heads = [head] as Array[StaffBase]
	rules.words = {}
	var stack: ItemStack = StaffRoll.roll(rules, PackedFloat64Array([0.5, 0.0, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.9, 0.0, 0.9, 0.0]))
	check_equal(stack.rolled.name, "", "unnamed")
	check(stack.rolled.problems().is_empty(), "so its numbers have no problem: %s" % [stack.rolled.problems()])
	check_equal(stack.shown_name(), "Sun's staff", "shown by its head's name")
	var loadout := PlayerLoadout.new()
	loadout.add_staff(0, head.id, stack.cards)
	check(loadout.set_staff_rolled(0, stack.rolled), "a loadout carries it")


func test_a_four_section_loadout_reads_as_premade_and_cards_past_the_slots_are_refused() -> void:
	var made := PlayerLoadout.new()
	made.add_staff(0, &"moon", [&"bolt", &"bolt", &"bolt"] as Array[StringName])
	var bytes := PackedByteArray()
	made.encode_into(bytes)
	# Four sections: the empty SIGILS and ROLLED (4 bytes each) gone.
	var old: PackedByteArray = bytes.slice(0, bytes.size() - 8)
	old[0] = 4
	var read := PlayerLoadout.new()
	check_equal(read.decode_at(old, 0), "", "a four-section loadout is read")
	check_equal(read.staff_rolled(0), null, "premade")
	var two := StaffNumbers.new()
	two.slots = 2
	check(not made.set_staff_rolled(0, two), "three cards on a staff of two slots are refused")


## A staff as a row (`StaffRow`, what `run_room_filled` carries) keeps its damage factor; a row from
## before it (its numbers one short) reads it as 1.
func test_a_staff_row_carries_its_damage_and_an_old_one_reads_one() -> void:
	var registry: Node = root.get_node("Registry")
	var curl: StaffBase = registry.get_resource(&"wizard", &"curl") as StaffBase
	var numbers := StaffNumbers.of_base(curl)
	numbers.cooldown = 0.4
	numbers.name = "Mighty Curl staff"
	var strong: StaffNumbers = numbers.with_damage(1.75)
	var row: Array = StaffRow.of(ItemStack.of_rolled(curl, strong, [&"bolt"] as Array[StringName]))
	var again: ItemStack = StaffRow.stack_of(row, registry)
	check(again != null and again.rolled.same_as(strong), "the same numbers, its damage too")
	var old: Array = row.duplicate()
	old[StaffRow.NUMBERS] = (row[StaffRow.NUMBERS] as PackedFloat64Array).slice(0, StaffRow.OLDEST_NUMBERS)
	var read: ItemStack = StaffRow.stack_of(old, registry)
	check(read != null, "an old row is read")
	check_equal(read.rolled.damage_mult, 1.0, "its damage the cards' own")
	check_equal(read.rolled.cooldown, 0.4, "its other numbers as they were")
	var short: Array = row.duplicate()
	short[StaffRow.NUMBERS] = (row[StaffRow.NUMBERS] as PackedFloat64Array).slice(0, 3)
	check_equal(StaffRow.stack_of(short, registry), null, "a row shorter still is refused")
	var zero: Array = row.duplicate()
	var values: PackedFloat64Array = (row[StaffRow.NUMBERS] as PackedFloat64Array).duplicate()
	values[StaffNumbers.FIELDS.find(&"damage_mult")] = 0.0
	zero[StaffRow.NUMBERS] = values
	check_equal(StaffRow.stack_of(zero, registry), null, "a damage of 0 is refused")


## The builder's lines show a staff's damage when it is not the cards' own.
## What a staff is strongest at is what its name says, else its best number; its lines leave that one out.
func test_a_staff_says_its_strong_point() -> void:
	var rules: Array[StaffRollRules] = [_rules(&"rare")]
	var words: Dictionary[StringName, String] = {}
	for roll in 200:
		var numbers: StaffNumbers = StaffRoll.roll(rules[0], StaffRoll.dice_of(Sim.seeded(3), &"strong", 0, roll)).rolled
		var field: StringName = StaffRoll.strongest(numbers, rules)
		check(numbers.name.begins_with(str(rules[0].words[String(field)]) + " "), "%s: %s" % [numbers.name, field])
		words[field] = numbers.words_of(field)
	check_equal(words.size(), 6, "every word comes (%s)" % [words])
	var plain := StaffNumbers.new()
	plain.damage_mult = 2.6
	plain.wind_up = 0.3
	check_equal(StaffRoll.strongest(plain, rules), &"damage_mult", "no such name: its best number")
	check_equal(plain.words_of(&"damage_mult"), "Damage 260%", "said by itself")
	check_equal(Array(plain.lines(&"damage_mult")), ["4 slots, 100 mana", "+10/s, cooldown 0.5s", "Wind-up 0.3s"], "the others")
	check_equal(plain.lines(&"mana_regen")[1], "Cooldown 0.5s", "a line begins with a capital")


func test_the_builder_s_lines_show_the_damage() -> void:
	var numbers := StaffNumbers.new()
	check(not " ".join(numbers.lines()).contains("Damage"), "at 1, no line")
	check(numbers.with_damage(0.85).lines().has("Damage 85%"), "85%%: %s" % [numbers.with_damage(0.85).lines()])
	check(numbers.with_damage(1.5).lines().has("Damage 150%"), "150%")
