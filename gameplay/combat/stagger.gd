class_name CombatStagger
extends RefCounted
## The stagger meter of every body (the owner's decision of 2026-12-07, gameplay/combat/README.md,
## "Stagger"; it replaces the decision of 2026-10-18, "A hit does not cancel the windup"). Combat owns
## it as it owns `HitStop`, and tells it what fills a meter as it happens; it is the meter's one
## owner and the only one that breaks a cast for it or dazes a body.
##
## - **A meter a body**, a row of packed arrays sized `Actors.ACTORS`, indexed by Combat's row (the
##   actor id). Its numbers are its kind's (`StaggerKind`, a row of `StaggerRules`, copied as the
##   body is registered: `open`): its interrupt mark as a share of its most health (the owner,
##   2026-12-07: "Early on, enemies should be easy to interrupt"), its drain a second as a share of
##   its mark, whether a full meter dazes it and whether its changes are told on the bus; the points
##   are worked out from the body's most health (`rescale`). Meter points are health points. A body
##   of no kind (a prop's, `&""`) has no meter: nothing fills it.
## - **Two parts:** the whole (`_fill`, up to the kind's whole) and the interrupt part (`_toward`, up to
##   the mark). A hit's damage, a shove and a freeze fill both (`fill`), at any time; both drain at
##   the kind's rate each second (`tick`).
## - **The interrupt mark:** a body whose interrupt part is at its mark while it winds up a cast has
##   the cast broken (`Spells.interrupt_winds`: it fizzles, its mana is paid, no cooldown starts), and
##   its interrupt part empties, so the next wind-up needs the whole mark again. No timed immunity. A
##   part already at its mark as a wind-up begins breaks it at the next thing that fills the meter.
## - **A full meter dazes** a body of a kind that dazes (bosses, mini bosses): its winding casts are
##   broken (its whole is the rules' `daze_scale` times its mark), it acts no more for the rules' `daze_seconds` (`is_dazed`: Combat's pace is 0, the actor
##   kit drops its driver's intent), the meter stays full and takes nothing meanwhile, and then it
##   empties. A kind that does not daze is only interrupted (its whole is its mark).
##
## It reaches Spells (core) to break a cast, as Combat reaches it to hold a wind-up (`hold_winds`),
## and the bus to tell; nothing else. State (hashed, in snapshots): every member but those in DERIVED.
## Allocates nothing after it is made.

const ActorsScript := preload("res://core/actors/actors.gd")
const EventsScript := preload("res://core/events/events.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const RULES: StaggerRules = preload("res://gameplay/combat/stagger_rules.tres")

## A told meter (`StaggerKind.told`) is told again as it drains by this share of its whole: the HUD's
## line moves in steps no wider than a pixel or two of its length, and the bus hears a few events a
## second at most.
const TOLD_STEP: float = 0.02

const ACTORS: int = ActorsScript.ACTORS

## Not state: the services it reaches, handed by its owner (`bind`), the rules (content), and the
## last share each told meter was told at (`_told_at`: only what the bus heard, set again after a
## restore, so the meter is told anew).
const DERIVED: Array[StringName] = [&"spells", &"events", &"rules", &"_told_at"]

var spells: SpellsScript = null
var events: EventsScript = null
var rules: StaggerRules = RULES

## Each row's kind's shares, copied as its body is registered (`open`): its mark as a share of its
## most health, and the share of its mark drained a second.
var _mark_share: PackedFloat32Array = PackedFloat32Array()
var _drain_share: PackedFloat32Array = PackedFloat32Array()
## Each row's mark, whole and drain a second in meter points (health points), worked out from its
## shares and its body's most health (`rescale`: as it opens and before each fill, so a body whose
## most health changes, a boss as players join, is measured by what it has now).
var _mark: PackedFloat32Array = PackedFloat32Array()
var _whole: PackedFloat32Array = PackedFloat32Array()
var _drain: PackedFloat32Array = PackedFloat32Array()
## Bits a row: DAZES (a full meter dazes it), TOLD (its changes are told), CASTS (it is a body of the
## actor kit, whose row is its caster number in Spells: only such a body has casts to break).
var _flags: PackedByteArray = PackedByteArray()
## The meter: its whole and its interrupt part, in meter points; and the seconds of a daze left.
var _fill: PackedFloat32Array = PackedFloat32Array()
var _toward: PackedFloat32Array = PackedFloat32Array()
var _dazed_left: PackedFloat32Array = PackedFloat32Array()
## What a hit takes from the row's body while it is dazed, in shares of its damage (`daze`; 1: its own).
var _dazed_takes: PackedFloat32Array = PackedFloat32Array()
## The seconds the row's body is open for (`open_guard`), and what a hit takes from it then.
var _open_left: PackedFloat32Array = PackedFloat32Array()
var _open_takes: PackedFloat32Array = PackedFloat32Array()
## What fills the row's meter counts so many times (`set_rate`; 1 but for a body that says more).
var _rate: PackedFloat32Array = PackedFloat32Array()
## How many casts its meter broke, and how many times it dazed, since the row opened (tests, the
## sheets; never read by the simulation's rules).
var _broke: PackedInt32Array = PackedInt32Array()
var _dazes: PackedInt32Array = PackedInt32Array()
## The share and mark share each told row was last told at (2 numbers a row; the share is 2 more
## while dazed; -1: never told).
var _told_at: PackedFloat32Array = PackedFloat32Array()

const DAZES: int = 1
const TOLD: int = 2
const CASTS: int = 4


func _init() -> void:
	_mark_share.resize(ACTORS)
	_drain_share.resize(ACTORS)
	_mark.resize(ACTORS)
	_whole.resize(ACTORS)
	_drain.resize(ACTORS)
	_flags.resize(ACTORS)
	_fill.resize(ACTORS)
	_toward.resize(ACTORS)
	_dazed_left.resize(ACTORS)
	_dazed_takes.resize(ACTORS)
	_dazed_takes.fill(1.0)
	_open_left.resize(ACTORS)
	_open_takes.resize(ACTORS)
	_open_takes.fill(1.0)
	_rate.resize(ACTORS)
	_rate.fill(1.0)
	_broke.resize(ACTORS)
	_dazes.resize(ACTORS)
	_told_at.resize(ACTORS * 2)
	_told_at.fill(-1.0)


## What it reaches: the spell runtime (to break casts) and the bus (to tell). Either may be null.
func bind(spell_runtime: SpellsScript, bus: EventsScript) -> void:
	spells = spell_runtime
	events = bus


## The row `row` holds a body of the kind `kind` now (`&""`: none, no meter) with `most_health`;
## `casts` for a body of the actor kit. Its meter starts empty.
func open(row: int, kind: StringName, casts: bool, most_health: float) -> void:
	clear(row)
	var numbers: StaggerKind = rules.kind_of(kind) if kind != &"" and rules != null else null
	if numbers == null or numbers.mark_share <= 0.0:
		return
	_mark_share[row] = numbers.mark_share
	_drain_share[row] = numbers.drain_share
	_flags[row] = (DAZES if numbers.dazes and rules.daze_scale > 1.0 else 0) | (TOLD if numbers.told else 0) | (CASTS if casts else 0)
	rescale(row, most_health)
	_tell(row)


## The row's body has `most_health` now: its mark (its kind's share of it), its whole (the rules'
## `daze_scale` times the mark for a body that dazes, else the mark) and its drain, in points. Its
## meter keeps its points, within the new whole and mark. A body with no health has no meter.
func rescale(row: int, most_health: float) -> void:
	var mark: float = _mark_share[row] * maxf(most_health, 0.0)
	if mark == _mark[row]:
		return
	_mark[row] = mark
	_whole[row] = mark * (rules.daze_scale if _flags[row] & DAZES != 0 else 1.0)
	_drain[row] = mark * _drain_share[row]
	_fill[row] = minf(_fill[row], _whole[row])
	_toward[row] = minf(_toward[row], mark)


## The row holds no meter (its body went, or another is registered there).
func clear(row: int) -> void:
	var told: bool = _flags[row] & TOLD != 0 and (_fill[row] > 0.0 or _dazed_left[row] > 0.0)
	_mark_share[row] = 0.0
	_drain_share[row] = 0.0
	_mark[row] = 0.0
	_whole[row] = 0.0
	_drain[row] = 0.0
	_fill[row] = 0.0
	_toward[row] = 0.0
	_dazed_left[row] = 0.0
	_dazed_takes[row] = 1.0
	open_guard(row, 0.0)
	_rate[row] = 1.0
	_broke[row] = 0
	_dazes[row] = 0
	if told and events != null:
		events.stagger_changed.emit(row, 0.0, 1.0, false)
	_flags[row] = 0
	_told_at[row * 2] = -1.0


## Whether the row's meter holds nothing (or it has none).
func is_empty(row: int) -> bool:
	return _fill[row] <= 0.0 and _toward[row] <= 0.0 and _dazed_left[row] <= 0.0 and _open_left[row] <= 0.0


## The row's meter empties and any daze ends, its kind kept (its body went down, or Combat cleared
## its state).
func empty(row: int) -> void:
	open_guard(row, 0.0)
	if _fill[row] <= 0.0 and _dazed_left[row] <= 0.0:
		return
	_fill[row] = 0.0
	_toward[row] = 0.0
	_dazed_left[row] = 0.0
	_dazed_takes[row] = 1.0
	_tell(row)


## What fills the row's meter counts `rate` times from now on (1: as it is).
func set_rate(row: int, rate: float) -> void:
	_rate[row] = maxf(rate, 0.0)


## The meter of the row's body fills by `amount` points (a hit's damage, a shove, a freeze): its
## interrupt part breaks what it winds up at the mark, a full meter dazes a body that dazes. Counted at the row's
## rate (`set_rate`). Nothing
## for a row with no meter, an amount of 0 or less, or a body dazed now (its meter is held full).
func fill(row: int, amount: float) -> void:
	if amount <= 0.0 or _mark[row] <= 0.0 or _dazed_left[row] > 0.0:
		return
	var points: float = amount * _rate[row]
	_fill[row] = minf(_fill[row] + points, _whole[row])
	_toward[row] = minf(_toward[row] + points, _mark[row])
	if _flags[row] & DAZES != 0 and _fill[row] >= _whole[row]:
		_daze(row, rules.daze_seconds if rules != null else 0.0)
	elif _toward[row] >= _mark[row] and _flags[row] & CASTS != 0 and spells != null and spells.interrupt_winds(row) > 0:
		_broke[row] += 1
		_toward[row] = 0.0
	_tell(row)


## A hit on the row's body: its `damage` (what it took) times `factor` (its shot's stagger,
## `HitProfile.stagger`: Jolt's 4; 1 for a plain hit) and its shove of `push` pixels a second (after
## the body's mass; 0: none) fill the meter, once, as one amount. The one entry for a hit.
func hit(row: int, damage: float, push: float, factor: float = 1.0) -> void:
	fill(row, maxf(damage, 0.0) * maxf(factor, 0.0) + (push * rules.shove_share if push > 0.0 and rules != null else 0.0))


## A shove of `push` pixels a second (after the body's mass) on the row's body: the rules' share of
## it fills the meter.
func shove(row: int, push: float) -> void:
	if push > 0.0 and rules != null:
		fill(row, push * rules.shove_share)


## The row's body froze: the rules' share of its mark fills the meter.
func froze(row: int) -> void:
	if rules != null:
		fill(row, _mark[row] * rules.freeze_share)


## One step of `delta` seconds of the row's meter: a daze counts down, and as it ends the meter
## empties; else both parts drain. Combat steps it with the row's statuses (a sleeping place's rows
## are not stepped).
func tick(row: int, delta: float) -> void:
	if _open_left[row] > 0.0:
		open_guard(row, _open_left[row] - delta, _open_takes[row])
	if _dazed_left[row] > 0.0:
		_dazed_left[row] = maxf(_dazed_left[row] - delta, 0.0)
		if _dazed_left[row] == 0.0:
			_dazed_takes[row] = 1.0
			_fill[row] = 0.0
			_toward[row] = 0.0
			_tell(row)
		return
	if _fill[row] <= 0.0:
		return
	var drained: float = _drain[row] * delta
	_fill[row] = maxf(_fill[row] - drained, 0.0)
	_toward[row] = maxf(_toward[row] - drained, 0.0)
	_tell(row)


## The row's body is dazed for `seconds` now, whatever its meter holds and its kind (a phase asks,
## `Combat.daze`), and each hit takes `takes` times its damage until it ends. Of two dazes at once the
## longer time and the higher share stand, the share for the whole of it.
func daze(row: int, seconds: float, takes: float = 1.0) -> void:
	if not (seconds > 0.0):
		return
	_dazed_takes[row] = maxf(_dazed_takes[row], takes)
	if seconds > _dazed_left[row]:
		_daze(row, seconds)
		_tell(row)


## The row's body is open for `seconds` from now on (0: no longer), each hit taking `takes` times its damage: it is
## not dazed, it only stands there (`AttackOpening`). A daze ends it.
func open_guard(row: int, seconds: float, takes_then: float = 1.0) -> void:
	_open_left[row] = maxf(seconds, 0.0)
	_open_takes[row] = maxf(takes_then, 1.0) if seconds > 0.0 else 1.0


## Seconds the row's body is still open for (0: it is not).
func open_left(row: int) -> float:
	return _open_left[row]


## What a hit takes from the row's body now, in shares of its damage: 1 but in a daze that said more, or open.
func takes(row: int) -> float:
	return maxf(_dazed_takes[row], _open_takes[row])


## True while the row's body is dazed: it acts no more (Combat's pace is 0).
func is_dazed(row: int) -> bool:
	return _dazed_left[row] > 0.0


## Seconds of the row's daze left (0: none).
func dazed_left(row: int) -> float:
	return _dazed_left[row]


## The row's meter (its whole, in points), 0 for none.
func fill_of(row: int) -> float:
	return _fill[row]


## The row's interrupt part (points), 0 for none.
func toward_of(row: int) -> float:
	return _toward[row]


## The row's interrupt mark (points; 0: no meter) and its whole (points).
func mark_of(row: int) -> float:
	return _mark[row]


func whole_of(row: int) -> float:
	return _whole[row]


## True when a full meter dazes the row's body.
func dazes(row: int) -> bool:
	return _flags[row] & DAZES != 0


## True when the row's meter is told on the bus (a wizard's, a boss's).
func is_told(row: int) -> bool:
	return _flags[row] & TOLD != 0


## How many casts the row's meter broke, and how many times it dazed, since the row opened.
func broke_of(row: int) -> int:
	return _broke[row]


func dazes_of(row: int) -> int:
	return _dazes[row]


## The share of the row's whole that is full (0 to 1).
func share_of(row: int) -> float:
	return clampf(_fill[row] / _whole[row], 0.0, 1.0) if _whole[row] > 0.0 else 0.0


## Where on the row's whole (0 to 1) the next wind-up is broken: the whole less what the interrupt
## part still needs to reach its mark.
func mark_share_of(row: int) -> float:
	return mark_share(_fill[row], _toward[row], _mark[row], _whole[row])


## Where on a meter of `whole` points (0 to 1) its next wind-up breaks, its whole at `fill` and its
## interrupt part at `toward` of `mark`: the one formula, for Combat's view's copy too.
static func mark_share(fill_points: float, toward: float, mark: float, whole: float) -> float:
	if whole <= 0.0:
		return 1.0
	return clampf((fill_points - toward + mark) / whole, 0.0, 1.0)


## A snapshot restored: every told meter is told anew (`_told_at`, DERIVED).
func rebuild_derived() -> void:
	_told_at.fill(-1.0)
	for row in ACTORS:
		if _flags[row] & TOLD != 0:
			_tell(row)


## The row's body is dazed, its meter full: its winding casts are broken, it acts no more for `seconds`,
## and it is told (`actor_dazed`).
func _daze(row: int, seconds: float) -> void:
	_fill[row] = _whole[row]
	_toward[row] = _mark[row]
	if seconds <= 0.0:
		return
	_dazed_left[row] = seconds
	open_guard(row, 0.0)
	_dazes[row] += 1
	if _flags[row] & CASTS != 0 and spells != null:
		_broke[row] += spells.interrupt_winds(row)
	if events != null:
		events.actor_dazed.emit(row, seconds)


## `stagger_changed` for a told row whose meter or mark moved by TOLD_STEP of its whole since it was
## last told, or emptied, filled, dazed or woke since.
func _tell(row: int) -> void:
	if _flags[row] & TOLD == 0 or events == null:
		return
	var share: float = share_of(row)
	var mark: float = mark_share_of(row)
	var dazed: bool = _dazed_left[row] > 0.0
	var at: int = row * 2
	var was: float = _told_at[at]
	var was_dazed: bool = was >= 2.0
	if was_dazed:
		was -= 2.0
	var same: bool = was >= 0.0 and dazed == was_dazed and absf(share - was) < TOLD_STEP and absf(mark - _told_at[at + 1]) < TOLD_STEP
	if same and not (share == 0.0 and was != 0.0) and not (share >= 1.0 and was < 1.0):
		return
	_told_at[at] = share + (2.0 if dazed else 0.0)
	_told_at[at + 1] = mark
	events.stagger_changed.emit(row, share, mark, dazed)
