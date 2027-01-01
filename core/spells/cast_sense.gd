class_name CastSense
extends RefCounted
## What one cast of a staff does, in numbers and yes/no answers, for an AI that plays whatever
## staffs it holds (docs/milestones/M2-enemy-ai.md, "What the AI knows of a cast"). Made once per
## compiled cast by `StaffCompiler` (`CompiledCast.sense`; compiled staffs are cached for every
## caster, so it costs nothing per actor or per frame) and read with `Spells.next_cast_sense` and
## `Caster.next_cast_sense`. It names no card: an AI knows a card only by what it does (owner,
## 2026-11-01; a test fails on any card or carrier id in the AI's code). Read-only.
##
## It reads the cast's own group: its carriers (a Pulse's ring among them). What its triggers
## fire later is not part of the cast's summary.

## Made whole by the staff compiler (`CastSense.of`) and never changed after: the state walk
## hashes it once (core/sim/README.md).
const FROZEN: bool = true

## The share of its reach an AI counts on.
const REACH_SURE: float = 0.95

## How far it goes along the aim (the carriers' `reach_of`, as the telegraph shows it); 0 when it
## is not aimed (a nova, an orbit, a totem) or does nothing.
var reach: float = 0.0
## Where along the aim it strikes, from the nearest to the farthest of its carriers that strike, each with what it
## bursts into there (`Carrier.strikes_from`, `reach_of`, `burst_past`) and how far its edge flies on (`StrikeEdge`): 0 to its `reach` for a cast that strikes all
## along its way; a blow that comes down on one spot (a slam) misses who stands nearer. An AI asks `strikes_at`.
var strikes_from: float = 0.0
var strikes_to: float = 0.0
## How far off it is best cast from: `strikes_from`, but for a cast whose heavy blow comes down further out than its lesser
## one begins to strike (`Carrier.stands_from`).
var stands_from: float = 0.0
## How far along the aim such a blow comes down, when all it strikes with does; 0 for any other cast.
var blow_at: float = 0.0
## How near the target must be for a cast that is not aimed to touch it (a nova's ring, an orbit's
## circle, a circling beam's length past it, a swing or slam's length); for an aimed cast its `reach`.
var close_reach: float = 0.0
## The hit width of its first carrier either side of its aim (pixels; `Carrier.lane_radius`: a spray's cone is wider).
var radius: float = 0.0
## True when an aimed carrier of it is stopped by whatever stops feet (`Carrier.keeps_low`: a saw disc, wisps).
var keeps_low: bool = false
## What the whole cast may deal: every carrier's hit times its shots, times the group's repeats;
## 0 when it hurts nobody.
var damage: float = 0.0
## The widest explosion at a carrier's end (`blast`): closer than this its caster is hurt too.
var blast: float = 0.0
## True when a blast of it goes off where it was cast, on its caster, wherever its target is: a
## carrier that goes out all round its cast point (`CarrierTraits.WAVE`, a Pulse's ring) blasts at its centre.
var blast_on_caster: bool = false
## The ward elements (`RelicBase.ward_bits`: fire, frost, lightning) of its hits that can come back
## onto its own caster (run loop RL7b): a blast on its caster (`blast_on_caster`), a carrier that
## returns, one that circles it (orbit), a nova round it. The builder's warning signs and the loot's
## `ward_lean` read it. 0 for none.
var caster_wards: int = 0
## True when it hits round a point or round its caster rather than along a line (a nova, a ring,
## an orbit, a fall from the sky, a rune).
var area: bool = false
## Shot speed of its first aimed carrier (pixels a second), for leading a moving target; 0 for
## one that is there at once (a beam, a swing) or not aimed.
var speed: float = 0.0
## True when it steers itself to a target (homing).
var homing: bool = false
## True when it moves its caster (a dash, a teleport), and how far.
var moves_caster: bool = false
var move_reach: float = 0.0
## True when that move runs its caster along a way over time (a dash; not a teleport's jump): the
## longer its line is clear, the farther it goes (boss plan OB14, the AI's run-up).
var moves_along: bool = false
## True when that move jumps its whole way and strikes only round where it sets its caster down (a
## leap, a teleport; `Carrier.landing_strike`), not along its way: it hurts a target its landing is
## near, wherever the target stood on the way. How far it jumps (`land_reach`), how far round its
## landing it strikes (`land_radius`) and how long it is on its way (`land_time`, seconds; 0 for a
## jump that is there at once). Where that is from a body's place, short of a wall, is its body's
## to say (`Mover.jump_goal`); an AI presses it for its strike only when that landing reaches a target.
## A cast with such a move in it is judged by that landing alone, whatever else it casts beside it.
var lands: bool = false
var land_reach: float = 0.0
var land_radius: float = 0.0
var land_time: float = 0.0
## With homing on such a move it lands at the edge of a target picked as it leaves, anywhere within
## this of its caster (`CarrierMove._aim_at_target`), so its strike reaches a target that near: its
## `close_reach` too. 0 without.
var home_reach: float = 0.0
## True when its caster steers that move to its target and ends it by letting its button go (a burrow,
## `Carrier.steered_reach`): it is `homing`, and its `home_reach` how far it can be steered.
var steers: bool = false
## True when it stops other actors' shots: a carrier that blocks (a wall), or a shield or deflect
## on the caster or on its carriers.
var blocks: bool = false
## True when it leaves a still thing on the floor a step ahead of its caster along the aim (a rune,
## a wall: `Carrier.place_reach`), and how far ahead its middle appears (`place_reach`). With homing
## it then creeps toward a target (`SpellLimits.HOMING_DRIFT`) found within `creep_reach` of it
## (its homing reach; 0 for one that stays put). `place_walls` when what it places stops shots (a
## wall; not a rune that only shields, `blocks`). An AI places it from range by these
## (gameplay/ai/README.md, "Placing").
var places: bool = false
var place_walls: bool = false
## True when what it places falls (Skyfall): carried to a shot's end, it lands there (`drops`).
var place_falls: bool = false
## True when its first aimed carrier carries such a placing to range as a payload where it ends
## (an `on expire` trigger whose payload `places`; not a sticky shot, whose end is on what it hit):
## how far from its caster along the aim what it places lands (`drop_reach`: its flight, short of
## its end by `SpellLimits.EXPIRE_BACKOFF`, and the payload's `place_reach`), how far that creeps on
## (`drop_creep`) and whether it is a wall (`drop_walls`). A shot that hits a body on the way casts
## no such payload.
var drops: bool = false
var drop_reach: float = 0.0
var drop_creep: float = 0.0
var drop_walls: bool = false
var place_reach: float = 0.0
var creep_reach: float = 0.0
## True when it comes down on its target from above, wherever the walls are (a homing thunderbolt or bell).
var from_above: bool = false
## True when it makes a body of its own that stays (a totem).
var spawns: bool = false
## True when it opens a way through the world that shots and bodies take (a portal).
var opens: bool = false
## True when it pulls foes in toward a point (a black hole, `CarrierTraits.WELL`), and how far round
## that point its widest pull reaches (`CompiledSpell.pull_reach`): an AI casts it at a crowd.
var pulls: bool = false
var pull_reach: float = 0.0
## True when its hits heal.
var heals: bool = false
## True when its hits apply a status.
var status: bool = false
## True when its hits turn who they strike into something else (a Polymorph's sheep, `HitProfile.turns_into`).
var turns: bool = false
## The elements its first carrier's hits carry, as the floor is touched with them (`FloorLends.mend_spot`).
var elements: Array[StringName] = []
## True when it stays on until the button is pressed again (`hold`).
var sustained: bool = false
## True when holding the button keeps it going or casts it anew (a beam, but not one that circles; a swing):
## worth holding as one long cast. (A held button casts any staff again when it is ready.)
var repeats_held: bool = false
## Its cost and its delay (`CompiledCast.mana`, `delay`).
var mana: float = 0.0
var delay: float = 0.0
## Seconds it winds up before it leaves (`CompiledCast.wind_up`: its staff's and its cards'; an
## enemy's telegraph, docs/milestones/cast-timing.md).
var wind_up: float = 0.0
## The longest life of its carriers (seconds): how long a held cast lasts once.
var lasts: float = 0.0
## True when the cast fires nothing at all (only wasted cards).
var empty: bool = true


## True when the cast can hurt someone: it deals damage, or explodes.
func harms() -> bool:
	return damage > 0.0 or blast > 0.0


## True when an aimed cast strikes a body `far` along its aim, `wide` its hurt circle's radius: no farther than it
## reaches, and no nearer than its blow comes down.
func strikes_at(far: float, wide: float) -> bool:
	return far <= maxf(reach, strikes_to) * REACH_SURE + wide and far >= strikes_from - wide


## The summary of `cast`.
static func of(cast: CompiledCast) -> CastSense:
	var sense := CastSense.new()
	sense.mana = cast.mana
	sense.delay = cast.delay
	sense.wind_up = cast.wind_up
	sense._read_group(cast.group)
	return sense


## How far what `group` casts reaches from where it is cast, along its aim or all round (the larger;
## 0 for nothing): how near a foe must be for `on near` to fire it (props W9b).
static func reach_of(group: CompiledGroup) -> float:
	var sense := CastSense.new()
	sense._read_group(group)
	return maxf(sense.reach, sense.close_reach)


func _read_group(group: CompiledGroup) -> void:
	if group == null or group.is_empty():
		return
	empty = false
	var repeats: float = float(maxi(group.repeats, 1))
	# The aimed numbers (`radius`, `speed`) are the first aimed carrier's: one that acts all round
	# its caster (`CarrierTraits.WAVE`) is not aimed.
	var first_carrier: bool = true
	var from: float = INF
	var stand: float = INF
	var blow: float = INF
	for spell: CompiledSpell in group.spells:
		_read_spell(spell, repeats, first_carrier)
		if _strikes(spell):
			var carrier: Carrier = Carriers.of(spell.carrier)
			var near: float = carrier.strikes_from(spell)
			var past: float = carrier.burst_past(spell)
			var off: float = carrier.stands_from(spell)
			from = minf(from, maxf(near - past, 0.0))
			stand = minf(stand, maxf(off - past, 0.0))
			blow = minf(blow, (off + carrier.reach_of(spell)) * 0.5 if off > 0.0 else 0.0)
			strikes_to = maxf(strikes_to, maxf(carrier.reach_of(spell) + past, StrikeEdge.reach_of(carrier, spell)))
		if not spell.has_trait(CarrierTraits.WAVE):
			first_carrier = false
	if close_reach <= 0.0:
		close_reach = reach
	# Cast every way at once, circling or falling, it is not aimed: judged by its `close_reach` alone.
	if reach > 0.0 and is_finite(from):
		strikes_from = from
		stands_from = stand
		blow_at = blow
		strikes_to = maxf(strikes_to, reach)
	else:
		strikes_to = 0.0


## True when `spell` itself strikes someone: its hit hurts or heals, or it explodes.
static func _strikes(spell: CompiledSpell) -> bool:
	if spell.behaviour(ModifierBase.Behaviour.BLAST) > 0.0:
		return true
	return spell.hit != null and spell.has_trait(CarrierTraits.HIT) and (spell.hit.damage > 0.0 or spell.hit.heal > 0)


## What `spell`, flying `flight` along its aim, places where it ends (`drops`).
func _read_drop(spell: CompiledSpell, flight: float) -> void:
	if spell.behaviour(ModifierBase.Behaviour.STICKY) > 0.0:
		return
	for trigger: CompiledSpell.Trigger in spell.triggers:
		if trigger.event != TriggerBase.Event.EXPIRE or trigger.payload == null:
			continue
		var payload := CastSense.new()
		payload._read_group(trigger.payload)
		if payload.places:
			drops = true
			# One that falls is set down where it is cast, on the floor line at the shot's end.
			drop_reach = maxf(flight - SpellLimits.EXPIRE_BACKOFF, 0.0) + (0.0 if payload.place_falls else payload.place_reach)
			drop_creep = payload.creep_reach
			drop_walls = payload.place_walls
			return


## `spell`'s hits can strike its caster: their ward elements join `caster_wards` (a heal's none).
func _ward_caster(spell: CompiledSpell) -> void:
	var hit: HitProfile = spell.hit
	if hit == null or hit.heal > 0:
		return
	caster_wards |= RelicBase.bit_of(hit.element_id)
	for id: StringName in hit.element_ids:
		caster_wards |= RelicBase.bit_of(id)


func _read_spell(spell: CompiledSpell, repeats: float, first: bool) -> void:
	var shield: bool = spell.behaviour(ModifierBase.Behaviour.SHIELD) > 0.0 or spell.behaviour(ModifierBase.Behaviour.DEFLECT) > 0.0
	var carrier: Carrier = Carriers.of(spell.carrier)
	var spell_reach: float = carrier.reach_of(spell)
	# A nova casts it every way at once: not aimed, an area as far out as each copy goes.
	var ways: int = spell.nova_ways()
	# Skyfall: it falls where it is cast, an area round there, not aimed.
	var falls: bool = Skyfall.falls_on(spell, carrier)
	if falls:
		spell_reach = 0.0
	var carried: float = spell.radius if falls else spell_reach
	# Orbit: it circles its caster, an area as wide as it reaches from there, not aimed.
	var circles: bool = Orbit.orbits_on(spell, carrier)
	if circles:
		spell_reach = 0.0
		carried = Orbit.reach_of(spell, carrier)
	# A ring that goes out all round its cast point (a Pulse): an area as far as it grows, not aimed.
	if ways > 1 or spell.has_trait(CarrierTraits.WAVE):
		spell_reach = 0.0
	if first:
		elements = spell.element_ids
		radius = carrier.lane_radius(spell)
		speed = spell.speed if spell_reach > 0.0 and spell.speed > 0.0 and spell.has_trait(CarrierTraits.PROJECTILE) else 0.0
	reach = maxf(reach, spell_reach)
	keeps_low = keeps_low or (spell_reach > 0.0 and carrier.keeps_low())
	lasts = maxf(lasts, spell.lifetime)
	# A blast strikes with the carrier's hit (`StaffCompiler.blast_hit`): a mend's blast only heals,
	# so it is no harm (owner 2026-11-12: a heal does nothing else).
	if spell.hit == null or spell.hit.heal <= 0:
		blast = maxf(blast, spell.behaviour(ModifierBase.Behaviour.BLAST))
		# Round its cast point, or ending nearer than its own blast (Point Blank): it catches its caster.
		var blast_of: float = spell.behaviour(ModifierBase.Behaviour.BLAST)
		if blast_of > 0.0 and (spell.has_trait(CarrierTraits.WAVE) or (spell.has_trait(CarrierTraits.SHUTS) and spell.homing_range <= 0.0) or (spell_reach > 0.0 and spell_reach < blast_of)):
			blast_on_caster = true
			_ward_caster(spell)
	if circles or ways > 1 or spell.behaviour(ModifierBase.Behaviour.RETURN) > 0.0 or (spell.edge != null and spell.edge.behaviour(ModifierBase.Behaviour.RETURN) > 0.0):
		_ward_caster(spell)
	if spell.homing_range > 0.0:
		homing = true
	# A strike from the sky comes down on its caster but for one that homes, on a foe in its reach.
	var sky_reach: float = spell.homing_range * spell.reach_scale if spell.has_trait(CarrierTraits.SKY) and ways <= 1 else 0.0
	from_above = from_above or sky_reach > 0.0
	# What shuts a place in (a bell) on its caster is cover: it catches nobody, and hurts nobody by itself.
	var covers: bool = spell.has_trait(CarrierTraits.SHUTS) and sky_reach <= 0.0
	# Totem: a move it casts moves the totem, never its caster.
	if spell.has_trait(CarrierTraits.MOVEMENT) and spell.behaviour(ModifierBase.Behaviour.TOTEM) <= 0.0:
		moves_caster = true
		# A dash runs its `ray_length` (or its flight), a teleport jumps it.
		move_reach = maxf(move_reach, maxf(spell_reach, maxf(spell.ray_length, spell.speed * spell.lifetime)))
		if spell.has_trait(CarrierTraits.TRAVEL):
			moves_along = true
		var strike: float = carrier.landing_strike(spell)
		if strike > 0.0 and not lands:
			# The first that lands is the cast's landing (a mirrored one's two cancel or add up).
			lands = true
			land_reach = CasterMoves.move_distance(spell.ray_length, spell.speed, spell.lifetime)
			land_radius = strike
			land_time = CasterMoves.move_seconds(spell.ray_length, spell.speed, spell.lifetime) if spell.has_trait(CarrierTraits.DURATION) else 0.0
			home_reach = maxf(spell.homing_range, 0.0)
			var steered: float = carrier.steered_reach(spell)
			if steered > 0.0:
				steers = true
				homing = true
				home_reach = steered
				land_reach = steered
				land_time = minf(spell.lifetime, SpellLimits.BURROW_MOST)
	if first and spell_reach > 0.0 and not drops:
		_read_drop(spell, spell_reach)
	var placed: float = carrier.place_reach(spell)
	if placed > 0.0 and not places:
		# The first that places is the cast's placing.
		places = true
		place_reach = placed
		place_falls = falls
		creep_reach = maxf(spell.homing_range, 0.0)
		place_walls = carrier.blocks_shots()
	if carrier.blocks_shots() or (shield and carrier.shield_on_touch()):
		blocks = true
	# Totem: it plants a body of its own that casts the rest for TOTEM_SECONDS.
	if spell.has_trait(CarrierTraits.MINION) or spell.behaviour(ModifierBase.Behaviour.TOTEM) > 0.0:
		spawns = true
	if spell.behaviour(ModifierBase.Behaviour.TOTEM) > 0.0:
		lasts = maxf(lasts, SpellLimits.TOTEM_SECONDS)
	if spell.has_trait(CarrierTraits.GATE):
		opens = true
	if spell.has_trait(CarrierTraits.WELL):
		pulls = true
		pull_reach = maxf(pull_reach, spell.pull_reach)
	if spell.behaviour(ModifierBase.Behaviour.HOLD) > 0.0:
		sustained = true
	# A line that circles its caster (Orbit) goes on by itself: nothing to hold on a target.
	if carrier.ai_holds() and not circles:
		repeats_held = true
	var ring: bool = spell.has_trait(CarrierTraits.WAVE) or falls or circles or ways > 1 or spell.spread >= 360.0 or carrier.payload_outward()
	if ring:
		area = true
	# How near a cast that is not aimed must be: a ring's flight, an orbit's circle, a melee arc.
	var near: float = 0.0
	if circles:
		# Its circle is where it goes, whatever it would have flown or been placed.
		near = carried
	elif spell_reach <= 0.0:
		if ring and spell.speed > 0.0:
			near = spell.speed * spell.lifetime
		near = maxf(near, spell.radius)
		near = maxf(near, spell.ray_length)
		near = maxf(near, carried)
		if spell.homing_range > 0.0 and carrier.landing_strike(spell) > 0.0:
			# A homing jump lands on a target anywhere in its homing reach, whatever its own length.
			near = spell.homing_range
		near = maxf(near, maxf(carrier.steered_reach(spell), sky_reach))
	close_reach = maxf(close_reach, near if spell_reach <= 0.0 else spell_reach)
	var hit: HitProfile = spell.hit
	var shots: float = float(maxi(spell.shots, 1) * ways)
	if hit != null:
		if hit.heal > 0:
			# A heal does nothing else (owner 2026-11-12): no damage, and its infusions' statuses never land.
			heals = true
		else:
			if spell.has_trait(CarrierTraits.HIT) and not covers:
				damage += hit.damage * shots * repeats
			if hit.status_id != &"":
				status = true
			if hit.turns_into != null:
				turns = true
