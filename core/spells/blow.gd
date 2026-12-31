class_name Blow
extends RefCounted
## What four cards do on a melee weapon (`CarrierTraits.BLOW`: a sweep, a rake, a flail's whirl, a crack,
## a thrust, a slam, a chakram's throw; docs/CARRIERS.md, "A blow goes on"). Nothing of a blow flies, so
## the blow itself is turned, or goes on from the bodies it struck:
##
## - Homing (`aimed`, `leaned`): it turns toward the nearest foe as it leaves; a whirl, which has no aim to
##   turn, leans its whole ring out toward that foe.
## - Pierce (`_pass`): it goes through each body it struck and on to the one right behind.
## - Chain (`_jump`): it jumps from the last body it struck to the nearest other foe, again and again.
## - Bounce (`_fly`): it flies straight on past the last body it struck and comes back off walls, until it
##   meets a body: the same one again, maybe.
##
## So Chain aims and needs another foe near; Bounce aims at nobody and needs a wall or a body in its way.
## A weapon says when a blow is over (`goes_on`) and nothing else. A chakram's ring flies: its chain is its
## own. Nothing here keeps state. Wizards only: these cards do nothing on a foe's weapon (`Carrier.only_as_blow`).


## The nearest foe a blow turns toward stands within its reach and this many pixels more.
const LOOK: float = 32.0
## It turns this many times as far as a beam bends (`CompiledSpell.homing_angle`): a beam goes on
## bending from body to body, a blow turns once.
const TURN: float = 2.0
## A whirl's ring leans out by at most this share of its reach.
const LEAN: float = 0.5
## Pierce reaches this far past the middle of a body it goes through, and this wide either side.
const PASS_REACH: float = 56.0
const PASS_HALF: float = 10.0
## Bounce flies this far, and as far again for each wall it may turn at; this wide either side.
const FLY_REACH: float = 96.0
const FLY_HALF: float = 6.0


## True when one of `spell`'s cards sends a blow of `carrier` on from the bodies it struck.
static func has_more(spell: CompiledSpell, carrier: Carrier) -> bool:
	return spell != null and (_passes(spell, carrier) > 0 or _jumps(spell, carrier) > 0 or spell.behaviour(ModifierBase.Behaviour.BOUNCE) > 0.0)


## How many bodies behind each one it struck a blow goes on to; how many times it jumps.
static func _passes(spell: CompiledSpell, carrier: Carrier) -> int:
	return maxi(spell.pierce, 0) if carrier.uses(CarrierNumbers.PASSES) else 0


static func _jumps(spell: CompiledSpell, carrier: Carrier) -> int:
	return 0 if carrier.has(CarrierTraits.FLIES) else maxi(spell.chain_jumps, 0)


## The hand a blow of `actor` leaves from, cast from `origin`: its body's, or `origin` where no body casts it.
static func _hand(kit: CarrierKit, actor: int, origin: Vector2) -> Vector2:
	var body: int = kit.caster_body(actor)
	return kit.aim_pivot(body) if body >= 0 and body < SpellRuntime.ACTORS and kit.aim_pivot(body).is_finite() else origin


## The aim `direction` of a launch of `spell` turned toward the nearest foe of `actor` in its reach (and LOOK
## more), with no wall between; as it is without Homing, for a whirl, or with no such foe it can turn to.
static func aimed(kit: CarrierKit, carrier: Carrier, spell: CompiledSpell, actor: int, origin: Vector2, direction: Vector2, source: Node) -> Vector2:
	if spell.homing_range <= 0.0 or carrier.whirls(spell) or kit.projectiles == null or not direction.is_finite() or direction.is_zero_approx():
		return direction
	var most: float = minf(deg_to_rad(spell.homing_angle) * TURN, PI)
	var hand: Vector2 = _hand(kit, actor, origin)
	var found: int = kit.projectiles.sweep(actor, hand, direction, 1, -most, most, carrier.reach_of(spell) + LOOK, SpellRuntime.LOW_HITS, source, true, 0.0, false)
	var best: float = INF
	var way: Vector2 = Vector2.ZERO
	for i in found:
		var node: Node = kit.projectiles.sweep_nodes[i]
		if not _is_foe(kit, actor, node):
			continue
		var to: Vector2 = kit.projectiles.target_centre(node) - hand
		if to.is_finite() and to.length() < best:
			best = to.length()
			way = to
	return direction if way.is_zero_approx() else DMath.rotated(direction, clampf(DMath.angle_to(direction, way), -most, most))


## How far, and which way, the whole ring of a whirl of `spell` leans from the hand at `hand` toward the
## nearest foe of `actor`; ZERO without Homing or with none near.
static func leaned(kit: CarrierKit, carrier: Carrier, spell: CompiledSpell, actor: int, hand: Vector2) -> Vector2:
	if spell.homing_range <= 0.0 or not carrier.whirls(spell) or kit.projectiles == null:
		return Vector2.ZERO
	var most: float = carrier.reach_of(spell) * LEAN
	if kit.chain_target(actor, hand, null, 0, carrier.reach_of(spell) + most + LOOK) == null:
		return Vector2.ZERO
	return (kit.chain_point() - hand).limit_length(most)


## Whether `node` is an actor's body on another team than `actor`'s.
static func _is_foe(kit: CarrierKit, actor: int, node: Node) -> bool:
	var owner: int = kit.projectiles.target_owner_of(node)
	return owner >= 0 and owner < SpellRuntime.ACTORS and SpellRuntime.ActorsScript.is_foe(kit.team(actor), kit.team(owner))


## A blow of `spell` (cast as `tag` by `actor`, from the hand at `hand`) is over, having struck the bodies
## of `struck`, in that order, with `hit` (null: its spell's own): its cards send it on from them, each new
## body a hit as the blow's own were (its `on hit`, its elements). `source` is the body it is cast from,
## which it spares. Its hits throw with the push of the carrier's blast (a whip's pull would fling them).
static func goes_on(kit: CarrierKit, carrier: Carrier, spell: CompiledSpell, tag: int, actor: int, hand: Vector2, struck: Array, hit: HitProfile, source: Node) -> void:
	if struck.is_empty() or not has_more(spell, carrier):
		return
	# Its own copies: what a hit sets off may strike with the lists it was handed.
	var bodies: Array = struck.duplicate()
	var with: HitProfile = _pushing(carrier, spell, hit)
	var spare: Node = kit.spared(spell, source if is_instance_valid(source) else null)
	if _passes(spell, carrier) > 0:
		_pass(kit, spell, tag, actor, hand, bodies, _passes(spell, carrier), with, spare)
	var at: int = bodies.size() - 1
	while at >= 0 and not _place(kit, bodies[at]).is_finite():
		at -= 1
	if at < 0:
		return
	var last: Node2D = bodies[at] as Node2D
	var from: Vector2 = _place(kit, last)
	var way: Vector2 = hand.direction_to(from) if not hand.is_equal_approx(from) else Vector2.RIGHT
	var before: int = 0
	for n in _jumps(spell, carrier):
		if not kit.is_spell_of(spell, tag):
			return
		var next: Node2D = kit.chain_target(actor, from, last if is_instance_valid(last) else null, before)
		if next == null:
			break
		var goal: Vector2 = kit.chain_point()
		var reached: Vector2 = _stopped(kit, spell, tag, actor, from, goal, with)
		_streak(kit, spell, tag, actor, from, reached)
		if not reached.is_equal_approx(goal):
			break
		before = kit.key_of(last) if is_instance_valid(last) else 0
		way = from.direction_to(goal)
		_strike(kit, spell, tag, actor, next, from, goal, with)
		last = next
		from = goal
	if kit.is_spell_of(spell, tag) and spell.behaviour(ModifierBase.Behaviour.BOUNCE) > 0.0:
		_fly(kit, spell, tag, actor, from, way, last, with, spare)


## Pierce: from each of `bodies`, outward from `hand`, on to the nearest `count` bodies behind it that the
## blow has not struck yet: each body once a blow.
static func _pass(kit: CarrierKit, spell: CompiledSpell, tag: int, actor: int, hand: Vector2, bodies: Array, count: int, hit: HitProfile, spare: Node) -> void:
	var passed: Array = bodies.duplicate()
	for body: Variant in bodies:
		var from: Vector2 = _place(kit, body)
		if not from.is_finite() or from.is_equal_approx(hand):
			continue
		var way: Vector2 = hand.direction_to(from)
		var half: float = DMath.atan2(PASS_HALF, PASS_REACH)
		var found: int = kit.projectiles.sweep(actor, from, way, 1, -half, half, PASS_REACH, SpellRuntime.LOW_HITS, spare, true, 0.0, false)
		var behind: Array[Node2D] = []
		var along: PackedFloat32Array = PackedFloat32Array()
		for i in found:
			var node: Node2D = kit.projectiles.sweep_nodes[i] as Node2D
			var far: float = (kit.projectiles.target_centre(node) - from).dot(way)
			if passed.has(node) or far <= 0.0:
				continue
			var k: int = along.size()
			while k > 0 and along[k - 1] > far:
				k -= 1
			behind.insert(k, node)
			along.insert(k, far)
		for k in mini(count, behind.size()):
			if not kit.is_spell_of(spell, tag):
				return
			var goal: Vector2 = _place(kit, behind[k])
			if not goal.is_finite():
				continue
			passed.append(behind[k])
			var reached: Vector2 = _stopped(kit, spell, tag, actor, from, goal, hit)
			_streak(kit, spell, tag, actor, from, reached)
			if not reached.is_equal_approx(goal):
				break
			_strike(kit, spell, tag, actor, behind[k], from, goal, hit)


## Bounce: from the body `last` at `from` straight on along `way`, turning at walls as a beam does, until
## it meets a body (one more for each pierce). It starts past the body it leaves, or, with a wall right
## behind that, at the wall, so it comes straight back. Once it has turned at a wall it may hit its caster,
## as anything that bounces does.
static func _fly(kit: CarrierKit, spell: CompiledSpell, tag: int, actor: int, from: Vector2, way: Vector2, last: Node2D, hit: HitProfile, spare: Node) -> void:
	var past: float = 2.0
	if is_instance_valid(last):
		past += HitShape.reach_toward(kit.projectiles.target_half(last), kit.projectiles.target_round(last), way) + FLY_HALF
	var start: Vector2 = kit.projectiles.grid().clip_to_walls(from, from + way * past)
	var bounces: int = kit.bounces(spell)
	kit.ray_begin(tag, way, 0, 0, hit, -1)
	var got: float = kit.projectiles.ray(actor, start, way, FLY_REACH * float(1 + bounces), maxi(spell.pierce, 0), SpellRuntime.HITS, tag, FLY_HALF, spare, bounces)
	var path: PackedVector2Array = kit.projectiles.ray_path.slice(0, kit.projectiles.ray_path_count)
	kit.ray_end()
	if got <= 0.0:
		return
	if path.size() < 2:
		path = PackedVector2Array([start, start + way * got])
	path[0] = from
	for n in path.size() - 1:
		_streak(kit, spell, tag, actor, path[n], path[n + 1])


## One body struck by a blow that went on from `from` to it at `goal`.
static func _strike(kit: CarrierKit, spell: CompiledSpell, tag: int, actor: int, body: Node2D, from: Vector2, goal: Vector2, hit: HitProfile) -> void:
	if not is_instance_valid(body):
		return
	var way: Vector2 = from.direction_to(goal)
	var edge: float = minf(HitShape.reach_toward(kit.projectiles.target_half(body), kit.projectiles.target_round(body), way), from.distance_to(goal))
	kit.strike_bodies(spell, tag, actor, [body] as Array[Node], PackedVector2Array([goal - way * edge]), PackedVector2Array([way]), 1, [], from, 0, 0, hit)


## How far a blow going on from `from` to `goal` gets: there, or short of it at a wall or a front held up at it.
static func _stopped(kit: CarrierKit, spell: CompiledSpell, tag: int, actor: int, from: Vector2, goal: Vector2, hit: HitProfile) -> Vector2:
	var reached: Vector2 = kit.projectiles.grid().clip_to_walls(from, goal)
	if kit.fronts_up():
		var front: Vector2 = kit.front_stop(actor, from, reached, maxf(spell.radius, 1.0), tag, hit)
		if front.is_finite():
			return front
	return reached


## Where `body` stands, its hit shape's middle; INF for one that is gone.
static func _place(kit: CarrierKit, body: Variant) -> Vector2:
	if not is_instance_valid(body) or not body is Node2D:
		return Vector2.INF
	var centre: Vector2 = kit.projectiles.target_centre(body as Node2D)
	# One that just died is no target any more, and the blow still goes on from it.
	return centre if centre.is_finite() else kit.projectiles.place_of(body as Node2D)


## The way a blow went on, seen: a streak of its spell's light, as a ray's jump.
static func _streak(kit: CarrierKit, spell: CompiledSpell, tag: int, actor: int, from: Vector2, to: Vector2) -> void:
	if kit.events == null or from.is_equal_approx(to):
		return
	kit.set_cue_tag(tag)
	kit.events.carrier_shown.emit(actor, SpellRuntime.RAY_CARD, from, from.direction_to(to), from.distance_to(to), spell.tint, spell.look)
	kit.set_cue_tag(0)


## What a blow hits with once it goes on: `hit` (null: `spell`'s own) with the push of `carrier`'s blast.
static func _pushing(carrier: Carrier, spell: CompiledSpell, hit: HitProfile) -> HitProfile:
	var base: HitProfile = hit if hit != null else spell.hit
	if base == null or carrier.blast_knockback(spell, base) == base.knockback:
		return hit
	var made: HitProfile = base.copy()
	made.knockback = carrier.blast_knockback(spell, base)
	return made
