class_name PropStateTriggers
extends ActorComponent
## A prop's states and their triggers (props W6, docs/milestones/props.md, "Triggers"): the component
## that makes a body react by data, a `PropStates` (a prop's, `PropBase.states`; it reads nothing
## else of the prop, so any actor could hold one). It holds which state the body is in (`state`, an
## index into `states.list`, the first to start), and fires that state's triggers
## (`PropTrigger`) on the moments it hears, all of them its own body's:
##
## - a hit (`Actor.damaged`: `element_hit`), a status put on it (`Actor.status_gained`: `status`), a
##   reaction between statuses on it (`Actor.reacted`: `reaction`), its health falling below a share
##   (`Health.changed`: `health_below`) or running out (`Health.depleted`: `death`);
## - one of its staffs' casts leaving (`Events.cast_left` for its caster number: `cast`), heard only
##   by a prop with a `cast` trigger;
## - a trigger's cast that did not go (`refused`, props W9c): its staff busy, or its mana paying none
##   of its casts (`dry`: the staff's press fizzled, `Events.cast_fizzled`), a moment inside the one
##   whose trigger cast it, right after that trigger; while it runs, its triggers' casts of that
##   staff do nothing (a `refused` row that casts it again, or enters a state that does, would be
##   refused again at once, round and round);
## - a state entered (`entered`);
## - its state's clock passing a whole number of a `timer` row's seconds (`timer`, told by `step`):
##   a prop with a timer row in any state keeps time (`keeps_time`), so its body is stepped, not
##   still, and its pools refill;
## - a body that walks overlapping its `area` (`Actor.touched`: `touched`, boss plan OB5), heard
##   while its state has a `touched` trigger: only then is its area laid in the actor table
##   (`Actors.set_touch_area`), where the walking bodies ask after their moves;
## - any hit that hurt it (`hit`, `Events.actor_hurt`: no burn's tick, nor a hit a ward took whole), heard only by a
##   prop with such a row, after the hit's `element_hit` if that left it in its state; and a body that walks pressing on its `area` without a break (`leaned`, told by
##   `step`: a state with such a row keeps time too);
## - a prop of its kind near it coming into a state (`neighbour`, BJ1; `Events.prop_state_changed`,
##   heard only by a prop with such a row);
## - a hit that cuts landing on it (`cut`; `Events.prop_cut`, heard only by a prop with such a row);
## - an element going over the floor at it, or touching it there (`passed`; `Events.floor_passed`, `floor_touched`, heard
##   only by a prop with such a row).
##
## **While it cannot be hit** Combat holds no row for it, so no status is put on it; one asked of it
## then (`Events.status_requested`: the wet floor under burnt thicket) is heard as put on it by its
## `status` rows.
##
## One hit is up to three moments, in the order its health tells them: `health_below`, `death`, then
## the hit itself (`element_hit`), each read against the state it finds.
##
## **The rule:** on a moment every trigger of the current state that matches fires, in the order
## listed (`cast`: the prop casts that staff, as itself, along its aim: the body's own cast, which
## outlasts a possession, and never one of a staff whose cast is leaving now); the first of them that names
## a `then` sets the next state, once, after they all fired. A moment inside another (a trigger's
## cast whose blast sets off this prop again) is read against the state then; once it moved the state
## on, the outer moment's triggers stop and its `then` is dropped: that state was left.
##
## **Entering a state:** the casts that state's predecessor wound up and this moment did not cast
## leave no more (a lit barrel shot apart blows now, and its fuse no longer does), but where the new state
## `keeps_winds`; its hurt shape and
## footprint follow `hittable` and `blocks`; `prop_state_changed` goes on the bus and `entered` here;
## then its `entered` triggers fire; and a `gone` state, if still the one it is in, frees the body.
## The state it starts in is not entered.
##
## **Swallowed** (docs/milestones/black-hole-carrier.md H8): a `swallowable` prop in a state it can be
## hit in (`hittable`) whose middle is in a black hole's reach (`Events.well_engulfed`) sends
## `prop_swallowed` and dies at once, quietly: no `death` trigger, no `gone` state, no rubble (an
## exploding barrel does not blow inside it).
##
## **Death is the prop's own:** it takes the body's 0 health (`Actor.downable`), so Combat neither
## frees it nor tells its death. Its `death` triggers run, and a possession of it ends. It is freed
## only by a `gone` state; without one its health stays empty and it stands.
##
## The state is the body's state (hashed, in snapshots); a fresh prop in its first state rests (props
## W2, `at_rest`).

## Its own signals. They are an object's that is no Node, so a step may send and connect them on the
## tick's thread, which the engine refuses of a Node in the tree (gameplay/actor/README.md, "A body's
## own signals"). Each is read through the property of its name below (`entered.emit(...)`,
## `entered.connect(...)`), never by name on the node; the script's own sends go to the object itself
## (`_signals.<name>.emit(...)`: no call of the getter).
class Signals extends RefCounted:
	## The state the body is in now, entered by a trigger (not the one it starts in).
	signal entered(state_id: StringName)


## Not state: the object of its signals (`Signals`), made with it and kept for as long as it lives; a
## listener's connection is to that object.
var _signals: Signals = Signals.new()
var entered: Signal:
	get:
		return _signals.entered

const ActorsScript := preload("res://core/actors/actors.gd")

## Moments within moments this deep are not fired (a loop in the data, which `PropStates.problems`
## names).
const MAX_DEPTH: int = 16
## How far a walking body's edge must stay off its ground for a `clear` row, in pixels: a cell of the
## room grid, in which the ground is laid.
const CLEAR_MARGIN: float = 8.0

## Not state: how deep in moments the component is and how many states it entered, only read within
## one moment (scratch).
const DERIVED: Array[StringName] = [&"_signals", &"_depth", &"_entries", &"_leaving", &"_fizzled", &"_refusing", &"_hit_in", &"_ground_ids"]

## Its states (set before the body is ready: `PropBody.make`).
@export var states: PropStates = null
## Where a body walking into it touches it, from its feet (`PropBase.area_rect`, set by
## `PropBody.make`; empty: nowhere, and its `touched` triggers never fire).
@export var area: Rect2 = Rect2()
## Whether a black hole swallows it (`PropBase.swallowable`, set by `PropBody.make`): a breakable prop,
## not invincible and with no role (docs/milestones/black-hole-carrier.md H8).
@export var swallowable: bool = false
## The index of the state it is in, in `states.list` (0: the one it starts in).
var state: int = 0
## Seconds it has been in that state, counted while the state has a `timer` row (`step`).
var clock: float = 0.0
## Seconds a body has pressed on it without a break (a state with a `leaned` row), and whether one did since
## its last step.
var lean: float = 0.0
var _pressed: bool = false
## Its health as last told (`Health.changed`), for `health_below`'s crossing; -1 before it is set up.
var _health_seen: float = -1.0
var _depth: int = 0
var _entries: int = 0
## The staffs whose casts are leaving now, by bit (`_on_cast_left`).
var _leaving: int = 0
## The staffs whose press fizzled (no cast its mana pays) during a trigger's cast, by bit
## (`_on_cast_fizzled`, read by `_cast`).
var _fizzled: int = 0
## The staffs whose `refused` moment runs now, by bit (`_cast`).
var _refusing: int = 0
## How many states it had entered as the hit being told began (`_on_damaged`): one hit moves it on once.
var _hit_in: int = -1
## Scratch of `_ground_clear`: empty until one of its rows first asks.
var _ground_ids: PackedInt32Array = PackedInt32Array()


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	if states == null:
		# No data, no triggers: the body lives and dies as any.
		return
	# Its 0 health is its death triggers', not Combat's (see the class doc).
	actor.downable = true
	actor.damaged.connect(_on_damaged)
	actor.status_gained.connect(_on_status_gained)
	actor.reacted.connect(_on_reacted)
	if states.hears_touch():
		actor.touched.connect(_on_touched)
	if actor.health != null:
		if _health_seen < 0.0:
			_health_seen = actor.health.health
		actor.health.changed.connect(_on_health_changed)
		actor.health.depleted.connect(_on_depleted)
	# Its body as its state makes it, before the hurt shape and footprint are attached.
	_shape_body(false)


func attach() -> void:
	if _hears_casts() and not actor.events.cast_left.is_connected(_on_cast_left):
		actor.events.cast_left.connect(_on_cast_left)
	if _hears_refusals() and not actor.events.cast_fizzled.is_connected(_on_cast_fizzled):
		actor.events.cast_fizzled.connect(_on_cast_fizzled)
	if _hears_hits() and not actor.events.actor_hurt.is_connected(_on_actor_hurt):
		actor.events.actor_hurt.connect(_on_actor_hurt)
	if actor.events != null and states != null and not actor.events.prop_state_requested.is_connected(_on_state_requested):
		actor.events.prop_state_requested.connect(_on_state_requested)
	if actor.events != null and states != null and not actor.events.well_engulfed.is_connected(_on_well_engulfed):
		actor.events.well_engulfed.connect(_on_well_engulfed)
	if _hears_neighbours() and not actor.events.prop_state_changed.is_connected(_on_prop_state_changed):
		actor.events.prop_state_changed.connect(_on_prop_state_changed)
	if _hears_cuts() and not actor.events.prop_cut.is_connected(_on_cut):
		actor.events.prop_cut.connect(_on_cut)
	if _hears_passing() and not actor.events.floor_passed.is_connected(_on_floor_passed):
		actor.events.floor_passed.connect(_on_floor_passed)
		actor.events.floor_touched.connect(_on_floor_touched)
	if _hears_asked_statuses() and not actor.events.status_requested.is_connected(_on_status_requested):
		actor.events.status_requested.connect(_on_status_requested)
	_lay_touch()


func detach() -> void:
	if actor.actors != null and is_instance_valid(actor.actors) and actor.id != ActorsScript.NONE:
		actor.actors.set_touch_area(actor.id, Rect2())
	if actor.events != null and is_instance_valid(actor.events) and actor.events.cast_left.is_connected(_on_cast_left):
		actor.events.cast_left.disconnect(_on_cast_left)
	if actor.events != null and is_instance_valid(actor.events) and actor.events.cast_fizzled.is_connected(_on_cast_fizzled):
		actor.events.cast_fizzled.disconnect(_on_cast_fizzled)
	if actor.events != null and is_instance_valid(actor.events) and actor.events.actor_hurt.is_connected(_on_actor_hurt):
		actor.events.actor_hurt.disconnect(_on_actor_hurt)
	if actor.events != null and is_instance_valid(actor.events) and actor.events.prop_state_requested.is_connected(_on_state_requested):
		actor.events.prop_state_requested.disconnect(_on_state_requested)
	if actor.events != null and is_instance_valid(actor.events) and actor.events.well_engulfed.is_connected(_on_well_engulfed):
		actor.events.well_engulfed.disconnect(_on_well_engulfed)
	if actor.events != null and is_instance_valid(actor.events) and actor.events.prop_state_changed.is_connected(_on_prop_state_changed):
		actor.events.prop_state_changed.disconnect(_on_prop_state_changed)
	if actor.events != null and is_instance_valid(actor.events) and actor.events.status_requested.is_connected(_on_status_requested):
		actor.events.status_requested.disconnect(_on_status_requested)
	if actor.events != null and is_instance_valid(actor.events) and actor.events.prop_cut.is_connected(_on_cut):
		actor.events.prop_cut.disconnect(_on_cut)
	if actor.events != null and is_instance_valid(actor.events) and actor.events.floor_passed.is_connected(_on_floor_passed):
		actor.events.floor_passed.disconnect(_on_floor_passed)
		actor.events.floor_touched.disconnect(_on_floor_touched)


## In the state it starts in, its health as told (props W2: a fresh prop rests), its clock at 0.
func at_rest() -> bool:
	return state == 0 and _is_fresh()


## In the state `state_id` it was started in (`start_in`), as fresh as it was then.
func is_as_started(state_id: StringName) -> bool:
	return state == _start_of(state_id) and _is_fresh()


## True when it is in `state_id` (or, for one it has not, its first).
func is_in(state_id: StringName) -> bool:
	return state == _start_of(state_id)


func _is_fresh() -> bool:
	return clock == 0.0 and lean == 0.0 and not _pressed and (actor.health == null or _health_seen == actor.health.health)


## True when some state of its data has a `timer` row (with `PropStates.rests`, the one it is in): the
## body is then stepped (`Actor.is_still` is false), and `step` counts its state's clock.
func keeps_time() -> bool:
	if states != null and states.rests:
		var now: PropState = current()
		return now != null and now.keeps_time()
	return states != null and states.keeps_time()


## One tick of its body (`Actor.step`, for a prop that keeps time): while its state has a `timer`
## row, the state's clock goes on by `delta` and the rows it passes fire.
func step(delta: float) -> void:
	var now: PropState = current()
	if now == null or delta <= 0.0 or not now.keeps_time():
		return
	if now.listens(PropTrigger.When.LEANED) and _step_lean(delta) != now:
		# It gave way: its new state's clock counts from the next step.
		return
	if not now.listens(PropTrigger.When.TIMER):
		return
	var before: float = clock
	clock += delta
	_moment(PropTrigger.When.TIMER, &"", clock, before)


## A body pressed on it since the last step: its time goes on, else it is over. The state it is in then.
func _step_lean(delta: float) -> PropState:
	var before: float = lean
	lean = lean + delta if _pressed else 0.0
	_pressed = false
	if lean > 0.0:
		_moment(PropTrigger.When.LEANED, &"", lean, before)
	return current()


## True while it is in the state it starts in (the first of its states).
func in_first_state() -> bool:
	return state == 0


## The state it is in now (null with no data).
func current() -> PropState:
	if states == null or state < 0 or state >= states.list.size():
		return null
	return states.list[state]


## The id of the state it is in now (&"" with no data).
func state_id() -> StringName:
	var now: PropState = current()
	return now.state_id if now != null else &""


## Enter the state `state_id` as a trigger's `then` would (its wind-ups end, its body takes its
## shape, `entered` is told, its `entered` triggers fire, a `gone` one frees the body): for what
## sets a prop's state from outside its triggers (`prop_state_requested`, props W8c; tests). A
## change of the game's state, so only from the simulation's step. False for a state it does not
## have, or a body going.
func enter(state_id: StringName) -> bool:
	var at: int = states.state_at(state_id) if states != null else -1
	if at < 0 or actor == null or actor.is_dying() or actor.is_leaving():
		return false
	_enter(at, 0)
	return true


## Before it is in play: it starts in `state_id`, unentered as its first would be.
func start_in(state_id: StringName) -> void:
	state = _start_of(state_id)


## The index of the state `start_in` starts it in: the first for one it has not.
func _start_of(state_id: StringName) -> int:
	return maxi(states.state_at(state_id) if states != null else -1, 0)


## Whether entering `state_id` now would close it on nobody: it is walked through there, or solid already, or no
## body that walks stands on its ground.
func closes_on_nobody(state_id: StringName) -> bool:
	var at: int = states.state_at(state_id) if states != null else -1
	var now: PropState = current()
	return at < 0 or now == null or not states.list[at].blocks or now.blocks or _ground_clear()


## `prop_state_requested` (props W8c): this body asked to enter `wanted` from outside its triggers
## (the hub's rules lighting the stone). A state it is in, or lacks, changes nothing.
func _on_state_requested(actor_id: int, wanted: StringName) -> void:
	if actor_id == actor.id and wanted != state_id() and states.state_at(wanted) >= 0:
		enter(wanted)


## `well_engulfed` (H8): a black hole of `caster` swallows what is within `reach` of `position`. This
## body, standing hittable with its middle in reach, falls in: told (`prop_swallowed`, its most health
## what it feeds the hole), then dead at once with no death triggers (its health is left as it is).
func _on_well_engulfed(caster: int, position: Vector2, reach: float, tag: int, shot: int) -> void:
	if not swallowable or actor.is_dying() or reach <= 0.0:
		return
	var now: PropState = current()
	if now == null or not now.hittable:
		return
	var middle: Vector2 = actor.place() + actor.body_offset
	if middle.distance_squared_to(position) > reach * reach:
		return
	var most: float = actor.health.max_health if actor.health != null else 0.0
	actor.events.prop_swallowed.emit(caster, actor, position, most, tag, shot)
	actor.die(-1)


func _hears_casts() -> bool:
	return actor.events != null and states != null and states.listens(PropTrigger.When.CAST)


func _hears_hits() -> bool:
	return actor.events != null and states != null and states.listens(PropTrigger.When.HIT)


func _hears_refusals() -> bool:
	return actor.events != null and states != null and states.listens(PropTrigger.When.REFUSED)


func _hears_neighbours() -> bool:
	return actor.events != null and states != null and actor.prop != null and states.listens(PropTrigger.When.NEIGHBOUR)


func _hears_cuts() -> bool:
	return actor.events != null and states != null and states.listens(PropTrigger.When.CUT)


func _hears_passing() -> bool:
	return actor.events != null and states != null and states.listens(PropTrigger.When.PASSED)


## Whether a state it cannot be hit in listens for a status.
func _hears_asked_statuses() -> bool:
	if actor.events == null or states == null:
		return false
	for state: PropState in states.list:
		if state != null and not state.hittable and state.listens(PropTrigger.When.STATUS):
			return true
	return false


func _on_damaged(_by: int, amount: float, element: StringName) -> void:
	_hit_in = _entries
	_moment(PropTrigger.When.ELEMENT_HIT, element, amount)


## `actor_hurt`, right after `damaged`: a hit, and no burn's tick.
func _on_actor_hurt(hurt: int, amount: float, _at: Vector2, _tag: int, _kind: StringName) -> void:
	if hurt == actor.id and _entries == _hit_in:
		_moment(PropTrigger.When.HIT, &"", amount)


func _on_status_gained(_by: int, status: StringName) -> void:
	_moment(PropTrigger.When.STATUS, status, 0.0)


## A status asked of it while Combat cannot put it on (the class doc).
func _on_status_requested(_by: int, target: Node, status: StringName, _seconds: float, _strength: float) -> void:
	if target != actor or status == &"":
		return
	var now: PropState = current()
	if now != null and not now.hittable:
		_moment(PropTrigger.When.STATUS, status, 0.0)


## Another prop came into a state: one of its kind is a neighbour, at its middle's distance.
func _on_prop_state_changed(other_id: int, entered_state: StringName) -> void:
	var now: PropState = current()
	if other_id == actor.id or now == null or actor.actors == null or not now.listens(PropTrigger.When.NEIGHBOUR):
		return
	var other := actor.actors.node_of(other_id) as Actor
	if other != null and other.prop != null and other.prop.id == actor.prop.id:
		_moment(PropTrigger.When.NEIGHBOUR, entered_state, other.place().distance_to(actor.place()))


func _on_cut(_by: int, cut: int, _direction: Vector2) -> void:
	if cut == actor.id:
		_moment(PropTrigger.When.CUT, &"", 0.0)


func _on_floor_passed(_casters: PackedInt32Array, _tags: PackedInt64Array, elements: Array[StringName], at: PackedVector2Array) -> void:
	var now: PropState = current()
	if now == null or not now.listens(PropTrigger.When.PASSED):
		return
	for n in elements.size():
		_element_at(elements[n], at[n], 0.0)


func _on_floor_touched(_by: int, element: StringName, at: Vector2, radius: float, _tag: int) -> void:
	_element_at(element, at, radius)


func _element_at(element: StringName, at: Vector2, radius: float) -> void:
	var now: PropState = current()
	if now != null and now.listens(PropTrigger.When.PASSED):
		_moment(PropTrigger.When.PASSED, element, maxf(actor.place().distance_to(at) - radius, 0.0))


func _on_reacted(_by: int, reaction: StringName) -> void:
	_moment(PropTrigger.When.REACTION, reaction, 0.0)


func _on_touched(by: int) -> void:
	var player: bool = actor.actors.seat_of(by) != ActorsScript.NONE
	_pressed = _pressed or _leans(player)
	_moment(PropTrigger.When.TOUCHED, &"", 1.0 if player else 0.0)


## Whether a `leaned` row of the state it is in counts a body pressing on it, one a player drives or not.
func _leans(player: bool) -> bool:
	var now: PropState = current()
	if now != null:
		for row: PropTrigger in now.triggers:
			if row != null and row.when == PropTrigger.When.LEANED and (player or not row.by_player):
				return true
	return false


func _on_health_changed(health: float, max_health: float) -> void:
	var before: float = _health_seen
	_health_seen = health
	if health >= before or max_health <= 0.0:
		return
	_moment(PropTrigger.When.HEALTH_BELOW, &"", health / max_health, before / max_health)


func _on_depleted(_killer: int) -> void:
	if actor.possessed_by != null:
		# Its death ends the possession, as a body's does (the seat goes home).
		actor.possessed_by.end()
	_moment(PropTrigger.When.DEATH, &"", 0.0)


func _on_cast_left(caster: int, staff: int) -> void:
	if caster != actor.caster_number() or caster < 0:
		return
	# While it leaves, its staff is not cast again by what its leaving sets off (a `cast` row casting
	# the staff it hears would cast it again before this cast is counted, down to MAX_DEPTH).
	var was: int = _leaving
	_leaving |= 1 << staff
	_moment(PropTrigger.When.CAST, &"", float(staff + 1))
	_leaving = was


## A press of its staff `staff` found no cast its mana pays (`Events.cast_fizzled`), heard while a
## trigger casts it (`_cast`).
func _on_cast_fizzled(caster: int, staff: int) -> void:
	if caster == actor.caster_number() and caster >= 0:
		_fizzled |= 1 << staff


## A trigger's cast of staff `at`: the body's own, never a press (it detonates no `on recast`), and
## none of a staff whose cast is leaving now. True if it cast; when its caster refused it, the
## `refused` moment comes first (`DRY` when its mana paid none of its casts).
func _cast(at: int) -> bool:
	var bit: int = 1 << at
	if actor.caster == null or (_leaving | _refusing) & bit != 0:
		return false
	_fizzled &= ~bit
	if actor.caster.cast(at, false, true):
		return true
	var was: int = _refusing
	_refusing |= bit
	_moment(PropTrigger.When.REFUSED, PropTrigger.DRY if _fizzled & bit != 0 else &"", float(at + 1))
	_refusing = was
	return false


## A moment of `kind` (see the class doc): every trigger of the state it is in that hears it fires,
## then the first `then` among them is entered.
func _moment(kind: PropTrigger.When, name: StringName, amount: float, before: float = 1.0) -> void:
	var now: PropState = current()
	if now == null or actor.is_dying() or actor.is_leaving():
		return
	if _depth >= MAX_DEPTH:
		push_warning("PropStateTriggers: %s goes on through moments %d deep; the rest is dropped (a loop in its data?)." % [actor.name, MAX_DEPTH])
		return
	_depth += 1
	var entries: int = _entries
	var next: int = -1
	var cast_bits: int = 0
	for row: PropTrigger in now.triggers:
		if _entries != entries:
			# A moment inside this one moved the state on: this state's triggers are over.
			break
		if row == null or not row.heard(kind, name, amount, before) or (row.clear and not _ground_clear()):
			continue
		if row.cast > 0 and _cast(row.cast - 1):
			cast_bits |= 1 << (row.cast - 1)
		if next < 0 and row.then != &"":
			next = states.state_at(row.then)
	if next >= 0 and _entries == entries:
		_enter(next, cast_bits)
	_depth -= 1


## Enter state `at` (see the class doc); the staffs in `cast_bits` were cast by the moment that
## entered it, so their wind-ups go on.
func _enter(at: int, cast_bits: int) -> void:
	state = at
	actor.view_due = true
	clock = 0.0
	lean = 0.0
	_pressed = false
	_entries += 1
	var entries: int = _entries
	if actor.caster != null and not current().keeps_winds:
		for staff in actor.caster.staff_count:
			if cast_bits & (1 << staff) == 0:
				actor.caster.cancel_wind(staff)
	var now: PropState = current()
	if now.mends and actor.health != null:
		actor.health.reset(actor.health.max_health)
	_shape_body(true)
	_lay_touch()
	if states.rests and actor.actors != null and actor.id != ActorsScript.NONE:
		actor.actors.set_still(actor.id, actor.is_still())
	if actor.events != null:
		actor.events.prop_state_changed.emit(actor.id, now.state_id)
	_signals.entered.emit(now.state_id)
	_moment(PropTrigger.When.ENTERED, &"", 0.0)
	if now.gone and _entries == entries and not actor.is_dying():
		actor.die(-1)


## The hurt shape and the footprint as the state wants them (`hittable`, `blocks`): `live` in play
## (registered or laid at once), else only their fields, before they are attached. What no hit lands on
## shots pass over, so its ground is `Footprint.low`: the one place that says so, for every prop.
func _shape_body(live: bool) -> void:
	var now: PropState = current()
	if now == null:
		return
	if actor.hurtbox != null:
		if live:
			actor.hurtbox.set_enabled(now.hittable)
		else:
			actor.hurtbox.enabled = now.hittable
	if actor.footprint != null:
		if live:
			actor.footprint.set_ground(now.blocks, not now.hittable)
		else:
			actor.footprint.solid = now.blocks
			actor.footprint.low = not now.hittable


## Whether no body that walks stands on its ground, solid or not: where it could close on nobody. A
## downed one counts, and one asleep with its place.
func _ground_clear() -> bool:
	if actor.footprint == null or actor.actors == null:
		return true
	var table: ActorsScript = actor.actors
	var ground: Rect2 = actor.footprint.rect_at(actor.place())
	for n in table.open_ids(_ground_ids):
		var id: int = _ground_ids[n]
		var at: Vector2 = table.places[id]
		var radius: float = table.radii[id] + CLEAR_MARGIN
		if at.distance_squared_to(at.clamp(ground.position, ground.end)) >= radius * radius:
			continue
		var body := table.node_of(id) as Actor
		if body != null and body.mover != null and not body.is_dying():
			return false
	return true


## Its area in the actor table while the state it is in has a `touched` trigger (room pixels: the
## area round its feet), else none, so the walking bodies ask only the props listening now. A prop
## never moves, so this is laid as it enters the tree and as it enters a state.
func _lay_touch() -> void:
	if actor == null or actor.actors == null or actor.id == ActorsScript.NONE or not TreeLater.in_play(actor):
		return
	var now: PropState = current()
	var listening: bool = now != null and area.has_area() and now.hears_touch()
	# Scaled with the body (`Actor.set_size`), as its footprint is.
	var box: Rect2 = Rect2(area.position * actor.size + actor.place(), area.size * actor.size)
	actor.actors.set_touch_area(actor.id, box if listening else Rect2())
