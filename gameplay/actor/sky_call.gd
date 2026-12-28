class_name SkyCall
extends ActorComponent
## A body that calls the storm down and is charged by it (the Lightning Rod:
## docs/milestones/boss-lightning-rod.md, "The one idea"). Its call is a cast like any other: the staff that winds
## up `call_cue`, holding a carrier that strikes from the sky.
##
## - **Lightning takes the easiest way down:** while it calls, the nearest prop of the kind `takes` that lies
##   within `reach` in one of the states `lying` takes the strike (`target`); with none it lands on the body.
##   Where it will land is told to the spell runtime at every step (`Spells.set_strike_place`), so the ring that
##   warns of it moves there. From `locks` seconds before the strike on nothing changes it.
## - **It strikes the body:** one more charge, up to `most`.
## - **It strikes a prop:** that goes into the state `struck`, every charge is gone, and the body is dazed for
##   `daze_seconds`, each hit taking `daze_takes` times its damage.
## - **What it leaves standing** (`AttackPlan.stays`, `AIStands`) is lightning too: such a prop lying within `drains` px
##   of it takes that as well, and it is over (`runs_off`, `run_off`). An attack may take charges off it (`spend`).
## - **A cast that lets it all go** (a staff that winds up `spend_cue`) takes every charge as it leaves.
##
## Wherever it lands, a call never costs the body health (its strike hurts whoever cast it: `SHELTER`).
##
## Which attacks a charge brings is its profile's (`AttackPlan.charge_least`, `charge_most`), what a phase starts
## with is the phase's (`EnemyPhase.charges`), and how it shows is its body's (`BodyPose.charges`).

const ActorsScript := preload("res://core/actors/actors.gd")
## Seconds the body is unhurt from the strike on it.
const SHELTER: float = 0.2

## Not state: scratch of `_nearest_lying`.
const DERIVED: Array[StringName] = [&"_ids"]

## The wind-up cues of the staff that calls, and of the one that lets every charge go (none: no such staff).
@export var call_cue: StringName = &""
@export var spend_cue: StringName = &""
## The kind of prop (its id) that takes the strike, the states it does so in, and the one it goes into then.
@export var takes: StringName = &""
@export var lying: Array[StringName] = []
@export var struck: StringName = &""
## How far from the body such a prop may lie (px).
@export var reach: float = 100.0
## How far from what it planted such a prop takes that (px; 0: none does).
@export var drains: float = 0.0
## The moment where it stood as that happens (content/cues; empty: only the arc).
@export var drains_cue: StringName = &""
## Seconds before the strike from which its place stays.
@export var locks: float = 0.6
@export_range(1, 8) var most: int = 3
@export var daze_seconds: float = 3.0
@export_range(1.0, 10.0) var daze_takes: float = 1.0


## How many charges it holds.
var charges: int = 0
## The prop (its actor id) that takes the strike it is calling, NONE for the body itself.
var target: int = ActorsScript.NONE
## Whether it calls now, and whether its strike's place is settled.
var calling: bool = false
var locked: bool = false
## Its call has left its staff in this step: what comes of it follows the strike itself.
var _strikes: bool = false
var _ids: PackedInt32Array = PackedInt32Array()


func attach() -> void:
	if actor.events != null and not actor.events.cast_left.is_connected(_on_cast_left):
		actor.events.cast_left.connect(_on_cast_left)


func detach() -> void:
	if actor.events != null and is_instance_valid(actor.events) and actor.events.cast_left.is_connected(_on_cast_left):
		actor.events.cast_left.disconnect(_on_cast_left)


## The phase that begins says how many charges it starts with (below 0: it keeps those it has).
func take_phase(with: int) -> void:
	if with >= 0:
		charges = mini(with, most)


## One tick, after the body's staffs stepped.
func step(_delta: float) -> void:
	if _strikes:
		_strikes = false
		_struck()
	var hand: int = _winding(call_cue)
	if hand < 0:
		if calling:
			_end_call()
		return
	if not calling:
		calling = true
		locked = false
	if not locked:
		target = _nearest_lying(actor.place(), reach)
		locked = actor.caster.wind_left(hand) <= locks
	_tell_place()


func at_rest() -> bool:
	return charges == 0 and not calling and not _strikes


func scale_by(factor: float) -> void:
	reach *= factor
	drains *= factor


## An attack that begins takes `many` charges (`AttackPlan.charge_costs`).
func spend(many: int) -> void:
	charges = maxi(charges - many, 0)


## Whether lightning that stands at `at` has an easier way down: a prop that takes it lies near.
func runs_off(at: Vector2) -> bool:
	return drains > 0.0 and _nearest_lying(at, drains) != ActorsScript.NONE


## It goes there: an arc, seen and heard.
func run_off(at: Vector2) -> void:
	var prop: Actor = _prop(_nearest_lying(at, drains))
	if prop == null or actor.events == null:
		return
	actor.events.discharge_arc.emit(actor.id, at, prop.place())
	if drains_cue != &"":
		actor.events.cue_shown.emit(actor.id, drains_cue, at, at.direction_to(prop.place()), 0.0, Color.WHITE, 0)


## Where the strike it is calling will land, INF while it calls none.
func strikes_at() -> Vector2:
	if not calling:
		return Vector2.INF
	var prop: Actor = _prop(target)
	return prop.place() if prop != null else actor.place()



func _on_cast_left(caster: int, staff: int) -> void:
	if caster != actor.id or actor.caster == null:
		return
	var base: StaffBase = actor.caster.staff_of(staff)
	if base == null or base.wind_cue == &"":
		return
	if base.wind_cue == spend_cue:
		charges = 0
	elif base.wind_cue == call_cue:
		_strikes = true
		if actor.health != null:
			actor.health.protect(SHELTER)


## The strike has landed.
func _struck() -> void:
	var prop: Actor = _prop(target)
	if prop == null:
		charges = mini(charges + 1, most)
		return
	charges = 0
	if actor.events != null:
		actor.events.prop_state_requested.emit(prop.id, struck)
	if actor.combat != null and daze_seconds > 0.0:
		actor.combat.daze(actor, daze_seconds, daze_takes)


func _end_call() -> void:
	calling = false
	locked = false
	target = ActorsScript.NONE
	if actor.spells != null:
		actor.spells.set_strike_place(actor.id, Vector2.INF)


## Its own feet too, when it takes the strike itself: a tall body's casts leave from far above them.
func _tell_place() -> void:
	if actor.spells != null:
		actor.spells.set_strike_place(actor.id, strikes_at())


## The staff that winds up `cue` now, -1 for none.
func _winding(cue: StringName) -> int:
	if actor.caster == null or cue == &"" or actor.is_down():
		return -1
	for at in actor.caster.staff_count:
		if actor.caster.is_winding(at):
			var base: StaffBase = actor.caster.staff_of(at)
			if base != null and base.wind_cue == cue:
				return at
	return -1


## The nearest prop that lies within `within` px of `here` and takes a strike, NONE for none. Of two as near, the lower id.
func _nearest_lying(here: Vector2, within: float) -> int:
	var found: int = ActorsScript.NONE
	if actor.actors == null or takes == &"":
		return found
	var best: float = within * within
	for n in actor.actors.all_ids(_ids):
		var id: int = _ids[n]
		var off: float = actor.actors.places[id].distance_squared_to(here)
		if off > best or (off == best and found != ActorsScript.NONE):
			continue
		var prop: Actor = _prop(id)
		if prop != null and prop.prop != null and prop.prop.id == takes and prop.state_triggers != null and lying.has(prop.state_triggers.state_id()):
			best = off
			found = id
	return found


func _prop(id: int) -> Actor:
	if id == ActorsScript.NONE or actor.actors == null:
		return null
	var body := actor.actors.node_of(id) as Actor
	return body if body != null and not body.is_dying() else null
