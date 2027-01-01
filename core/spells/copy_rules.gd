class_name CopyRules
extends RefCounted
## What a foe's staff makes of a spell it copied from a player, so that it is fair to those who made it
## (`StaffBase.copies_at_most`; docs/milestones/boss-favourite.md, "Copying, and odd spells"). It names no card: a card
## says itself whether a foe may copy it (`SpellComponent.foes_copy`), the compiler which does nothing where.
##
## - Cards no foe may copy are left out, then those that do nothing without them; of a spell that falls apart then,
##   its first cast stays.
## - It fires at most MOST_SHOTS, payloads and all: cards that make more shots of it go, the last first,
##   then its triggers with what they let go; one carrier's own swarm stays.
## - None flies faster than MOST_SPEED; one that did lasts longer, so it reaches as far.
## - One cast takes at most `copies_at_most` of one body that stands STANDS seconds in what lasts: its damage is
##   turned down to that, or up to it, at most MOST_FACTOR times.
## - What is left hurts somebody, never its own caster, and helps no foe; else it is nobody's to cast (null).
##
## Static only; it keeps nothing. Its caller keeps what it made (`Caster`).

const MOST_SHOTS: int = 12
const MOST_SPEED: float = 500.0
const MOST_FACTOR: float = 3.0
const STANDS: float = 1.0
## The most times a spell is read again with cards left out.
const READS: int = 12
## What a copy may not be.
const NEVER: Array[StringName] = [BuildCheck.EMPTY, BuildCheck.HARMLESS, BuildCheck.SELF, BuildCheck.HELPS, BuildCheck.PRICE]


## `spell` as `staff` casts it, its body hitting `power` times as hard as its cards say (null: it passes it over).
static func fit(spells: Node, spell: CompiledCast, staff: StaffBase, spell_scale: float, relics: Array[RelicBase], power: float) -> CompiledStaff:
	var cards: Array[StringName] = []
	var levels := PackedInt32Array()
	for at in spell.cards.size():
		if spells.component_foes_copy(spell.cards[at]):
			cards.append(spell.cards[at])
			levels.append(spell.card_levels[at] if at < spell.card_levels.size() else CardLevels.FIRST)
	var read: CompiledStaff = null
	for turn in READS:
		read = spells.compile_staff(cards, staff, spell_scale, cards.size(), levels, relics, true)
		if read.is_empty():
			return null
		var out: Dictionary = _too_much(spells, read)
		if out.is_empty():
			break
		if turn == READS - 1:
			return null
		for at in range(cards.size() - 1, -1, -1):
			if out.has(at):
				cards.remove_at(at)
				levels.remove_at(at)
	for problem: StringName in BuildCheck.problems(read, _numbers_of(staff)):
		if problem in NEVER:
			return null
	var takes: float = BuildCheck.taken_by_one(read.casts[0].group, STANDS) * maxf(power, 0.01)
	if takes <= 0.0:
		return null
	var own := staff.duplicate() as StaffBase
	own.damage_mult = maxf(staff.damage_mult * minf(staff.copies_at_most / takes, MOST_FACTOR), StaffBase.DAMAGE_LEAST)
	var made: CompiledStaff = spells.compile_staff(cards, own, spell_scale, cards.size(), levels, relics, true)
	for node: CompiledSpell in made.nodes:
		_hold_back(node)
	return made


## The places of the cards that go next, by which there are none: those past its first cast, those that do nothing, or
## one that makes too many shots of it (a card that multiplies them, else a trigger: without it its payload is a cast
## of its own, which goes next).
static func _too_much(spells: Node, read: CompiledStaff) -> Dictionary:
	var out: Dictionary = {}
	if read.casts.size() > 1:
		for at in read.cards.size():
			if not read.casts[0].slots.has(at):
				out[at] = true
		return out
	if not read.wasted.is_empty():
		return read.wasted.duplicate()
	if shots_of(read.casts[0].group) > MOST_SHOTS:
		for at in range(read.cards.size() - 1, -1, -1):
			if spells.component_multiplies(read.cards[at]):
				out[at] = true
				return out
		for at in range(read.cards.size() - 1, -1, -1):
			if spells.component_kind(read.cards[at]) == &"trigger":
				out[at] = true
				return out
		# Nothing to take away: a carrier's own swarm.
	return out


## How many shots a cast of `group` lets go, with all that they let go.
static func shots_of(group: CompiledGroup) -> int:
	if group == null:
		return 0
	var many: int = 0
	for spell: CompiledSpell in group.spells:
		var own: int = maxi(spell.shots, 1) * spell.copies()
		many += own
		for trigger: CompiledSpell.Trigger in spell.triggers:
			many += own * shots_of(trigger.payload)
		if spell.edge != null:
			# A strike's flying edges are shots too, and let go what they fire.
			var edges: int = maxi(spell.edge.shots, 1) * spell.copies()
			many += edges
			for trigger: CompiledSpell.Trigger in spell.edge.triggers:
				many += edges * shots_of(trigger.payload)
	return many * maxi(group.repeats, 1)


static func _hold_back(node: CompiledSpell) -> void:
	var fastest: float = node.speed * maxf(1.0, maxf(node.speed_start, node.speed_end))
	if fastest <= MOST_SPEED or not node.has_trait(CarrierTraits.PROJECTILE):
		return
	node.lifetime *= fastest / MOST_SPEED
	node.speed *= MOST_SPEED / fastest


static func _numbers_of(staff: StaffBase) -> StaffNumbers:
	var numbers := StaffNumbers.new()
	numbers.max_mana = staff.max_mana
	numbers.mana_regen = staff.mana_regen
	numbers.damage_mult = staff.damage_mult
	return numbers
