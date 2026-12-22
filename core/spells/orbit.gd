class_name Orbit
extends RefCounted
## Orbit, the circling modifier (owner, 2026-11-09; docs/milestones/carrier-modifiers.md Part 5): the
## next carrier circles its caster instead of going out. It changes only how the carrier moves;
## its look, size, hits, pierce, payloads and infusions are its own, and it adds no count (Split,
## Nova and the like make more). The card sets the circle's radius (`behaviour_reach`, as
## `CompiledSpell.orbit_radius`) and a slow drift (`behaviour_strength`, turns a second); the carrier
## turns by the drift plus its own speed over the radius, so a fast one goes round faster. How long it
## circles is the card's general `lifetime_base`, not orbit code.
##
## A beam has no row in the manager, so it goes round by the same model on its own (the owner,
## 2026-12-22: "it should automatically rotate around the caster"): it starts on the circle
## (`beam_start`) round its caster and points straight out from it, first the way it was cast, then
## turning at a steady rate (`sweep_of`). Its caster's aim and staff have no part in it after the cast.
##
## All of the modifier is here. The runtime calls it at the places marked "Orbit": `_land_shots`
## (every row a carrier makes is put on its circle, `circle`) and the beam's start and step
## (`centre_of`, `beam_start`, `sweep_of`); CastSense asks how far it reaches (`reach_of`), and it,
## `next_cast_reach`, the staff's animation (`StaffPoses.strike_of`) and the compiler ask `orbits_on`
## (an area, not aimed; not held by the staff; no homing range). A row is turned into a circler after
## it is spawned (`Projectiles.set_orbit`), so no carrier knows about orbit. Taking it out again is
## this file, the card folder, those calls, and `set_orbit` in the projectile manager.

##
## Every second cast of an enemy's staff may go round the other way (`StaffBase.orbit_turns_back`,
## `turns_back`; the owner's boss, docs/milestones/graveyard.md): its shots and its beams alike take
## the cast's way as they start (`way_of`). A telegraph draws a lane for each copy of a beam that
## circles (`lanes_of`, `lane_turn`), worked out as the launch does it (`SpellLaunches._cast_nova`).

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")

## The most lanes a circling beam's telegraph shows.
const LANES_MOST: int = 8
## The cards that start a spell elsewhere than at its caster's body.
const ELSEWHERE: Array[int] = [ModifierBase.Behaviour.PENTA, ModifierBase.Behaviour.SKYFALL, ModifierBase.Behaviour.TOTEM]

## Not state: the runtime's kit, set up again (core/sim/README.md).
const DERIVED: Array[StringName] = [&"_kit"]

var _kit: CarrierKit = null


func _init(kit: CarrierKit) -> void:
	_kit = kit


## True when `spell` circles on `carrier`: it has the card, and the card does something there.
static func orbits_on(spell: CompiledSpell, carrier: Carrier) -> bool:
	return spell.behaviour(ModifierBase.Behaviour.ORBIT) > 0.0 and carrier.works(ModifierBase.Behaviour.ORBIT)


## How fast a carrier of `spell` drifts round its caster on top of its own speed, in radians a
## second (0 for one that does not circle on `carrier`).
static func drift_of(spell: CompiledSpell, carrier: Carrier) -> float:
	return TAU * spell.behaviour(ModifierBase.Behaviour.ORBIT) if orbits_on(spell, carrier) else 0.0


## How far from its caster `spell` strikes as it circles on `carrier`: a shot, or what stands, as far
## as its circle and its size; a line that points out from the circle (a beam), its whole length on.
static func reach_of(spell: CompiledSpell, carrier: Carrier) -> float:
	return spell.orbit_radius + (carrier.reach_of(spell) if carrier.has(CarrierTraits.RAY) else spell.radius)


## How fast a beam of `spell` goes round its caster, in radians a second: its drift times its speed
## cards (`CompiledSpell.speed_scale`: a beam has no speed of its own for them to act on), so Faster
## turns it faster and Slow slower. 0 for one that does not circle.
func sweep_of(spell: CompiledSpell) -> float:
	return Orbit.drift_of(spell, _kit.carrier_of(spell)) * spell.speed_scale


## True when cast number `cast` (its casts before it) of `staff` goes round the other way.
static func turns_back(staff: StaffBase, cast: int) -> bool:
	return staff != null and staff.orbit_turns_back and cast % 2 == 1


## Which way what the launch tagged `tag` casts goes round: 1, or -1 when its staff's latest cast turns
## back.
func way_of(tag: int) -> float:
	return -1.0 if _kit.cast_turns_back(SpellTag.caster_of(tag), SpellTag.staff_of(tag)) else 1.0


## How many lanes tell where the copies of `spell` start when it is a ray that circles its caster's own
## body on `carrier` (Mirror's, Nova's and Split's; at most LANES_MOST), 0 for any other spell and for
## one that starts elsewhere (Penta's ring, Skyfall's spot, a totem's). Copies that start the same way
## share one. With too many, a fan shows only its middle, then what is left thins out evenly.
static func lanes_of(spell: CompiledSpell, carrier: Carrier) -> int:
	if not carrier.has(CarrierTraits.RAY) or not orbits_on(spell, carrier):
		return 0
	for elsewhere: int in ELSEWHERE:
		if spell.behaviour(elsewhere) > 0.0:
			return 0
	var ways: int = _ways_of(spell)
	return mini(ways * _fan_of(spell, ways), LANES_MOST)


## Radians off the aim lane `n` of `lanes_of(spell)` points, for a cast that is its staff's number `cast`.
static func lane_turn(spell: CompiledSpell, n: int, cast: int) -> float:
	var ways: int = _ways_of(spell)
	var fan: int = _fan_of(spell, ways)
	var copies: int = ways * fan
	@warning_ignore("integer_division")
	var copy: int = n * copies / LANES_MOST if copies > LANES_MOST else n
	# Of a fan cut to one beam its middle one, or of an even fan one of the two beside it.
	@warning_ignore("integer_division")
	var shot: int = copy % fan if fan == spell.shots else spell.shots / 2
	var novas: int = spell.nova_ways()
	var spin: float = SpellLaunches.nova_share(cast) * TAU / float(novas) if novas > 1 else 0.0
	@warning_ignore("integer_division")
	return spin + TAU * float(copy / fan) / float(ways) + SpellLaunches.fan_angle(shot, spell.shots, spell)


## How many ways round a cast of `spell` goes, evenly: its nova's, twice as many with a Mirror when that
## one's fall between them (an even nova's fall on its own).
static func _ways_of(spell: CompiledSpell) -> int:
	var ways: int = spell.nova_ways()
	return ways * 2 if spell.mirrors() and ways % 2 == 1 else ways


## How many beams of a fan of `spell` get a lane, with `ways` of them: all, or its middle.
static func _fan_of(spell: CompiledSpell, ways: int) -> int:
	return spell.shots if ways * spell.shots <= LANES_MOST or ways == 1 else 1


## The point the launch of `spell` by `actor` from `origin` circles when no body of the actor's own
## casts it: the body, shot or point that does, or, while something falls, that point on its floor line.
func centre_of(spell: CompiledSpell, actor: int, origin: Vector2) -> Vector2:
	return _kit.on_floor(spell, _kit.caster_place(actor, origin))


## Where a beam of `spell` starts that points out at `angle` from `centre`: on its circle, short of a
## wall between (a ghost one passes it).
func beam_start(spell: CompiledSpell, centre: Vector2, angle: float) -> Vector2:
	if _kit.ghost(spell):
		return centre + DMath.from_angle(angle) * spell.orbit_radius
	return _kit.ring_point(centre, spell.orbit_radius, angle)


## Puts each of the first `count` rows in `slots` (-1 for one not made) of a launch of `spell` by
## `actor` on its circle, when `spell` circles: round its caster (the actor's body, which it follows;
## for a payload the shot that cast it or the point it was cast from, `Spells._register_shots`; while
## something falls, that point on its floor line), starting the way it would have gone: its heading,
## or, for a row that does not move, the way from the centre to where it stands. A row the manager
## will not circle (no centre) goes on as it was. The card's cue is shown once, round the centre.
func circle(slots: PackedInt32Array, count: int, spell: CompiledSpell, tag: int) -> void:
	var carrier: Carrier = _kit.carrier_of(spell)
	if not Orbit.orbits_on(spell, carrier):
		return
	var first: int = -1
	for n in count:
		if slots[n] >= 0:
			first = slots[n]
			break
	if first < 0:
		return
	var projectiles: ProjectilesScript = _kit.projectiles
	var actor: int = SpellTag.caster_of(tag)
	# The actor's own body is the manager's own centre (its anchor, INF here); any other caster, where it is.
	var centre: Vector2 = Vector2.INF
	if _kit.caster_body(actor) != actor:
		centre = centre_of(spell, actor, projectiles.get_position_of(first))
	var around: Vector2 = centre if centre.is_finite() else projectiles.get_anchor(actor)
	if not around.is_finite():
		return
	var drift: float = Orbit.drift_of(spell, carrier)
	var back: float = way_of(tag)
	var circled: bool = false
	for n in count:
		var slot: int = slots[n]
		if slot < 0:
			continue
		var way: Vector2 = projectiles.get_velocity_of(slot)
		if way.is_zero_approx():
			way = projectiles.get_position_of(slot) - around
		var angle: float = DMath.angle(way) if not way.is_zero_approx() else 0.0
		circled = projectiles.set_orbit(slot, spell.orbit_radius, angle, drift, centre, back) or circled
	var cue: StringName = spell.cue_of(ModifierBase.Behaviour.ORBIT)
	if circled and cue != &"" and _kit.events != null:
		_kit.set_cue_tag(tag)
		_kit.events.cue_shown.emit(actor, cue, around, Vector2.RIGHT, spell.orbit_radius, spell.tint, spell.look)
		_kit.set_cue_tag(0)
