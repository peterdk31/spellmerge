class_name CarrierBlackHole
extends Carrier
## A black hole (`&"black_hole"`; docs/milestones/black-hole-carrier.md, approved by the owner on
## 2026-12-03): a dark core, a still shot of the projectile manager, so its life, Hold, Split, Orbit,
## homing's creep, its triggers and its end are the shots' own.
##
## - **H1, it is born at its origin, then grows and drifts.** It opens where it is cast from (the
##   staff's tip, the point a payload or a Penta copy fires from), a point `grow_from` of its full size,
##   and is born there for `birth_time`: still, its pull as small as it is. Then it drifts on along its
##   aim at its `speed` and grows to its full core and pull over `grow_time` (the owner, 2026-12-03: "A
##   black hole should always start at the origin point, not ahead. And then it grows a bit while
##   flying forward."; "So it starts as a rotating point sucking in motes in a spiral and then it grows
##   and flies forward."). It stops just short of a wall and stays open there.
## - **H2, it pulls foes.** Every step it lives it sends `Events.well_pulled`: every foe of its
##   caster's team within its `pull_reach` is pulled toward its middle at its `pull_strength` at the
##   core, falling in a straight line to `SpellLimits.HOLE_EDGE_SHARE` of it at the reach (Combat's
##   `pull_well`, divided by mass, the stronger pull at a body winning). Teammates, its caster and
##   props are never pulled.
## - **H3, it crushes what is in its core.** Its shot hits every body touching its `radius`, any team,
##   its caster too, again every `SpellLimits.POOL_TICK` (it forgets what it touched, as a pool does);
##   its hits never spend it.
## - **H6, it collapses.** When its shot ends (its life out, a held one let go) every body within half
##   its pull reach is struck with `SpellLimits.HOLE_COLLAPSE` times its damage and thrown outward
##   with its knockback; its blast and `on expire` are its shot's, at its middle.
##
## Bigger widens its core and pull together (`CompiledSpell.pull_reach`, `scale_size`); Growth widens
## them over its life (its pull reach follows its shot's radius). Shots pass it by for now (BH2 bends
## and eats them).
##
## Its rows (state, H7): each live hole's slot and its shot's birth, whose and which card it is, the
## time to its next crush, where its middle was and how much it had grown at its last step (for its
## collapse once its shot is gone), the way it drifts, its age and how far open it is (its share of
## its full size, `grow_from` to 1), in the order they were cast. A row
## whose slot ended, or holds another shot, collapses at its next step; one ended quietly (a revoked
## build, its caster gone, `clear`) is dropped with no collapse.

## How far short of a wall a drifting hole stops (pixels): a shot in a wall ends.
const WALL_GAP: float = 2.0

var _bh_slot: PackedInt32Array = PackedInt32Array()
var _bh_seq: PackedInt64Array = PackedInt64Array()
var _bh_actor: PackedInt32Array = PackedInt32Array()
var _bh_tag: PackedInt32Array = PackedInt32Array()
var _bh_clock: PackedFloat32Array = PackedFloat32Array()
var _bh_at: PackedVector2Array = PackedVector2Array()
var _bh_grown: PackedFloat32Array = PackedFloat32Array()
var _bh_way: PackedVector2Array = PackedVector2Array()
var _bh_age: PackedFloat32Array = PackedFloat32Array()
var _bh_open: PackedFloat32Array = PackedFloat32Array()


func id() -> StringName:
	return &"black_hole"


## What draws its look: its shot stands still, one quad (a placeholder until its own art, BH4).
func look_drawer() -> int:
	return LOOK_STILL


## A rune's minus GUARD: it eats what falls in, it blocks nothing.
func traits() -> int:
	return CarrierTraits.OBJECT | CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.STEERABLE


## SPEED: how fast it drifts. Not REACH (it opens at its origin), not PIERCE (its hits never spend it).
func numbers() -> int:
	return CarrierNumbers.SPEED | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD


func payload_outward() -> bool:
	return true


## After the shots (the projectile manager's step), as a pool: a crush only clears what it touched,
## for the manager's next step, and a shot that ended in that step collapses here.
func step_order() -> int:
	return 6


func required_fields() -> Dictionary:
	return {
		"speed": "A black hole needs a `speed` above 0 (how fast it drifts on).",
		"grow_time": "A black hole needs a `grow_time` above 0 (how long it takes to open fully).",
		"grow_from": "A black hole needs a `grow_from` above 0 (how big it opens, a share of its full size).",
		"radius": "A black hole needs a `radius` above 0 (its core).",
		"pull_reach": "A black hole needs a `pull_reach` above 0 (where its pull begins).",
		"pull_strength": "A black hole needs a `pull_strength` above 0 (its pull at the core).",
	}


## How far it drifts in its life, and its core.
func reach_of(spell: CompiledSpell) -> float:
	return spell.speed * spell.lifetime + spell.radius


## Its core and its pull grow together.
func scale_size(spell: CompiledSpell, factor: float) -> void:
	super(spell, factor)
	spell.pull_reach *= factor


# --- Casting -----------------------------------------------------------------------------------

## One hole of the launch along `heading`: its still shot, set up as a shot (`land_shot`), joining
## the live holes.
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, heading: Vector2, n: int, count: int, source: Node, lifetime: float, chain: int, prev: int) -> int:
	var slot: int = spawn_row(spell, tag, actor, origin, direction, heading, n, count, lifetime)
	if slot < 0:
		return 0
	var seq: int = kit.projectiles.get_seq_of(slot)
	var made: int = kit.land_shot(slot, spell, tag, source, chain, prev)
	if made <= 0 or not kit.projectiles.is_alive(slot) or kit.projectiles.get_seq_of(slot) != seq:
		return made
	var lies: Vector2 = kit.projectiles.get_position_of(slot)
	_bh_slot.append(slot)
	_bh_seq.append(seq)
	_bh_actor.append(actor)
	_bh_tag.append(tag)
	_bh_clock.append(SpellLimits.POOL_TICK)
	_bh_at.append(lies)
	_bh_grown.append(_open_of(spell))
	_bh_way.append(heading)
	_bh_age.append(0.0)
	_bh_open.append(_open_of(spell))
	if kit.events != null:
		kit.set_cue_tag(tag)
		kit.events.carrier_shown.emit(actor, spell.carrier_card_id, lies, heading, spell.radius, spell.tint, spell.look)
		kit.set_cue_tag(0)
	return made


## A still shot at `origin` (it opens where it is cast from), `grow_from` of its full size, never
## spent by a hit. As any shot, it spares the body it was cast from until it has left it
## (`ProjectileManager.exclude`): it opens at its caster's staff tip and drifts away.
func spawn_row(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, _direction: Vector2, heading: Vector2, _n: int, _count: int, lifetime: float) -> int:
	var at: Vector2 = kit.on_floor(spell, origin)
	var slot: int = kit.projectiles.spawn(actor, at, Vector2.ZERO, lifetime, spell.radius * _open_of(spell), SpellRuntime.HITS, SpellRuntime.PIERCE_ALL, tag, SpellRuntime.ProjectilesScript.MOTION_STILL)
	if slot >= 0:
		kit.projectiles.set_facing(slot, heading)
	return slot


# --- Its life ----------------------------------------------------------------------------------

## Every live hole opens further, drifts on (`_drift`), pulls (`well_pulled`) and its crush clock runs
## on by `delta`; one whose shot is gone collapses and is dropped. In the order they were cast.
func step(delta: float) -> void:
	var i: int = 0
	while i < _bh_slot.size():
		var slot: int = _bh_slot[i]
		if not kit.projectiles.is_alive(slot) or kit.projectiles.get_seq_of(slot) != _bh_seq[i]:
			_collapse(i)
			_drop(i)
			continue
		var spell: CompiledSpell = kit.spell_of(_bh_tag[i])
		if spell == null:
			_drop(i)
			continue
		_open_up(i, slot, spell, delta)
		_drift(i, slot, spell, delta)
		var at: Vector2 = kit.projectiles.get_position_of(slot)
		_bh_at[i] = at
		if spell.radius > 0.0:
			_bh_grown[i] = kit.projectiles.get_radius_of(slot) / spell.radius
		var reach: float = spell.pull_reach * _bh_grown[i]
		if kit.events != null and reach > 0.0 and spell.pull_strength > 0.0:
			kit.events.well_pulled.emit(_bh_actor[i], at, reach, spell.pull_strength, spell.pull_strength * SpellLimits.HOLE_EDGE_SHARE, _bh_tag[i])
		_bh_clock[i] -= delta
		if _bh_clock[i] <= 0.0:
			_bh_clock[i] += SpellLimits.POOL_TICK
			kit.projectiles.forget_hits(slot)
		i += 1


## How far open a hole of `spell` is as it opens: `grow_from` of its full size (1 for none).
static func _open_of(spell: CompiledSpell) -> float:
	return clampf(spell.grow_from, 0.01, 1.0) if spell.grow_from > 0.0 else 1.0


## True while row `i`'s hole of `spell` is being born: still and small where it opened.
func _being_born(i: int, spell: CompiledSpell) -> bool:
	return _bh_age[i] < spell.birth_time


## Row `i`'s hole, in `slot`, ages by `delta` and, once born (`birth_time`), opens on in a straight line
## from `grow_from` to its full size over `grow_time`: its radius is scaled by the share it opened by,
## on top of whatever else grows it (Growth), which keeps its own part.
func _open_up(i: int, slot: int, spell: CompiledSpell, delta: float) -> void:
	_bh_age[i] += delta
	var was: float = _bh_open[i]
	if was >= 1.0 or _being_born(i, spell):
		return
	var from: float = _open_of(spell)
	var now: float = 1.0
	if spell.grow_time > 0.0:
		now = minf(from + (1.0 - from) * (_bh_age[i] - maxf(spell.birth_time, 0.0)) / spell.grow_time, 1.0)
	_bh_open[i] = now
	kit.projectiles.set_radius(slot, kit.projectiles.get_radius_of(slot) / was * now)


## Row `i`'s hole, in `slot`, drifts on along its way at `spell.speed` for `delta` (a move of the
## manager's next step, `move_shot`), unless that would bring its middle within WALL_GAP of a wall:
## then it stays where it is; nor while it is being born. A hole that circles its caster (Orbit) does
## not drift.
func _drift(i: int, slot: int, spell: CompiledSpell, delta: float) -> void:
	var step: Vector2 = _bh_way[i] * spell.speed * delta
	if step == Vector2.ZERO or _being_born(i, spell):
		return
	var at: Vector2 = kit.projectiles.get_position_of(slot)
	var ahead: Vector2 = at + step + _bh_way[i] * WALL_GAP
	if not kit.projectiles.grid().clip_to_walls(at, ahead).is_equal_approx(ahead):
		return
	kit.projectiles.move_shot(slot, step, delta)


## Row `i`'s hole collapses where it last was at its last step (H6: a still shot's place; one that
## creeps or grows is a step behind, as a pool's last touch is): its end cue, and a strike of every body within
## half its pull reach with HOLE_COLLAPSE times what it hits with, thrown outward with its knockback.
func _collapse(i: int) -> void:
	var tag: int = _bh_tag[i]
	var spell: CompiledSpell = kit.spell_of(tag)
	if spell == null:
		return
	var actor: int = _bh_actor[i]
	var at: Vector2 = _bh_at[i]
	var reach: float = spell.pull_reach * _bh_grown[i] * SpellLimits.HOLE_COLLAPSE_REACH
	if kit.events != null:
		kit.set_cue_tag(tag)
		kit.events.carrier_ended.emit(actor, spell.carrier_card_id, at, Vector2.RIGHT, reach, spell.tint, spell.look)
		kit.set_cue_tag(0)
	if reach <= 0.0:
		return
	var base: HitProfile = spell.echo_hit if kit.is_echo(spell) and spell.echo_hit != null else spell.hit
	kit.strike_round(spell, tag, actor, at, Vector2.RIGHT, reach, base.scaled(SpellLimits.HOLE_COLLAPSE, 1.0))


## Takes row `i` off, keeping the others in the order they were cast.
func _drop(i: int) -> void:
	_bh_slot.remove_at(i)
	_bh_seq.remove_at(i)
	_bh_actor.remove_at(i)
	_bh_tag.remove_at(i)
	_bh_clock.remove_at(i)
	_bh_at.remove_at(i)
	_bh_grown.remove_at(i)
	_bh_way.remove_at(i)
	_bh_age.remove_at(i)
	_bh_open.remove_at(i)


## Its holes of `tag` end quietly (a revoked build): no collapse.
func end_of(tag: int) -> void:
	var i: int = _bh_slot.size() - 1
	while i >= 0:
		if _bh_tag[i] == tag:
			_drop(i)
		i -= 1


## Its holes of `actor` end quietly (its caster closed).
func end_actor(actor: int) -> void:
	var i: int = _bh_slot.size() - 1
	while i >= 0:
		if _bh_actor[i] == actor:
			_drop(i)
		i -= 1


## Every hole gone at once (`Spells.clear`): their shots go with the manager's.
func clear() -> void:
	_bh_slot.resize(0)
	_bh_seq.resize(0)
	_bh_actor.resize(0)
	_bh_tag.resize(0)
	_bh_clock.resize(0)
	_bh_at.resize(0)
	_bh_grown.resize(0)
	_bh_way.resize(0)
	_bh_age.resize(0)
	_bh_open.resize(0)


# --- For tests ---------------------------------------------------------------------------------

static func of(spells: SpellRuntime) -> CarrierBlackHole:
	return spells.carrier(&"black_hole") as CarrierBlackHole


## How many holes are open now.
func hole_count() -> int:
	return _bh_slot.size()


## The slot of open hole `i` (in the order they were cast).
func hole_slot(i: int) -> int:
	return _bh_slot[i]
