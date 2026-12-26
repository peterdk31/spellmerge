class_name CarrierLob
extends Carrier
## The Lob card's carrier (`&"lob"`; the owner, 2026-12-16: "An arcing shot thrown over enemies and
## low walls, its landing shadow on the floor; it bursts where it lands. Great for hitting behind
## cover").
##
## A shot thrown in an arc: it leaves the staff along the aim and comes down `ray_length` away (a
## reach card throws it farther), never farther than it flies in its `lifetime`; its time in the air that distance at its `speed`
## (`CasterMoves.move_seconds`, as a leap's: a faster one lands sooner, on a lower arc). While it
## flies it is in the air: it touches nothing, no body, no shot, no wall (it is no row of the
## projectile manager, so no shield, deflect, well, field or gate meets it either). Where it lands it
## bursts: it strikes every body within its `radius` once, outward from the spot, its caster's too
## (it left its caster long ago; `CarrierKit.strike_round`, a wall hiding none), and its card's
## `end_cue` shows the burst there. A spot inside a wall or past the room is not floor: it lands
## short of it, back along its throw (`_floor_short`). Its height is drawn only, never simulated:
## the looks draw it up its arc (`AirRules.height_at`, the one gravity of a leap) over its shadow on
## the floor, and mark where it will land (`read_view`, a `LobView`; gameplay/feel/lob_looks.gd).
##
## How the cards meet it is its tags alone (docs/CARRIERS.md):
## - **Homing** (`CarrierTraits.STEERABLE`) throws it onto a target: one picked at random within its
##   homing reach of where it is thrown from (at least its own throw, `homes_at_once`), landing on
##   that target's middle; nothing in reach, it lands where it was aimed.
## - **Chain** (`CarrierTraits.FLIES`): when its burst caught a foe, it is thrown on from where it
##   landed onto the next foe in reach of the one it landed nearest (`_chain_on`; never that one nor the
##   one before), an arc at its speed, once a jump, each landing bursting, before its bounces' hops.
## - **Bounce** (`CarrierTraits.ARC`) hops it on where it lands, once a bounce, along the way it
##   flew, HOP_SHARE of its last throw each time (a homing one onto a target in reach of the spot);
##   each landing bursts. A spot that is no floor (a wall, past the room) turns it back: it hops
##   the other way, as a bouncing shot turns at a wall.
## - **Return** (`CarrierTraits.ARC`) throws it home once it has landed for the last time (after its
##   bounces): an arc from where it came down to where its caster is then (a point that cast it: where
##   it was thrown from), landing and bursting there. That burst (and a blast with it) hurts its
##   caster as any of their own spells does, as a returning bolt does (the owner, 2026-12-17: "I
##   thought that all returned shots hurt me?"). That landing is its end.
## - **Hold** casts it again each time it lands (`CarrierTraits.REPEATING`), as a held Pulse rings
##   out again: a held lob keeps throwing.
## - Its triggers that fire while it flies (Timer, On Hurt, On Recast, On Near) fire from its
##   shadow on the floor (`LC_ROW`, `tip_of`), cast by that point. Its last landing is its end: its
##   `blast` and `on expire` go off there after its burst, cast by the spot; with no blast its
##   elements touch the floor round it, as wide as it bursts.
## - Not a `CarrierTraits.PROJECTILE`: it never meets a wall, so ghost, `on wall` and the cards that
##   change a path on the ground (linger, spiral, sticky, plow) do nothing on it; not a
##   `CarrierTraits.GUARD` (nothing in the air meets a shot); not an `CarrierTraits.OBJECT` (nothing
##   rides on a thing in the air).
##
## Its rows: the lobs in the air, which it keeps itself (`bind` makes them), starts (`shoot`), runs
## (`step`) and ends (`end_of`, `end_actor`, `clear`).

## Lob rows made at once; more when every one is in the air.
const ROWS_START: int = 16
## Each bounce's hop is this share of the throw before it.
const HOP_SHARE: float = 0.6
## How far back along its throw a landing that is no floor steps at a time, pixels, and the most
## steps it takes (past them it lands where it was thrown from).
const SHORT_STEP: float = 4.0
const SHORT_STEPS: int = 64
## How a lob's Return stands: it has none, it goes home after its last landing, it has been thrown
## home (so its next landing is its end).
const BACK_NONE: int = 0
const BACK_DUE: int = 1
const BACK_HOMING: int = 2

## The lobs in the air: ROWS_START rows at first, more when every one is on. Each keeps its spell
## and tag, the actor whose card it is, who casts it (`Spells._caster`, and its seq: what its
## strikes are cast by), where it was thrown from and where it lands, its way, its age and its whole
## time in the air, what it hits with, the hops its bounces have left, its chain's jumps left and the
## foe it landed nearest last (a target key), where it was first thrown from (a point caster's home)
## and how its Return stands (`BACK_*`).
var _lb_on: PackedByteArray = PackedByteArray()
var _lb_born: PackedInt64Array = PackedInt64Array()
var _lb_next_born: int = 0
var _lb_spell: Array[CompiledSpell] = []
var _lb_tag: PackedInt64Array = PackedInt64Array()
var _lb_actor: PackedInt32Array = PackedInt32Array()
var _lb_caster: PackedInt32Array = PackedInt32Array()
var _lb_caster_seq: PackedInt64Array = PackedInt64Array()
var _lb_from: PackedVector2Array = PackedVector2Array()
var _lb_to: PackedVector2Array = PackedVector2Array()
var _lb_dir: PackedVector2Array = PackedVector2Array()
var _lb_age: PackedFloat32Array = PackedFloat32Array()
var _lb_time: PackedFloat32Array = PackedFloat32Array()
var _lb_hit: Array[HitProfile] = []
var _lb_hops: PackedInt32Array = PackedInt32Array()
var _lb_chain: PackedInt32Array = PackedInt32Array()
var _lb_prev: PackedInt64Array = PackedInt64Array()
var _lb_home: PackedVector2Array = PackedVector2Array()
var _lb_back: PackedByteArray = PackedByteArray()


func id() -> StringName:
	return &"lob"


## What draws its look: Feel, from one typed read of its lobs a frame (`read_view`).
func look_drawer() -> int:
	return LOOK_NONE


## The lobs of the runtime `spells` (its bound `lob` carrier, `Spells.carrier`), for what reads its
## own getters (the tests).
static func of(spells: SpellRuntime) -> CarrierLob:
	return spells.carrier(&"lob") as CarrierLob


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.STEERABLE | CarrierTraits.REPEATING | CarrierTraits.ARC | CarrierTraits.FLIES


func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SPEED | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD


## Where it will land is known at once (a homing one's too): its homing looks at least as far as it
## is thrown (`homing_range`).
func homes_at_once() -> bool:
	return true


## After the pulses (6).
func step_order() -> int:
	return 7


## Its hits feel like an explosion (`HitProfile.kind`).
func hit_kind() -> StringName:
	return &"burst"


func required_fields() -> Dictionary:
	return {
		"ray_length": "A lob needs a `ray_length` (how far it is thrown) above 0.",
		"speed": "A lob needs a `speed` (its distance at that speed is its time in the air) above 0.",
		"radius": "A lob needs a `radius` (how far round where it lands it bursts) above 0.",
	}


## How far it is thrown: its `ray_length`, but never farther than it flies in its `lifetime` at its
## `speed` (a Point Blank drops it at the staff's tip, a slow one short): where it lands, its
## burst's middle (an AI's sense of it, a telegraph).
func reach_of(spell: CompiledSpell) -> float:
	return minf(CasterMoves.move_distance(spell.ray_length, spell.speed, spell.lifetime), _most(spell))


## The farthest a lob of `spell` flies in its life (INF with no speed or life to say).
static func _most(spell: CompiledSpell) -> float:
	return spell.speed * spell.lifetime if spell.speed > 0.0 and spell.lifetime > 0.0 else INF


## A reach card throws it farther, and keeps it in the air as much longer, so it really reaches
## that far (its throw is never farther than it flies in its life, `reach_of`).
func stretch_reach(spell: CompiledSpell, mult: float) -> void:
	spell.ray_length *= mult
	spell.lifetime *= mult


## Makes this carrier's rows for `runtime`, which casts it.
func bind(runtime_kit: CarrierKit, staff_poses: StaffPoses) -> void:
	super(runtime_kit, staff_poses)
	_grow(ROWS_START)


## One lob of a launch, thrown from `origin` along `heading`: its landing is its throw along it,
## or, with homing, a target in reach. One that falls (Skyfall: cast from the hole up the screen)
## lands on the floor line below where its throw would end (`CarrierKit.on_floor`): on the spot under
## the hole, its fan's lobs beside it, never its whole throw on down the screen.
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, _direction: Vector2, heading: Vector2, _n: int, _count: int, _source: Node, _lifetime: float, chain: int, prev: int) -> int:
	if not origin.is_finite() or not heading.is_finite() or heading.is_zero_approx():
		return 0
	var at: int = _lb_on.find(0)
	if at < 0:
		at = _lb_on.size()
		_grow(at * 2)
	_lb_on[at] = 1
	_lb_born[at] = _lb_next_born
	_lb_next_born += 1
	_lb_spell[at] = spell
	_lb_tag[at] = tag
	_lb_actor[at] = actor
	_lb_caster[at] = kit.caster()
	_lb_caster_seq[at] = kit.caster_seq()
	_lb_hit[at] = spell.echo_hit if kit.is_echo(spell) else null
	_lb_hops[at] = kit.bounces(spell)
	_lb_chain[at] = chain
	_lb_prev[at] = prev
	_lb_home[at] = origin
	_lb_back[at] = BACK_DUE if spell.behaviour(ModifierBase.Behaviour.RETURN) > 0.0 else BACK_NONE
	var way: Vector2 = heading.normalized()
	var aimed: Vector2 = origin + way * reach_of(spell)
	if is_finite(kit.floor_now()):
		aimed = kit.on_floor(spell, aimed)
	_throw(at, origin, way, aimed, true)
	kit.shot_started(tag)
	if kit.events != null:
		kit.set_cue_tag(tag)
		kit.events.carrier_shown.emit(actor, spell.carrier_card_id, origin, _lb_dir[at], _lb_from[at].distance_to(_lb_to[at]), spell.tint, spell.look)
		kit.set_cue_tag(0)
	kit.live_join(spell, tag, SpellRuntime.LC_ROW, at, _lb_born[at], true, spell.lifetime, origin, _lb_dir[at])
	return 1


## Throws lob `at` from `from` onto `to` (with `seeks`, a homing one onto a target in its reach
## instead), landing short of what is no floor, and starts its time in the air; `way` is its way
## when `to` is `from`.
func _throw(at: int, from: Vector2, way: Vector2, to: Vector2, seeks: bool) -> void:
	var spell: CompiledSpell = _lb_spell[at]
	if not to.is_equal_approx(from):
		way = from.direction_to(to)
	if seeks and spell.homing_range > 0.0:
		var goal: Vector2 = kit.pick_target(_lb_actor[at], from, spell.homing_range)
		if goal.is_finite() and not goal.is_equal_approx(from):
			way = from.direction_to(goal)
			# On the target, but never farther than it flies in its life (as an aimed throw).
			to = from + way * minf(from.distance_to(goal), _most(spell))
	to = _floor_short(from, to)
	_lb_from[at] = from
	_lb_to[at] = to
	_lb_dir[at] = way
	_lb_age[at] = 0.0
	# Its distance at its speed; one that goes nowhere (a wall at the staff) lands at once.
	var length: float = from.distance_to(to)
	_lb_time[at] = length / spell.speed if length > 0.0 and spell.speed > 0.0 else 0.0


## Where a lob thrown from `from` toward `to` comes down: `to`, or, when that is in a wall or past
## the room, the first floor back along its throw (SHORT_STEP at a time); `from` with none.
func _floor_short(from: Vector2, to: Vector2) -> Vector2:
	var grid: RoomGrid = kit.projectiles.grid() if kit.projectiles != null else null
	if grid == null or not grid.circle_blocked(to, 0.0):
		return to
	var length: float = from.distance_to(to)
	var back: Vector2 = from.direction_to(to)
	for n in range(1, SHORT_STEPS + 1):
		var along: float = length - SHORT_STEP * float(n)
		if along <= 0.0:
			break
		var at: Vector2 = from + back * along
		if not grid.circle_blocked(at, 0.0):
			return at
	return from


## Runs lob `at` on by `delta`: it lands when its time in the air is out.
func _lob_step(at: int, delta: float) -> void:
	_lb_age[at] += delta
	if _lb_age[at] >= _lb_time[at]:
		_land(at)


## Lob `at` lands: it bursts there; with a hop left it is
## thrown on from there, then, with a Return, home to its caster; else it is over.
func _land(at: int) -> void:
	# In the air it crosses no flower bed: it takes what the one it lands in lends.
	var spell: CompiledSpell = kit.beds().lent_at(_lb_spell[at], _lb_to[at])
	_lb_hit[at] = kit.beds().hit_as(_lb_spell[at], spell, _lb_hit[at])
	_lb_spell[at] = spell
	var tag: int = _lb_tag[at]
	var actor: int = _lb_actor[at]
	var spot: Vector2 = _lb_to[at]
	var way: Vector2 = _lb_dir[at]
	var born: int = _lb_born[at]
	if kit.events != null:
		kit.set_cue_tag(tag)
		kit.events.carrier_ended.emit(actor, spell.carrier_card_id, spot, way, spell.radius, spell.tint, spell.look)
		kit.set_cue_tag(0)
	kit.strike_round(spell, tag, actor, spot, way, spell.radius, _lb_hit[at])
	# What its burst set off may have ended it (a revoked build) or taken its row.
	if _lb_on[at] == 0 or _lb_born[at] != born:
		return
	if _chain_on(at, spot):
		_shown(at)
		return
	if _lb_hops[at] > 0:
		_lb_hops[at] -= 1
		var hop: float = _lb_from[at].distance_to(spot) * HOP_SHARE
		_throw(at, spot, way, spot + _hop_way(spot, way, hop) * hop, true)
		_shown(at)
		return
	if _lb_back[at] == BACK_DUE:
		_lb_back[at] = BACK_HOMING
		_throw(at, spot, way, kit.caster_place(actor, _lb_home[at]), false)
		_shown(at)
		return
	_end(at, true)


## Lob `at` landed at `spot` with chain jumps left and its burst caught a foe (the one nearest the
## spot within its radius): it is thrown on from there onto the next foe in reach of the spot
## (`CarrierKit.chain_target`; never that one nor the one it landed nearest before), one jump fewer.
## True when it was; false with no jump left, no foe caught or none in reach.
func _chain_on(at: int, spot: Vector2) -> bool:
	if _lb_chain[at] <= 0:
		return false
	var spell: CompiledSpell = _lb_spell[at]
	var caught: Node2D = kit.chain_target(_lb_actor[at], spot, null, 0, spell.radius)
	if caught == null or kit.chain_target(_lb_actor[at], spot, caught, _lb_prev[at]) == null:
		return false
	var aim: Vector2 = kit.chain_point()
	if not aim.is_finite() or aim.is_equal_approx(spot):
		return false
	_lb_chain[at] -= 1
	_lb_prev[at] = kit.key_of(caught)
	_throw(at, spot, spot.direction_to(aim), aim, false)
	return true


## The way a bounce's hop of `hop` pixels from `spot` goes: on along `way`, or, when that comes
## down on no floor (a wall, past the room), back the other way, as a bouncing shot turns at a
## wall.
func _hop_way(spot: Vector2, way: Vector2, hop: float) -> Vector2:
	var grid: RoomGrid = kit.projectiles.grid() if kit.projectiles != null else null
	if grid == null or hop <= 0.0 or not grid.circle_blocked(spot + way * hop, 0.0):
		return way
	return -way


## Lob `at` is thrown again from where it landed (a hop, or home): its look starts its new arc.
func _shown(at: int) -> void:
	if kit.events == null:
		return
	var spell: CompiledSpell = _lb_spell[at]
	kit.set_cue_tag(_lb_tag[at])
	kit.events.carrier_shown.emit(_lb_actor[at], spell.carrier_card_id, _lb_from[at], _lb_dir[at], _lb_from[at].distance_to(_lb_to[at]), spell.tint, spell.look)
	kit.set_cue_tag(0)


## Lob `at` is over. With `finished` (it landed for the last time), its `blast` and `on expire`
## payload happen where it landed, along the way it flew (with no blast, its elements touch the
## floor round it as wide as it burst: `CarrierKit.land`); one ended early ends quietly. The row is
## off before either, so what they set off may throw a lob in it.
func _end(at: int, finished: bool) -> void:
	if _lb_on[at] == 0:
		return
	_lb_on[at] = 0
	var spell: CompiledSpell = _lb_spell[at]
	var tag: int = _lb_tag[at]
	var actor: int = _lb_actor[at]
	var spot: Vector2 = _lb_to[at]
	var way: Vector2 = _lb_dir[at]
	_lb_spell[at] = null
	_lb_hit[at] = null
	if finished and spell != null:
		kit.land(spell, tag, actor, spot, spell.radius)
		if spell.fires_on(TriggerBase.Event.EXPIRE):
			kit.fire_payloads(spell, TriggerBase.Event.EXPIRE, tag, actor, spot, way, null)
	kit.shot_ended(tag)


## Makes room for `size` lob rows (the new ones off).
func _grow(size: int) -> void:
	_lb_on.resize(size)
	_lb_born.resize(size)
	_lb_spell.resize(size)
	_lb_tag.resize(size)
	_lb_actor.resize(size)
	_lb_caster.resize(size)
	_lb_caster_seq.resize(size)
	_lb_from.resize(size)
	_lb_to.resize(size)
	_lb_dir.resize(size)
	_lb_age.resize(size)
	_lb_time.resize(size)
	_lb_hit.resize(size)
	_lb_hops.resize(size)
	_lb_chain.resize(size)
	_lb_prev.resize(size)
	_lb_home.resize(size)
	_lb_back.resize(size)


## Where lob `at`'s shadow is on the floor now (its place under its arc).
func _ground(at: int) -> Vector2:
	var time: float = _lb_time[at]
	var share: float = clampf(_lb_age[at] / time, 0.0, 1.0) if time > 0.0 else 1.0
	return _lb_from[at].lerp(_lb_to[at], share)


## Where lob `at` is (its shadow on the floor) while it is the lob born `born`: where its timer and
## `on hurt` payloads leave from; INF once it has ended.
func tip_of(at: int, born: int) -> Vector2:
	return _ground(at) if at >= 0 and at < _lb_on.size() and _lb_on[at] != 0 and _lb_born[at] == born else Vector2.INF


## See `Carrier.stand`.
func stand(rows: StandingRows) -> void:
	rows.park(_lb_on, _lb_actor, _lb_born)


## Runs every lob in the air on by `delta` (one thrown meanwhile, by a payload, waits for the next).
## Its strikes are cast by what cast it (a pull on its hit moves that); a shot that cast it and has
## ended leaves a point.
func step(delta: float) -> void:
	var first_new: int = _lb_next_born
	for at in _lb_on.size():
		if _lb_on[at] != 0 and _lb_born[at] < first_new:
			if _lb_caster[at] >= 0 and kit.live_caster_shot(_lb_caster[at], _lb_caster_seq[at]) < 0:
				_lb_caster[at] = SpellRuntime.CASTER_POINT
			kit.cast_as(_lb_caster[at], _lb_caster_seq[at])
			_lob_step(at, delta)
			kit.cast_done()


## Ends the lobs of `tag` quietly (a revoked build, a hold switched off).
func end_of(tag: int) -> void:
	for at in _lb_on.size():
		if _lb_on[at] != 0 and _lb_tag[at] == tag:
			_end(at, false)


## The lobs of `actor` end quietly (its caster closed).
func end_actor(actor: int) -> void:
	for at in _lb_on.size():
		if _lb_on[at] != 0 and _lb_actor[at] == actor:
			_end(at, false)


## Every lob gone at once, quietly (`Spells.clear`).
func clear() -> void:
	_lb_on.fill(0)
	_lb_spell.fill(null)
	_lb_hit.fill(null)


## What a viewer may know of the lobs in the air now, into `view` (Feel's look: one typed read a
## frame): each lob's id, where it was thrown from and lands, how far through its time in the air it
## is and that time, its caster, tag, look, core colour and burst. Allocates nothing once `view` has
## held as many.
func read_view(view: LobView) -> void:
	view.lobs = 0
	for at in _lb_on.size():
		if _lb_on[at] == 0 or _lb_spell[at] == null:
			continue
		var r: int = view.lobs
		view.hold(r + 1)
		var time: float = _lb_time[at]
		view.id[r] = _lb_born[at]
		view.from[r] = _lb_from[at]
		view.to[r] = _lb_to[at]
		view.share[r] = clampf(_lb_age[at] / time, 0.0, 1.0) if time > 0.0 else 1.0
		view.seconds[r] = time
		view.caster[r] = _lb_actor[at]
		view.tag[r] = _lb_tag[at]
		view.look[r] = _lb_spell[at].look
		view.core[r] = _lb_spell[at].tint
		view.radius[r] = _lb_spell[at].radius
		view.grown[r] = _lb_spell[at].radius_scale
		view.lobs = r + 1


## Lobs in the air over every caster, and where row `at` lands and is now, for the tests.
func lob_count() -> int:
	return _lb_on.count(1)


func lob_on(at: int) -> bool:
	return at >= 0 and at < _lb_on.size() and _lb_on[at] != 0


func lob_landing(at: int) -> Vector2:
	return _lb_to[at]


func lob_ground(at: int) -> Vector2:
	return _ground(at)
