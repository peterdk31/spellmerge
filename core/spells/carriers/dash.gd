class_name CarrierDash
extends CarrierMove
## Moves its caster `ray_length` along the move direction, striking every body it passes once
## (`&"dash"`). Homing turns it as it goes; its shield guards what it moves. Its speed over the move
## is its cards' curve (`MoveCurve`, `move_curve`), its pass is as wide as what it moves
## (`_pass_reach`), and it ends where its mover stops (`on_move_end`: a head-on wall, boss plan OB10).


## A dash under way (rules R4c, `_start_pass`): it strikes every body its mover passes, once each.
class MovePass:
	extends RefCounted
	## State as who they point at: other bodies, never entered (core/sim/README.md).
	const REFS: Array[StringName] = [&"struck"]
	var tag: int = 0
	var spell: CompiledSpell = null
	var actor: int = 0
	## The body it moves (the card's actor's own, or one that fired its payload: a totem), or -1 for
	## a shot: the shot it moves and that shot's seq.
	var body: int = -1
	var shot: int = -1
	## Who cast it (`CarrierKit.caster`, with the shot's birth): its strikes hit as that cast.
	var caster: int = SpellRuntime.CASTER_BODY
	var caster_seq: int = 0
	var seq: int = 0
	## Where the mover was at the last step (where it started, before the first), and the seconds left.
	var last: Vector2 = Vector2.INF
	var left: float = 0.0
	## The way it faces: its own way as it set off, then the way its mover goes while that keeps
	## ahead of it (a homing dash turns), never the way something else moves its mover (a shove, a
	## carry, a slide along a wall). Its front half strikes (`_pass_step`).
	var way: Vector2 = Vector2.RIGHT
	## How far round its mover's way it strikes (`_pass_reach`, at its start).
	var reach: float = SpellLimits.PASS_REACH
	## The chain jumps its hits carry, the body before them, and what it hits with when not its
	## spell's own `hit` (an echo's), as a swing's.
	var chain: int = 0
	var prev: int = 0
	var hit: HitProfile = null
	var struck: Array[Node] = []
## A pass turns its front to the way its mover went in a step only when it went this far (pixels).
const FACES_LEAST: float = 1.0

## Per actor, the homing of its body's last dash, made as it is first asked for (null: never yet); the body
## steers with it (`move_homing`).
var _dash_homing: Array[Homing] = []
## Per actor, the speed curve of its body's last dash (`MoveCurve`; `move_curve`).
var _dash_curve: PackedVector3Array = PackedVector3Array()
## The homing of a dash that does not home (`move_homing` for an actor out of range).
var _no_homing: Homing = Homing.new()
## The dashes under way (`_start_pass`), and spare records for the next ones.
var _passes: Array[MovePass] = []
var _passes_free: Array[MovePass] = []


func id() -> StringName:
	return &"dash"



## The dash of the runtime `spells` (its bound `dash` carrier, `Spells.carrier`), for what reads
## its own getters (the looks, `ai`, the actor's mover, the tests).
static func of(spells: SpellRuntime) -> CarrierDash:
	return spells.carrier(&"dash") as CarrierDash


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.STEERABLE | CarrierTraits.MOVEMENT | CarrierTraits.TRAVEL | CarrierTraits.GUARD | CarrierTraits.ATTACHED


func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SPEED


func holds_staff() -> bool:
	return true


func step_order() -> int:
	return 1


func bind(runtime_kit: CarrierKit, staff_poses: StaffPoses) -> void:
	super(runtime_kit, staff_poses)
	_dash_homing.resize(SpellRuntime.ACTORS)
	_dash_curve.resize(SpellRuntime.ACTORS)
	_dash_curve.fill(MoveCurve.NONE)


## Every dash under way ends quietly (`Spells.clear`).
func clear() -> void:
	for dash in _passes:
		dash.spell = null
		dash.hit = null
		dash.struck.clear()
		_passes_free.append(dash)
	_passes.clear()


## `actor`'s dashes strike nothing more and end at their next step (`Spells.clear_air`).
func clear_actor(actor: int) -> void:
	super(actor)
	for dash in _passes:
		if dash.actor == actor:
			dash.left = 0.0


func _move_seconds(spell: CompiledSpell) -> float:
	return CasterMoves.move_seconds(spell.ray_length, spell.speed, spell.lifetime)


## The body dashes: it may home with `move_homing`, and other moves add to it, and it strikes
## every body it passes (`_start_pass`). Its look is its card's cues: `dash_start` (at
## `carrier_shown`) gives off its streaks and cards where it really goes until it lands (a `stream`
## part, gameplay/feel), `dash_land` where it lands (`carrier_ended`).
func _move_body(spell: CompiledSpell, tag: int, actor: int, body: int, origin: Vector2, way: Vector2, offset: Vector2, seconds: float, chain: int, prev: int) -> void:
	move_homing(body).start(spell, hash(Vector2i(actor, tag)))
	# Screened once here, so the body's mover takes a curve only as `move_shot` takes one.
	var curve: Vector3 = MoveCurve.of(spell)
	_dash_curve[body] = curve if MoveCurve.shapes(curve) else MoveCurve.NONE
	kit.events.caster_move_requested.emit(body, &"dash", offset, seconds, tag)
	var reach: float = origin.distance_to(kit.projectiles.grid().clip_to_walls(origin, origin + offset))
	kit.set_cue_tag(tag)
	kit.events.carrier_shown.emit(actor, &"dash", origin, way, reach, spell.tint, spell.look)
	kit.set_cue_tag(0)
	_start_pass(spell, tag, actor, body, -1, way, seconds, chain, prev)
	kit.live_join(spell, tag, SpellRuntime.LC_ACTOR, body, 0, false, seconds, origin, way)


func _moved_shot(spell: CompiledSpell, tag: int, actor: int, shot: int, way: Vector2, seconds: float, chain: int, prev: int) -> void:
	_start_pass(spell, tag, actor, -1, shot, way, seconds, chain, prev)


## A dash under way (rules R4c): for its `seconds` (and SpellLimits.PASS_GRACE more, as its mover
## is moved and told a step later) it strikes every body its mover passes, once each, with its hit
## (`_pass_step`): the body of `body` (its anchor) or the shot it moves (`body` -1). A new dash of
## the same body or shot ends the one before (its mover replaces the move). Its echo hits as an echo.
func _start_pass(spell: CompiledSpell, tag: int, actor: int, body: int, shot: int, way: Vector2, seconds: float, chain: int, prev: int) -> void:
	for other in _passes:
		if other.body == body and other.shot == shot:
			other.left = 0.0
	if _passes_free.is_empty():
		_passes_free.append(MovePass.new())
	var dash: MovePass = _passes_free.pop_back()
	dash.tag = tag
	dash.spell = spell
	dash.actor = actor
	dash.caster = kit.caster()
	dash.caster_seq = kit.caster_seq()
	dash.body = body
	dash.shot = shot
	dash.seq = kit.projectiles.get_seq_of(shot) if shot >= 0 else 0
	dash.last = kit.projectiles.get_anchor(body) if shot < 0 else kit.projectiles.get_position_of(shot)
	dash.left = seconds + SpellLimits.PASS_GRACE
	dash.reach = _pass_reach(spell, body, shot)
	dash.way = way if way.is_finite() and not way.is_zero_approx() else Vector2.RIGHT
	dash.chain = chain
	dash.prev = prev
	dash.hit = spell.echo_hit if kit.is_echo(spell) else null
	dash.struck.clear()
	_passes.append(dash)
	kit.shot_started(tag)


## Runs the dashes under way on by `delta` (`Spells.step`): each strikes what its mover passed since the last step
## (and deflects the shots it passed, with `deflect`), then ends when its time is up, its mover is
## gone or its build is forgotten.
func step(delta: float) -> void:
	var i: int = 0
	while i < _passes.size():
		var dash: MovePass = _passes[i]
		if kit.stands(dash.body) if dash.shot < 0 else kit.shot_stands(dash.shot):
			i += 1
			continue
		var at: Vector2 = Vector2.INF
		if dash.shot < 0:
			at = kit.projectiles.get_anchor(dash.body)
		elif kit.projectiles.is_alive(dash.shot) and kit.projectiles.get_seq_of(dash.shot) == dash.seq:
			at = kit.projectiles.get_position_of(dash.shot)
		if dash.left > 0.0 and at.is_finite() and kit.is_spell_of(dash.spell, dash.tag):
			kit.cast_as(dash.caster, dash.caster_seq)
			_pass_step(dash, dash.last if dash.last.is_finite() else at, at)
			kit.cast_done()
			dash.last = at
			dash.left -= delta
		else:
			dash.left = 0.0
		if dash.left > 0.0:
			i += 1
			continue
		_passes.remove_at(i)
		var tag: int = dash.tag
		# Its move is over: what it carried is let go (Plow, boss plan OB11).
		kit.plow().let_go(tag, dash.body, dash.shot)
		dash.spell = null
		dash.hit = null
		dash.struck.clear()
		_passes_free.append(dash)
		kit.shot_ended(tag)


## How far round its mover's way a dash of `spell` strikes (boss plan OB10: a move's pass is as wide
## as its body): a body's hurt shape (the radius it is rounded by and the larger half of its box)
## times its size (`radius_scale`: its cards', `bigger`, and its caster's spell scale, as every
## carrier's size; the owner, 2026-12-18, in place of 2026-11-18's cards alone: "make the leftovers
## follow the size like the rest", docs/CARRIERS.md, "Size"), a shot's hit radius (its size's
## already); never under SpellLimits.PASS_REACH. A wizard's dash hardly changes, a big body's strikes
## what the body meets, and with `bigger` or a bigger body past it, as its land cue is drawn.
func _pass_reach(spell: CompiledSpell, body: int, shot: int) -> float:
	var reach: float = 0.0
	if shot >= 0:
		reach = kit.projectiles.get_radius_of(shot)
	else:
		var node: Node = kit.body_node(body)
		var half: Vector2 = kit.projectiles.target_half(node)
		reach = (kit.projectiles.target_round(node) + maxf(half.x, half.y)) * spell.radius_scale
	return maxf(reach, SpellLimits.PASS_REACH) if is_finite(reach) else SpellLimits.PASS_REACH


## A dash's telegraph is as wide as its pass (`Carrier.pass_radius`): what `body`'s dash of `spell`
## will strike, either side of its way and past its end.
func pass_radius(spell: CompiledSpell, body: int) -> float:
	return _pass_reach(spell, body, -1)


func pass_length(spell: CompiledSpell) -> float:
	return CasterMoves.move_distance(spell.ray_length, spell.speed, spell.lifetime)


## How far round its mover a body this dash's pass struck reaches, for Plow (`Carrier.carry_reach`):
## its pass's reach, for what it moves now (the cast under way is the hit's).
func carry_reach(spell: CompiledSpell, actor: int, _slot: int) -> float:
	var moved: int = CasterMoves.moved_by(kit.caster(), actor)
	if moved >= 0:
		return _pass_reach(spell, -1, moved)
	return _pass_reach(spell, SpellRuntime.body_of(moved, actor), -1)


## The dash `dash` moved from `from` to `to`: it strikes each body within its reach (`_pass_reach`) of
## that way that it has not struck yet (`Projectiles.sweep` round points its reach apart, so a
## fast dash misses nothing), and with `deflect` turns the shots within MOVE_GUARD_REACH of it.
## Only its front half strikes (the owner, 2026-11-18): a body level with its mover's middle or
## ahead of it, never one wholly behind, which its lane on the floor does not show. Each is struck
## from the mover's middle outward, as a whole circle strikes.
func _pass_step(dash: MovePass, from: Vector2, to: Vector2) -> void:
	# What the flower beds on its way lend, from here on.
	var spell: CompiledSpell = kit.beds().lent_along(dash.spell, from, to)
	dash.hit = kit.beds().hit_as(dash.spell, spell, dash.hit)
	dash.spell = spell
	var reach: float = dash.reach
	# It touches the floor all along its way (the floor's first slice).
	kit.pass_floor(spell, dash.tag, dash.actor, from, to)
	# It turns with its mover only while that goes on ahead (FACES_LEAST px or more, not back or aside).
	var went: Vector2 = to - from
	if went.length_squared() >= FACES_LEAST * FACES_LEAST and went.dot(dash.way) > 0.0:
		dash.way = went.normalized()
	var way: Vector2 = dash.way
	if spell.behaviour(ModifierBase.Behaviour.DEFLECT) > 0.0:
		kit.guard(kit.projectiles.shots_on_segment(dash.actor, from, to, SpellLimits.MOVE_GUARD_REACH), dash.actor, dash.tag, true, 0, from, to, id())
	var samples: int = maxi(ceili(from.distance_to(to) / reach), 1)
	# The body that dashes is not struck by its own pass (melee; a dashing shot is no body).
	var spare: Node = kit.spared(spell, kit.body_node(dash.body))
	for n in samples:
		var point: Vector2 = from.lerp(to, float(n + 1) / samples)
		var found: int = kit.projectiles.sweep(dash.actor, point, way, 1, -PI * 0.5, PI * 0.5, reach, SpellRuntime.LOW_HITS, spare)
		for i in found:
			# A wedge answers where it meets the body and the way it turns there: a pass strikes from
			# its middle, outward (the way to the body: its turn's way turned back).
			var turned: Vector2 = kit.projectiles.sweep_heads[i]
			kit.projectiles.sweep_heads[i] = Vector2(turned.y, -turned.x)
			kit.projectiles.sweep_points[i] = point
		if found > 0:
			kit.strike(spell, dash.tag, dash.actor, found, dash.struck, point, dash.chain, dash.prev, dash.hit)
			if dash.left <= 0.0 or dash.spell != spell:
				return


## Its pass took what the flower beds on its way lend; the last step of it is still to come.
func moved_spell(spell: CompiledSpell, tag: int, actor: int, at: Vector2, caster: int) -> CompiledSpell:
	var body: int = SpellRuntime.body_of(caster, actor)
	for dash in _passes:
		if dash.tag == tag and dash.spell != null and (dash.shot == caster if caster >= 0 else dash.shot < 0 and dash.body == body):
			return kit.beds().lent_along(dash.spell, dash.last, at)
	return spell


## A dash of the body (not a shot's) ended at `at` (`CasterMoves.end`: its way done, or a head-on
## wall stopped it, `Mover`): its pass strikes no longer than SpellLimits.PASS_GRACE more, so a dash
## stopped at a wall does not go on striking there for the rest of its time.
func on_move_end(_spell: CompiledSpell, tag: int, actor: int, _at: Vector2, _heading: Vector2) -> void:
	# The body that moved casts what its end point does (`CasterMoves.end`), so only its pass ends.
	var body: int = SpellRuntime.body_of(kit.caster(), actor)
	for dash in _passes:
		if dash.tag == tag and dash.shot < 0 and dash.body == body:
			dash.left = minf(dash.left, SpellLimits.PASS_GRACE)


## The speed curve of `actor`'s last dash (`MoveCurve`), for its body's mover; NONE for an actor out
## of range.
func move_curve(actor: int) -> Vector3:
	return _dash_curve[actor] if actor >= 0 and actor < _dash_curve.size() else MoveCurve.NONE


## The homing of `actor`'s last dash, for the wizard to turn it as it goes (`Homing.steer`); one
## that does not home when the dash does not, or `actor` is out of range. The simulation's to ask: it makes the
## first one of `actor`, which is state.
func move_homing(actor: int) -> Homing:
	if actor < 0 or actor >= _dash_homing.size():
		return _no_homing
	if _dash_homing[actor] == null:
		_dash_homing[actor] = Homing.new()
	return _dash_homing[actor]
