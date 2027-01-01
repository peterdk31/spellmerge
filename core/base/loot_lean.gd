class_name LootLean
extends RefCounted
## The build lean of a fight's dropped card (docs/milestones/run-loop.md, RL3a, "Drops: coins and a
## card for each player"; the owner, 2026-12-02: "little but good", leaning toward the party's builds).
## Each card of `RewardCards` weighs `1 × (1 + lean × fit)`, where `fit` (0 to 1) is how well it fits
## what the party holds now:
##
## - **its element:** an element card, the share of the party's held element cards that are it;
## - **a carrier's wanted modifiers:** a modifier, trigger or multicast card, how short the party is
##   of them for its carriers (each carrier wants about `WANTED_A_CARRIER` of them);
## - **a copy held:** any card the party already holds one of (toward a merge, card levels).
##
## Each part counts half, the sum at most 1. "Good" (the owner's): as the run deepens (`depth`, the
## fights begun before this one), a card under the complexity floor (`floor_of`) weighs `DULL` times
## as much, so the dull cards fall back without ever being all there is.
##
## **The ward lean** (run loop RL7b, `ward_lean`): a relic that wards an element the seat's own casts can
## hit it with (`CastSense.caster_wards`: a return, an orbit, a nova, a blast on its caster) weighs
## WARD_LEAN times as much in a chest's or an altar's relic lines, so a self-hitting fire staff finds
## Ember Ward sooner; a self ward (RL7c, `RelicBase.passes` `self`: nothing its holder casts touches
## them) covers every element, so any such staff finds it sooner too.
##
## A pure function of its arguments: it reads no node and keeps nothing (`loot_lean`, a `RunStats`
## row, is handed in, so a relic may sharpen it).
##
##     var weights: PackedFloat64Array = LootLean.weigh(cards, held, depth, lean)
##     var at: int = LootLean.pick(weights, among, sim.chance(...))

## A part of `fit`: each of the three counts this much (their sum held to 1).
const PART: float = 0.5
## How many modifiers, triggers or multicasts a carrier wants (the kind part's measure).
const WANTED_A_CARRIER: float = 2.0
## The complexity floor rises by one each FLOOR_DEPTHS fights begun, to at most FLOOR_MOST.
const FLOOR_DEPTHS: int = 3
const FLOOR_MOST: int = 2
## What a card under the floor weighs, times its weight.
const DULL: float = 0.25
## How many times as much a relic weighs that wards an element its seeker's casts can hit it with.
const WARD_LEAN: float = 3.0
## The kinds a carrier wants (`SpellComponent.kind`).
const WANTED_KINDS: Array[StringName] = [&"modifier", &"trigger", &"multicast", &"copy"]


## Each card of `cards`' weight (by its index), for a party holding `held` (card ids, one entry a copy:
## every present wizard's staffs and bag), `depth` fights in, leaning `lean` (0: every card alike).
static func weigh(cards: RewardCards, held: Array[StringName], depth: int, lean: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	if cards == null:
		return out
	# What the party holds, counted once: each id's copies, its element cards, carriers and wanted kinds.
	var copies: Dictionary = {}
	var elements: int = 0
	var carriers: int = 0
	var wanted: int = 0
	for id: StringName in held:
		copies[id] = int(copies.get(id, 0)) + 1
		var kind: StringName = cards.kind_of(id)
		if kind == &"element":
			elements += 1
		elif kind == &"carrier":
			carriers += 1
		elif WANTED_KINDS.has(kind):
			wanted += 1
	var short: float = 0.0
	if carriers > 0:
		var want: float = WANTED_A_CARRIER * float(carriers)
		short = clampf((want - float(wanted)) / want, 0.0, 1.0)
	var floor_now: int = floor_of(depth)
	for at in cards.size():
		var id: StringName = cards.ids[at]
		var kind: StringName = cards.kinds[at]
		var held_of: int = int(copies.get(id, 0))
		var fit: float = 0.0
		if kind == &"element" and elements > 0:
			fit += PART * float(held_of) / float(elements)
		elif WANTED_KINDS.has(kind):
			fit += PART * short
		if held_of > 0:
			fit += PART
		var weight: float = 1.0 + maxf(lean, 0.0) * minf(fit, 1.0)
		if cards.complexities[at] < floor_now:
			weight *= DULL
		out.append(weight)
	return out


## Each relic of `relics` that wards an element of `caster_wards` (`CastSense.caster_wards`, ward bits),
## or passes its holder's spells through its holder (a self ward, any element), by its id, with WARD_LEAN: what a chest's or an altar's relic lines are weighed by (any relic not
## in it weighs as its line says).
static func ward_lean(relics: Array[RelicBase], caster_wards: int) -> Dictionary[StringName, float]:
	var out: Dictionary[StringName, float] = {}
	if caster_wards == 0:
		return out
	for relic: RelicBase in relics:
		# What the relic does, read from its summary (`RelicEffects.covers_self_hits`, RL7c).
		if relic != null and RelicEffects.of([relic] as Array[RelicBase]).covers_self_hits(caster_wards):
			out[relic.id] = WARD_LEAN
	return out


## The complexity floor `depth` fights in (0 at the start: none).
static func floor_of(depth: int) -> int:
	@warning_ignore("integer_division")
	return mini(maxi(depth, 0) / FLOOR_DEPTHS, FLOOR_MOST)


## The index among `among` (indices into `weights`) that `roll` (in [0, 1), the run's chance) lands on,
## by their weights; -1 for none. Every weight at 0 picks by count instead.
static func pick(weights: PackedFloat64Array, among: PackedInt32Array, roll: float) -> int:
	if among.is_empty():
		return -1
	var total: float = 0.0
	for at: int in among:
		total += maxf(weights[at], 0.0)
	if total <= 0.0:
		return among[mini(floori(roll * float(among.size())), among.size() - 1)]
	var aim: float = roll * total
	for at: int in among:
		var weight: float = maxf(weights[at], 0.0)
		if aim < weight:
			return at
		aim -= weight
	return among[among.size() - 1]
