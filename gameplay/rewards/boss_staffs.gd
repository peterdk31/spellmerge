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
##   own. What it spends is any staff's of the tier, between what the rare and the very rare ones do: more, and all
##   three would be the best at everything.
##
## The run's chance: its dice under the caller's purpose (PURPOSE, or REROLL_PURPOSE for a reward reroll), what each is
## best at under that purpose and LEADS, keyed by the seat, counted by the caller. Static only; it keeps nothing.

const RegistryScript := preload("res://core/registry/registry.gd")

## What an offer of them names as its table (no file of content/rewards).
const TABLE: StringName = &"boss_staffs"
const PURPOSE: StringName = &"staff_roll_boss"
const REROLL_PURPOSE: StringName = &"staff_roll_boss_reroll"
const LEADS: StringName = &"_leads"
## How many staffs an offer holds.
const COUNT: int = 3
## The roll tier of all of them.
const TIER: StringName = &"boss"


## `offer` filled with seat `seat`'s staffs of the run's `place`th place, the `counter`th such offer under `purpose`.
static func roll_into(offer: RewardOffer, sim: Sim, seat: int, counter: int, place: int, registry: RegistryScript, purpose: StringName = PURPOSE) -> void:
	var rules: StaffRollRules = StaffLines.rules_of(ItemKinds.STAFF, TIER, registry)
	if rules == null or sim == null:
		return
	var leads: Array[StringName] = _leads(rules, sim, StringName(String(purpose) + String(LEADS)), seat, counter)
	var turn: float = 0.0
	for at in mini(COUNT, leads.size()):
		var dice: PackedFloat64Array = StaffRoll.dice_of(sim, purpose, seat, counter * COUNT + at)
		if at == 0:
			turn = dice[StaffRoll.DIE_HEAD]
		dice[StaffRoll.DIE_HEAD] = fposmod(turn + float(at) / float(rules.heads.size()), 1.0)
		for field: StringName in leads:
			dice[StaffRoll.DIE_FIELDS + StaffNumbers.FIELDS.find(field)] = 1.0 if field == leads[at] else 0.0
		var stack: ItemStack = StaffRoll.roll(rules, dice, null, place)
		if stack != null:
			offer.add(ItemKinds.STAFF, TIER, 1)
			offer.set_stack(offer.size() - 1, stack)


## COUNT different numbers `rules` have a word for, drawn evenly.
static func _leads(rules: StaffRollRules, sim: Sim, purpose: StringName, seat: int, counter: int) -> Array[StringName]:
	var left: Array[StringName] = StaffNumbers.FIELDS.filter(func(field: StringName) -> bool: return rules.rolls(field) and rules.words.has(String(field)))
	var out: Array[StringName] = []
	while out.size() < COUNT and not left.is_empty():
		out.append(left.pop_at(sim.chance_int(purpose, seat, counter * COUNT + out.size(), left.size())))
	return out
