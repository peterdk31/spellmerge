class_name CarrierFlail
extends Carrier
## Melee: the staff's head swells into a spiked ball (its card's `staff_form`, "flail") as it winds
## up, then breaks off on a chain and whirls round its caster for its `lifetime`, hitting every body
## its chain and head pass (each again only after REHIT_GAP), and snaps back onto the staff at the
## end. The owner, 2026-12-16: "The staff's head breaks off on a chain and whirls round you for a
## moment, hitting whatever it passes, then snaps back."
##
## Unlike a swing (one sweep at once), it lasts: it goes round TURNS times, gathering speed through
## its first SPIN_UP like a heavy weight, and it stays with its caster's hand all the while, so its
## caster walks it into a crowd. Its chain pays out over PAY_OUT and is hauled back in over SNAP.
##
## Its rows: the live whirls, which it keeps itself (`bind` makes them), starts (`start`, from
## `shoot`), runs (`step`) and ends (`end_of`, `end_actor`, `clear`), as a swing's. Its strikes go
## through the runtime as a swing's (`CarrierKit.strike`), so its cards, payloads and chains work as
## a shot's do. Its look is the staff's: the staff turns round the hand with the head
## (`CarrierKit.turn_staff`), and where the head is, from the hand, is the point its animation
## strikes (`StaffPoses.land_at`), which the flail form draws its chain out to (`StaffFlail`).


## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_fl_source", &"_fl_struck", &"_fl_blow"]

## The rows it starts with; more when every one is on (no whirl ends another).
const ROWS_START: int = 4
## Full turns the head makes in one whirl, whatever its `lifetime`: a longer whirl is a slower one.
## A whole number, so the staff ends where it began, on the aim, and goes back to rest from there.
## Two: one turn is over before it reads as a whirl (a swing's job), three blurs.
const TURNS: float = 2.0
## The share of the whirl the head spends gathering speed from still (then it keeps its speed): a
## heavy weight, not a blade. With TURNS 2 and the card's 1 s, its top speed is about 2.4 turns a
## second, about 650 pixels a second at its reach: 11 a step, inside the step's sweep.
const SPIN_UP: float = 0.35
## Seconds the chain takes to pay out from the staff's tip to its reach (slowing as it goes taut),
## and to be hauled back in at the end (speeding up into the click). A whirl shorter than both
## shares it between them.
const PAY_OUT: float = 0.12
const SNAP: float = 0.1
## Where the head sits from the hand while it is on the staff (pixels): about the staff's drawn tip.
## The look draws it no nearer than the tip (`StaffFlail`).
const HEAD_START: float = 14.0
## Seconds before the whirl can hit a body it hit again. Under one turn at its top speed (about
## 0.41 s), so a body in its ring is hit once each time the head comes round, and never twice on one
## pass however slowly the head crosses it.
const REHIT_GAP: float = 0.3

## The live whirls: for each, the hand it is held by and the aim locked at the cast, which way it
## turns (1 clockwise on screen, -1 back), how long it has run and its wind-up, how far it has turned
## (radians off the aim) and how far out its head is, what it hit with, its shield charges, and
## whether it is the one that turns its caster's staff (the first of a cast) and when that staff's
## animation began. The bodies it has struck lately (`_fl_struck`, with when, `_fl_struck_at`) are
## not struck by it again until REHIT_GAP has passed.
var _fl_on: PackedByteArray = PackedByteArray()
var _fl_born: PackedInt64Array = PackedInt64Array()
var _fl_next_born: int = 0
var _fl_spell: Array[CompiledSpell] = []
var _fl_source: Array[Node] = []
var _fl_tag: PackedInt64Array = PackedInt64Array()
var _fl_actor: PackedInt32Array = PackedInt32Array()
var _fl_caster: PackedInt32Array = PackedInt32Array()
var _fl_caster_seq: PackedInt64Array = PackedInt64Array()
var _fl_origin: PackedVector2Array = PackedVector2Array()
var _fl_dir: PackedVector2Array = PackedVector2Array()
var _fl_side: PackedInt32Array = PackedInt32Array()
var _fl_age: PackedFloat32Array = PackedFloat32Array()
var _fl_wind: PackedFloat32Array = PackedFloat32Array()
## Seconds its whirl lasts: its `lifetime`, shorter when its staff casts again before its animation
## is over (`StaffPoses.leave_rates`): it goes round its TURNS that much faster, paying out, hauling
## back and coming round to strike again (REHIT_GAP) in step, so each body in its ring is struck as
## many times, and the next whirl's wind-up never cuts it short.
var _fl_life: PackedFloat32Array = PackedFloat32Array()
var _fl_turned: PackedFloat32Array = PackedFloat32Array()
var _fl_reach: PackedFloat32Array = PackedFloat32Array()
var _fl_chain: PackedInt32Array = PackedInt32Array()
var _fl_prev: PackedInt64Array = PackedInt64Array()
var _fl_hit: Array[HitProfile] = []
var _fl_shield: PackedInt32Array = PackedInt32Array()
var _fl_drives: PackedByteArray = PackedByteArray()
var _fl_posed_at: PackedFloat64Array = PackedFloat64Array()
var _fl_struck: Array[Array] = []
var _fl_struck_at: Array[Array] = []
## The bodies whirl `at` struck in the half turn it is in, first struck first: its cards send that blow on
## from them as the half turn ends (`Blow`), so it goes on twice a turn, soon after it struck.
var _fl_blow: Array[Array] = []
## How far whirl `at`'s ring leans from the hand toward the nearest foe with its chain paid out (Homing,
## `Blow.leaned`): its head turns round `_middle_of`. ZERO without.
var _fl_lean: PackedVector2Array = PackedVector2Array()

## The staff animations its carrier plays on the caster's body.
var poses: StaffPoses = null


func id() -> StringName:
	return &"flail"


## What draws its look: no look of its own (the staff's flail and its card's cues).
func look_drawer() -> int:
	return LOOK_NONE


## The whirls of the runtime `spells` (its bound `flail` carrier, `Spells.carrier`), for what reads
## its own getters (the tests).
static func of(spells: SpellRuntime) -> CarrierFlail:
	return spells.carrier(&"flail") as CarrierFlail


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.REPEATING | CarrierTraits.GUARD | CarrierTraits.ATTACHED | CarrierTraits.BLOW


## Its reach and its heads, never a spread: it whirls from the true aim (the owner, 2026-12-17), so
## a card that narrows the spread (Sniper) does nothing on it (`shoot`).
func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SHOTS | CarrierNumbers.PASSES


func shield_on_touch() -> bool:
	return true


func poses_itself() -> bool:
	return true


func step_order() -> int:
	return 4


func required_fields() -> Dictionary:
	return {
		"ray_length": "A flail needs a `ray_length` (how far out its head whirls) above 0.",
	}


func hit_kind() -> StringName:
	return &"swing"


func reach_of(spell: CompiledSpell) -> float:
	return spell.ray_length


## A body in its ring is hit each time the head comes round.
func hits_per_target(_lifetime: float) -> int:
	return int(TURNS)


## A flail's size is its chain's reach too: a bigger one whirls it further out.
func scale_reach(spell: CompiledSpell, factor: float) -> void:
	spell.ray_length *= factor


## A held flail is switched off: it ends quietly.
func switch_off(tag: int) -> void:
	end_of(tag)


## Makes this carrier's rows for `runtime`, which casts it.
func bind(runtime_kit: CarrierKit, staff_poses: StaffPoses) -> void:
	super(runtime_kit, staff_poses)
	poses = staff_poses
	_grow(ROWS_START)


## A whirl: it leaves once its cast has wound up (the staff's head swelling into a flail's,
## `Spells._wind_pose`; one no staff holds, a point's or a shot's, winds up on its own after it
## leaves, played by its stand-in: `add_stand_ins`), held by its caster's hand all the while, with
## the aim locked now; its head goes round from the aim `side`'s way (`whirl_share`), out on its
## chain (`whirl_reach`), striking what it passes (`_strike_path`); then it snaps back, its `blast`
## and `on expire` out where its whirl ended (`_end`). Returns false when it could not start (no direction).
## `caster` and `caster_seq` are who casts it (`Spells._caster`), `echoed` whether it is an echo's
## firing.
func start(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, heading: Vector2, chain: int, prev: int, source: Node, caster: int, caster_seq: int, echoed: bool) -> bool:
	if not heading.is_finite() or heading.is_zero_approx() or not origin.is_finite():
		return false
	var at: int = _fl_on.find(0)
	if at < 0:
		at = _fl_on.size()
		_grow(at * 2)
	var dir: Vector2 = heading.normalized()
	_fl_on[at] = 1
	_fl_born[at] = _fl_next_born
	_fl_next_born += 1
	_fl_spell[at] = spell
	_fl_source[at] = source
	_fl_tag[at] = tag
	_fl_actor[at] = actor
	_fl_caster[at] = caster
	_fl_caster_seq[at] = caster_seq
	_fl_origin[at] = origin
	_fl_dir[at] = dir
	_fl_side[at] = StaffPoses.up_side(dir)
	_fl_age[at] = 0.0
	# A staff's cast wound up before it left (docs/milestones/cast-timing.md): it whirls now.
	_fl_wind[at] = 0.0
	_fl_life[at] = maxf(spell.lifetime, 0.001)
	_fl_turned[at] = 0.0
	_fl_reach[at] = HEAD_START
	_fl_chain[at] = chain
	_fl_prev[at] = prev
	_fl_hit[at] = spell.echo_hit if echoed else null
	_fl_shield[at] = roundi(spell.behaviour(ModifierBase.Behaviour.SHIELD))
	_fl_drives[at] = 0
	_fl_posed_at[at] = -INF
	_fl_struck[at].clear()
	_fl_struck_at[at].clear()
	_fl_blow[at] = []
	_fl_lean[at] = Vector2.ZERO
	var mine: bool = actor >= 0 and actor < SpellRuntime.ACTORS
	var holder: int = SpellRuntime.body_of(caster, actor)
	if holder >= 0 and mine and kit.aim_pivot(holder).is_finite():
		_fl_origin[at] = kit.aim_pivot(holder)
	if Carrier.stood_in(caster, actor):
		# No staff winds it up (a point's or a shot's: a Penta copy, a payload; or a body not the
		# actor's own, a totem's): it does on its own, and its stand-in plays it (`add_stand_ins`).
		_fl_wind[at] = StaffPoses.stand_in_wind(spell)
		if holder < 0 and kit.live_caster_shot(caster, caster_seq) < 0:
			_fl_caster[at] = SpellRuntime.CASTER_POINT
	elif mine:
		# The actor's own body whirls its staff, only for the first whirl of a cast (a split's
		# others go round with it, turning no staff of their own); every whirl of its cast goes
		# round at its animation's pace (`StaffPoses.leave_rates`).
		var rates: Vector2 = poses.leave_rates(actor, spell, _fl_life[at], true)
		_fl_life[at] /= rates.x
		if poses.started_at(actor) != kit.clock():
			poses.start(actor, spell, tag, _fl_wind[at], _fl_life[at], dir, _fl_side[at], true, rates.y)
			_fl_drives[at] = 1
			_fl_posed_at[at] = poses.started_at(actor)
	_fl_lean[at] = Blow.leaned(kit, self, spell, actor, _fl_origin[at])
	kit.shot_started(tag)
	_step_row(at, 0.0)
	if _fl_on[at] != 0:
		kit.live_join(spell, tag, SpellRuntime.LC_ROW, at, _fl_born[at], true, _fl_wind[at] + _fl_life[at], head_of(at), dir)
	return true


## How far round (a share of TURNS) a whirl `x` of its time gone is: speeding up evenly through its
## first SPIN_UP, then at the speed it reached, ending at 1.
static func whirl_share(x: float) -> float:
	var top: float = 1.0 / (1.0 - SPIN_UP * 0.5)
	if x <= 0.0:
		return 0.0
	if x >= 1.0:
		return 1.0
	if x < SPIN_UP:
		return top * x * x / (2.0 * SPIN_UP)
	return top * (x - SPIN_UP * 0.5)


## How far from the hand the head of a whirl is `into` seconds into its `life`, whirling out to
## `reach`: paid out from HEAD_START over PAY_OUT (slowing as the chain goes taut), out at its reach,
## then hauled back over the last SNAP (speeding up into the click). A whirl too short for both
## shares its time between them.
static func whirl_reach(into: float, life: float, reach: float) -> float:
	var scale: float = minf(1.0, life / (PAY_OUT + SNAP))
	var out: float = PAY_OUT * scale
	var back: float = SNAP * scale
	if into < out:
		var x: float = into / out
		return lerpf(HEAD_START, reach, 1.0 - (1.0 - x) * (1.0 - x))
	if into > life - back:
		var y: float = clampf((into - (life - back)) / back, 0.0, 1.0)
		return lerpf(reach, HEAD_START, y * y)
	return reach


## Runs whirl `at` on by `delta`: held by its caster through its wind-up, then round.
func _step_row(at: int, delta: float) -> void:
	_fl_age[at] += delta
	_follow(at)
	if _fl_on[at] == 0:
		return
	var spell: CompiledSpell = _fl_spell[at]
	var into: float = _fl_age[at] - _fl_wind[at]
	if into < 0.0:
		return
	var tag: int = _fl_tag[at]
	var life: float = _fl_life[at]
	var was: float = _fl_turned[at]
	var head_was: Vector2 = head_of(at)
	_fl_turned[at] = TURNS * TAU * whirl_share(into / life)
	# Its chain pays out and is hauled back in step with the whirl, however fast it goes.
	var card: float = maxf(spell.lifetime, 0.001)
	_fl_reach[at] = whirl_reach(into / life * card, card, spell.ray_length)
	_forget(at)
	_drive_staff(at)
	# Its head touches the floor along its way (the floor's first slice).
	kit.pass_floor(spell, tag, _fl_actor[at], head_was, head_of(at))
	_guard(at, was, delta)
	if _fl_on[at] == 0 or _fl_spell[at] != spell or _fl_tag[at] != tag:
		return
	# Nothing is struck on the step it breaks off: the head is still on the staff.
	if into > 0.0:
		_strike_path(at, was)
	if _fl_on[at] == 0 or _fl_spell[at] != spell or _fl_tag[at] != tag:
		return
	if into >= life or floori(was / PI) != floori(_fl_turned[at] / PI):
		_half_done(at)
	if into >= life and _fl_on[at] != 0 and _fl_spell[at] == spell and _fl_tag[at] == tag:
		_end(at, true)


## A half turn of whirl `at` is over: its cards send the blow on from who it struck in it (`Blow`).
func _half_done(at: int) -> void:
	var struck: Array = _fl_blow[at]
	if struck.is_empty():
		return
	_fl_blow[at] = []
	Blow.goes_on(kit, self, _fl_spell[at], _fl_tag[at], _fl_actor[at], _fl_origin[at], struck, _fl_hit[at], _fl_source[at] if is_instance_valid(_fl_source[at]) else null)


## A whirl has no aim to turn: its whole ring leans (`_middle_of`).
func whirls(_spell: CompiledSpell) -> bool:
	return true


## What whirl `at`'s head turns round: the hand, leaning out toward a foe as its chain pays out (short of a
## wall) and back into the hand as it is hauled in.
func _middle_of(at: int) -> Vector2:
	var spell: CompiledSpell = _fl_spell[at]
	if spell == null or _fl_lean[at].is_zero_approx():
		return _fl_origin[at]
	var out: float = clampf((_fl_reach[at] - HEAD_START) / maxf(spell.ray_length - HEAD_START, 1.0), 0.0, 1.0)
	return kit.projectiles.grid().clip_to_walls(_fl_origin[at], _fl_origin[at] + _fl_lean[at] * out)


## Puts whirl `at` where its caster holds it now: the hand of its body (one with no aim any more,
## down or gone, ends it quietly), or the shot that cast it while that flies.
func _follow(at: int) -> void:
	var caster: int = _fl_caster[at]
	var holder: int = SpellRuntime.body_of(caster, _fl_actor[at])
	if holder >= 0:
		if holder >= SpellRuntime.ACTORS:
			return
		if kit.aim_origin(holder).is_finite():
			_fl_origin[at] = kit.aim_pivot(holder) if kit.aim_pivot(holder).is_finite() else kit.aim_origin(holder)
		elif kit.aim_seen(holder):
			_end(at, false)
	elif caster >= 0:
		if kit.projectiles.is_alive(caster) and kit.projectiles.get_seq_of(caster) == _fl_caster_seq[at]:
			_fl_origin[at] = kit.projectiles.get_position_of(caster)
		else:
			_fl_caster[at] = SpellRuntime.CASTER_POINT


## The bodies whirl `at` struck REHIT_GAP ago or more (as much less as its whirl is faster than its
## card's, `_fl_life`) may be struck again.
func _forget(at: int) -> void:
	var struck: Array = _fl_struck[at]
	var when: Array = _fl_struck_at[at]
	var gap: float = REHIT_GAP * _fl_life[at] / maxf(_fl_spell[at].lifetime, 0.001)
	for i in range(struck.size() - 1, -1, -1):
		if _fl_age[at] - float(when[i]) >= gap:
			struck.remove_at(i)
			when.remove_at(i)


## The staff of the whirl that turns it points at its head, and its animation strikes where the head
## is: while that animation is still the one this whirl began.
func _drive_staff(at: int) -> void:
	if _fl_drives[at] == 0 or poses.started_at(_fl_actor[at]) != _fl_posed_at[at]:
		return
	var turned: float = _fl_turned[at] * float(_fl_side[at])
	if _fl_lean[at].is_zero_approx():
		kit.turn_staff(_fl_actor[at], turned)
		poses.land_at(_fl_tag[at], DMath.rotated(_fl_dir[at], turned) * _fl_reach[at])
		return
	var head: Vector2 = head_of(at) - _fl_origin[at]
	# A leaning ring's head stands off the way it has turned: the staff points at the head.
	kit.turn_staff(_fl_actor[at], turned + DMath.angle_to(DMath.rotated(_fl_dir[at], turned), head))
	poses.land_at(_fl_tag[at], head)


## Whirl `at` turned from `from` radians to where it is now: it strikes each body in the wedge its
## chain and head swept (out to the head's far side, as wide either way as the head) that it has not
## struck lately, outward from its hand, and keeps what it hit with.
func _strike_path(at: int, from: float) -> void:
	var spell: CompiledSpell = _fl_spell[at]
	var tag: int = _fl_tag[at]
	var reach: float = _fl_reach[at] + spell.radius
	var pad: float = DMath.atan2(spell.radius, maxf(_fl_reach[at], 1.0))
	var base: Vector2 = DMath.rotated(_fl_dir[at], from * float(_fl_side[at]))
	var source: Node = kit.spared(spell, _fl_source[at] if is_instance_valid(_fl_source[at]) else null)
	var found: int = kit.projectiles.sweep(_fl_actor[at], _middle_of(at), base, _fl_side[at], -pad, _fl_turned[at] - from + pad, reach, SpellRuntime.LOW_HITS, source)
	if found == 0:
		return
	var struck: Array = _fl_struck[at]
	var before: int = struck.size()
	kit.strike(spell, tag, _fl_actor[at], found, struck, _fl_origin[at], _fl_chain[at], _fl_prev[at], _fl_hit[at])
	# A hit handler may have ended this whirl (a rebuild) or reused its row.
	if _fl_on[at] == 0 or _fl_spell[at] != spell or _fl_tag[at] != tag:
		return
	var goes_on: bool = Blow.has_more(spell, self)
	for i in range(before, struck.size()):
		_fl_struck_at[at].append(_fl_age[at])
		if goes_on:
			_fl_blow[at].append(struck[i])


## The shots of other teams in the wedge whirl `at` swept since `from` (and `ahead` seconds of each
## shot's way): deflected outward from the hand (`deflect`), else stopped while its shield has
## charges (melee I3).
func _guard(at: int, from: float, ahead: float) -> void:
	var spell: CompiledSpell = _fl_spell[at]
	var deflects: bool = spell.behaviour(ModifierBase.Behaviour.DEFLECT) > 0.0
	if not deflects and _fl_shield[at] <= 0:
		return
	var origin: Vector2 = _middle_of(at)
	var pad: float = DMath.atan2(spell.radius, maxf(_fl_reach[at], 1.0))
	var base: Vector2 = DMath.rotated(_fl_dir[at], from * float(_fl_side[at]))
	var found: int = kit.projectiles.shots_in_wedge(_fl_actor[at], origin, base, _fl_side[at], -pad, _fl_turned[at] - from + pad, _fl_reach[at] + spell.radius, ahead)
	_fl_shield[at] = kit.guard(found, _fl_actor[at], _fl_tag[at], deflects, _fl_shield[at], origin, Vector2.INF, id())


## Whirl `at` is over. With `finished` (its head is back), its end cue (the click) happens where the
## head is, on the staff's tip; its `blast` and `on expire` payload where its whirl ended, out on its
## ring (`ray_length`, short of a wall) along the way it last went, which is the aim it began on (whole
## turns), so they land where the caster aimed; and its staff, round whole turns, is on the aim again
## with nothing to unwind. One ended early (a rebuild, its wizard down) ends quietly.
func _end(at: int, finished: bool) -> void:
	if _fl_on[at] == 0:
		return
	_fl_on[at] = 0
	var spell: CompiledSpell = _fl_spell[at]
	var tag: int = _fl_tag[at]
	var actor: int = _fl_actor[at]
	_fl_spell[at] = null
	_fl_source[at] = null
	_fl_hit[at] = null
	# New lists, not cleared ones: a strike under way when a hit handler ended it (and maybe started
	# another whirl in this row) still holds the old one, and its late additions go there.
	_fl_struck[at] = []
	_fl_struck_at[at] = []
	_fl_blow[at] = []
	# The staff keeps where it points, wound back into one turn, so nothing unwinds as it settles
	# (round whole turns at a finished end: on the aim).
	if _fl_drives[at] != 0 and poses.started_at(actor) == _fl_posed_at[at]:
		kit.turn_staff(actor, wrapf(_fl_turned[at] * float(_fl_side[at]), -PI, PI))
	if finished and spell != null:
		var way: Vector2 = DMath.rotated(_fl_dir[at], _fl_turned[at] * float(_fl_side[at]))
		var grid: RoomGrid = kit.projectiles.grid()
		if kit.events != null:
			kit.events.carrier_ended.emit(actor, spell.carrier_card_id, grid.clip_to_walls(_fl_origin[at], head_of(at)), way, spell.radius, spell.tint, spell.look)
		# Its last blow lands where its whirl ends, out on its ring along the aim it began on.
		var point: Vector2 = grid.clip_to_walls(_fl_origin[at], _fl_origin[at] + way * spell.ray_length)
		kit.land(spell, tag, actor, point)
		if spell.fires_on(TriggerBase.Event.EXPIRE):
			kit.fire_payloads(spell, TriggerBase.Event.EXPIRE, tag, actor, point, way, null)
	kit.shot_ended(tag)


## Where the head of whirl `at` is now: round its hand as far as it has turned, as far out as its
## chain is.
func head_of(at: int) -> Vector2:
	return _middle_of(at) + DMath.rotated(_fl_dir[at], _fl_turned[at] * float(_fl_side[at])) * _fl_reach[at]


## Where the head of row `at` is now, while it is the whirl born `born` (a live carrier's place, for
## its timer and `on hurt` payloads); INF once it has ended.
func tip_of(at: int, born: int) -> Vector2:
	return head_of(at) if at >= 0 and at < _fl_on.size() and _fl_on[at] != 0 and _fl_born[at] == born else Vector2.INF


## The way a payload of whirl `at` leaves while it lasts: outward from the hand through its head, so
## one never crosses its caster (the owner, 2026-12-17: "Outward from the head").
func tip_way(at: int, born: int) -> Vector2:
	if at < 0 or at >= _fl_on.size() or _fl_on[at] == 0 or _fl_born[at] != born:
		return Vector2.ZERO
	return DMath.rotated(_fl_dir[at], _fl_turned[at] * float(_fl_side[at]))


## Makes room for `size` rows (the new ones off, each with its own struck lists).
func _grow(size: int) -> void:
	var old: int = _fl_on.size()
	_fl_on.resize(size)
	_fl_born.resize(size)
	_fl_spell.resize(size)
	_fl_source.resize(size)
	_fl_tag.resize(size)
	_fl_actor.resize(size)
	_fl_caster.resize(size)
	_fl_caster_seq.resize(size)
	_fl_origin.resize(size)
	_fl_dir.resize(size)
	_fl_side.resize(size)
	_fl_age.resize(size)
	_fl_wind.resize(size)
	_fl_life.resize(size)
	_fl_turned.resize(size)
	_fl_reach.resize(size)
	_fl_chain.resize(size)
	_fl_prev.resize(size)
	_fl_hit.resize(size)
	_fl_shield.resize(size)
	_fl_drives.resize(size)
	_fl_posed_at.resize(size)
	_fl_lean.resize(size)
	for i in range(old, size):
		_fl_struck.append([])
		_fl_struck_at.append([])
		_fl_blow.append([])


## Ends the whirls of `tag` quietly (a revoked build, a hold switched off).
func end_of(tag: int) -> void:
	for at in _fl_on.size():
		if _fl_on[at] != 0 and _fl_tag[at] == tag:
			_end(at, false)


## Every whirl gone at once, quietly (`Spells.clear`).
func clear() -> void:
	_fl_on.fill(0)
	_fl_spell.fill(null)
	_fl_source.fill(null)
	_fl_hit.fill(null)
	for at in _fl_struck.size():
		_fl_struck[at].clear()
		_fl_struck_at[at].clear()
		_fl_blow[at] = []


## The whirls of `actor` end quietly (its caster closed).
func end_actor(actor: int) -> void:
	for at in _fl_on.size():
		if _fl_on[at] != 0 and _fl_actor[at] == actor:
			_end(at, false)


func in_hand(actor: int) -> bool:
	for at in _fl_on.size():
		if _fl_on[at] != 0 and _fl_actor[at] == actor:
			return true
	return false


## See `Carrier.stand`.
func stand(rows: StandingRows) -> void:
	rows.put_off(_fl_on, _fl_actor, _fl_posed_at)
	rows.park(_fl_on, _fl_actor, _fl_born)


## Runs every live whirl on by `delta` (one started meanwhile, by a payload, waits for the next).
func step(delta: float) -> void:
	var first_new: int = _fl_next_born
	for at in _fl_on.size():
		if _fl_on[at] != 0 and _fl_born[at] < first_new:
			kit.cast_as(_fl_caster[at], _fl_caster_seq[at])
			_step_row(at, delta)
			kit.cast_done()


## A stand-in for each live whirl no staff holds: its hand where the whirl is held, its staff
## swelling through the whirl's own wind-up, then turned with the head and striking where it is.
func add_stand_ins(view: StandInView) -> void:
	for at in _fl_on.size():
		if _fl_on[at] == 0:
			continue
		var hand: Vector2 = _fl_origin[at]
		var out: bool = _fl_age[at] >= _fl_wind[at]
		var way: Vector2 = DMath.rotated(_fl_dir[at], _fl_turned[at] * float(_fl_side[at]))
		var head: Vector2 = head_of(at) - hand if out else Vector2.INF
		if Carrier.stood_in(_fl_caster[at], _fl_actor[at]):
			view.fill(view.add(_fl_born[at]), poses, _fl_spell[at], _fl_age[at], _fl_wind[at], way, _fl_side[at], _fl_actor[at], hand, head, SpellRuntime.body_of(_fl_caster[at], _fl_actor[at]))
		else:
			var rank: int = Carrier.echo_rank(poses, at, _fl_caster[at], _fl_on, _fl_born, _fl_tag, _fl_actor, _fl_age, _fl_dir)
			if rank >= 0:
				# A whirl its staff does not turn (a Double's other): an echo of a flail, turned as it
				# goes round, its head on its own ring.
				Carrier.add_echo(view, poses, _fl_spell[at], _fl_actor[at], _fl_born[at], rank, _fl_age[at], _fl_wind[at], _fl_life[at], _fl_dir[at], way, _fl_side[at], hand, head)


## Live whirls over every caster, and whether row `at` is one, for tests.
func whirl_count() -> int:
	return _fl_on.count(1)


func whirl_on(at: int) -> bool:
	return at >= 0 and at < _fl_on.size() and _fl_on[at] != 0


## How far whirl `at` has turned (radians off its aim, its own way) and how far out its head is.
func whirl_turned(at: int) -> float:
	return _fl_turned[at]


func whirl_reach_of(at: int) -> float:
	return _fl_reach[at]


## A whirl of its own, cast by whoever casts this launch (`Spells._caster`): from the true aim on its
## fan's line, never scattered off it by the staff's spread (`numbers`).
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, heading: Vector2, n: int, count: int, source: Node, _lifetime: float, chain: int, prev: int) -> int:
	if direction.is_finite() and not direction.is_zero_approx():
		heading = DMath.from_angle(DMath.angle(direction) + kit.fan_angle(n, count, spell))
	return 1 if start(spell, tag, actor, origin, heading, chain, prev, source, kit.caster(), kit.caster_seq(), kit.is_echo(spell)) else 0
