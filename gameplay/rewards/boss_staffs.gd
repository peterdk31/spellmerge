class_name BossStaffs
extends RefCounted
## The staffs a boss leaves (the owner, 2026-12-29: "Everyone picks 1 of 3, empty"): beside its chest each player
## gets an offer of their own (`room_staffs_due`, Flow's; `RewardOffer` with the table TABLE), COUNT rolled staffs
## to pick one of, with no card and no sigil on them.
##
## - **How rich:** one roll tier of their own (TIER, `content/staff_rolls/boss.tres`), its numbers the place's the boss
##   fell in (`StaffGrowth`).
## - **Each unlike the others:** each is best at a number of its own (a different one, drawn among those the tier has a
##   word for, so its name says it: "Mighty Moon staff"), poor at what the two others are best at, with a head of its
##   own. HEAVY_LEADS of them are best at one of the numbers a staff spends the most on (damage, slots, cooldown): so
##   each lacks at least one of those that another has, where three light ones would all be the best at all three.
## - **A rare kind, late:** from the place a kind's rules name (`StaffRollRules.boss_from`, `boss_chance`: the Wellspring)
##   one of it may lie in the last one's stead, rolled by its own rules.
##
## The run's chance: its dice under the caller's purpose (PURPOSE, or REROLL_PURPOSE for a reward reroll), what each is
## best at under that purpose and LEADS, whether a rare kind lies there under it and KINDS, keyed by the seat, counted by the caller. Static only; it keeps nothing.

const RegistryScript := preload("res://core/registry/registry.gd")

## What an offer of them names as its table (no file of content/rewards).
const TABLE: StringName = &"boss_staffs"
const PURPOSE: StringName = &"staff_roll_boss"
const REROLL_PURPOSE: StringName = &"staff_roll_boss_reroll"
const LEADS: StringName = &"_leads"
const KINDS: StringName = &"_kinds"
## How many staffs an offer holds.
const COUNT: int = 3
## How many of them are best at a number that costs more than LIGHT of the tier's spend.
const HEAVY_LEADS: int = 2
const LIGHT: float = 1.0
## The roll tier of all of them.
const TIER: StringName = &"boss"


## `offer` filled with seat `seat`'s staffs of the run's `place`th place, the `counter`th such offer under `purpose`.
static func roll_into(offer: RewardOffer, sim: Sim, seat: int, counter: int, place: int, registry: RegistryScript, purpose: StringName = PURPOSE) -> void:
	var rules: StaffRollRules = StaffLines.rules_of(ItemKinds.STAFF, TIER, registry)
	if rules == null or sim == null:
		return
	var leads: Array[StringName] = _leads(rules, sim, StringName(String(purpose) + String(LEADS)), seat, counter)
	var rare: StaffRollRules = _rare_kind(sim, StringName(String(purpose) + String(KINDS)), seat, counter, place, registry)
	var count: int = mini(COUNT, leads.size())
	var turn: float = 0.0
	for at in count:
		var dice: PackedFloat64Array = StaffRoll.dice_of(sim, purpose, seat, counter * COUNT + at)
		if rare != null and at == count - 1:
			_add(offer, rare, dice, place)
			continue
		if at == 0:
			turn = dice[StaffRoll.DIE_HEAD]
		dice[StaffRoll.DIE_HEAD] = fposmod(turn + float(at) / float(rules.heads.size()), 1.0)
		for field: StringName in leads:
			dice[StaffRoll.DIE_FIELDS + StaffNumbers.FIELDS.find(field)] = 1.0 if field == leads[at] else 0.0
		_add(offer, rules, dice, place)


## A staff of `rules` rolled with `dice` in the run's `place`th place, one more choice of `offer`.
static func _add(offer: RewardOffer, rules: StaffRollRules, dice: PackedFloat64Array, place: int) -> void:
	var stack: ItemStack = StaffRoll.roll(rules, dice, null, place)
	if stack != null:
		offer.add(ItemKinds.STAFF, rules.id, 1)
		offer.set_stack(offer.size() - 1, stack)


## The rare kind of staff that lies among them this time (null: none): each that a boss of the run's `place`th place may
## leave has its own chance, in id order, a roll of `purpose` each.
static func _rare_kind(sim: Sim, purpose: StringName, seat: int, counter: int, place: int, registry: RegistryScript) -> StaffRollRules:
	for id: StringName in registry.get_ids(StaffRoll.FOLDER):
		var kind := registry.get_resource(StaffRoll.FOLDER, id) as StaffRollRules
		if kind != null and kind.boss_from > 0 and place >= kind.boss_from and sim.chance(StringName("%s_%s" % [purpose, id]), seat, counter) < kind.boss_chance:
			return kind
	return null


## COUNT different numbers `rules` have a word for: HEAVY_LEADS of the heavy ones, then any of what is left, each drawn
## evenly.
static func _leads(rules: StaffRollRules, sim: Sim, purpose: StringName, seat: int, counter: int) -> Array[StringName]:
	var left: Array[StringName] = StaffNumbers.FIELDS.filter(func(field: StringName) -> bool: return rules.rolls(field) and rules.words.has(String(field)))
	var heavy: Array[StringName] = left.filter(func(field: StringName) -> bool: return rules.weight_of(field) > LIGHT)
	var out: Array[StringName] = []
	while out.size() < COUNT and not left.is_empty():
		var among: Array[StringName] = heavy if out.size() < HEAVY_LEADS and not heavy.is_empty() else left
		var lead: StringName = among[sim.chance_int(purpose, seat, counter * COUNT + out.size(), among.size())]
		left.erase(lead)
		heavy.erase(lead)
		out.append(lead)
	return out
