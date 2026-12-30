class_name BuildCheck
extends RefCounted
## Whether a build someone else than a player put together is one worth holding: every card in it does
## something, its staff can pay for it, and an enemy that plays it can use it and hurts with it
## (gameplay/run/elite_staffs.gd; the owner, 2026-12-23: elites' staffs are "often having unusable card
## combinations"). It asks the compiled staff and names no card: which card does nothing where is the
## compiler's to say (`CompiledStaff.wasted`, docs/CARRIERS.md), what a cast does `CastSense`'s.
##
## A builder tells a player of a wasted card and lets them be; this is for what the game itself deals.
## Static only; it keeps nothing.
##
##     BuildCheck.problems(compiled, stack.numbers())   # empty: every card works

## What may be wrong with a build.
const EMPTY: StringName = &"empty"
## A card of it does nothing (a trigger with no payload is one).
const WASTED: StringName = &"wasted"
## A cast costs more than the staff's whole pool.
const PRICE: StringName = &"price"
## It casts less than once in MOST_WAIT seconds, its mana counted.
const SLOW: StringName = &"slow"
## One of its casts hurts nobody, so an AI never presses it and the staff stands still there.
const HARMLESS: StringName = &"harmless"
## A cast of it hurts its own caster every time, wherever a foe it reaches stands.
const SELF: StringName = &"self"
## It heals or shields the foe it hits.
const HELPS: StringName = &"helps"
## One cast may take more of a wizard than MOST_CAST.
const HARSH: StringName = &"harsh"

## The most seconds between two casts, on average over its cycle.
const MOST_WAIT: float = 4.0
## The most one hit of it, and all the hits of one cast that may land on one body (`_lands`), take of a
## wizard's 100 health.
const MOST_HIT: float = 16.0
const MOST_CAST: float = 20.0
## How far clear of its own blast an AI wants a foe before it casts (`AIBrain.BLAST_MARGIN`).
const BLAST_CLEAR: float = 8.0
## How many of a cast's shots land on one body at the most, of those that leave it apart (a fan, a ring);
## all of them do of those that home, one of those that circle the caster. A totem casts again and again:
## counted this often.
const APART_LANDS: int = 2
const TOTEM_LANDS: int = 2
## The triggers whose payload is cast from where their caster stands.
const FROM_CASTER: Array[int] = [TriggerBase.Event.CAST, TriggerBase.Event.HURT, TriggerBase.Event.ANY_CAST]


## What is wrong with `compiled` on a staff of `numbers`: a list of the names above, empty when all of
## it works.
static func problems(compiled: CompiledStaff, numbers: StaffNumbers) -> Array[StringName]:
	var out: Array[StringName] = []
	if compiled == null or numbers == null or compiled.is_empty():
		return [EMPTY]
	if not compiled.wasted.is_empty():
		out.append(WASTED)
	var mana: float = 0.0
	var seconds: float = 0.0
	for cast: CompiledCast in compiled.casts:
		mana += cast.mana
		seconds += cast.wind_up + cast.delay
		if cast.mana > numbers.max_mana:
			_add(out, PRICE)
		if not cast.sense.harms():
			_add(out, HARMLESS)
		if cast.sense.blast_on_caster or _strikes_caster(cast.group) or _blasts_within(cast.sense):
			_add(out, SELF)
		if _lands(cast.group) > MOST_CAST:
			_add(out, HARSH)
	if maxf(seconds, mana / maxf(numbers.mana_regen, 0.01)) > MOST_WAIT * float(compiled.casts.size()):
		out.append(SLOW)
	for spell: CompiledSpell in compiled.nodes:
		if spell.hit == null:
			continue
		if spell.hit.heal > 0 or spell.hit.barrier > 0:
			_add(out, HELPS)
		if foes_part(spell.hit) > MOST_HIT and spell.has_trait(CarrierTraits.HIT):
			_add(out, HARSH)
	return out


## True when no foe `sense` reaches stands clear of its blast (Blast on a short blade), so an AI never presses it.
static func _blasts_within(sense: CastSense) -> bool:
	var far: float = maxf(sense.reach, sense.close_reach)
	return sense.blast > 0.0 and not sense.moves_caster and far > 0.0 and far < sense.blast + BLAST_CLEAR


## True when a cast of `group`, made where its caster stands, strikes them: a bolt from the sky on its
## own spot (`CarrierTraits.SKY`: not one that homes, that a totem casts, that goes out as a ring, or that
## stays there and hurts nobody by landing, a bell), or a
## blast round a ring's middle; also as what a trigger casts from them.
static func _strikes_caster(group: CompiledGroup) -> bool:
	if group == null:
		return false
	for spell: CompiledSpell in group.spells:
		if spell.behaviour(ModifierBase.Behaviour.TOTEM) > 0.0:
			continue
		if spell.has_trait(CarrierTraits.SKY) and not spell.has_trait(CarrierTraits.STAYS) and spell.homing_range <= 0.0 and spell.nova_ways() <= 1:
			return true
		if spell.has_trait(CarrierTraits.WAVE) and spell.behaviour(ModifierBase.Behaviour.BLAST) > 0.0:
			return true
		for trigger: CompiledSpell.Trigger in spell.triggers:
			if trigger.event in FROM_CASTER and _strikes_caster(trigger.payload):
				return true
	return false


## What one cast of `group` may take of one body: each spell's hit by as many of its shots as may land
## there, and what its triggers cast: once for each shot that hits it, once for any other trigger (what a
## shot lets go where it ends, or on its way, leaves apart from the others').
static func _lands(group: CompiledGroup) -> float:
	return taken_by_one(group)


## `_lands`, for one who also stands `stands` seconds in what hits again and again while it lasts (a beam, a pool), its
## blasts and echoes counted (0: one hit of it, and none of those).
static func taken_by_one(group: CompiledGroup, stands: float = 0.0) -> float:
	if group == null:
		return 0.0
	var total: float = 0.0
	for spell: CompiledSpell in group.spells:
		if spell.hit != null and spell.has_trait(CarrierTraits.HIT) and spell.hit.heal <= 0:
			total += foes_part(spell.hit) * float(_times(spell)) * float(_ticks(spell, stands))
			if stands > 0.0:
				total += _besides(spell)
		for trigger: CompiledSpell.Trigger in spell.triggers:
			# Each shot that lands lets its own go; one that fires over time counts once.
			total += taken_by_one(trigger.payload, stands) * float(_times(spell) if trigger.event == TriggerBase.Event.HIT else 1)
	return total * float(maxi(group.repeats, 1))


## The damage `hit` does from whom such a build is made for: a foe (`HitProfile.foes_damage`).
static func foes_part(hit: HitProfile) -> float:
	return hit.damage * hit.foes_damage


## What a hit of `spell` brings along besides itself: its blast, its echo.
static func _besides(spell: CompiledSpell) -> float:
	var more: float = foes_part(spell.blast_hit) * float(_times(spell)) if spell.blast_hit != null else 0.0
	return more + (foes_part(spell.echo_hit) * float(_times(spell) * spell.echoes) if spell.echo_hit != null else 0.0)


## How often `spell` hits a body that stays in it for `stands` seconds.
static func _ticks(spell: CompiledSpell, stands: float) -> int:
	var every: float = 0.0
	if spell.has_trait(CarrierTraits.RAY):
		every = SpellLimits.BEAM_TICK
	elif spell.has_trait(CarrierTraits.STAYS) and not spell.has_trait(CarrierTraits.SHUTS):
		every = SpellLimits.POOL_TICK
	return maxi(floori(minf(stands, spell.lifetime) / every), 1) if every > 0.0 and stands > 0.0 else 1


## How often one cast of `spell` hits one body at the most.
static func _times(spell: CompiledSpell) -> int:
	var lands: int = maxi(spell.shots, 1)
	if spell.behaviour(ModifierBase.Behaviour.ORBIT) > 0.0:
		lands = 1
	elif spell.homing_range <= 0.0:
		lands = mini(lands, APART_LANDS)
	return lands * (TOTEM_LANDS if spell.behaviour(ModifierBase.Behaviour.TOTEM) > 0.0 else 1)


static func _add(out: Array[StringName], what: StringName) -> void:
	if not out.has(what):
		out.append(what)
