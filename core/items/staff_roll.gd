class_name StaffRoll
extends RefCounted
## Rolled staffs (run loop RL5a, docs/milestones/run-loop.md, "Rolled staffs"; the owner, 2026-12-02:
## "every staff found is a new trade-off"): a staff made from a roll tier's rules
## (`StaffRollRules`, `content/staff_rolls/<id>.tres`) and the caller's dice, and how good a staff's
## numbers are (`value`), which sets its rarity tier (`tier_of`, read by `LootTier`).
##
## - **The roll** (`roll(rules, dice)`) is a pure function: the dice are the caller's (`dice_of`: the
##   run's chance under the caller's purpose, `staff_roll_chest` by seat, `staff_roll_reroll` by
##   seat, `staff_roll_shop` by room, `staff_roll_elite` by room, each counted one a roll), so no
##   source's roll shifts another's. It
##   picks a head, draws a spend (a share of the whole) and splits it over the numbers by a die each,
##   so the numbers' qualities, each by its weight, add up to the spend: one number high leaves less
##   for the rest. Each number is then a whole step (`STEPS`) between its range's ends. It may put a
##   card and a sigil on it, and names it by its best number ("Quick Curl staff"). Its ranges grow with the
##   place of the run it is found in (`GROWTH`, `StaffGrowth`): the first place's are the rules' own.
## - **The value** (`value(numbers)`, 0 to 1) is the numbers' qualities on one scale for every staff
##   (`SCALE`, weighed by `WEIGHTS`), rolled or premade, so a premade staff has a tier as a rolled one
##   does. The tiers are cut where the common rules' rolls are: the bottom half common, then uncommon
##   to the top fifth, rare, the top twentieth very rare, the top two hundredth fabled (`TIER_AT`); a
##   sigil on it is one tier up (`tier_of`). `tests/core/test_staff_roll.gd` holds the common rules'
##   rolls to those shares.
##
## Static only; it keeps nothing, and reads nothing but its rules and dice.
##
##     var rules: StaffRollRules = registry.get_resource(StaffRoll.FOLDER, &"common")
##     var stack: ItemStack = StaffRoll.roll(rules, StaffRoll.dice_of(sim, &"staff_roll_chest", seat, rolls))
##     rolls += 1
##     LootTier.of(stack, registry, spells)

const SimScript := preload("res://core/sim/sim.gd")

## The registry folder of the roll tiers' rules (`content/staff_rolls/`).
const FOLDER: StringName = &"staff_rolls"
## The dice one roll takes (`dice_of`), in this order: the spend, the head, a die for each of
## `StaffNumbers.FIELDS` (by its place there), the card's chance and pick, the sigil's chance and pick.
const DICE: int = 14
const DIE_SPEND: int = 0
const DIE_HEAD: int = 1
const DIE_FIELDS: int = 2
## Past the fields' dice (DIE_FIELDS + StaffNumbers.FIELDS.size()).
const DIE_CARD: int = 10
const DIE_CARD_PICK: int = 11
const DIE_SIGIL: int = 12
const DIE_SIGIL_PICK: int = 13
## The least a number's die counts in its share of the spend, so no die leaves a number at its worst
## by itself.
const DIE_FLOOR: float = 0.05

## Every staff's numbers on one scale: by field, Vector2(worst, best). A rule's ranges lie within it. Its best ends
## are the first place's: a later place's staffs roll past them (`GROWTH`), told by the number and not by a richer
## tier, else most late staffs would look fabled.
const SCALE: Dictionary = {
	&"slots": Vector2(2.0, 12.0),
	&"max_mana": Vector2(50.0, 300.0),
	&"mana_regen": Vector2(5.0, 40.0),
	&"cooldown": Vector2(1.5, 0.05),
	&"wind_up": Vector2(0.5, 0.0),
	&"first_wait": Vector2(1.0, 0.0),
	&"spread": Vector2(10.0, 0.0),
	&"damage_mult": Vector2(0.25, 2.0),
}
## How a roll's ranges grow with the place it is found in.
const GROWTH: StaffGrowth = preload("res://core/items/staff_growth.tres")
## How much each number counts in a staff's value (the rules weigh their spend the same way, so a
## roll's value follows its spend). Damage counts over its whole scale, a little wider than the rules' range (0.5 to
## 2), so its weight there is the 2 the rules spend on that range, the most of any number, since it scales every
## hit as a cooldown only paces a cycle.
const WEIGHTS: Dictionary = {
	&"slots": 1.5, &"max_mana": 1.0, &"mana_regen": 1.0, &"cooldown": 1.5, &"wind_up": 1.0, &"first_wait": 0.5, &"spread": 0.5,
	&"damage_mult": 7.0 / 3.0,
}
## The whole steps of each number: a slot, 5 mana, half a mana a second, a twentieth of a second,
## half a degree, a twentieth of the cards' damage. A rolled number is always one, so a loadout
## carries it exactly.
const STEPS: Dictionary = {
	&"slots": 1.0, &"max_mana": 5.0, &"mana_regen": 0.5, &"cooldown": 0.05, &"wind_up": 0.05, &"first_wait": 0.05, &"spread": 0.5,
	&"damage_mult": 0.05,
}
## The value where each tier above common starts (uncommon, rare, very rare, fabled): where the common
## rules' (`content/staff_rolls/common.tres`) rolls cross a half, four fifths, nineteen twentieths and
## 199 two-hundredths.
const TIER_AT: PackedFloat64Array = [0.5066, 0.7123, 0.8511, 0.8987]


## The dice of one roll: DICE rolls of the run's chance `sim` under `purpose` and `key`, the
## `counter`th roll of that purpose and key (count it up by one a roll).
static func dice_of(sim: SimScript, purpose: StringName, key: int, counter: int) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(DICE)
	for die in DICE:
		out[die] = sim.chance(purpose, key, counter * DICE + die)
	return out


## A staff rolled by `rules` with `dice` (DICE rolls in [0, 1)): its head, its numbers (`rolled`),
## its name, maybe a card and a sigil, its pool full. Null for rules with no head or too few dice.
## The card and the sigil are picked among those of the rules that `pool`, the run's content, allows
## (`ContentPool.kept`, meta progression MP4; null: all of them). `place`: the place of the run it is found in (1:
## the first), whose ranges it rolls in (`GROWTH`).
static func roll(rules: StaffRollRules, dice: PackedFloat64Array, pool: ContentPool = null, place: int = StaffGrowth.FIRST) -> ItemStack:
	if rules == null or rules.heads.is_empty() or dice.size() < DICE:
		return null
	var head: StaffBase = rules.heads[_pick(dice[DIE_HEAD], rules.heads.size())]
	if head == null:
		return null
	var numbers: StaffNumbers = StaffNumbers.of_base(head)
	var quality: Dictionary = _split(rules, dice)
	var best: StringName = &""
	for field: StringName in StaffNumbers.FIELDS:
		if not quality.has(field):
			continue
		var span: Vector2 = rules.range_at(field, place)
		numbers.set(field, _stepped(field, lerpf(span.x, span.y, float(quality[field])), span))
		if rules.words.has(String(field)) and (best == &"" or _better(field, best, quality, dice)):
			best = field
	numbers.name = _name_of(rules, best, head)
	var may_cards: Array[StringName] = pool.kept(rules.cards, ItemKinds.CARD) if pool != null else rules.cards
	var may_sigils: Array[StringName] = pool.kept(rules.sigils, ItemKinds.SIGIL) if pool != null else rules.sigils
	var cards: Array[StringName] = []
	if dice[DIE_CARD] < rules.card_chance and not may_cards.is_empty():
		cards.append(may_cards[_pick(dice[DIE_CARD_PICK], may_cards.size())])
	var made := ItemStack.of_rolled(head, numbers, cards)
	if dice[DIE_SIGIL] < rules.sigil_chance and not may_sigils.is_empty():
		made.sigils.append(may_sigils[_pick(dice[DIE_SIGIL_PICK], may_sigils.size())])
	return made


## How good `numbers` are, 0 to 1: each number's quality on SCALE (0 its worst end, 1 its best, past
## either end held there), weighed by WEIGHTS.
static func value(numbers: StaffNumbers) -> float:
	if numbers == null:
		return 0.0
	var total: float = 0.0
	var whole: float = 0.0
	for field: StringName in StaffNumbers.FIELDS:
		var weight: float = WEIGHTS[field]
		total += weight * quality_on(numbers.value_of(field), SCALE[field])
		whole += weight
	return total / whole


## The number (one of `StaffNumbers.FIELDS`) a staff of `numbers` is strongest at: the one its name says ("Mighty Moon
## staff", by the words of the roll tiers `rules`), else, for a name with none of their words, the one
## furthest up SCALE (past its best end further still), the one that counts most of those alike.
static func strongest(numbers: StaffNumbers, rules: Array[StaffRollRules]) -> StringName:
	var word: String = numbers.name.get_slice(" ", 0)
	for tier: StaffRollRules in rules:
		for field: String in tier.words:
			if word != "" and str(tier.words[field]) == word:
				return StringName(field)
	var best: StringName = &""
	for field: StringName in StaffNumbers.FIELDS:
		var more: float = _along(numbers, field) - (_along(numbers, best) if best != &"" else -INF)
		if more > 0.0 or (more == 0.0 and WEIGHTS[field] > WEIGHTS[best]):
			best = field
	return best


## How far up SCALE its number `field` is: 0 its worst end, 1 its best, and on past either.
static func _along(numbers: StaffNumbers, field: StringName) -> float:
	var scale: Vector2 = SCALE[field]
	return (numbers.value_of(field) - scale.x) / (scale.y - scale.x)


## The rarity tier (`LootTier`) of a staff of `numbers`: by its value against TIER_AT, one tier up
## when `with_sigil`, at most fabled.
static func tier_of(numbers: StaffNumbers, with_sigil: bool = false) -> int:
	var worth: float = value(numbers)
	var tier: int = LootTier.COMMON
	for at in TIER_AT.size():
		if worth >= TIER_AT[at]:
			tier = at + 1
	return LootTier.stepped(tier, 1 if with_sigil else 0)


## Where `number` lies on `scale` (Vector2(worst, best)): 0 at its worst end, 1 at its best, held
## within.
static func quality_on(number: float, scale: Vector2) -> float:
	if is_equal_approx(scale.x, scale.y):
		return 1.0
	return clampf((number - scale.x) / (scale.y - scale.x), 0.0, 1.0)


## Whether `number` lies on `scale`, both ends included.
static func within(number: float, scale: Vector2) -> bool:
	return number >= minf(scale.x, scale.y) and number <= maxf(scale.x, scale.y)


## The weighed qualities `rules` and `dice` give, by field (only the fields it rolls): their sum is the
## spend, each at most 1. The spend is filled like water, each number by its die: a number held at 1
## gives what it could not take to the others, so the sum is the spend whenever it fits.
static func _split(rules: StaffRollRules, dice: PackedFloat64Array) -> Dictionary:
	var fields: Array[StringName] = []
	var whole: float = 0.0
	for field: StringName in StaffNumbers.FIELDS:
		if rules.rolls(field):
			fields.append(field)
			whole += rules.weight_of(field)
	var share: float = rules.spend_low + (rules.spend_high - rules.spend_low) * DMath.pow(dice[DIE_SPEND], rules.spend_ease)
	var spend: float = clampf(share, 0.0, 1.0) * whole
	var quality: Dictionary = {}
	var free: Array[StringName] = fields.duplicate()
	var held: float = 0.0
	# At most one pass a field: each pass holds at least one more at 1, or ends.
	for _pass in fields.size() + 1:
		var drawn: float = 0.0
		for field: StringName in free:
			drawn += rules.weight_of(field) * _die(dice, field)
		var scale: float = (spend - held) / drawn if drawn > 0.0 else 0.0
		var over: Array[StringName] = []
		for field: StringName in free:
			var q: float = _die(dice, field) * scale
			quality[field] = minf(q, 1.0)
			if q >= 1.0:
				over.append(field)
		if over.is_empty():
			break
		for field: StringName in over:
			free.erase(field)
			held += rules.weight_of(field)
	return quality


## Whether `field` is a better number than `other` for the name: its quality higher, or as high (both
## at the top) and its die higher.
static func _better(field: StringName, other: StringName, quality: Dictionary, dice: PackedFloat64Array) -> bool:
	var mine: float = quality[field]
	var theirs: float = quality[other]
	if mine != theirs:
		return mine > theirs
	return _die(dice, field) > _die(dice, other)


## A field's die, at least DIE_FLOOR.
static func _die(dice: PackedFloat64Array, field: StringName) -> float:
	return DIE_FLOOR + (1.0 - DIE_FLOOR) * dice[DIE_FIELDS + StaffNumbers.FIELDS.find(field)]


## `number` on `field`'s whole steps, kept within `span`'s ends.
static func _stepped(field: StringName, number: float, span: Vector2) -> Variant:
	var step: float = STEPS[field]
	# The ends on the steps too (a range is float32: Vector2), so a number is always a whole step.
	var low: float = snappedf(minf(span.x, span.y), step)
	var high: float = snappedf(maxf(span.x, span.y), step)
	var stepped: float = clampf(snappedf(number, step), low, high)
	if field == &"slots":
		return roundi(stepped)
	return stepped


## The name of a staff with `head` whose best number is `best`: its word before the head's name
## ("Quick Curl staff"); the head's name alone with no word, or one too long; "" when even that is no
## staff name (`StaffNumbers.is_name`).
static func _name_of(rules: StaffRollRules, best: StringName, head: StaffBase) -> String:
	# A head's name that is no staff name (a digit, an apostrophe) leaves the staff unnamed: its stack
	# shows its head's name then (`ItemStack.shown_name`), and a loadout still carries its numbers.
	var plain: String = head.shown_name()
	if best != &"":
		var named: String = "%s %s" % [str(rules.words[String(best)]), plain]
		if StaffNumbers.is_name(named):
			return named
	return plain if StaffNumbers.is_name(plain) else ""


## A die's pick of `count` things (0 to count - 1).
static func _pick(die: float, count: int) -> int:
	return clampi(floori(die * float(count)), 0, maxi(count - 1, 0))
