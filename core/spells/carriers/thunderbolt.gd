class_name CarrierThunderbolt
extends Carrier
## The Thunderbolt card's carrier (`&"thunderbolt"`; the owner, 2026-12-20: "A lightning strike. It
## strikes from above"; docs/milestones/thunderbolt.md).
##
## A bolt comes down from the sky onto its caster's own spot, at once: it strikes every body within
## its `radius` there, outward, **its caster included** (the owner: "Hurts its caster";
## `CarrierKit.strike_round`, a wall hiding none), then its `blast`, its `on expire` and its elements
## touching the floor go off there (`CarrierKit.land`), as a lob's landing does. There is no warning
## for players; an enemy's wind-up is its warning (`landing_radius`: a ring on the floor where it
## strikes). Its row lasts its `lifetime` after the strike: the look's time (`read_view`, a
## `ThunderboltView`; gameplay/feel/thunderbolt_looks.gd), and Hold's repeat. It meets no wall and
## nothing meets it: it is no row of the projectile manager.
##
## Where it strikes (`_spot`), the cards around it decide:
## - bare: where its caster stands (`CarrierKit.caster_place`: the wizard's body, a totem's, the
##   shot that cast it, a point);
## - **Homing** (`CarrierTraits.STEERABLE`, `homes_at_once`): on the nearest foe within its homing
##   reach of that spot; none in reach, the spot itself;
## - **Nova**: each of its firings one strike-width out along its own way (`NOVA_OUT`), a ring of
##   strikes round its caster (the owner's exception to "stacked");
## - **Orbit** (`CarrierTraits.SKY`): on the orbit ring round its caster, in the aim's direction,
##   walking on round the ring with the clock at the card's drift (a held one's repeats go round);
## - **Skyfall**: on the floor under the hole (`CarrierKit.on_floor`), after the hole's delay;
## - **+2, +3, Mirror, spread**: every extra bolt of the same cast lands on the same spot, at once:
##   one row, its `stack` counted up, each bolt striking with the spell's whole damage, drawn as
##   one bolt with more strands (the owner);
## - a Penta's points, a totem, an `on hit`: each its own caster, so its own spot.
## **Chain** (`CarrierTraits.SKY`): when its strike caught a foe, the next foe in reach of the spot
## (`CarrierKit.chain_target`, never that one nor the one before) is struck from the sky the next
## step, a row of its own, once a jump (`_chain_on`). **Hold** (`CarrierTraits.REPEATING`) strikes
## again each time the last bolt is over: a storm. Wasted (its tags): bounce, return, ghost, spiral,
## sticky, linger, plow, pierce, faster, slow, growth, magnet, zap, shield, deflect, taunt, and the
## triggers that need it to last (`on near`, `on hurt`, `on any cast`, `timer`, `on recast`), `on wall`
## and `on block`.
##
## Its rows: the bolts, which it keeps itself (`bind` makes them), starts (`shoot`), runs (`step`)
## and ends (`end_of`, `end_actor`, `clear`).

## Bolt rows made at once; more when every one is on.
const ROWS_START: int = 16
## How far out a Nova's strikes land, in strike radii (two: one strike-width out).
const NOVA_OUT: float = 2.0
## How near two strikes of one cast must land to stack on one row (pixels).
const SAME_SPOT: float = 0.5

## The bolts: ROWS_START rows at first, more when every one is on. Each keeps its spell and tag, the
## actor whose card it is, who casts it (`Spells._caster`, and its seq: what its strikes are cast
## by), where it strikes, its age since the strike and its look's time, how many bolts stack on it,
## what it hits with, whether it waits to strike (a chain's jump, struck the next step), its chain's
## jumps left and the foe its strike caught (a target key).
var _tb_on: PackedByteArray = PackedByteArray()
var _tb_born: PackedInt64Array = PackedInt64Array()
var _tb_next_born: int = 0
var _tb_spell: Array[CompiledSpell] = []
var _tb_tag: PackedInt64Array = PackedInt64Array()
var _tb_actor: PackedInt32Array = PackedInt32Array()
var _tb_caster: PackedInt32Array = PackedInt32Array()
var _tb_caster_seq: PackedInt64Array = PackedInt64Array()
var _tb_at: PackedVector2Array = PackedVector2Array()
var _tb_age: PackedFloat32Array = PackedFloat32Array()
var _tb_life: PackedFloat32Array = PackedFloat32Array()
var _tb_stack: PackedInt32Array = PackedInt32Array()
var _tb_hit: Array[HitProfile] = []
var _tb_due: PackedByteArray = PackedByteArray()
var _tb_chain: PackedInt32Array = PackedInt32Array()
var _tb_prev: PackedInt64Array = PackedInt64Array()
## When each row struck (`CarrierKit.clock`): the bolts of one cast struck in the same step on the
## same spot stack on one row (`_stacked`), whichever of its firings (a Mirror's) cast them.
var _tb_struck: PackedFloat64Array = PackedFloat64Array()

## The rows that struck at `_fresh_clock` (some may have ended since), with `_tb_next_born` as it was
## when last told (`_fresh_born`): what `_stacked` looks among, so a storm of hundreds of rows is not
## walked whole for every bolt cast (the owner, 2026-12-20: "Like 100, 200, 500?"). Found afresh from
## the rows when either has moved on otherwise (another step, a restore).
const DERIVED: Array[StringName] = [&"_fresh", &"_fresh_clock", &"_fresh_born"]
var _fresh: PackedInt32Array = PackedInt32Array()
var _fresh_clock: float = NAN
var _fresh_born: int = -1


func id() -> StringName:
	return &"thunderbolt"


## What draws its look: Feel, from one typed read of its bolts a frame (`read_view`).
func look_drawer() -> int:
	return LOOK_NONE


## The bolts of the runtime `spells` (its bound `thunderbolt` carrier, `Spells.carrier`), for what
## reads its own getters (the tests).
static func of(spells: SpellRuntime) -> CarrierThunderbolt:
	return spells.carrier(&"thunderbolt") as CarrierThunderbolt


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.STEERABLE | CarrierTraits.REPEATING | CarrierTraits.SKY


## Only added shots count on it (they stack on its spot): it is not aimed, flies no way and has no
## reach of its own to stretch (but `numbers_with_cards`).
func numbers() -> int:
	return CarrierNumbers.SHOTS


## A reach card stretches its Homing's reach, its Chain's reach and its Orbit ring (the owner,
## 2026-12-20; docs/milestones/thunderbolt.md): wasted alone, working with one of them.
func numbers_with_cards() -> Dictionary:
	return {CarrierNumbers.REACH: [ModifierBase.Behaviour.HOMING, ModifierBase.Behaviour.CHAIN, ModifierBase.Behaviour.ORBIT]}


## A reach card stretches what its other cards reach (`CompiledSpell.reach_scale`, read where it strikes).
func stretch_reach(spell: CompiledSpell, mult: float) -> void:
	spell.reach_scale *= mult


## Where it strikes is known at once: a homing one is placed on its target as it is cast.
func homes_at_once() -> bool:
	return true


## After the lobs (7), beside the saw discs (8): neither reads the other's rows.
func step_order() -> int:
	return 8


## Its hits feel like an explosion (`HitProfile.kind`).
func hit_kind() -> StringName:
	return &"burst"


func required_fields() -> Dictionary:
	return {
		"radius": "A thunderbolt needs a `radius` (how far round its spot it strikes) above 0.",
		"lifetime": "A thunderbolt needs a `lifetime` (its look's time, and a held one's repeat) above 0.",
	}


## An enemy's telegraph: a ring as wide as it strikes, round its feet, for its wind-up (the owner,
## 2026-12-20: "Enemies who cast it have their own wind-up, and that wind-up is the warning"). A
## homing one's spot is picked only as it is cast, and one cast round a ring (a Nova) or on the
## orbit ring is not on the feet: none.
func landing_radius(spell: CompiledSpell) -> float:
	if spell.homing_range > 0.0 or spell.nova_ways() > 1 or Orbit.orbits_on(spell, self):
		return 0.0
	return spell.radius


## Makes this carrier's rows for `runtime`, which casts it.
func bind(runtime_kit: CarrierKit, staff_poses: StaffPoses) -> void:
	super(runtime_kit, staff_poses)
	_grow(ROWS_START)


## One bolt of a launch: it strikes its spot (`_spot`) at once, on a row of its own, or stacked on
## the row a bolt of the same cast struck on that spot in this step.
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, _heading: Vector2, _n: int, _count: int, _source: Node, _lifetime: float, chain: int, prev: int) -> int:
	if not origin.is_finite() or not direction.is_finite():
		return 0
	var spot: Vector2 = _spot(spell, actor, origin, direction)
	if not spot.is_finite():
		return 0
	var hit: HitProfile = spell.echo_hit if kit.is_echo(spell) else null
	var at: int = _stacked(tag, spot, hit)
	if at >= 0:
		_tb_stack[at] += 1
	else:
		at = _row(spell, tag, actor, spot, hit, chain, prev)
	_strike(at)
	return 1


## Where a bolt of `spell` cast from `origin` along `direction` strikes (the class doc).
func _spot(spell: CompiledSpell, actor: int, origin: Vector2, direction: Vector2) -> Vector2:
	if is_finite(kit.floor_now()):
		# Skyfall: on the floor under the hole.
		return kit.on_floor(spell, origin)
	var centre: Vector2 = kit.caster_place(actor, origin)
	if Orbit.orbits_on(spell, self):
		var turn: float = Orbit.drift_of(spell, self) * kit.clock()
		return centre + DMath.rotated(direction.normalized(), turn) * spell.orbit_radius * spell.reach_scale
	if spell.nova_ways() > 1:
		return centre + direction.normalized() * spell.radius * NOVA_OUT
	if spell.homing_range > 0.0:
		var foe: Node2D = kit.chain_target(actor, centre, null, 0, spell.homing_range * spell.reach_scale)
		var goal: Vector2 = kit.chain_point() if foe != null else Vector2.INF
		if goal.is_finite():
			return goal
	return centre


## The row with `tag` that struck `spot` with `hit` in this step, -1 for none (the first such row).
func _stacked(tag: int, spot: Vector2, hit: HitProfile) -> int:
	var now: float = kit.clock()
	_fresh_now(now)
	var found: int = -1
	for at: int in _fresh:
		if (found < 0 or at < found) and _tb_on[at] != 0 and _tb_struck[at] == now and _tb_tag[at] == tag and _tb_due[at] == 0 and _tb_hit[at] == hit and _tb_at[at].distance_to(spot) <= SAME_SPOT:
			found = at
	return found


## `_fresh` for the step at `now`: kept while it was told every row struck since (the same step and
## no row made untold), else found afresh from the rows.
func _fresh_now(now: float) -> void:
	if _fresh_clock == now and _fresh_born == _tb_next_born:
		return
	_fresh_clock = now
	_fresh_born = _tb_next_born
	_fresh.clear()
	for at in _tb_on.size():
		if _tb_on[at] != 0 and _tb_struck[at] == now:
			_fresh.append(at)


## Row `at` struck at `now`: `_fresh` hears of it while it is this step's.
func _struck_now(at: int, now: float) -> void:
	if _fresh_clock != now:
		return
	if _fresh_born + 1 == _tb_next_born:
		# Made just now (`_row`).
		_fresh_born = _tb_next_born
	elif _fresh_born != _tb_next_born:
		return
	_fresh.append(at)


## A new row of `spell` striking `spot` (the strike is the caller's): its index.
func _row(spell: CompiledSpell, tag: int, actor: int, spot: Vector2, hit: HitProfile, chain: int, prev: int) -> int:
	var at: int = _tb_on.find(0)
	if at < 0:
		at = _tb_on.size()
		_grow(at * 2)
	_tb_on[at] = 1
	_tb_born[at] = _tb_next_born
	_tb_next_born += 1
	_tb_spell[at] = spell
	_tb_tag[at] = tag
	_tb_actor[at] = actor
	_tb_caster[at] = kit.caster()
	_tb_caster_seq[at] = kit.caster_seq()
	_tb_at[at] = spot
	_tb_age[at] = 0.0
	_tb_life[at] = maxf(spell.lifetime, 0.0)
	_tb_stack[at] = 1
	_tb_hit[at] = hit
	_tb_due[at] = 0
	_tb_chain[at] = maxi(chain, 0)
	_tb_prev[at] = prev
	_tb_struck[at] = kit.clock()
	_struck_now(at, _tb_struck[at])
	kit.shot_started(tag)
	return at


## Row `at`'s bolt strikes its spot: its card's `end_cue` there (once a row: stacked bolts are one
## look), every body within its `radius`, its caster's too, then its `blast`, `on expire` and its
## elements on the floor, then its chain's next strike.
func _strike(at: int) -> void:
	var spell: CompiledSpell = _tb_spell[at]
	var tag: int = _tb_tag[at]
	var actor: int = _tb_actor[at]
	var spot: Vector2 = _tb_at[at]
	var born: int = _tb_born[at]
	if kit.events != null and _tb_stack[at] == 1:
		kit.set_cue_tag(tag)
		kit.events.carrier_ended.emit(actor, spell.carrier_card_id, spot, Vector2.DOWN, spell.radius, spell.tint, spell.look)
		kit.set_cue_tag(0)
	kit.strike_round(spell, tag, actor, spot, Vector2.DOWN, spell.radius, _tb_hit[at])
	# What its strike set off may have ended it (a revoked build) or taken its row.
	if _tb_on[at] == 0 or _tb_born[at] != born:
		return
	kit.land(spell, tag, actor, spot, spell.radius)
	if spell.fires_on(TriggerBase.Event.EXPIRE):
		kit.fire_payloads(spell, TriggerBase.Event.EXPIRE, tag, actor, spot, Vector2.DOWN, null)
	if _tb_on[at] == 0 or _tb_born[at] != born:
		return
	_chain_on(at)


## Row `at` struck with chain jumps left and caught a foe (the one nearest its spot within its
## radius): the next foe in reach of the spot (never that one nor the one before) is struck from the
## sky the next step, on a row of its own with one jump fewer. A stacked bolt's jump stacks there too.
func _chain_on(at: int) -> void:
	if _tb_chain[at] <= 0:
		return
	var spell: CompiledSpell = _tb_spell[at]
	var spot: Vector2 = _tb_at[at]
	var caught: Node2D = kit.chain_target(_tb_actor[at], spot, null, 0, spell.radius)
	if caught == null or kit.chain_target(_tb_actor[at], spot, caught, _tb_prev[at], SpellLimits.CHAIN_RANGE * spell.reach_scale) == null:
		return
	var aim: Vector2 = kit.chain_point()
	if not aim.is_finite():
		return
	var key: int = kit.key_of(caught)
	for n in _tb_on.size():
		if _tb_on[n] != 0 and _tb_due[n] != 0 and _tb_tag[n] == _tb_tag[at] and _tb_hit[n] == _tb_hit[at] and _tb_at[n].distance_to(aim) <= SAME_SPOT:
			_tb_stack[n] += 1
			return
	var next: int = _row(spell, _tb_tag[at], _tb_actor[at], aim, _tb_hit[at], _tb_chain[at] - 1, key)
	_tb_caster[next] = _tb_caster[at]
	_tb_caster_seq[next] = _tb_caster_seq[at]
	_tb_due[next] = 1


## Row `at` is over: its look's time is out (its strike and what it left went off as it struck), or
## it ends early, quietly. The row is off before its end is told, so what that sets off may strike in it.
func _end(at: int) -> void:
	if _tb_on[at] == 0:
		return
	_tb_on[at] = 0
	var tag: int = _tb_tag[at]
	_tb_spell[at] = null
	_tb_hit[at] = null
	kit.shot_ended(tag)


## Makes room for `size` bolt rows (the new ones off).
func _grow(size: int) -> void:
	_tb_on.resize(size)
	_tb_born.resize(size)
	_tb_spell.resize(size)
	_tb_tag.resize(size)
	_tb_actor.resize(size)
	_tb_caster.resize(size)
	_tb_caster_seq.resize(size)
	_tb_at.resize(size)
	_tb_age.resize(size)
	_tb_life.resize(size)
	_tb_stack.resize(size)
	_tb_hit.resize(size)
	_tb_due.resize(size)
	_tb_chain.resize(size)
	_tb_prev.resize(size)
	_tb_struck.resize(size)


## Runs every bolt on by `delta` (one made meanwhile waits for the next step): a chain's waiting
## strike strikes, a struck bolt ages and ends when its look's time is out. Its strikes are cast by
## what cast it (a pull on its hit moves that); a shot that cast it and has ended leaves a point.
func step(delta: float) -> void:
	var first_new: int = _tb_next_born
	for at in _tb_on.size():
		if _tb_on[at] == 0 or _tb_born[at] >= first_new:
			continue
		if _tb_caster[at] >= 0 and kit.live_caster_shot(_tb_caster[at], _tb_caster_seq[at]) < 0:
			_tb_caster[at] = SpellRuntime.CASTER_POINT
		kit.cast_as(_tb_caster[at], _tb_caster_seq[at])
		if _tb_due[at] != 0:
			# A chain's strike: each bolt stacked on it strikes, as a cast's stacked bolts do.
			_tb_due[at] = 0
			_tb_struck[at] = kit.clock()
			_struck_now(at, _tb_struck[at])
			var bolts: int = _tb_stack[at]
			var born: int = _tb_born[at]
			_tb_stack[at] = 0
			for n in bolts:
				if _tb_on[at] == 0 or _tb_born[at] != born:
					break
				_tb_stack[at] += 1
				_strike(at)
		else:
			_tb_age[at] += delta
			if _tb_age[at] >= _tb_life[at]:
				_end(at)
		kit.cast_done()


## Ends the bolts of `tag` quietly (a revoked build).
func end_of(tag: int) -> void:
	# A row a hold's recast makes meanwhile (`shot_ended`) is not one of them.
	var first_new: int = _tb_next_born
	for at in _tb_on.size():
		if _tb_on[at] != 0 and _tb_tag[at] == tag and _tb_born[at] < first_new:
			_end(at)


## The bolts of `actor` end quietly (its caster closed).
func end_actor(actor: int) -> void:
	var first_new: int = _tb_next_born
	for at in _tb_on.size():
		if _tb_on[at] != 0 and _tb_actor[at] == actor and _tb_born[at] < first_new:
			_end(at)


## A snapshot restored (core/sim/snapshot.gd): `_fresh` is found afresh from the restored rows.
func rebuild_derived() -> void:
	_fresh.clear()
	_fresh_clock = NAN
	_fresh_born = -1


## Every bolt gone at once, quietly (`Spells.clear`).
func clear() -> void:
	_fresh.clear()
	_fresh_clock = NAN
	_tb_on.fill(0)
	_tb_spell.fill(null)
	_tb_hit.fill(null)


## What a viewer may know of the bolts now, into `view` (Feel's look: one typed read a frame): each
## struck bolt's id, spot, age and look's time, how many stack on it, its caster, tag, look, core
## colour, how wide it strikes and how many times its cards grew it, and its infusions (`strands`
## of them, at most `ThunderboltView.STRANDS`: each one's colour and element). A chain's strike not
## yet struck is not shown. Allocates nothing once `view` has held as many.
func read_view(view: ThunderboltView) -> void:
	view.bolts = 0
	for at in _tb_on.size():
		if _tb_on[at] == 0 or _tb_due[at] != 0 or _tb_spell[at] == null:
			continue
		var spell: CompiledSpell = _tb_spell[at]
		var r: int = view.bolts
		view.hold(r + 1)
		view.id[r] = _tb_born[at]
		view.at[r] = _tb_at[at]
		view.age[r] = _tb_age[at]
		view.life[r] = _tb_life[at]
		view.stack[r] = _tb_stack[at]
		view.caster[r] = _tb_actor[at]
		view.tag[r] = _tb_tag[at]
		view.look[r] = spell.look
		view.core[r] = spell.tint
		view.radius[r] = spell.radius
		view.grown[r] = spell.radius_scale
		view.set_strands(r, spell.element_ids, spell.infusion_looks)
		view.bolts = r + 1


## Bolts on over every caster, and row `at`'s spot and stack, for the tests.
func bolt_count() -> int:
	return _tb_on.count(1)


func bolt_on(at: int) -> bool:
	return at >= 0 and at < _tb_on.size() and _tb_on[at] != 0


func bolt_spot(at: int) -> Vector2:
	return _tb_at[at]


func bolt_stack(at: int) -> int:
	return _tb_stack[at]
