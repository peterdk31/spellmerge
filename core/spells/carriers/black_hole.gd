class_name CarrierBlackHole
extends Carrier
## A black hole (`&"black_hole"`; docs/milestones/black-hole-carrier.md, approved by the owner on
## 2026-12-03): a dark core, a shot of the projectile manager, still while it is born and flying from
## then on, so its life, Hold, Split, Orbit, homing, the cards that change a flight (spiral, return,
## a speed curve, bounce, linger, ghost...), portals, its triggers and its end are the shots' own.
##
## - **H1, it is born at its origin, then grows and drifts** (the owner, 2026-12-03: "black hole
##   should fly further and last longer": its card's 5 seconds at 40 pixels a second, about 180 pixels). It opens where it is cast from (the
##   staff's tip, the point a payload or a Penta copy fires from), a point `grow_from` of its full size,
##   and is born there for `birth_time`: still, its pull as small as it is. Then it flies on along its
##   aim at its `speed` (`_fly`: its still shot set flying, `set_flying`, and given the cards that change
##   a flight, `CarrierKit.travel`; it drifts steady, a card's speed curve its only curve, `speed_curve`)
##   and grows, its core and pull together (`_open_up`). As changed by the owner on
##   2026-12-04 ("A black hole can start smaller, but it can grow bigger. It seems there is a cap on
##   growth"): it opens at 15% (`grow_from`) and grows steadily over the rest of its life (its card has no
##   `grow_time`, `grown_share`), to its full size only as its life ends, and every thing it swallows (a
##   shot, a prop: SpellLimits.HOLE_MEAL_GROW of its full size; a beam feeding it as many meals as its
##   feed is worth, `beam_growth`) and every hole it merges with (H10) grows
##   it more, past its full size, with no most but the technical bound (its pull no wider than the room's
##   longer side), at most SpellLimits.HOLE_GROW_RATE a second (smooth). First built (the owner, 2026-12-03: "A
##   black hole should always start at the origin point, not ahead. And then it grows a bit while
##   flying forward."; "So it starts as a rotating point sucking in motes in a spiral and then it grows
##   and flies forward."). It halts just short of a wall and stays open there (`F_HOLE`, `halt`; a bounce
##   card bounces it first, a ghost one passes), and holds still in its freeze (H6).
## - **H2, it pulls foes.** Every step it lives it sends `Events.well_pulled`: every foe of its
##   caster's team within its `pull_reach` is pulled toward its middle at its `pull_strength` at the
##   core, falling in a straight line to `SpellLimits.HOLE_EDGE_SHARE` of it at the reach (Combat's
##   `pull_well`, divided by mass, the stronger pull at a body winning). Teammates, its caster and
##   props are never pulled. In its last suck (H6) it pulls `SpellLimits.HOLE_SUCK_PULL` times as
##   hard; in its freeze not at all.
## - **H3, it crushes what is in its core.** Its shot hits every body touching its `radius`, any team,
##   its caster too, again every `SpellLimits.POOL_TICK` (it forgets what it touched, as a pool does);
##   its hits never spend it.
## - **H4, it bends shots and eats them.** Each hole is a well of the projectile manager
##   (`open_well`), moved with it every step (its middle, its core, its reach as it grows): every
##   flying shot of any team in its reach is turned toward it by `pull_strength /
##   SpellLimits.HOLE_BEND_PER` radians a second at its middle, falling off as its pull does, and one
##   whose middle comes into its core is eaten (`wells_eaten`): it ends there with no end point
##   (`ProjectileManager.swallow`: no blast, no `on expire`, no hit). A shot born in its core (its own
##   payloads) is spared until it has left it. A hole's own shot is no well's (`F_HOLE`): holes pull one
##   another instead (H11).
## - **H6, it implodes, then bursts** (the owner, 2026-12-03: "it needs a crazier ending"; "implode then
##   burst"). In the last `SpellLimits.HOLE_SUCK` seconds before its freeze it sucks: its pull and its
##   bend of shots are `SpellLimits.HOLE_SUCK_PULL` times as strong. In its last
##   `SpellLimits.HOLE_FREEZE` seconds it is frozen: it holds still and pulls and swallows nothing
##   (it still eats and crushes what falls in). A hole that lives less than its suck and freeze over
##   `SpellLimits.HOLE_END_SHARE` sucks and freezes over that share of its life. When its shot ends (its life out, a held one let go:
##   one let go early bursts at once, with no suck nor freeze) it bursts: every body within
##   `SpellLimits.HOLE_COLLAPSE_REACH` of its pull reach is struck with `SpellLimits.HOLE_COLLAPSE`
##   times its damage, plus what it ate (H8, `hole_fed`), at most `SpellLimits.HOLE_FEED_MOST` times
##   its damage, and thrown outward with `SpellLimits.HOLE_BURST_THROW` times its knockback; its blast
##   and `on expire` are its shot's, at its middle. Its look (the shrink to a point, the freeze, the
##   white ring, the shake, the motes thrown) is Feel's: its card's `look_fade` is the suck and the
##   freeze together, its end cue the burst.
## - **H7, at most `SpellLimits.WELLS_MOST` wells.** A hole cast past them collapses the oldest open
##   one early (its shot's life runs out at the next step, its well closed now).
## - **H8, it swallows breakable props, and keeps a tally** (the owner, 2026-12-03: "it should
##   "swallow" props on it's way"). Every step it lives but its freeze it sends `Events.well_engulfed`:
##   every breakable prop (`PropBase.swallowable`: not invincible, no role) standing hittable with its
##   middle within `SpellLimits.HOLE_SWALLOW_REACH` of its pull reach falls in and is gone
##   (`Events.prop_swallowed`, from the prop: no death trigger, so an exploding barrel does not blow;
##   Feel draws it falling in and shrinking). **Its tally** is what it consumed, two numbers kept
##   until it bursts: `hole_fed`, the damage it was fed (HOLE_FEED_SHARE of each shot it ate and of the
##   most health of each prop it swallowed, plus what beams fed it), which its burst adds; and
##   `hole_eaten`, how many things it swallowed (shots and props; a beam is no thing). A relic that
##   grows the burst with what it consumed reads them (`collapse_share` is where the fed damage goes).
## - **H9, a bang** (the owner, 2026-12-03: The Big Bang, content/relics/big_bang/: "When a black hole
##   dies, whatever it consumed explodes violently outwards"; "One big blast"). Its card's
##   `collapse_bang` (0 on the card, raised 1 a copy by the relic's card change; `bang_of`) makes its
##   burst violent with its tally, with no most (the owner, 2026-12-04: "Stronger, no cap"): harder
##   (`collapse_share`), wider (`collapse_reach`) and throwing harder (`collapse_throw`) the more it
##   swallowed (`bang_grow`), its reach and push held only by technical bounds
##   (HOLE_BANG_REACH_PX_MOST, HOLE_BANG_PUSH_MOST), and its look bigger (BANG_CUE over its end cue).
##   One that ate nothing is a bit stronger still. No shot is fired again.
##
## - **H10, holes that come right together merge** (the owner, 2026-12-04: "They orbit/pass but they can
##   also merge, if they are very close"). Holes pull each other (H11) and so mostly orbit or pass; where
##   one's middle comes within another's core, the smaller (the younger of two as big) falls into the
##   bigger (`_merge_holes`): the bigger takes its tally (`hole_fed`, `hole_eaten`, so a bang counts it)
##   and grows to hold both by area, keeping its own life, with its eat cue; the smaller's well closes and
##   it spirals in to the bigger's middle over SpellLimits.HOLE_MERGE_TIME (MERGE_SPIN round, shrinking to
##   nothing), then ends quietly, with no burst: one bigger burst later (its crush strikes nothing new
##   as it falls). Holes cast together never merge (they open on one spot), a frozen hole swallows none,
##   and a hole still being born or in its last suck or freeze is never swallowed (a quick recast from
##   the spot the last hole opened at does not merge into it; a dying hole bursts as its own).
## - **H11, holes pull one another and keep flying** (the owner, 2026-12-04: "They should still have
##   forward momentum, but also still attract each other. So we get like orbiting planets moving
##   forwards"). Each flying hole carries a velocity of its own on top of its flight, its pull
##   (`_bh_pull`, moved by `move_shot` each step), and every pair of holes pulls on it, equal and
##   opposite as their sizes go, so the middle of a group goes on as their flights do while they swing
##   round it (`_attract`). Holes cast together (a +2, a Multicast, a Split; one caster's one spell) are a pack: each pair is
##   held HOLE_PACK_GAP of their cores apart (a spring, damped along the line between them) and swung
##   round each other at HOLE_PACK_SPIN radians a second, while within HOLE_PACK_REACH of that gap, so
##   they open on one spot, fan out and circle as the pack drifts on along the aim, wider as they grow.
##   Holes of other casts pull each other within the wider one's pull reach as gravity does
##   (HOLE_ATTRACT, softened by HOLE_ATTRACT_SOFT, times the size and pull of the one pulling), so they
##   bend round each other, pass, orbit or merge (H10). Only a flying hole is moved: one being born,
##   halted at a wall, frozen, merging or circling its caster (Orbit) is moved by none (it still pulls
##   the others); a hole's pull is at most HOLE_PULL_MOST pixels a second a second.
## - **H12, through portals.** A flying hole whose middle goes into a gate comes out of where it leads
##   as a shot does (`CarrierPortal`): the first way out keeps the hole (`pass_gate`: its own pull is
##   dropped, it comes out at its flight's turned speed), every other way out makes a full copy of it
##   (`copy_through_gate`): its size, age, growth, tally (`hole_fed`, `hole_eaten`, so each copy's burst
##   counts what the hole ate, as a copied shot hits as hard), its whole life (`set_span`), and its cast,
##   so a copy never merges with the hole it was copied from nor with that hole's pack (H10), and swings
##   with them (H11) where they come out together. Its well, pull and look go with it.
##
## Bigger widens its core and pull together (`CompiledSpell.pull_reach`, `scale_size`); Growth widens
## them over its life (its pull reach follows its shot's radius). A beam ends at its core (H5: the
## ray's walk stops at its well, `ray_wells`) and feeds it every tick it stays (`take_feed`).
##
## Its rows (state, H7): each live hole's slot and its shot's birth, whose and which card it is, the
## time to its next crush, where its middle was and how much it had grown at its last step (for its
## collapse once its shot is gone), its aim (the way it flies off once born), its age and how far open it is (its share of
## its full size, `grow_from` to 1), its well's row in the projectile manager (-1 once closed: it is
## collapsing early), the damage it ate (already its feed's share) and how many things it swallowed
## (its tally, H8), in the order they were cast. A row
## whose slot ended, or holds another shot, collapses at its next step; one ended quietly (a revoked
## build, its caster gone, `clear`) is dropped with no collapse.

## The cue a hole plays where it swallows shots (`content/cues/black_hole_eat.tres`).
const EAT_CUE: StringName = &"black_hole_eat"
## The cue a violent collapse plays over its end cue, as wide as its burst (a bang, `bang_of`;
## `content/cues/black_hole_big_bang.tres`: a wider white ring, more motes and shake, grown with its size).
const BANG_CUE: StringName = &"black_hole_big_bang"
## Where a hole is in its ending (H6, `ending_of`): open, in its last suck, frozen.
const ENDING_OPEN: int = 0
const ENDING_SUCK: int = 1
const ENDING_FROZEN: int = 2
## How far round a merging hole spirals as it falls into the bigger one (radians, H10).
const MERGE_SPIN: float = 4.7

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
var _bh_well: PackedInt32Array = PackedInt32Array()
var _bh_fed: PackedFloat32Array = PackedFloat32Array()
var _bh_eaten: PackedInt32Array = PackedInt32Array()
## The manager's step each hole last played its eat cue in (`_show_eat`; -1 for none).
var _bh_cued: PackedInt64Array = PackedInt64Array()
## How much each hole has grown by what it consumed (H1: HOLE_MEAL_GROW a thing, and a merged hole's
## size), a share of its full size, on top of its growth over its life.
var _bh_gain: PackedFloat32Array = PackedFloat32Array()
## The manager's step each hole was cast in (`step_count`): holes cast together never merge (H10).
var _bh_cast: PackedInt64Array = PackedInt64Array()
## A merging hole (H10): the slot and birth of the hole it falls into (-1 for none: not merging), the
## seconds of its fall left, where it was from that hole's middle when it began and where that middle
## last was.
var _bh_into: PackedInt32Array = PackedInt32Array()
var _bh_into_seq: PackedInt64Array = PackedInt64Array()
var _bh_merge: PackedFloat32Array = PackedFloat32Array()
var _bh_spiral: PackedVector2Array = PackedVector2Array()
var _bh_spiral_at: PackedVector2Array = PackedVector2Array()
## Each hole's own velocity on top of its flight (H11: what the other holes' pulls gave it), pixels a
## second, and whether it has started to fly (1 once born: its still shot set flying).
var _bh_pull: PackedVector2Array = PackedVector2Array()
var _bh_flew: PackedByteArray = PackedByteArray()
## The manager's step whose eaten shots were swallowed last (`step_count`), so each step's list is
## taken once, before a cast closes a well whose row a new hole would take (`_make_room`).
var _bh_ate: int = -1


func id() -> StringName:
	return &"black_hole"


## What draws its look: its shot stands still, one quad (a placeholder until its own art, BH4).
func look_drawer() -> int:
	return LOOK_STILL


## A rune's minus GUARD: it eats what falls in, it blocks nothing. PROJECTILE: once born it flies along
## a path through the world (H1), so what changes a flight changes it. WELL: it pulls (the AI's summary).
func traits() -> int:
	return CarrierTraits.PROJECTILE | CarrierTraits.OBJECT | CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.STEERABLE | CarrierTraits.WELL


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


## It drifts steady (H1): only its cards' speed curve curves it, not every shot's burst (each factor its
## cards' share of the spell's, SpellLimits.SHOT_SPEED_*).
func speed_curve(spell: CompiledSpell) -> Vector3:
	return Vector3(spell.speed_start / SpellLimits.SHOT_SPEED_START, spell.speed_end / SpellLimits.SHOT_SPEED_END, spell.speed_ease / SpellLimits.SHOT_SPEED_EASE)


# --- Casting -----------------------------------------------------------------------------------

## One hole of the launch along `heading`: its still shot, set up as a shot (`land_shot`), joining
## the live holes.
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, heading: Vector2, n: int, count: int, source: Node, lifetime: float, chain: int, prev: int) -> int:
	_make_room()
	var slot: int = spawn_row(spell, tag, actor, origin, direction, heading, n, count, lifetime)
	if slot < 0:
		return 0
	var seq: int = kit.projectiles.get_seq_of(slot)
	var made: int = kit.land_shot(slot, spell, tag, source, chain, prev)
	if made <= 0 or not kit.projectiles.is_alive(slot) or kit.projectiles.get_seq_of(slot) != seq:
		return made
	kit.projectiles.set_hole(slot)
	_add_row(slot, seq, actor, tag, heading, _open_of(spell), kit.projectiles.step_count())
	_place_well(_bh_slot.size() - 1, slot, spell, maxf(spell.pull_strength, 0.0))
	_show_open(_bh_slot.size() - 1, spell, heading)
	return made


## A new live hole's row, last: the hole in `slot` (born `seq`) of `actor`'s cast `tag` aimed along
## `way`, `open` of its full size, cast in the manager's step `cast`; where it is now, nothing eaten,
## no well yet, not merging, not flying.
func _add_row(slot: int, seq: int, actor: int, tag: int, way: Vector2, open: float, cast: int) -> void:
	_bh_slot.append(slot)
	_bh_seq.append(seq)
	_bh_actor.append(actor)
	_bh_tag.append(tag)
	_bh_clock.append(SpellLimits.POOL_TICK)
	_bh_at.append(kit.projectiles.get_position_of(slot))
	_bh_grown.append(open)
	_bh_way.append(way)
	_bh_age.append(0.0)
	_bh_open.append(open)
	_bh_well.append(-1)
	_bh_fed.append(0.0)
	_bh_eaten.append(0)
	_bh_cued.append(-1)
	_bh_gain.append(0.0)
	_bh_cast.append(cast)
	_bh_into.append(-1)
	_bh_into_seq.append(0)
	_bh_merge.append(0.0)
	_bh_spiral.append(Vector2.ZERO)
	_bh_spiral_at.append(Vector2.ZERO)
	_bh_pull.append(Vector2.ZERO)
	_bh_flew.append(0)


## Row `row`'s hole is shown where it is, facing `way` (`carrier_shown`: its open cue and sound).
func _show_open(row: int, spell: CompiledSpell, way: Vector2) -> void:
	if kit.events == null:
		return
	kit.set_cue_tag(_bh_tag[row])
	kit.events.carrier_shown.emit(_bh_actor[row], spell.carrier_card_id, _bh_at[row], way, spell.radius, spell.tint, spell.look)
	kit.set_cue_tag(0)


## A still shot at `origin` (it opens where it is cast from), `grow_from` of its full size, never
## spent by a hit. As any shot, it spares the body it was cast from until it has left it
## (`ProjectileManager.exclude`): it opens at its caster's staff tip and drifts away.
func spawn_row(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, _direction: Vector2, heading: Vector2, _n: int, _count: int, lifetime: float) -> int:
	var at: Vector2 = kit.on_floor(spell, origin)
	var slot: int = kit.projectiles.spawn(actor, at, Vector2.ZERO, lifetime, spell.radius * _open_of(spell), SpellRuntime.HITS, SpellRuntime.PIERCE_ALL, tag, SpellRuntime.ProjectilesScript.MOTION_STILL)
	if slot >= 0:
		kit.projectiles.set_facing(slot, heading)
	return slot


# --- Through a gate (H12) ----------------------------------------------------------------------

## A hole that went into a gate comes out at `at` going `velocity` (its flight turned as the gates are):
## its own pull is dropped, so it leaves at its flight's speed; its well follows at its next step.
func pass_gate(slot: int, at: Vector2, velocity: Vector2) -> bool:
	var row: int = _row_of(slot)
	if not super(slot, at, velocity):
		return false
	if row >= 0:
		_bh_pull[row] = Vector2.ZERO
		_bh_at[row] = at
	return true


## A full copy of the hole in `slot` comes out at `at` going `velocity` (H12): a hole of its own, flying,
## as big and as old as it, with its tally, its whole life and its cast (so it never merges with it or
## its pack), and a well of its own (room is made for it as for a hole cast, H7). A hole falling into
## another (H10) is not copied; a shot of a spell of this card that is no live hole is copied as a plain
## shot is.
func copy_through_gate(slot: int, spell: CompiledSpell, tag: int, actor: int, at: Vector2, velocity: Vector2, radius: float, life: float) -> int:
	var row: int = _row_of(slot)
	if row < 0:
		return super(slot, spell, tag, actor, at, velocity, radius, life)
	if _bh_into[row] >= 0:
		return -1
	var manager := kit.projectiles
	var span: float = manager.get_span_of(slot)
	_make_room()
	# Making room may have taken rows' wells (never a row itself): find it again.
	row = _row_of(slot)
	if row < 0:
		return -1
	var copy: int = manager.spawn(actor, at, Vector2.ZERO, life, radius, SpellRuntime.HITS, SpellRuntime.PIERCE_ALL, tag, SpellRuntime.ProjectilesScript.MOTION_STILL)
	if copy < 0:
		return -1
	var seq: int = manager.get_seq_of(copy)
	if kit.land_shot(copy, spell, tag, null, 0, 0) <= 0 or not manager.is_alive(copy) or manager.get_seq_of(copy) != seq:
		return -1
	manager.set_hole(copy)
	manager.set_span(copy, span)
	var way: Vector2 = velocity.normalized() if not velocity.is_zero_approx() else _bh_way[row]
	_add_row(copy, seq, actor, tag, way, _bh_open[row], _bh_cast[row])
	var n: int = _bh_slot.size() - 1
	_bh_clock[n] = _bh_clock[row]
	_bh_grown[n] = _bh_grown[row]
	_bh_age[n] = _bh_age[row]
	_bh_fed[n] = _bh_fed[row]
	_bh_eaten[n] = _bh_eaten[row]
	_bh_gain[n] = _bh_gain[row]
	_bh_flew[n] = 1
	if manager.set_flying(copy, velocity):
		kit.travel(copy, spell)
	_place_well(n, copy, spell, maxf(spell.pull_strength, 0.0) * pull_share(hole_ending(n)))
	_show_open(n, spell, way)
	return copy


# --- Its life ----------------------------------------------------------------------------------

## Every live hole opens further, flies on (`_fly`, pulled by the others: `_attract`), pulls
## (`well_pulled`) and its crush clock runs on by `delta`; one whose shot is gone collapses and is
## dropped. In the order they were cast.
func step(delta: float) -> void:
	_eat()
	_take_feeds()
	_merge_holes()
	_attract(delta)
	var i: int = 0
	while i < _bh_slot.size():
		var slot: int = _bh_slot[i]
		if not kit.projectiles.is_alive(slot) or kit.projectiles.get_seq_of(slot) != _bh_seq[i]:
			# One merging into another ends quietly however it went: the other bursts for both.
			if _bh_into[i] < 0:
				_collapse(i)
			_drop(i)
			continue
		var spell: CompiledSpell = kit.spell_of(_bh_tag[i])
		if spell == null:
			_drop(i)
			continue
		if _bh_into[i] >= 0:
			if not _spiral_in(i, slot, delta):
				i += 1
			continue
		var ending: int = ending_of(kit.projectiles.get_life_of(slot), kit.projectiles.get_span_of(slot))
		_open_up(i, slot, spell, delta)
		if ending == ENDING_FROZEN:
			_hold_still(i, slot)
		else:
			_fly(i, slot, spell, delta)
		var at: Vector2 = kit.projectiles.get_position_of(slot)
		_bh_at[i] = at
		if spell.radius > 0.0:
			_bh_grown[i] = kit.projectiles.get_radius_of(slot) / spell.radius
		var pull: float = maxf(spell.pull_strength, 0.0) * pull_share(ending)
		_place_well(i, slot, spell, pull)
		var reach: float = spell.pull_reach * _bh_grown[i]
		if kit.events != null and reach > 0.0 and ending != ENDING_FROZEN:
			if pull > 0.0:
				kit.events.well_pulled.emit(_bh_actor[i], at, reach, pull, pull * SpellLimits.HOLE_EDGE_SHARE, _bh_tag[i])
			kit.events.well_engulfed.emit(_bh_actor[i], at, reach * SpellLimits.HOLE_SWALLOW_REACH, _bh_tag[i], slot)
		_bh_clock[i] -= delta
		if _bh_clock[i] <= 0.0:
			_bh_clock[i] += SpellLimits.POOL_TICK
			kit.projectiles.forget_hits(slot)
		i += 1


## The shots the manager's last step found in a hole's core (`wells_eaten`) are swallowed, each feeding
## the hole whose well ate it with HOLE_FEED_SHARE of its damage (H6), in the order they were found.
func _eat() -> void:
	var manager := kit.projectiles
	if manager.step_count() == _bh_ate:
		return
	_bh_ate = manager.step_count()
	var found: int = manager.wells_eaten()
	if found == 0:
		return
	for n in found:
		var row: int = _bh_well.find(manager.eaten_by(n))
		var shot: int = manager.eaten_shot(n)
		if row < 0 or not manager.is_alive(shot):
			continue
		var hit: HitProfile = kit.shot_hit(manager.get_tag_of(shot), shot)
		if manager.swallow(shot):
			_ate(row, hit.damage if hit != null else 0.0)


## A prop of `health` most health fell into the hole whose shot is `shot` (H8, `Events.prop_swallowed`,
## from the prop): its tally takes it (one thing more, HOLE_FEED_SHARE of its health fed), with its eat
## cue. Nothing for a shot that is no live hole's.
func swallowed(shot: int, health: float) -> void:
	var row: int = _row_of(shot)
	if row < 0 or _bh_into[row] >= 0:
		return
	_ate(row, health)


## The row of the live hole whose shot is in `slot` now (-1 for none).
func _row_of(slot: int) -> int:
	if slot < 0 or not kit.projectiles.is_alive(slot):
		return -1
	var seq: int = kit.projectiles.get_seq_of(slot)
	for i in _bh_slot.size():
		if _bh_slot[i] == slot and _bh_seq[i] == seq:
			return i
	return -1


## Row `row`'s hole swallowed one thing worth `worth` (a shot's damage, a prop's most health): its tally
## takes it (one thing more, HOLE_FEED_SHARE of its worth fed), it grows by HOLE_MEAL_GROW (H1), and its
## eat cue plays.
func _ate(row: int, worth: float) -> void:
	_bh_eaten[row] += 1
	_bh_fed[row] += maxf(worth, 0.0) * SpellLimits.HOLE_FEED_SHARE
	_bh_gain[row] += SpellLimits.HOLE_MEAL_GROW
	_show_eat(row)


## Its eat cue (`EAT_CUE`: a small inward spark and its soft suck) where row `row`'s hole ate: at most once
## a step a hole, whether a shot or a beam fed it, so a volley or a beam is one tick, not a stream (the
## cue's `every` holds it to a few a second).
func _show_eat(row: int) -> void:
	var step: int = kit.projectiles.step_count()
	if _bh_cued[row] == step:
		return
	_bh_cued[row] = step
	var spell: CompiledSpell = kit.spell_of(_bh_tag[row])
	if spell == null or kit.events == null:
		return
	kit.set_cue_tag(_bh_tag[row])
	kit.events.cue_shown.emit(_bh_actor[row], EAT_CUE, _bh_at[row], Vector2.RIGHT, spell.radius * _bh_grown[row], spell.tint, spell.look)
	kit.set_cue_tag(0)


## What the beams that ended at each hole's core fed its well (H5) is its own now, with its eat cue,
## and grows it (`beam_growth`).
func _take_feeds() -> void:
	for i in _bh_well.size():
		var fed: float = kit.projectiles.take_feed(_bh_well[i])
		if fed > 0.0:
			_bh_fed[i] += fed
			var spell: CompiledSpell = kit.spell_of(_bh_tag[i])
			if spell != null and spell.hit != null:
				_bh_gain[i] += beam_growth(fed, spell.hit.damage)
			_show_eat(i)


## How much a beam that fed a hole of `damage` its `fed` grows it, a share of its full size (H1; the
## owner, 2026-12-04: beams grow it too): as many meals (HOLE_MEAL_GROW each) as the shots of the
## hole's own damage that would have fed it as much (HOLE_FEED_SHARE of each), so a beam as strong as
## the hole grows it a meal every POOL_TICK it stays. None for a hole of no damage.
static func beam_growth(fed: float, damage: float) -> float:
	if damage <= 0.0 or fed <= 0.0:
		return 0.0
	return SpellLimits.HOLE_MEAL_GROW * fed / (SpellLimits.HOLE_FEED_SHARE * damage)


## Row `i`'s hole, in `slot`, has its well where it is now (opened at its first step, or again once
## there is room for it): its core is its shot, its reach its pull's, its bend `pull / HOLE_BEND_PER`
## at its middle (`pull`: its pull now, `pull_share`), falling to HOLE_EDGE_SHARE of it at its reach.
## One collapsing early (its life run out) has none.
func _place_well(i: int, slot: int, spell: CompiledSpell, pull: float) -> void:
	var manager := kit.projectiles
	var at: Vector2 = manager.get_position_of(slot)
	var core: float = manager.get_radius_of(slot)
	var reach: float = maxf(spell.pull_reach * _bh_grown[i], 0.0)
	var bend: float = pull / SpellLimits.HOLE_BEND_PER
	var well: int = _bh_well[i]
	if well >= 0 and manager.move_well(well, at, core, reach, bend, bend * SpellLimits.HOLE_EDGE_SHARE):
		return
	_bh_well[i] = -1
	if manager.get_life_of(slot) > 0.0:
		_bh_well[i] = manager.open_well(at, core, reach, bend, bend * SpellLimits.HOLE_EDGE_SHARE)


## Before a hole opens: while SpellLimits.WELLS_MOST holes have wells open, the oldest of them
## collapses early (H7): its well closes now and its shot's life runs out at the manager's next step,
## which plays its collapse. The last step's eaten shots are taken first, so each feeds the hole
## that ate it before its well's row is free for the new hole. A row whose slot holds another shot
## by now is passed by (its hole collapses at its step).
func _make_room() -> void:
	_eat()
	_take_feeds()
	var open: int = 0
	for i in _bh_well.size():
		if _bh_well[i] >= 0:
			open += 1
	var i: int = 0
	while open >= SpellLimits.WELLS_MOST and i < _bh_well.size():
		if _bh_well[i] >= 0:
			kit.projectiles.close_well(_bh_well[i])
			_bh_well[i] = -1
			if kit.projectiles.is_alive(_bh_slot[i]) and kit.projectiles.get_seq_of(_bh_slot[i]) == _bh_seq[i]:
				kit.projectiles.end_life(_bh_slot[i])
			open -= 1
		i += 1


## Where a hole whose shot has `left` of its `span` seconds of life is in its ending (H6): ENDING_FROZEN
## in its last HOLE_FREEZE seconds, ENDING_SUCK in the HOLE_SUCK before them, else ENDING_OPEN; both
## shortened alike to HOLE_END_SHARE of its life for a short-lived hole.
static func ending_of(left: float, span: float) -> int:
	var both: float = SpellLimits.HOLE_SUCK + SpellLimits.HOLE_FREEZE
	var share: float = clampf(maxf(span, 0.0) * SpellLimits.HOLE_END_SHARE / both, 0.0, 1.0)
	if left <= SpellLimits.HOLE_FREEZE * share:
		return ENDING_FROZEN
	if left <= both * share:
		return ENDING_SUCK
	return ENDING_OPEN


## Its pull (and bend) at `ending` (`ending_of`), a share of its card's: HOLE_SUCK_PULL in its suck, none
## frozen, else all of it.
static func pull_share(ending: int) -> float:
	if ending == ENDING_SUCK:
		return SpellLimits.HOLE_SUCK_PULL
	if ending == ENDING_FROZEN:
		return 0.0
	return 1.0


## How far open a hole of `spell` is as it opens: `grow_from` of its full size (1 for none).
static func _open_of(spell: CompiledSpell) -> float:
	return clampf(spell.grow_from, 0.01, 1.0) if spell.grow_from > 0.0 else 1.0


## True while row `i`'s hole of `spell` is being born: still and small where it opened.
func _being_born(i: int, spell: CompiledSpell) -> bool:
	return _bh_age[i] < spell.birth_time


## Row `i`'s hole, in `slot`, ages by `delta` and, once born (`birth_time`), grows (H1): to `grown_share`
## of its full size by its age, plus what it consumed (`_bh_gain`), at most HOLE_GROW_RATE of its full
## size a second (so a meal or a merge swells it smoothly), and never so big that its pull reaches past
## the room's longer side (`room_size`, the technical bound). Its radius is scaled by the share it grew
## by, on top of whatever else grows it (Growth), which keeps its own part.
func _open_up(i: int, slot: int, spell: CompiledSpell, delta: float) -> void:
	_bh_age[i] += delta
	if _being_born(i, spell):
		return
	var manager := kit.projectiles
	var was: float = _bh_open[i]
	var want: float = grown_share(_open_of(spell), _bh_age[i], spell.birth_time, spell.grow_time, manager.get_span_of(slot)) + _bh_gain[i]
	var now: float = minf(want, was + SpellLimits.HOLE_GROW_RATE * delta)
	var radius: float = manager.get_radius_of(slot)
	var room: float = manager.room_size()
	if room > 0.0 and spell.pull_reach > 0.0 and spell.radius > 0.0 and radius > 0.0:
		now = minf(now, maxf(was, was * room / (spell.pull_reach * radius / spell.radius)))
	if now <= was or was <= 0.0:
		return
	_bh_open[i] = now
	manager.set_radius(slot, radius / was * now)


## The share of its full size a hole that opens at `from` of it has grown to by its age `age` (H1), born
## for `birth` seconds: in a straight line to 1 over `grow` seconds after its birth, or, with no `grow`
## (the black hole's card), over the rest of its life `span`, full only as its life ends.
static func grown_share(from: float, age: float, birth: float, grow: float, span: float) -> float:
	var over: float = grow if grow > 0.0 else span - maxf(birth, 0.0)
	if over <= 0.0:
		return 1.0
	return from + (1.0 - from) * clampf((age - maxf(birth, 0.0)) / over, 0.0, 1.0)


## Row `i`'s hole, in `slot`, flies (H1): once born, its still shot is set flying along its aim at its
## `speed` and takes its cards that change a flight (`CarrierKit.travel`); from then on its own pull
## (H11) carries it on top of its flight, for `delta` (a move of the manager's next step). One that a
## wall halted (still again), or that circles its caster (Orbit), keeps no pull.
func _fly(i: int, slot: int, spell: CompiledSpell, delta: float) -> void:
	var manager := kit.projectiles
	if _bh_flew[i] == 0:
		if _being_born(i, spell):
			return
		_bh_flew[i] = 1
		if manager.set_flying(slot, _bh_way[i] * spell.speed):
			kit.travel(slot, spell)
		return
	if manager.motion_of(slot) != SpellRuntime.ProjectilesScript.MOTION_STRAIGHT:
		_bh_pull[i] = Vector2.ZERO
		return
	if _bh_pull[i] != Vector2.ZERO:
		manager.move_shot(slot, _bh_pull[i] * delta, delta)


## Row `i`'s hole, in `slot`, holds still where it is (its freeze, H6; one falling into another, H10):
## its flight and its pull stop.
func _hold_still(i: int, slot: int) -> void:
	_bh_pull[i] = Vector2.ZERO
	kit.projectiles.set_still(slot)


## True while row `i`'s hole flies on its own (H11): born, live, not merging, and its shot flying
## (not halted at a wall, frozen or circling).
func _flying(i: int) -> bool:
	return _bh_flew[i] != 0 and _bh_into[i] < 0 and _live(i) and kit.projectiles.motion_of(_bh_slot[i]) == SpellRuntime.ProjectilesScript.MOTION_STRAIGHT


## Every pair of live holes pulls on each other for `delta` (H11, the owner, 2026-12-04: "orbiting planets
## moving forwards"), each pair once, in the order they were cast, from where they are after the
## manager's last step. Holes cast together (a pack, within HOLE_PACK_REACH of their gap) are held their
## gap apart and swung round each other (`pack_pull`); others pull within the wider one's pull reach as
## gravity does (`gravity_pull`). What a pair asks of its two holes is equal and opposite as their sizes
## go (so the middle of the two flies on as their flights do), each at most HOLE_PULL_MOST; only a
## flying hole takes its share (`_flying`).
func _attract(delta: float) -> void:
	var manager := kit.projectiles
	var count: int = _bh_slot.size()
	for i in count:
		if _bh_into[i] >= 0 or not _live(i):
			continue
		var flies_i: bool = _flying(i)
		for j in range(i + 1, count):
			if _bh_into[j] >= 0 or not _live(j):
				continue
			var flies_j: bool = _flying(j)
			if not flies_i and not flies_j:
				continue
			var slot_i: int = _bh_slot[i]
			var slot_j: int = _bh_slot[j]
			var apart: Vector2 = manager.get_position_of(slot_j) - manager.get_position_of(slot_i)
			var mass_i: float = maxf(_bh_grown[i], 0.0)
			var mass_j: float = maxf(_bh_grown[j], 0.0)
			if mass_i + mass_j <= 0.0:
				continue
			# What j's middle asks of i's, as a change of the velocity between them (j's less i's).
			var ask: Vector2 = Vector2.ZERO
			if _pack(i, j):
				var between: Vector2 = manager.get_velocity_of(slot_j) + _bh_pull[j] - manager.get_velocity_of(slot_i) - _bh_pull[i]
				ask = pack_pull(apart, between, manager.get_radius_of(slot_i) + manager.get_radius_of(slot_j), _bh_way[i])
				# A pack's bond: each takes its share of the change, the bigger the smaller one.
				if flies_i:
					_bh_pull[i] -= (ask * (mass_j / (mass_i + mass_j))).limit_length(SpellLimits.HOLE_PULL_MOST) * delta
				if flies_j:
					_bh_pull[j] += (ask * (mass_i / (mass_i + mass_j))).limit_length(SpellLimits.HOLE_PULL_MOST) * delta
				continue
			var reach: float = maxf(_pull_reach_of(i), _pull_reach_of(j))
			if apart.length_squared() >= reach * reach:
				continue
			# Gravity: each pulled toward the other by the other's size and pull now.
			var spell_i: CompiledSpell = kit.spell_of(_bh_tag[i])
			var spell_j: CompiledSpell = kit.spell_of(_bh_tag[j])
			if flies_i and spell_j != null:
				_bh_pull[i] += gravity_pull(apart, mass_j * pull_share(hole_ending(j))).limit_length(SpellLimits.HOLE_PULL_MOST) * delta
			if flies_j and spell_i != null:
				_bh_pull[j] += gravity_pull(-apart, mass_i * pull_share(hole_ending(i))).limit_length(SpellLimits.HOLE_PULL_MOST) * delta


## True when rows `i` and `j` are holes of one pack (H11): cast together, by one caster, of one spell
## (a copy out of a portal keeps all three, H12).
func _pack(i: int, j: int) -> bool:
	return _bh_cast[i] == _bh_cast[j] and _bh_actor[i] == _bh_actor[j] and _bh_tag[i] == _bh_tag[j]


## Row `i`'s hole's pull reach now (its card's, grown as it is), pixels; 0 for one of no spell.
func _pull_reach_of(i: int) -> float:
	var spell: CompiledSpell = kit.spell_of(_bh_tag[i])
	return maxf(spell.pull_reach * _bh_grown[i], 0.0) if spell != null else 0.0


## The change a pack asks of the velocity between two of its holes (H11), pixels a second a second: one
## hole `apart` from the other (the second's middle less the first's), the second going `between`
## faster than the first, their cores `cores` pixels together: a spring (HOLE_PACK_SPRING) toward their
## gap (HOLE_PACK_GAP times `cores`, plus HOLE_PACK_GAP_PX) damped along the line between them
## (HOLE_PACK_DAMP), and a turn of the second round the first toward HOLE_PACK_SPIN radians a second,
## anticlockwise (HOLE_PACK_SPIN_RATE). None past HOLE_PACK_REACH times their gap. Two on one spot are
## pushed apart across `aim` (the first's), the second to its left.
static func pack_pull(apart: Vector2, between: Vector2, cores: float, aim: Vector2) -> Vector2:
	var gap: float = SpellLimits.HOLE_PACK_GAP * maxf(cores, 0.0) + SpellLimits.HOLE_PACK_GAP_PX
	var far: float = apart.length()
	if far > gap * SpellLimits.HOLE_PACK_REACH:
		return Vector2.ZERO
	var line: Vector2 = apart / far if far > 0.0 else Vector2(aim.y, -aim.x)
	if not line.is_finite() or line == Vector2.ZERO:
		line = Vector2.UP
	var round_way: Vector2 = Vector2(-line.y, line.x)
	var along: float = -SpellLimits.HOLE_PACK_SPRING * (far - gap) - SpellLimits.HOLE_PACK_DAMP * between.dot(line)
	var turn: float = SpellLimits.HOLE_PACK_SPIN_RATE * (SpellLimits.HOLE_PACK_SPIN * far - between.dot(round_way))
	return line * along + round_way * turn


## The pull on a hole of one `mass` (the other's size and pull share) `apart` from it (the other's middle
## less its own), pixels a second a second (H11): toward it, HOLE_ATTRACT times `mass` over the cube of
## their distance softened by HOLE_ATTRACT_SOFT (square roots, no trig: the same on every machine).
static func gravity_pull(apart: Vector2, mass: float) -> Vector2:
	if mass <= 0.0:
		return Vector2.ZERO
	var soft: float = apart.length_squared() + SpellLimits.HOLE_ATTRACT_SOFT * SpellLimits.HOLE_ATTRACT_SOFT
	return apart * (SpellLimits.HOLE_ATTRACT * mass / (soft * sqrt(soft)))


## Holes that come right together merge (H10, the owner, 2026-12-04: "They orbit/pass but they can
## also merge, if they are very close"): where a hole's middle is within another's core, the smaller
## (the younger of two as big) falls into the bigger (`_begin_merge`). Holes cast together never merge
## (they open on one spot and drift apart), a frozen hole swallows nothing, and one merging already
## takes no part; in the order they were cast.
func _merge_holes() -> void:
	var manager := kit.projectiles
	var count: int = _bh_slot.size()
	for i in count:
		for j in range(i + 1, count):
			if _bh_into[i] >= 0 or _bh_into[j] >= 0 or _bh_cast[i] == _bh_cast[j] or not _live(i) or not _live(j):
				continue
			var big: int = i
			var small: int = j
			if manager.get_radius_of(_bh_slot[j]) > manager.get_radius_of(_bh_slot[i]):
				big = j
				small = i
			# A frozen hole swallows none; one still being born, or in its last suck or freeze, is not
			# swallowed (a quick recast from the same spot opens in the last; a dying one bursts as its own).
			if hole_ending(big) == ENDING_FROZEN or hole_ending(small) != ENDING_OPEN or _being_born_row(small):
				continue
			var core: float = manager.get_radius_of(_bh_slot[big])
			if manager.get_position_of(_bh_slot[small]).distance_squared_to(manager.get_position_of(_bh_slot[big])) <= core * core:
				_begin_merge(small, big)


## True while row `i`'s hole is being born (`_being_born`, by its spell; a hole of no spell is not).
func _being_born_row(i: int) -> bool:
	var spell: CompiledSpell = kit.spell_of(_bh_tag[i])
	return spell != null and _being_born(i, spell)


## True while row `i`'s shot is still its hole's.
func _live(i: int) -> bool:
	return kit.projectiles.is_alive(_bh_slot[i]) and kit.projectiles.get_seq_of(_bh_slot[i]) == _bh_seq[i]


## Row `small`'s hole begins to fall into row `big`'s (H10): the bigger takes its tally (what it was fed
## and how many things it swallowed, so a bang counts them) and grows to hold both by area (its radius
## to the root of the sum of their squares, smoothly, `_open_up`), keeping its own life, with its eat
## cue. The smaller's well closes now: it pulls, bends, eats and swallows nothing more, and spirals in
## (`_spiral_in`).
func _begin_merge(small: int, big: int) -> void:
	var manager := kit.projectiles
	var into: int = _bh_slot[big]
	var big_radius: float = manager.get_radius_of(into)
	var small_radius: float = manager.get_radius_of(_bh_slot[small])
	_bh_fed[big] += _bh_fed[small]
	_bh_eaten[big] += _bh_eaten[small]
	_bh_fed[small] = 0.0
	_bh_eaten[small] = 0
	if big_radius > 0.0:
		_bh_gain[big] += _bh_open[big] * (sqrt(big_radius * big_radius + small_radius * small_radius) / big_radius - 1.0)
	manager.close_well(_bh_well[small])
	_bh_well[small] = -1
	_hold_still(small, _bh_slot[small])
	_bh_into[small] = into
	_bh_into_seq[small] = _bh_seq[big]
	_bh_merge[small] = SpellLimits.HOLE_MERGE_TIME
	_bh_at[small] = manager.get_position_of(_bh_slot[small])
	_bh_spiral_at[small] = manager.get_position_of(into)
	_bh_spiral[small] = _bh_at[small] - _bh_spiral_at[small]
	_show_eat(big)


## Row `i`'s merging hole, in `slot`, falls on for `delta` (H10): over HOLE_MERGE_TIME it spirals in to
## the middle of the hole it falls into (or where that middle last was, if that hole is gone), MERGE_SPIN
## round, its distance and its core shrinking to nothing together, smoothly; then its shot is
## swallowed (no burst, no `on expire`) and its row dropped. True once it is.
func _spiral_in(i: int, slot: int, delta: float) -> bool:
	var manager := kit.projectiles
	var into: int = _bh_into[i]
	if manager.is_alive(into) and manager.get_seq_of(into) == _bh_into_seq[i]:
		_bh_spiral_at[i] = manager.get_position_of(into)
	var was: float = _bh_merge[i] / SpellLimits.HOLE_MERGE_TIME
	_bh_merge[i] -= delta
	var share: float = _bh_merge[i] / SpellLimits.HOLE_MERGE_TIME
	if share <= 0.0 or was <= 0.0:
		if manager.swallow(slot) or not manager.is_alive(slot):
			_drop(i)
			return true
		return false
	var at: Vector2 = manager.get_position_of(slot)
	var to: Vector2 = _bh_spiral_at[i] + DMath.rotated(_bh_spiral[i], MERGE_SPIN * (1.0 - share)) * share
	manager.move_shot(slot, to - at, delta)
	manager.set_radius(slot, manager.get_radius_of(slot) * share / was)
	_bh_at[i] = at
	return false


## Row `i`'s hole bursts where it last was at its last step (H6: a still shot's place; one that
## creeps or grows is a step behind, as a pool's last touch is): its end cue, and a strike of every body within
## HOLE_COLLAPSE_REACH of its pull reach with HOLE_COLLAPSE times what it hits with and what it ate
## (`collapse_share`), thrown outward with HOLE_BURST_THROW times its knockback. A bang (its card's
## `collapse_bang`, The Big Bang's) widens its reach and its throw with what it swallowed (`bang_grow`),
## and plays BANG_CUE over its end cue, as wide.
func _collapse(i: int) -> void:
	var tag: int = _bh_tag[i]
	var spell: CompiledSpell = kit.spell_of(tag)
	if spell == null:
		return
	var actor: int = _bh_actor[i]
	var at: Vector2 = _bh_at[i]
	var bang: float = bang_of(spell)
	var grow: float = bang_grow(bang, _bh_eaten[i])
	var reach: float = collapse_reach(spell.pull_reach * _bh_grown[i], grow)
	if kit.events != null:
		kit.set_cue_tag(tag)
		kit.events.carrier_ended.emit(actor, spell.carrier_card_id, at, Vector2.RIGHT, reach, spell.tint, spell.look)
		if bang > 0.0 and reach > 0.0:
			kit.events.cue_shown.emit(actor, BANG_CUE, at, Vector2.RIGHT, reach, spell.tint, spell.look)
		kit.set_cue_tag(0)
	if reach <= 0.0:
		return
	var base: HitProfile = spell.echo_hit if kit.is_echo(spell) and spell.echo_hit != null else spell.hit
	kit.strike_round(spell, tag, actor, at, Vector2.RIGHT, reach, base.scaled(collapse_share(base.damage, _bh_fed[i], bang), collapse_throw(grow, base.knockback)))


## How many times a hole's own `damage` its collapse strikes with, having eaten `fed` (the share of
## the damage of what it ate that feeds it), with `bang` bangs (`bang_of`): HOLE_COLLAPSE, plus what it
## ate, at most HOLE_FEED_MOST; each bang adds HOLE_BANG_BASE and counts what it ate HOLE_BANG_FEED times
## more, and a bang's has no most (the owner, 2026-12-04: "Stronger, no cap").
static func collapse_share(damage: float, fed: float, bang: float = 0.0) -> float:
	var own: float = SpellLimits.HOLE_COLLAPSE + SpellLimits.HOLE_BANG_BASE * bang
	if damage <= 0.0:
		return own
	var share: float = own + maxf(fed, 0.0) / damage * (1.0 + SpellLimits.HOLE_BANG_FEED * bang)
	return share if bang > 0.0 else minf(share, SpellLimits.HOLE_FEED_MOST)


## The bangs of a hole of `spell`: its `collapse_bang`, 0 to GRAFT_COPIES (copies past them count for
## nothing, as a relic's do).
static func bang_of(spell: CompiledSpell) -> float:
	return clampf(spell.collapse_bang, 0.0, float(SpellLimits.GRAFT_COPIES))


## How much `bang` bangs grow a burst that swallowed `eaten` things (shots and props): HOLE_BANG_GROW,
## plus HOLE_BANG_GROW_PER a thing, each bang, with no most; 0 with none.
static func bang_grow(bang: float, eaten: int) -> float:
	return bang * (SpellLimits.HOLE_BANG_GROW + SpellLimits.HOLE_BANG_GROW_PER * float(maxi(eaten, 0)))


## Its burst's reach in pixels for a hole whose pull reaches `pull` pixels now, grown by `grow`
## (`bang_grow`): HOLE_COLLAPSE_REACH of it, times one plus `grow`; a grown one at most
## HOLE_BANG_REACH_PX_MOST (the technical bound), never less than a plain one's.
static func collapse_reach(pull: float, grow: float) -> float:
	var plain: float = maxf(pull, 0.0) * SpellLimits.HOLE_COLLAPSE_REACH
	if grow <= 0.0:
		return plain
	return maxf(minf(plain * (1.0 + grow), SpellLimits.HOLE_BANG_REACH_PX_MOST), plain)


## Its burst's throw, times its `knockback` (pixels a second), grown by `grow` (`bang_grow`):
## HOLE_BURST_THROW, times one plus HOLE_BANG_THROW_SHARE of `grow`; a grown one throws at most
## HOLE_BANG_PUSH_MOST pixels a second (the technical bound), never less than a plain one.
static func collapse_throw(grow: float, knockback: float) -> float:
	var plain: float = SpellLimits.HOLE_BURST_THROW
	if grow <= 0.0:
		return plain
	var throw: float = plain * (1.0 + SpellLimits.HOLE_BANG_THROW_SHARE * grow)
	if knockback > 0.0:
		throw = minf(throw, SpellLimits.HOLE_BANG_PUSH_MOST / knockback)
	return maxf(throw, plain)


## Takes row `i` off, its well closed, keeping the others in the order they were cast.
func _drop(i: int) -> void:
	var tag: int = _bh_tag[i]
	var actor: int = _bh_actor[i]
	kit.projectiles.close_well(_bh_well[i])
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
	_bh_well.remove_at(i)
	_bh_fed.remove_at(i)
	_bh_eaten.remove_at(i)
	_bh_cued.remove_at(i)
	_bh_gain.remove_at(i)
	_bh_cast.remove_at(i)
	_bh_into.remove_at(i)
	_bh_into_seq.remove_at(i)
	_bh_merge.remove_at(i)
	_bh_spiral.remove_at(i)
	_bh_spiral_at.remove_at(i)
	_bh_pull.remove_at(i)
	_bh_flew.remove_at(i)
	# The last hole of a spell lets go of its hum, however it went (the first collapse does not).
	if kit.events != null and not _bh_tag.has(tag):
		kit.events.carrier_spell_ended.emit(actor, tag)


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
	var told: PackedInt32Array = PackedInt32Array()
	for i in _bh_well.size():
		kit.projectiles.close_well(_bh_well[i])
		if kit.events != null and not told.has(_bh_tag[i]):
			told.append(_bh_tag[i])
			kit.events.carrier_spell_ended.emit(_bh_actor[i], _bh_tag[i])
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
	_bh_well.resize(0)
	_bh_fed.resize(0)
	_bh_eaten.resize(0)
	_bh_cued.resize(0)
	_bh_gain.resize(0)
	_bh_cast.resize(0)
	_bh_into.resize(0)
	_bh_into_seq.resize(0)
	_bh_merge.resize(0)
	_bh_spiral.resize(0)
	_bh_spiral_at.resize(0)
	_bh_pull.resize(0)
	_bh_flew.resize(0)
	_bh_ate = -1


# --- For tests ---------------------------------------------------------------------------------

static func of(spells: SpellRuntime) -> CarrierBlackHole:
	return spells.carrier(&"black_hole") as CarrierBlackHole


## How many holes are open now.
func hole_count() -> int:
	return _bh_slot.size()


## The slot of open hole `i` (in the order they were cast).
func hole_slot(i: int) -> int:
	return _bh_slot[i]


## The well of open hole `i` in the projectile manager (-1 for one collapsing early).
func hole_well(i: int) -> int:
	return _bh_well[i]


## The damage open hole `i` was fed (its tally's first number, H8: HOLE_FEED_SHARE of each eaten shot's
## damage and of each swallowed prop's most health, and what beams fed it), which its burst adds.
func hole_fed(i: int) -> float:
	return _bh_fed[i]


## How many things open hole `i` swallowed (its tally's second number, H8: shots and props).
func hole_eaten(i: int) -> int:
	return _bh_eaten[i]


## Where open hole `i` is in its ending (H6: ENDING_OPEN, ENDING_SUCK or ENDING_FROZEN).
func hole_ending(i: int) -> int:
	return ending_of(kit.projectiles.get_life_of(_bh_slot[i]), kit.projectiles.get_span_of(_bh_slot[i]))
