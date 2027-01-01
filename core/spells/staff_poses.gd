class_name StaffPoses
extends RefCounted
## The staff animation of each actor's body (`CarrierCard.staff_pose`), kept by the spell runtime
## (`Spells`, which owns it): `start` plays a carrier's keys from its cast, `end_strike` cuts its
## strike short when the carrier's last shot ends, and `staff_pose` and the other getters (read
## through `Spells.poses`) give the body's look where the staff is now. A carrier no staff holds
## plays its animation with no actor (`stand_in_wind`, `read_stand_in`: its stand-in's, worked out
## from its keys and its row's age alone, with no state here).

## Not state: memos of what the state says (the pose worked out last, `_pose_out*`, and which
## animations are over, `_pose_ended`), cleared wherever the state they follow is written and after a
## restore (`rebuild_derived`).
const DERIVED: Array[StringName] = [&"_pose_out", &"_pose_out_mood", &"_pose_out_actor", &"_pose_out_clock", &"_pose_ended", &"look_rows", &"_look_state", &"_looks_open", &"_one_look", &"looks_native", &"_pose_edits", &"_leaving_actor", &"_leaving_gap", &"_leaving_wind", &"_begun"]

## actor -> its body's last staff animation (`staff_pose`): when it began (INF for none), the
## carrier's wind-up and strike in seconds (its strike ends early when its last shot does: the tag
## it plays for), the aim locked at the cast, which way it turns (a swing's side), its keys
## (`CarrierCard.packed_pose`), the carrier's tint (its glow's colour), and where the staff was when it
## began (POSE_CHANNELS numbers a body, in its own frame: what the first key starts from).
var _pose_start: PackedFloat64Array = PackedFloat64Array()
var _pose_wind: PackedFloat32Array = PackedFloat32Array()
var _pose_strike: PackedFloat32Array = PackedFloat32Array()
var _pose_tag: PackedInt64Array = PackedInt64Array()
var _pose_dir: PackedVector2Array = PackedVector2Array()
## 1 when the animation keeps the aim of the cast (a swing, a slam: their aim is locked), 0 when
## it turns with the live aim (a held beam follows it).
var _pose_lock: PackedByteArray = PackedByteArray()
var _pose_side: PackedInt32Array = PackedInt32Array()
var _pose_keys: Array[PackedFloat32Array] = []
var _pose_tint: PackedColorArray = PackedColorArray()
var _pose_from: PackedFloat32Array = PackedFloat32Array()
## Where the animation's carrier strikes, as an offset from the hand (`Carrier.strike_point`, short
## of a wall; INF for nowhere): where its `land` channel puts the drawn tip, and where a form drawn
## out to it ends (a lash, a flail's head: `StaffForm.reach`). For an animation that
## turns with the live aim (a cast winding up) it is worked out again along that aim when read.
var _pose_land: PackedVector2Array = PackedVector2Array()
## How far from the hand at most it strikes (`Carrier.lands_within`): found as it begins and, for one that turns with the live
## aim, at each step (`step`), since a look may not ask it.
var _pose_within: PackedFloat32Array = PackedFloat32Array()
## How far (radians) the carrier `actor` holds has turned its staff round the hand on top of its
## animation (`turn_staff`: a flail's whirl, a chakram's catch), until the next animation.
var _pose_turned: PackedFloat32Array = PackedFloat32Array()
## The card each animation plays for (its carrier's `strike_point` along the live aim).
var _pose_spell: Array[CompiledSpell] = []
## How many times `_pose_keys` and `_pose_spell` were written (a pose begun, `clear`, a restore): a
## copy takes those two lists only when it changed (`StaffPosesSeen.copy_from`, perf plan T4-11i2).
## Not state: a count of writes, never read by the simulation.
var _pose_edits: int = 0
## The blow of each animation: its last wind key, which keeps its card's own pace however long the
## wind-up is (a charged slam still comes down fast), or -1 when none does (a single wind key, a
## spell timed for no wind-up); and the seconds each wind key before it is at a fraction of 1,
## so those keys share the rest (the wind-up itself when there is no blow).
var _pose_blow: PackedInt32Array = PackedInt32Array()
var _pose_lead: PackedFloat32Array = PackedFloat32Array()
## The pose worked out last (`_pose_now`), for whom and when: the channels and the mood.
var _pose_out: PackedFloat32Array = PackedFloat32Array()
var _pose_out_mood: int = 0
var _pose_out_actor: int = -1
var _pose_out_clock: float = -1.0
## 1 once the animation that began at `_pose_start` is past its last key (`_pose_now`). It stays
## over as the clock goes on, so it is not worked out again: a body that cast once is asked for its
## pose by its looks every step, and each answer walked the keys. Cleared when a new one starts or
## its strike is cut, and after a snapshot (the clock may be earlier).
var _pose_ended: PackedByteArray = PackedByteArray()
## The actors an animation was begun for (each once, in no order that matters; an actor leaves as its
## caster closes): where a walk over the animations looks, never at every slot of the actor table. Asking
## all 1024 each tick for the few staffs that move was 0.75 ms of a tick on the web (2026-12-29).
var _begun: PackedInt32Array = PackedInt32Array()
## The looks' table (perf plan F4: `begin_looks` fills it for a drawn frame's bodies in one call):
## `Look.SIZE` numbers an actor, as `read_look` writes them, at `actor * Look.SIZE`; which actors'
## rows the open pass read (0 not read, 1 playing none, 2 playing), and whether a pass is open (a look
## reads its row then, `look_row`); and one look's numbers read outside a pass. View: what the state
## says, never state.
var look_rows: PackedFloat32Array = PackedFloat32Array()
var _look_state: PackedByteArray = PackedByteArray()
var _looks_open: bool = false
var _one_look: PackedFloat32Array = PackedFloat32Array()
## Numbers a pose has: CarrierCard.POSE_CHANNELS (turn, lift, push, glow, stretch, shake, land, form).
const POSE_CHANNELS: int = 8
## What `staff_infusions` answers with no spell (never written).
const NO_INFUSIONS: PackedColorArray = []
## The "hold" phase's number (`CarrierCard.POSE_PHASES`), looked up once.
const HOLD_PHASE: int = CarrierCard.POSE_PHASES["hold"]
## Where `land` and `form` are among them.
const LAND: int = 6
const FORM: int = 7

## The runtime this belongs to (`CarrierKit`): its clock and its actors' aims.
var kit: CarrierKit = null

## The cast leaving now (`leaving`, set only while its carriers launch; scratch, never across a
## step): whose it is and the seconds after it before that staff may cast again (its
## `CompiledCast.delay`; INF while none leaves).
var _leaving_actor: int = -1
var _leaving_gap: float = INF
var _leaving_wind: float = 0.0
## The most times faster than their keys an animation's `after` keys play (`rates_for`): past it, its
## strike is shortened too, where it follows the animation, else the rest is cut short (eased, as any
## new cast does); and the most times faster a strike plays.
const AFTER_MOST: float = 4.0
const STRIKE_MOST: float = 8.0
## A strike is never made shorter than this (seconds; three steps), so it is still seen to move: a
## short one (a swing's 0.06 s sweep) is barely shortened at all.
const STRIKE_LEAST: float = 0.05


func _init(runtime_kit: CarrierKit) -> void:
	kit = runtime_kit
	_pose_start.resize(SpellRuntime.ACTORS)
	_pose_wind.resize(SpellRuntime.ACTORS)
	_pose_strike.resize(SpellRuntime.ACTORS)
	_pose_dir.resize(SpellRuntime.ACTORS)
	_pose_side.resize(SpellRuntime.ACTORS)
	_pose_turned.resize(SpellRuntime.ACTORS)
	_pose_keys.resize(SpellRuntime.ACTORS)
	_pose_tag.resize(SpellRuntime.ACTORS)
	_pose_lock.resize(SpellRuntime.ACTORS)
	_pose_tint.resize(SpellRuntime.ACTORS)
	_pose_land.resize(SpellRuntime.ACTORS)
	_pose_within.resize(SpellRuntime.ACTORS)
	_pose_spell.resize(SpellRuntime.ACTORS)
	_pose_blow.resize(SpellRuntime.ACTORS)
	_pose_lead.resize(SpellRuntime.ACTORS)
	_pose_from.resize(SpellRuntime.ACTORS * POSE_CHANNELS)
	_pose_out.resize(POSE_CHANNELS)
	_pose_ended.resize(SpellRuntime.ACTORS)
	look_rows.resize(SpellRuntime.ACTORS * Look.SIZE)
	_look_state.resize(SpellRuntime.ACTORS)
	_one_look.resize(Look.SIZE)
	clear()


## The clock the animations run by and `actor`'s live aim: the runtime's (`CarrierKit.clock`,
## `aim_dir`). The copy the views read while the runtime's view is detached answers with what it was
## handed (`StaffPosesSeen`).
func _now() -> float:
	return kit.clock()


func _aim(actor: int) -> Vector2:
	return kit.aim_dir(actor)


## No actor's staff moves (`Spells.clear`).
func clear() -> void:
	_pose_start.fill(INF)
	_pose_spell.fill(null)
	_pose_edits += 1
	_pose_turned.fill(0.0)
	_begun.clear()
	_forget_worked_out()


## After a snapshot gave the state back: nothing is known worked out (the clock may be earlier).
func rebuild_derived() -> void:
	_forget_worked_out()
	_begun.clear()
	for actor in SpellRuntime.ACTORS:
		if is_finite(_pose_start[actor]):
			_begun.append(actor)
	# Its lists are the snapshot's now: a copy takes them again.
	_pose_edits += 1


## The memos (DERIVED) forgotten: the next ask works the pose out from the state.
func _forget_worked_out() -> void:
	_pose_out_actor = -1
	_pose_out_clock = -1.0
	_pose_ended.resize(SpellRuntime.ACTORS)
	_pose_ended.fill(0)


## `actor`'s staff does not move (a caster opened or closed under its id).
func reset_actor(actor: int) -> void:
	_pose_start[actor] = INF
	_pose_turned[actor] = 0.0
	_pose_ended[actor] = 0
	var at: int = _begun.find(actor)
	if at >= 0:
		_begun.remove_at(at)


## The staffs of those whose time stands still (`StoppedTime`) stay as they are: their animations began
## later by the step.
func stand(rows: StandingRows) -> void:
	for actor: int in _begun:
		if is_finite(_pose_start[actor]) and rows.holds(actor):
			_pose_start[actor] += rows.delta
			_pose_edits += 1


## When `actor`'s last staff animation began (INF for none): one cast's carriers start one.
func started_at(actor: int) -> float:
	return _pose_start[actor]


## How long the strike of a spell of `carrier` lasts for its staff animation (`CarrierCard.staff_pose`): the working time
## of a carrier the staff keeps working (a beam's or dash's `lifetime`, a held one's until its
## last shot ends); none for one that leaves the staff (a bolt, a rune, a beam that circles: Orbit).
static func strike_of(carrier: Carrier, spell: CompiledSpell, lifetime: float) -> float:
	return maxf(lifetime, 0.0) if carrier.holds_staff() and not Orbit.orbits_on(spell, carrier) else 0.0


## The cast of `actor` leaving now is followed by `gap` seconds before its staff may cast again, and `wind` more of
## wind-up before that one leaves (`SpellCasts`, round its carriers' launch; -1 and INF once they have): what
## `leave_rates` and `leaving_period` read. Returns what they were, to be put back (a cast made while another leaves).
func leaving(actor: int, gap: float, wind: float) -> Vector3:
	var was: Vector3 = Vector3(float(_leaving_actor), _leaving_gap, _leaving_wind)
	_leaving_actor = actor
	_leaving_gap = gap
	_leaving_wind = wind
	return was


## The seconds after the cast leaving now before `actor`'s staff may cast again (`leaving`), INF
## when no cast of its leaves now (a payload, a point's cast).
func leaving_gap(actor: int) -> float:
	return _leaving_gap if actor >= 0 and actor == _leaving_actor else INF


## The seconds from the cast leaving now to the next like it of `actor`'s staff, its button held: `leaving_gap` and the
## wind-up after it.
func leaving_period(actor: int) -> float:
	return leaving_gap(actor) + _leaving_wind


## How many times faster than its keys `spell`'s animation plays on `actor`'s staff from its cast
## leaving now (`rates_for` with `leaving_gap`): (1, 1) unless its staff may cast again before it is
## over. `strike` is its strike in seconds at its card's pace, and `follows` whether that strike may
## play faster too (a carrier whose hits follow its animation: a swing's sweep, a flail's whirl, which
## then strikes for `strike` / x), else it is the carrier's own working time (a beam's).
## Another carrier of the same cast whose spell's animation does not play (one began this step for
## another spell) keeps its own pace: (1, 1).
func leave_rates(actor: int, spell: CompiledSpell, strike: float, follows: bool) -> Vector2:
	if actor >= 0 and actor < SpellRuntime.ACTORS and _pose_start[actor] == _now() and (_pose_spell[actor] == null or _pose_spell[actor].as_compiled() != spell.as_compiled()):
		return Vector2.ONE
	return rates_for(spell.staff_pose, strike, leaving_gap(actor), follows)


## How many times faster than its keys an animation of `keys` plays once its cast has left, so all
## of it (its strike, then its `after` keys) is played before its staff may cast again `gap` seconds
## on (the owner, 2026-12-17: "the animations should play faster, so they still animate fully"): x
## for its strike, y for its `after` keys, never below 1. Its wind-up is not in it (the cast's own,
## already as fast as its cards make it). The `after` keys go faster first, up to AFTER_MOST; only
## then a strike that `follows` (`leave_rates`) is shortened, up to STRIKE_MOST and never below
## STRIKE_LEAST, so a strike that fits
## keeps its card's pace (its hits too). Past both, the next cast cuts the rest short, eased.
static func rates_for(keys: PackedFloat32Array, strike: float, gap: float, follows: bool) -> Vector2:
	var after: float = after_of(keys)
	var work: float = maxf(strike, 0.0)
	if not is_finite(gap) or after + work <= gap:
		return Vector2.ONE
	# A staff that may cast again at once: as fast as an animation goes.
	gap = maxf(gap, 0.0)
	if after > 0.0 and gap - work >= after / AFTER_MOST:
		return Vector2(1.0, after / (gap - work))
	if not follows and work >= gap:
		# Its carrier still works when its staff may cast again (a held beam): nothing to fit.
		return Vector2.ONE
	if not follows or work <= 0.0:
		return Vector2(1.0, AFTER_MOST if after > 0.0 else 1.0)
	var room: float = gap - after / AFTER_MOST
	var most: float = clampf(work / STRIKE_LEAST, 1.0, STRIKE_MOST)
	var strike_rate: float = minf(work / room, most) if room > 0.0 else most
	return Vector2(maxf(strike_rate, 1.0), AFTER_MOST if after > 0.0 else 1.0)


## Seconds the `after` keys of `keys` take past the strike (the last one's `at`; 0 for none).
static func after_of(keys: PackedFloat32Array) -> float:
	var stride: int = CarrierCard.POSE_STRIDE
	var after: int = CarrierCard.POSE_PHASES["after"]
	var most: float = 0.0
	for k in keys.size() / stride:
		if roundi(keys[k * stride + CarrierCard.PK_PHASE]) == after:
			most = maxf(most, keys[k * stride + CarrierCard.PK_AT])
	return most


## `keys` with their `after` keys `rate` times sooner (a copy; `keys` itself for a rate of 1 or
## less). Its wind, strike and hold keys are fractions of, or rounds within, times given apart.
static func faster(keys: PackedFloat32Array, rate: float) -> PackedFloat32Array:
	if rate <= 1.0:
		return keys
	var out: PackedFloat32Array = keys.duplicate()
	var stride: int = CarrierCard.POSE_STRIDE
	var after: int = CarrierCard.POSE_PHASES["after"]
	for k in out.size() / stride:
		if roundi(out[k * stride + CarrierCard.PK_PHASE]) == after:
			out[k * stride + CarrierCard.PK_AT] /= rate
	return out


## Starts `actor`'s staff animation for `spell` (its `staff_pose`, cast with `tag`) now: `wind` and
## `strike` seconds of wind-up and strike, the aim `dir` locked now, turning `side` (1, or -1 for a
## backhand). It starts from where the last one has the staff now, so a new cast never jumps.
## `rate` (`leave_rates`' y) plays its `after` keys that many times faster (a strike that follows the
## animation is passed already shortened), so it is over before its staff casts again.
func start(actor: int, spell: CompiledSpell, tag: int, wind: float, strike: float, dir: Vector2, side: int, lock: bool = false, rate: float = 1.0) -> void:
	var at: int = actor * POSE_CHANNELS
	var was: Vector2 = staff_pose_dir(actor)
	if was.is_zero_approx():
		for c in POSE_CHANNELS:
			_pose_from[at + c] = 0.0
	else:
		_pose_now(actor)
		var heading: float = DMath.angle(was) + deg_to_rad(_pose_out[0]) * _pose_side[actor] + _pose_turned[actor]
		for c in POSE_CHANNELS:
			_pose_from[at + c] = _pose_out[c]
		_pose_from[at] = rad_to_deg(angle_difference(DMath.angle(dir), heading)) * side
	_pose_out_actor = -1
	_pose_turned[actor] = 0.0
	_pose_ended[actor] = 0
	if spell.staff_pose.is_empty():
		_pose_start[actor] = INF
		return
	_pose_start[actor] = _now()
	if not _begun.has(actor):
		_begun.append(actor)
	_pose_wind[actor] = wind
	_pose_strike[actor] = strike
	_pose_tag[actor] = tag
	_pose_dir[actor] = dir
	_pose_lock[actor] = 1 if lock else 0
	_pose_side[actor] = side
	_pose_keys[actor] = faster(spell.staff_pose, rate)
	_pose_tint[actor] = spell.tint
	_pose_spell[actor] = spell
	_pose_edits += 1
	_pose_within[actor] = _within(actor, spell, dir)
	_pose_land[actor] = _land_point(actor, spell, dir)
	_time_wind(actor, spell, wind)


## Times the wind keys of `actor`'s animation for `spell` over `wind` seconds: they are fractions
## of the wind-up their card is timed for (`CompiledSpell.pose_wind_up`). A shorter wind-up (faster
## casting) plays them all faster; a longer one (a charge, a staff's own wind-up) is spent on the
## keys before the last, and the last, the blow into the release, keeps its card's pace: a slam
## charged for 2 s more raises its hammer slowly and still smashes it down in a blink.
func _time_wind(actor: int, spell: CompiledSpell, wind: float) -> void:
	var keys: PackedFloat32Array = spell.staff_pose
	var stride: int = CarrierCard.POSE_STRIDE
	var last: int = -1
	var before: int = -1
	for k in keys.size() / stride:
		if roundi(keys[k * stride + CarrierCard.PK_PHASE]) == CarrierCard.POSE_PHASES["wind"]:
			before = last
			last = k
	_pose_blow[actor] = -1
	_pose_lead[actor] = wind
	if before < 0 or spell.pose_wind_up <= 0.0 or wind <= spell.pose_wind_up:
		return
	var at_last: float = keys[last * stride + CarrierCard.PK_AT]
	var at_before: float = keys[before * stride + CarrierCard.PK_AT]
	if at_before <= 0.0:
		return
	var blow: float = maxf(at_last - at_before, 0.0) * spell.pose_wind_up
	_pose_blow[actor] = last
	_pose_lead[actor] = maxf(at_last * wind - blow, 0.0) / at_before


## Finds how far out each animation that turns with the live aim strikes at most now (`Spells.step`, after its carriers), but
## for those whose time stands still (`StoppedTime`): their staffs stay as they are.
func step(standing: StandingRows) -> void:
	for actor: int in _begun:
		if standing.holds(actor) or _pose_lock[actor] != 0 or not is_finite(_pose_start[actor]) or not _pose_land[actor].is_finite() or _pose_spell[actor] == null:
			continue
		var live: Vector2 = _aim(actor)
		if live.is_finite() and not live.is_zero_approx():
			_pose_within[actor] = _within(actor, _pose_spell[actor], live.normalized())


## How far from `actor`'s hand at most `spell`'s carrier strikes along `dir` (`Carrier.lands_within`).
func _within(actor: int, spell: CompiledSpell, dir: Vector2) -> float:
	var carrier: Carrier = kit.carrier_of(spell)
	var offset: Vector2 = carrier.strike_point(spell, dir)
	var pivot: Vector2 = kit.aim_pivot(actor)
	if not offset.is_finite() or not pivot.is_finite() or kit.projectiles == null:
		return INF
	return carrier.lands_within(spell, actor, pivot, pivot + offset)


## Where `spell`'s carrier strikes from `actor`'s hand along `dir` (`Carrier.strike_point`, `lands_at`), stopped
## at a wall, for the `land` keys of its animation and a form drawn out to it (a whip's lash); INF for
## a carrier that strikes no point (so no other cast looks for walls).
func _land_point(actor: int, spell: CompiledSpell, dir: Vector2) -> Vector2:
	var carrier: Carrier = kit.carrier_of(spell)
	var offset: Vector2 = carrier.strike_point(spell, dir)
	var pivot: Vector2 = kit.aim_pivot(actor)
	if not offset.is_finite() or not pivot.is_finite() or kit.projectiles == null:
		return offset
	return carrier.lands_at(pivot, pivot + offset, _pose_within[actor]) - pivot


## The carrier with `tag` struck `offset` from the hand (a slam's impact, where its hand was then):
## where the `land` channel of the animation it plays puts the staff's tip from now on. With `along`,
## the aim of the strike, only the strike the animation plays (along its aim) moves it: the others
## of its cast (Plus Two's) are their echoes' (`Carrier.echo_rank`), never the staff's.
func land_at(tag: int, offset: Vector2, along: Vector2 = Vector2.INF) -> void:
	var actor: int = SpellTag.caster_of(tag)
	if actor < 0 or actor >= SpellRuntime.ACTORS or not is_finite(_pose_start[actor]) or _pose_tag[actor] != tag:
		return
	if along.is_finite() and not along.is_equal_approx(_pose_dir[actor]):
		return
	_pose_land[actor] = offset


## The carrier with `tag` has no shot left: the strike of the animation it plays ends now.
func end_strike(tag: int) -> void:
	var actor: int = SpellTag.caster_of(tag)
	if actor < 0 or actor >= SpellRuntime.ACTORS or not is_finite(_pose_start[actor]) or _pose_tag[actor] != tag:
		return
	var into: float = maxf(_now() - _pose_start[actor] - _pose_wind[actor], 0.0)
	if into < _pose_strike[actor]:
		_pose_strike[actor] = into
		_pose_out_actor = -1
		# A shorter strike only ends it sooner; cleared all the same, so every write of an
		# animation's numbers forgets what was worked out from them.
		_pose_ended[actor] = 0


## The carrier with the tag `from` goes on under `to` (`SpellGenerations.change_infusions`): the animation
## it plays goes on with it.
func change_tag(from: int, to: int) -> void:
	var actor: int = SpellTag.caster_of(from)
	if actor >= 0 and actor < SpellRuntime.ACTORS and _pose_tag[actor] == from:
		_pose_tag[actor] = to


## The strike of the animation the carrier with `tag` plays lasts `seconds` longer (shorter where
## negative, never shorter than it has run): a chakram's ring that a chain flies on is drawn as long as
## it flies (`CarrierChakram._pause`).
func stretch_strike(tag: int, seconds: float) -> void:
	var actor: int = SpellTag.caster_of(tag)
	if actor < 0 or actor >= SpellRuntime.ACTORS or not is_finite(_pose_start[actor]) or _pose_tag[actor] != tag:
		return
	var into: float = maxf(_now() - _pose_start[actor] - _pose_wind[actor], 0.0)
	_pose_strike[actor] = maxf(_pose_strike[actor] + seconds, minf(into, _pose_strike[actor]))
	_pose_out_actor = -1
	_pose_ended[actor] = 0


## How long a broken cast's staff takes back to rest (`settle`), in seconds.
const SETTLE_SECONDS: float = 0.22
## The animation `settle` plays (`CarrierCard.packed_pose`'s layout): a key at once where the staff is
## (its channels and mood filled in by `settle`), then one at SETTLE_SECONDS with every channel at
## rest, slowing into it.
const SETTLE_KEYS: PackedFloat32Array = [3.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 3.0, SETTLE_SECONDS, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0]


## The cast with `tag` was broken while it wound up (a stagger past its mark, a daze:
## `SpellCasts.interrupt_winds`): the animation it plays stops where it is and the staff eases back to
## rest from there over SETTLE_SECONDS (AGENTS.md, "Smooth": no jump), its glow, stretch, form and
## turn going with it, its face keeping the cast's mood until it is there. A body plays one animation,
## its last cast's: nothing changes when `tag`'s is not the one playing (another staff's took it).
func settle(tag: int) -> void:
	var actor: int = SpellTag.caster_of(tag)
	if actor < 0 or actor >= SpellRuntime.ACTORS or _pose_tag[actor] != tag or not _pose_now(actor):
		return
	# A copy of its own (one an interrupt, never a frame): the first key holds where the staff is.
	var keys: PackedFloat32Array = SETTLE_KEYS.duplicate()
	for c in POSE_CHANNELS:
		keys[CarrierCard.PK_CHANNELS + c] = _pose_out[c]
	# What its carrier turned it round the hand is folded into the turn it eases back from.
	keys[CarrierCard.PK_CHANNELS] += rad_to_deg(_pose_turned[actor]) * _pose_side[actor]
	keys[CarrierCard.PK_MOOD] = float(maxi(_pose_out_mood, 0))
	var at: int = actor * POSE_CHANNELS
	for c in POSE_CHANNELS:
		_pose_from[at + c] = keys[CarrierCard.PK_CHANNELS + c]
	_pose_turned[actor] = 0.0
	_pose_start[actor] = _now()
	_pose_wind[actor] = 0.0
	_pose_strike[actor] = 0.0
	_pose_blow[actor] = -1
	_pose_lead[actor] = 0.0
	_pose_tag[actor] = -1
	_pose_land[actor] = Vector2.INF
	_pose_within[actor] = INF
	_pose_keys[actor] = keys
	_pose_edits += 1
	_pose_out_actor = -1
	_pose_ended[actor] = 0


## Where `actor`'s staff is in its animation now (its carrier's `staff_pose`), for its look: x the
## turn off the aim locked at the cast (radians, a backhand's the other way; with what its carrier turned it,
## `turn_staff`), y the lift and z the
## push along that aim (pixels). Zero when it plays none: then `staff_pose_dir` is zero too and the
## look follows the aim. A new animation starts from where the last one had the staff.
func staff_pose(actor: int) -> Vector3:
	if not _pose_now(actor):
		return Vector3.ZERO
	return Vector3(deg_to_rad(_pose_out[0]) * _pose_side[actor] + _pose_turned[actor], _pose_out[1], _pose_out[2])


## The way `actor`'s animation turns its staff: 1 as its keys say (clockwise), -1 the other way.
func staff_side(actor: int) -> int:
	return _pose_side[actor] if actor >= 0 and actor < SpellRuntime.ACTORS else 1


## The carrier `actor` holds turns its staff `radians` round the hand, on top of its animation, from
## now until the next animation starts (a flail's whirl, a chakram's catch). Only while an animation plays (`staff_pose`).
func turn_staff(actor: int, radians: float) -> void:
	if actor >= 0 and actor < SpellRuntime.ACTORS and is_finite(radians):
		_pose_turned[actor] = radians


## How strongly `actor`'s staff glows now (0 to 1), and in what colour: its carrier's infusion's,
## or white for a plain one (the look takes the player's colour then).
func staff_glow(actor: int) -> float:
	return _pose_out[3] if _pose_now(actor) else 0.0


func staff_glow_tint(actor: int) -> Color:
	return _pose_tint[actor] if actor >= 0 and actor < SpellRuntime.ACTORS else Color.WHITE


## How much `actor`'s staff is stretched along its aim now (0 none, negative squashed), and the
## pixels it shakes by.
func staff_stretch(actor: int) -> float:
	return _pose_out[4] if _pose_now(actor) else 0.0


func staff_shake(actor: int) -> float:
	return _pose_out[5] if _pose_now(actor) else 0.0


## How far (0 to 1) `actor`'s staff has turned into its spell's form now (`staff_form_id`: a slam's
## hammer, a javelin's spear), for its look.
func staff_form(actor: int) -> float:
	return _pose_out[FORM] if _pose_now(actor) else 0.0


## What `actor`'s staff turns into while its animation plays (`CarrierCard.staff_form`: `&"hammer"`,
## `&"spear"`), `&""` for none or while it plays none.
func staff_form_id(actor: int) -> StringName:
	if actor < 0 or actor >= SpellRuntime.ACTORS or not _pose_now(actor) or _pose_spell[actor] == null:
		return &""
	return _pose_spell[actor].staff_form


## How many times its cards grew the spell `actor`'s staff animation plays for
## (`CompiledSpell.radius_scale`: 1.6 with a bigger card), for a look that draws it bigger as the
## spell grows (a slam's hammer, a javelin's spear): 1 while it plays none.
func staff_grown(actor: int) -> float:
	if actor < 0 or actor >= SpellRuntime.ACTORS or not _pose_now(actor) or _pose_spell[actor] == null:
		return 1.0
	return _pose_spell[actor].radius_scale


## How each different infusion on the spell `actor`'s staff animation plays for looks, in slot
## order (`CompiledSpell.infusion_looks`: rgb its tint, alpha its look kind / 255), for a look that
## shows each (a slam's hammer binds one in each of its bands); empty while it plays none, or for a
## spell of none. Shared: read it, never change it.
func staff_infusions(actor: int) -> PackedColorArray:
	if actor < 0 or actor >= SpellRuntime.ACTORS or not _pose_now(actor) or _pose_spell[actor] == null:
		return NO_INFUSIONS
	return _pose_spell[actor].infusion_looks


## How far (0 to 1) `actor`'s staff is moved so its tip lies on the point its carrier strikes, and
## that point as an offset from the hand: 0 and INF while its carrier strikes none.
func staff_land(actor: int) -> float:
	return _pose_out[LAND] if _pose_now(actor) and _pose_land[actor].is_finite() else 0.0


## An animation that turns with the live aim (the wind-up of a slam: its aim follows the stick
## until it leaves) lands along that aim, not the one it was pressed along, so the staff never comes
## down one way and jumps to the impact the other.
func staff_land_point(actor: int) -> Vector2:
	if actor < 0 or actor >= SpellRuntime.ACTORS or not _pose_now(actor):
		return Vector2.INF
	if _pose_lock[actor] == 0 and _pose_land[actor].is_finite() and _pose_spell[actor] != null:
		var live: Vector2 = staff_pose_dir(actor)
		if live.is_finite() and not live.is_zero_approx():
			return _land_point(actor, _pose_spell[actor], live.normalized())
	return _pose_land[actor]


## Where `actor`'s staff would land had its cards and its caster not grown its spell
## (`plain_point` of `staff_land_point`): where its body is moved to while its weapon is drawn
## longer to the point it strikes (`StaffForms.landed_at`, `longer`). INF while it lands nowhere.
func staff_land_plain(actor: int) -> Vector2:
	var point: Vector2 = staff_land_point(actor)
	if not point.is_finite():
		return point
	return plain_point(_pose_spell[actor], point)


## Where a cast of `spell` striking `point` from the hand (short of a wall) would strike were it
## not grown: along the same way, no further than its `ray_length` (where a carrier whose animation
## lands strikes: `Carrier.strike_point`) over how many times its cards and its caster grew it
## (`radius_scale`, never under 1). A bigger weapon strikes further out by being longer, never by
## moving its caster further (the owner, 2026-12-18: "the caster stays in the same location but the
## weapons get longer/bigger like the rest of the weapons"), so a staff's body lands here and its
## weapon reaches the rest (`StaffForms.longer`). Static: a stand-in's look asks it too.
static func plain_point(spell: CompiledSpell, point: Vector2) -> Vector2:
	if spell == null or not point.is_finite():
		return point
	return point.limit_length(spell.ray_length / maxf(spell.radius_scale, 1.0))


## Where `actor`'s staff keeps its grip while it lands, from the hand (`grip_point` of
## `staff_land_point`): INF for one whose body goes with its weapon, or that lands nowhere.
func staff_land_grip(actor: int) -> Vector2:
	var point: Vector2 = staff_land_point(actor)
	return grip_point(_pose_spell[actor], point) if point.is_finite() else point


## Where a cast of `spell` striking `point` from the hand keeps its staff's grip (`Carrier.grip_at`).
## Static, as `plain_point`.
static func grip_point(spell: CompiledSpell, point: Vector2) -> Vector2:
	if spell == null or not point.is_finite():
		return Vector2.INF
	return Carriers.of(spell.carrier).grip_at(spell, point)


## The mood `actor`'s staff animation shows on its face now (`CarrierCard.POSE_MOODS`), or empty.
func staff_mood(actor: int) -> StringName:
	if not _pose_now(actor) or _pose_out_mood <= 0:
		return &""
	return CarrierCard.POSE_MOODS[_pose_out_mood - 1]


## False when `actor`'s staff surely plays no animation now (none started, or the last one is known
## to be over): what a look asks first every drawn frame, at the cost of two reads (performance,
## 2026-11-28). True may still be an animation past its last key: `staff_pose_dir` tells.
func may_play(actor: int) -> bool:
	return actor >= 0 and actor < SpellRuntime.ACTORS and _pose_ended[actor] == 0 and is_finite(_pose_start[actor])


## What `read_look` writes, in order: the aim it turns from (`staff_pose_dir`, x and y), the turn,
## lift and push (`staff_pose`), the glow, stretch and shake (`staff_glow`, `staff_stretch`,
## `staff_shake`), the mood (its number: 0 none, else 1 + its index in `CarrierCard.POSE_MOODS`), and
## the glow's tint (`staff_glow_tint`: r, g, b, a).
enum Look { DIR_X, DIR_Y, TURN, LIFT, PUSH, GLOW, STRETCH, SHAKE, MOOD, TINT_R, TINT_G, TINT_B, TINT_A, SIZE }


## Everything a body's look shows of `actor`'s staff animation now, in one call (a look asks every
## drawn frame: performance, 2026-11-28): into `out` (`Look.SIZE` numbers, in `Look`'s order; each
## the same number its getter answers, as 32-bit floats). False, and `out` left as it was, when it
## plays none. Allocation-free.
func read_look(actor: int, out: PackedFloat32Array) -> bool:
	return _read_look_into(actor, out, 0)


## `read_look` into `out` from `at` on (`look_rows` takes an actor's at its row).
func _read_look_into(actor: int, out: PackedFloat32Array, at: int) -> bool:
	if not _pose_now(actor):
		return false
	# `staff_pose_dir`, written out (its calls were most of this one's cost).
	var dir: Vector2 = _pose_dir[actor]
	if _pose_lock[actor] == 0:
		var live: Vector2 = _aim(actor)
		if live.is_finite() and not live.is_zero_approx():
			dir = live
	out[at + Look.DIR_X] = dir.x
	out[at + Look.DIR_Y] = dir.y
	out[at + Look.TURN] = deg_to_rad(_pose_out[0]) * _pose_side[actor] + _pose_turned[actor]
	out[at + Look.LIFT] = _pose_out[1]
	out[at + Look.PUSH] = _pose_out[2]
	out[at + Look.GLOW] = _pose_out[3]
	out[at + Look.STRETCH] = _pose_out[4]
	out[at + Look.SHAKE] = _pose_out[5]
	out[at + Look.MOOD] = float(maxi(_pose_out_mood, 0))
	var tint: Color = _pose_tint[actor]
	out[at + Look.TINT_R] = tint.r
	out[at + Look.TINT_G] = tint.g
	out[at + Look.TINT_B] = tint.b
	out[at + Look.TINT_A] = tint.a
	return true


## What `BodyKernel.pose_looks` is handed with the keys: their layout and the look's size, in its
## order (native/src/body_looks.cpp, `Layout`).
const LOOKS_LAYOUT: PackedInt32Array = [CarrierCard.POSE_STRIDE, CarrierCard.PK_PHASE, CarrierCard.PK_AT, CarrierCard.PK_CHANNELS, CarrierCard.PK_EASE, CarrierCard.PK_MOOD, POSE_CHANNELS, HOLD_PHASE, Look.SIZE]

## Whether `begin_looks` runs the native module's kernel when it is loaded (tests compare the two).
static var looks_native: bool = true


## Opens a drawn frame's pass (perf plan F4): the staff animation of each of the first `count` of
## `ids` read at once into `look_rows` (`read_look`'s numbers at the actor's row), which `look_row`
## answers from until `end_looks`. One native call (`BodyKernel.pose_looks`, the live aim put in
## after) when the module is loaded, else `gd_read_looks`, the reference it mirrors to the bit
## (tests/gameplay/actor/test_looks_kernel.gd). Nothing changes the state between the two: the looks
## only read it. Allocation-free.
func begin_looks(ids: PackedInt32Array, count: int) -> void:
	_look_state.fill(0)
	var kernel: Object = WallSlide.kernel() if looks_native else null
	if kernel == null or not kernel.has_method(&"pose_looks") or not kernel.call(&"pose_looks", ids, count, _now(), LOOKS_LAYOUT, _pose_keys, _pose_start, _pose_wind, _pose_strike, _pose_lead, _pose_blow, _pose_from, _pose_side, _pose_turned, _pose_dir, _pose_tint, _pose_ended, look_rows, _look_state):
		gd_read_looks(ids, count)
	else:
		# The live aim of an animation that turns with it, as `_read_look_into` reads it.
		for i in count:
			var actor: int = ids[i]
			if actor >= 0 and actor < SpellRuntime.ACTORS and _look_state[actor] == 2 and _pose_lock[actor] == 0:
				var live: Vector2 = _aim(actor)
				if live.is_finite() and not live.is_zero_approx():
					look_rows[actor * Look.SIZE + Look.DIR_X] = live.x
					look_rows[actor * Look.SIZE + Look.DIR_Y] = live.y
	_looks_open = true


## `begin_looks` in GDScript: each actor's `read_look` at its row of `look_rows`.
func gd_read_looks(ids: PackedInt32Array, count: int) -> void:
	for i in count:
		var actor: int = ids[i]
		if actor >= 0 and actor < SpellRuntime.ACTORS:
			_look_state[actor] = 2 if _read_look_into(actor, look_rows, actor * Look.SIZE) else 1


## Closes the frame's pass: `look_row` reads the animation again when asked.
func end_looks() -> void:
	_looks_open = false


## Where `actor`'s look numbers (`read_look`'s, `Look`'s order) start in `look_rows`, or -1 while it
## plays none: the open pass's row (`begin_looks`), else read now (`may_play`, `read_look`).
func look_row(actor: int) -> int:
	if actor < 0 or actor >= SpellRuntime.ACTORS:
		return -1
	if _looks_open:
		var known: int = _look_state[actor]
		if known != 0:
			return actor * Look.SIZE if known == 2 else -1
	if not may_play(actor) or not read_look(actor, _one_look):
		return -1
	var at: int = actor * Look.SIZE
	for i in Look.SIZE:
		look_rows[at + i] = _one_look[i]
	return at



## The aim `actor`'s staff animation turns from, or zero when it plays none: the aim of the cast
## for a carrier that locks it (a swing, a slam), else the live aim (a held beam turns with it).
func staff_pose_dir(actor: int) -> Vector2:
	if not _pose_now(actor):
		return Vector2.ZERO
	if _pose_lock[actor] == 0 and _aim(actor).is_finite() and not _aim(actor).is_zero_approx():
		return _aim(actor)
	return _pose_dir[actor]


## Works out `actor`'s animation now into `_pose_out` and `_pose_out_mood` (once per actor and
## clock); false when it plays none (none started, or past its last key). Allocation-free.
func _pose_now(actor: int) -> bool:
	if actor < 0 or actor >= SpellRuntime.ACTORS or not is_finite(_pose_start[actor]) or _pose_ended[actor] != 0:
		return false
	# The runtime's clock, asked once.
	var clock: float = _now()
	if _pose_out_actor == actor and _pose_out_clock == clock:
		return _pose_out_mood >= 0
	_pose_out_actor = actor
	_pose_out_clock = clock
	if _pose_at(_pose_keys[actor], clock - _pose_start[actor], _pose_wind[actor], _pose_strike[actor], _pose_lead[actor], _pose_blow[actor], actor * POSE_CHANNELS):
		return true
	_pose_ended[actor] = 1
	return false


## Works out the animation of `keys` `s` seconds in, into `_pose_out` and `_pose_out_mood`; false
## (the mood -1) when it is past its last key. `wind` and `strike` are its wind-up and strike in
## seconds, `lead` and `blow` how its wind keys are timed (`_time_wind`), and `base` where in
## `_pose_from` the staff was when it began (-1: at rest). The keys run from there; "hold" keys
## repeat, each round from the last of them, while the strike lasts. Allocation-free.
func _pose_at(keys: PackedFloat32Array, s: float, wind: float, strike: float, lead: float, blow: int, base: int) -> bool:
	var stride: int = CarrierCard.POSE_STRIDE
	var count: int = keys.size() / stride
	# Where the last key passed left the staff (the start: where it was at the cast), and when.
	var from_key: int = -1
	var from_t: float = 0.0
	var mood: int = 0
	var hold: int = HOLD_PHASE
	var k: int = 0
	while k < count:
		var phase: int = roundi(keys[k * stride + CarrierCard.PK_PHASE])
		if phase == hold:
			# The run of hold keys, played round and round through the strike.
			var first: int = k
			while k < count and roundi(keys[k * stride + CarrierCard.PK_PHASE]) == phase:
				k += 1
			var last: int = k - 1
			var period: float = keys[last * stride + CarrierCard.PK_AT]
			if s < wind and strike > 0.0:
				# Still winding up past its last wind key: it stays there until the strike.
				return _pose_between(keys, base, from_key, first, 0.0, mood)
			if s >= wind and s < wind + strike and period > 0.0:
				var into: float = s - wind
				var round_n: int = floori(into / period)
				var u: float = into - round_n * period
				var h_from: int = from_key if round_n == 0 else last
				var h_t: float = 0.0
				for h in range(first, last + 1):
					var t: float = keys[h * stride + CarrierCard.PK_AT]
					if u < t:
						return _pose_between(keys, base, h_from, h, clampf((u - h_t) / (t - h_t), 0.0, 1.0) if t > h_t else 1.0, mood)
					h_from = h
					h_t = t
					mood = _mood_of(keys, h, mood)
				return _pose_between(keys, base, h_from, h_from, 1.0, mood)
			if s >= wind + strike or strike <= 0.0:
				from_key = last if strike > 0.0 else from_key
				from_t = wind + strike
			continue
		var at: float = keys[k * stride + CarrierCard.PK_AT]
		# A wind key before the blow is timed by the lead (`_time_wind`), the blow and the rest by the wind-up.
		var t: float = at * (lead if k < blow else wind) if phase == 0 else (wind + at * strike if phase == 1 else wind + strike + at)
		if s < t:
			return _pose_between(keys, base, from_key, k, clampf((s - from_t) / (t - from_t), 0.0, 1.0) if t > from_t else 1.0, mood)
		from_key = k
		from_t = t
		mood = _mood_of(keys, k, mood)
		k += 1
	_pose_out_mood = -1
	return false


## How long a carrier that plays its own staff animation (`Carrier.poses_itself`: a swing, a slam)
## winds up on its own when no staff holds it (a point's or a shot's cast: a Penta copy, a payload;
## the owner, 2026-11-30, "Delay the strike"): the wind-up its animation is timed for, so the
## stand-in the looks draw there (`StandInView`) plays all of it before it strikes. None for a card
## with no animation.
static func stand_in_wind(spell: CompiledSpell) -> float:
	return maxf(spell.pose_wind_up, 0.0) if not spell.staff_pose.is_empty() else 0.0


## The animation of a carrier no staff holds (`stand_in_wind`), for its stand-in: `spell`'s keys
## `age` seconds in, with `wind` and `strike` seconds of wind-up and strike, aimed along `dir` and
## turning `side`, from a staff at rest, into `out` from `at` on (`StandInView.SIZE` numbers:
## `Look`'s, each as `read_look` writes it, then its form, the land and how many times its cards
## grew it). False, and `out` left as it was, when it plays none. Allocation-free.
func read_stand_in(spell: CompiledSpell, age: float, wind: float, strike: float, dir: Vector2, side: int, out: PackedFloat32Array, at: int) -> bool:
	# The scratch is taken: an actor's pose is worked out again when asked.
	_pose_out_actor = -1
	if spell == null or spell.staff_pose.is_empty() or not _pose_at(spell.staff_pose, age, wind, strike, wind, -1, -1):
		return false
	out[at + Look.DIR_X] = dir.x
	out[at + Look.DIR_Y] = dir.y
	out[at + Look.TURN] = deg_to_rad(_pose_out[0]) * side
	out[at + Look.LIFT] = _pose_out[1]
	out[at + Look.PUSH] = _pose_out[2]
	out[at + Look.GLOW] = _pose_out[3]
	out[at + Look.STRETCH] = _pose_out[4]
	out[at + Look.SHAKE] = _pose_out[5]
	out[at + Look.MOOD] = float(maxi(_pose_out_mood, 0))
	out[at + Look.TINT_R] = spell.tint.r
	out[at + Look.TINT_G] = spell.tint.g
	out[at + Look.TINT_B] = spell.tint.b
	out[at + Look.TINT_A] = spell.tint.a
	out[at + StandInView.FORM] = _pose_out[FORM]
	out[at + StandInView.LAND] = _pose_out[LAND]
	out[at + StandInView.GROWN] = spell.radius_scale
	return true


## The aim the animation `actor`'s staff plays now for a cast with `tag` was locked along (the
## strike it plays of that cast: `Carrier.echo_rank` tells the others), INF when it plays none for
## it. A cast's spells (a Double's two carriers) share a tag but for its node
## (`SpellTag.generation_key`).
func played_aim(actor: int, tag: int) -> Vector2:
	if not _pose_now(actor) or SpellTag.generation_key(_pose_tag[actor]) != SpellTag.generation_key(tag):
		return Vector2.INF
	return _pose_dir[actor]


## The tag of the spell `actor`'s staff plays its animation for now (`start`'s; the strike it plays
## of its cast: `Carrier.echo_rank` tells the others), -1 when it plays none.
func played_tag(actor: int) -> int:
	if not _pose_now(actor):
		return -1
	return _pose_tag[actor]


## How long (seconds) `actor`'s staff has played its animation now (since `start`), INF when it
## plays none.
func played_for(actor: int) -> float:
	if not _pose_now(actor):
		return INF
	return _now() - _pose_start[actor]


## The animation of an echo of `actor`'s staff (a strike its cards made beside the one its staff
## plays: `Carrier.echo_rank`) for a strike of `spell`, `age` seconds old, of `wind` and `strike`
## seconds of wind-up and strike, along `dir`, turning `side`, for its look (`StandInView.fill_echo`):
## into `out` from `at` on, `read_stand_in`'s numbers. One of the carrier the staff plays plays the
## staff's own keys at the same moment as the staff, so it strikes with it; one of another carrier (a
## Javelin + Whip Double's lash) its own carrier's keys at its own age (`read_stand_in`), its own
## weapon. False, and `out` left as it was, when the staff plays none, or its carrier has none.
## Allocation-free.
func read_echo(actor: int, spell: CompiledSpell, age: float, wind: float, strike: float, dir: Vector2, side: int, out: PackedFloat32Array, at: int) -> bool:
	if not _pose_now(actor) or _pose_spell[actor] == null or spell == null:
		return false
	if spell.carrier_card_id != _pose_spell[actor].carrier_card_id:
		return read_stand_in(spell, age, wind, strike, dir, side, out, at)
	var tint: Color = _pose_tint[actor]
	out[at + Look.DIR_X] = dir.x
	out[at + Look.DIR_Y] = dir.y
	out[at + Look.TURN] = deg_to_rad(_pose_out[0]) * side
	out[at + Look.LIFT] = _pose_out[1]
	out[at + Look.PUSH] = _pose_out[2]
	out[at + Look.GLOW] = _pose_out[3]
	out[at + Look.STRETCH] = _pose_out[4]
	out[at + Look.SHAKE] = _pose_out[5]
	out[at + Look.MOOD] = float(maxi(_pose_out_mood, 0))
	out[at + Look.TINT_R] = tint.r
	out[at + Look.TINT_G] = tint.g
	out[at + Look.TINT_B] = tint.b
	out[at + Look.TINT_A] = tint.a
	out[at + StandInView.FORM] = _pose_out[FORM]
	out[at + StandInView.LAND] = _pose_out[LAND]
	out[at + StandInView.GROWN] = _pose_spell[actor].radius_scale
	return true


## The mood shown once key `k` is passed: its own, else the one before.
static func _mood_of(keys: PackedFloat32Array, k: int, mood: int) -> int:
	var own: int = roundi(keys[k * CarrierCard.POSE_STRIDE + CarrierCard.PK_MOOD])
	return own if own > 0 else mood


## Puts into `_pose_out` the pose `x` of the way from key `from` (-1: where the staff was at the
## cast, at `base` of `_pose_from`; at rest for a `base` of -1) to key `to`, eased by `to`'s ease,
## with `mood`; true.
func _pose_between(keys: PackedFloat32Array, base: int, from: int, to: int, x: float, mood: int) -> bool:
	var stride: int = CarrierCard.POSE_STRIDE
	var eased: float = pose_ease(x, roundi(keys[to * stride + CarrierCard.PK_EASE]))
	for c in POSE_CHANNELS:
		var a: float = (_pose_from[base + c] if base >= 0 else 0.0) if from < 0 else keys[from * stride + CarrierCard.PK_CHANNELS + c]
		_pose_out[c] = lerpf(a, keys[to * stride + CarrierCard.PK_CHANNELS + c], eased)
	_pose_out_mood = mood
	return true


## The side a staff animation turns for a carrier that is no swing: the one where a negative turn
## lifts the head (toward the top of the screen) whichever way it faces.
static func up_side(aim: Vector2) -> int:
	return 1 if aim.x >= 0.0 else -1


## `x` (0 to 1) of the way into a key, eased by `ease` (`CarrierCard.POSE_EASES`: 0 slow, fast, slow;
## 1 slowing into the key; 2 speeding up into it; 3 barely moving and then whipping into it).
static func pose_ease(x: float, ease: int) -> float:
	match ease:
		1:
			return 1.0 - (1.0 - x) * (1.0 - x)
		2:
			return x * x
		3:
			# "slam": barely moving at first, then whipping into the key (a heavy blow coming down).
			return x * x * x * x
	return CarrierSwing.swing_ease(x)
