class_name BodyView
extends RefCounted
## What the views read of one body (perf plan change 4, T4-10d: docs/milestones/perf-plan.md; the
## owner's decision of 2026-12-01, a copy by object): its view row. A body's looks, Feel's passes
## and the HUD ask it what they asked the body (`seen.aim`, `seen.is_downed()`, `seen.health`),
## never the body or its components, so a tick on a thread of its own can write the body while a
## frame is drawn. Each body holds its one row (`Actor.seen`); the simulation, and a view's moment
## (`ViewLater.hear_at`, made in the steps), keep reading the body.
##
## Two ways, as the actor table's view (`ActorsView`, core/actors/actors_view.gd), whose switch it
## follows (`Actors.detach_view`):
##
##     attached  (today, and the web for good) every answer is read from the body as it is asked
##               for: a body changed outside a tick shows at once, as it did, and nothing is
##               copied or allocated.
##     detached  (for the tick's thread, perf plan T4-11) every answer is this row's own copy,
##               written by `take` and by nothing else (`Actor.write_view`: at each tick's end,
##               `Actor.write_views`, called by the Tick before the table's hand-over; as its id
##               opens; after a snapshot restored). A frame reads what the last one held, whatever
##               the steps wrote since. A detached answer never reads a member a step writes, of
##               the body or a component (`place_seen` asks the table's view with the body's id).
##               After `Actors.detach_view` on a table with open bodies, their rows are unwritten
##               until the first hand-over: detach, then `Actor.write_views`.
##
## Results are copied, not objects: a staff's tip in the world (`muzzle_position`), the controller's
## telegraph, the possession's time. One is a reference, to what no step writes: `staff` (the
## staff on show: the looks read its art, set as the staff is made).
##
## Why an object a body and not columns by actor id: these values live on the node and its
## components (the Mover's moves, the Health, the Caster, the controller), not in the table, so an
## attached column could only be current by a copy every frame, for every body, whoever reads it.
## What the table does keep current is read from its view as before (a body's place, its `FLAG_*`
## bits, its team). Not state (core/sim/README.md): the body's VIEW `seen`.
##
## The answers asked every frame for every body read the body's members themselves when attached
## (`fall_left`, `spawn_left`, `_down`: no call into the body), so an attached answer costs what
## the body's own did.

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true
const ActorsScript := preload("res://core/actors/actors.gd")

var _body: Actor = null
## The view of the table its body's id is open in (kept past the id's close), or null with none:
## the row is detached while it is.
var _of: ActorsView = null

var _aim: Vector2 = Vector2.DOWN
var _velocity: Vector2 = Vector2.ZERO
var _intent_move: Vector2 = Vector2.ZERO
var _size: float = 1.0
var _spawn_style: StringName = &""
var _down: bool = false
var _downed: bool = false
var _dying: bool = false
var _spawning: bool = false
var _spawn_share: float = 1.0
var _falling: bool = false
var _fall_share: float = 0.0
var _airborne: bool = false
var _on_void: bool = false
var _air_height: float = 0.0
var _hovers: bool = false
var _over_props: bool = false
var _hover_left: float = INF
var _hover_age: float = 0.0
var _ghost_left: float = INF
var _ghost_shown: float = 1.0
var _fade_shown: float = 1.0
var _fade_glow: float = 0.0
var _sheep_age: float = 0.0
var _sheep_left: float = 0.0
var _sheep_seconds: float = 0.0
var _sheep_warns: bool = false
var _rests: bool = false
var _gone: bool = false
## Its hooks (`Hooks`), a row each (empty: it has none).
var _hook_states: PackedByteArray = PackedByteArray()
var _hook_ages: PackedFloat32Array = PackedFloat32Array()
var _hook_at: PackedVector2Array = PackedVector2Array()
var _hook_high: PackedFloat32Array = PackedFloat32Array()
var _hook_who: PackedInt32Array = PackedInt32Array()
var _under: bool = false
var _ambush_stage: int = Ambush.Stage.NONE
var _ambush_share: float = 0.0
var _ambush_way: Vector2 = Vector2.RIGHT
var _ambush_near: bool = false
var _snuff_stage: int = Snuffing.Stage.NONE
var _snuff_share: float = 0.0
var _snuff_at: Vector2 = Vector2.ZERO
var _snuffed_all: bool = false
var _tunnels: bool = false
var _stirs: float = 0.0
var _burrow_earth: StringName = &""
var _guard_up: float = 1.0
var _guard_shut: float = 0.0
var _charges: int = -1
var _copied: Array[StringName] = []
var _copied_of: int = -1
var _strikes_at: Vector2 = Vector2.INF
var _fence_rod: StringName = &""
var _fence_stands: Array[StringName] = []
var _guard_aside: bool = false
var _guard_whole: float = 1.0
var _guard_risen: float = 1.0
var _guard_stops: int = 0
var _guard_stop_at: Vector2 = Vector2.ZERO
var _moving: bool = false
var _dashing: bool = false
var _move_direction: Vector2 = Vector2.ZERO
var _foot_radius: float = -1.0
var _health: float = 0.0
var _max_health: float = 0.0
var _protect_left: float = 0.0
var _held: bool = false
var _staff_current: int = 0
var _staff: StaffBase = null
var _mana: float = 0.0
var _max_mana: float = 0.0
var _reach: float = 0.0
var _aim_pivot: Vector2 = Vector2.ZERO
var _muzzle: Vector2 = Vector2.ZERO
var _telegraphing: bool = false
var _telegraph_progress: float = 0.0
var _winds_by: StringName = &""
var _telegraph_staff: int = 0
var _opens_by: StringName = &""
var _open_progress: float = 0.0
var _transitioning: bool = false
var _lying: bool = false
var _lent: StringName = &""
var _possessed: bool = false
var _empty: bool = false
var _possess_left: float = 0.0
var _possess_seconds: float = 0.0
var _possess_bars: bool = false
var _phase: int = -1
var _state_id: StringName = &""
var _stagger_kind: StringName = &""
var _bursting: bool = false
var _burst_sound: StringName = &""
var _tied_to: int = ActorsScript.NONE
var _partner_fell_at: Vector2 = Vector2.ZERO
var _partner: Actor = null
var _halved: bool = false
var _parted: bool = false
var _circled: bool = false
var _tied_element: StringName = &""
var _called_from: Vector2 = Vector2.INF
var _revive: float = 0.0
var _possess_ramp: int = ActorsScript.RAMP_ENEMY
var _foot_solid: bool = false
## Its shape: what is set before the body is added and changes only with its size
## (`Actor.set_size`), taken when the size is not `_shape_size` (`_take_shape`), never every tick.
var _shape_size: float = NAN
var _hurt_radius: float = -1.0
var _hurt_top: float = -INF
var _foot_offset: Vector2 = Vector2.ZERO
var _foot_half: Vector2 = Vector2.ZERO
## The hand above the feet (`Actor.hand_offset`): `aim_pivot` is the row's place plus it.
var _hand_offset: Vector2 = Vector2.ZERO
## What the staff part was last taken at (`take_changed`): its caster's hands, which of them hold a
## staff and the actor's own reach. The staff itself and the hand on show are `_staff` and
## `_staff_current`.
var _hands_at: int = -1
var _empty_at: int = -1
var _own_reach_at: float = NAN

## What the body is made of, fixed once it is set up (`made`): whether it has a Mover (it can
## move), a Footprint, a Health (Combat's view answers -1 for a body with none), a FadeAway (it can fade) and a boss's phases (`Actor.phases`; the phases themselves are its data's,
## `Actor.data.phases`, which no step writes). Plain members: read every frame for every body.
var has_mover: bool = false
var has_health: bool = false
var has_footprint: bool = false
var has_phases: bool = false
var has_fade: bool = false
## Whether it is a ghost (`Actor.ghost`), for as long as it is in play.
var is_ghost: bool = false
## How tall its look draws it at rest, in pixels over the feet at its size 1 (0: not told, only its hurt
## shape says), told once by the look as it is set up and never by a step (`Actor.take_drawn`; `CreatureLook`: a living staff
## stands far over its hurt circle).
var drawn_tall: float = 0.0
## The look that says where its spells are drawn from (`ActorLook.cast_rise`; null: its hand), told the same way.
var cast_look: ActorLook = null
## True once its body found its components (`made`): the facts above hold for good from then on.
var is_made: bool = false
## Its body's cold-part mark was taken into its other row since this one last took (perf plan
## T4-11l, `Actor._take_into`): its next take takes the cold part too.
var pending_due: bool = false

## Where it aims (`Actor.aim`).
var aim: Vector2:
	get:
		return _aim if _of != null and _of.detached else _body.aim
## Its velocity (`Actor.velocity`).
var velocity: Vector2:
	get:
		return _velocity if _of != null and _of.detached else _body.velocity
## The way its controller wants it to walk (`Actor.intent.move`).
var intent_move: Vector2:
	get:
		return _intent_move if _of != null and _of.detached else _body.intent.move
## Its scale (`Actor.size`).
var size: float:
	get:
		return _size if _of != null and _of.detached else _body.size
## The style it spawns in by (`Actor.spawn_style`).
var spawn_style: StringName:
	get:
		return _spawn_style if _of != null and _of.detached else _body.spawn_style
## Its health and its most (`Health.health`, `max_health`; both 0 for a body with none).
var health: float:
	get:
		return _health if _of != null and _of.detached else (_body.health_hit().health if _body.health_hit() != null else 0.0)
var max_health: float:
	get:
		return _max_health if _of != null and _of.detached else (_body.health_hit().max_health if _body.health_hit() != null else 0.0)
## The staff on show (`Caster.current`; 0 with no caster), the staff itself (`Caster.staff_of`; null
## with no caster) and its mana and its pool (`Caster.mana_of`, `max_mana_of`; 0 with none).
var staff_current: int:
	get:
		return _staff_current if _of != null and _of.detached else (_body.caster.current if _body.caster != null else 0)
var staff: StaffBase:
	get:
		return _staff if _of != null and _of.detached else (_body.caster.staff_of(_body.caster.current) if _body.caster != null else null)
var mana: float:
	get:
		return _mana if _of != null and _of.detached else (_body.caster.mana_of(_body.caster.current) if _body.caster != null else 0.0)
var max_mana: float:
	get:
		return _max_mana if _of != null and _of.detached else (_body.caster.max_mana_of(_body.caster.current) if _body.caster != null else 0.0)
## The phase a boss is in (`Phases.current`; -1 for none, and for a body with no phases).
var phase: int:
	get:
		return _phase if _of != null and _of.detached else (_body.phases.current if _body.phases != null else -1)


func _init(body: Actor) -> void:
	_body = body


## Its body found its components (`Actor._set_up`, once): what it is made of.
func made() -> void:
	has_mover = _body.mover != null
	has_health = _body.health != null
	has_footprint = _body.footprint != null
	has_phases = _body.phases != null
	has_fade = _body.fade != null
	is_ghost = _body.ghost != null
	is_made = true


## Its body's id opened in the table `table_view` is the view of (null: none): the row follows that
## view's switch from now on.
func follow(table_view: ActorsView) -> void:
	_of = table_view


## Where it stands for a view (global, room pixels): its row of the table's view
## (`ActorsView.place_of`: the table's own detached too), or its node's place with no table.
func place_seen() -> Vector2:
	return _of.place_of(_body) if _of != null else _body.global_position


## Where `node` is drawn for a view: a body's drawn place (its row's `place_seen`: between its last two
## ticks, core/actors/drawn_places.gd), any other node's own place. What a view drawing at a body reads
## (a bar, a marker, a light, a mark, motes), never the node's `global_position`, the last tick's row
## (`tests/core/test_views_draw_at_drawn_places.gd`).
static func drawn_of(node: Node2D) -> Vector2:
	var body := node as Actor
	return body.seen.place_seen() if body != null and body.seen != null else node.global_position


## True while the row answers from its own copy (see the class doc).
func is_detached() -> bool:
	return _of != null and _of.detached


## `Actor.is_down`: downed, falling or spawning in.
func is_down() -> bool:
	return _down if _of != null and _of.detached else (_body._down or _body.fall_left > 0.0 or _body.spawn_left > 0.0)


## `Actor.is_downed`.
func is_downed() -> bool:
	return _downed if _of != null and _of.detached else _body._down


## `Actor.is_dying`.
func is_dying() -> bool:
	return _dying if _of != null and _of.detached else _body._dying


## `Actor.is_spawning` and `spawn_share`.
func is_spawning() -> bool:
	return _spawning if _of != null and _of.detached else _body.spawn_left > 0.0


func spawn_share() -> float:
	if _of != null and _of.detached:
		return _spawn_share
	return _body.spawn_share() if _body.spawn_left > 0.0 else 1.0


## `Actor.is_falling` and `fall_share`.
func is_falling() -> bool:
	return _falling if _of != null and _of.detached else _body.fall_left > 0.0


func fall_share() -> float:
	if _of != null and _of.detached:
		return _fall_share
	return _body.fall_share() if _body.fall_left > 0.0 else 0.0


## `Actor.is_airborne` and `air_height`.
func is_airborne() -> bool:
	return _airborne if _of != null and _of.detached else (_body.mover != null and _body.mover.is_airborne())


func air_height() -> float:
	if _of != null and _of.detached:
		return _air_height
	# `Mover.is_moving` written out (its count of moves): asked every frame for every body.
	return _body.air_height() if _body.mover != null and _body.mover._count > 0 else 0.0


## `Actor.hovers`, and whether it is over a prop's ground now (`Mover.over_props`; graveyard GY13).
func hovers() -> bool:
	return _hovers if _of != null and _of.detached else _body.hovers()


func is_over_props() -> bool:
	return _over_props if _of != null and _of.detached else (_body.mover != null and _body.mover.over_props)


## The seconds left before it hovers no more, INF for one that does not hover or that a relic it wears
## holds up; and how long it has hovered, to `Mover.HOVER_AGE_MOST` (`Mover.hover_left`, `hover_age`).
func hover_left() -> float:
	return _hover_left if _of != null and _of.detached else _left_of(_body)


func hover_age() -> float:
	return _hover_age if _of != null and _of.detached else (_body.mover.hover_age if _body.mover != null else 0.0)


static func _left_of(body: Actor) -> float:
	return body.mover.hover_left if body.hovers() and not body.mover.hover_worn else INF


## How much of the body shows, 0 to 1, how far the glow where it will appear has come, and whether it
## is gone (`FadeAway.shown`, `glow`, `is_gone`: 1, 0 and false for a body that never fades).
func fade_shown() -> float:
	return _fade_shown if _of != null and _of.detached else _shown_of(_body)


## Being a sheep (`Polymorph`): seconds since it turned, seconds left, how long it is one in all (0, all three, while
## it is itself), and whether it trembles, soon to be itself.
func sheep_age() -> float:
	return _sheep_age if _of != null and _of.detached else (_body.polymorph.age if _body.polymorph != null else 0.0)


func sheep_left() -> float:
	return _sheep_left if _of != null and _of.detached else (_body.polymorph.left if _body.polymorph != null else 0.0)


func sheep_seconds() -> float:
	return _sheep_seconds if _of != null and _of.detached else (_body.polymorph.seconds if _body.polymorph != null else 0.0)


func sheep_warns() -> bool:
	return _sheep_warns if _of != null and _of.detached else (_body.polymorph != null and _body.polymorph.is_warning())


## Whether it holds its fire (`Caster.rests`: it turned somebody a moment ago).
func rests() -> bool:
	return _rests if _of != null and _of.detached else (_body.caster != null and _body.caster.rests())


## Seconds a ghost still stands (`Ghostly.left`), INF for a body that is none.
func ghost_left() -> float:
	return _ghost_left if _of != null and _of.detached else (_body.ghost.left if _body.ghost != null else INF)


## How much of a ghost shows as it leaves (`Ghostly.shown`), 1 for a body that is none.
func ghost_shown() -> float:
	return _ghost_shown if _of != null and _of.detached else (_body.ghost.shown() if _body.ghost != null else 1.0)


## A ghost that vanishes fades from as much of it as it shows.
static func _shown_of(body: Actor) -> float:
	var here: float = body.fade.shown() if body.fade != null else 1.0
	return here * body.ghost.shown() if body.ghost != null else here


func fade_glow() -> float:
	return _fade_glow if _of != null and _of.detached else (_body.fade.glow() if _body.fade != null else 0.0)


func is_gone() -> bool:
	return _gone if _of != null and _of.detached else (_body.fade != null and _body.fade.is_gone())


## What its hook `row` does (`Hooks.State`; NONE for a body with none), for how long already (s), and where it is.
func hook_state(row: int) -> int:
	if _of != null and _of.detached:
		return _hook_states[row] if row < _hook_states.size() else Hooks.State.NONE
	return _body.hooks.states[row] if _body.hooks != null else Hooks.State.NONE


func hook_age(row: int) -> float:
	if _of != null and _of.detached:
		return _hook_ages[row] if row < _hook_ages.size() else 0.0
	return _body.hooks.ages[row] if _body.hooks != null else 0.0


func hook_at(row: int) -> Vector2:
	if _of != null and _of.detached:
		return _hook_at[row] if row < _hook_at.size() else Vector2.ZERO
	return _body.hooks.at[row] if _body.hooks != null else Vector2.ZERO


## How high over the floor that hook is (px), and the id of whom it holds (`Actors.NONE`: nobody).
func hook_high(row: int) -> float:
	if _of != null and _of.detached:
		return _hook_high[row] if row < _hook_high.size() else 0.0
	return _body.hooks.high[row] if _body.hooks != null else 0.0


func hook_who(row: int) -> int:
	if _of != null and _of.detached:
		return _hook_who[row] if row < _hook_who.size() else ActorsScript.NONE
	return _body.hooks.who[row] if _body.hooks != null else ActorsScript.NONE


## Whether one of its hooks holds the actor `id`: its own look draws the line then.
func hooks_hold(id: int) -> bool:
	for row in Hooks.MOST:
		if hook_state(row) == Hooks.State.TOWS and hook_who(row) == id:
			return true
	return false


## How it lies in wait (`Ambush.Stage`; NONE for a body that does not), how far through that it is (0 to 1), and the way.
func ambush_stage() -> int:
	return _ambush_stage if _of != null and _of.detached else (_body.ambush.stage if _body.ambush != null else Ambush.Stage.NONE)


func ambush_share() -> float:
	return _ambush_share if _of != null and _of.detached else (_body.ambush.share() if _body.ambush != null else 0.0)


func ambush_way() -> Vector2:
	return _ambush_way if _of != null and _of.detached else (_body.ambush.way if _body.ambush != null else Vector2.RIGHT)


## Whether somebody comes near it as it lies in wait (`Ambush.is_neared`).
func ambush_near() -> bool:
	return _ambush_near if _of != null and _of.detached else (_body.ambush != null and _body.ambush.is_neared())


## How it puts a light out with its cap (`Snuffing`): its stage, how far through that it is, and where the flame is.
func snuff_stage() -> int:
	return _snuff_stage if _of != null and _of.detached else (_body.snuffing.stage if _body.snuffing != null else Snuffing.Stage.NONE)


func snuff_share() -> float:
	return _snuff_share if _of != null and _of.detached else (_body.snuffing.share() if _body.snuffing != null else 0.0)


func snuff_at() -> Vector2:
	return _snuff_at if _of != null and _of.detached else (_body.snuffing.flame if _body.snuffing != null else Vector2.ZERO)


## Whether a body that puts lights out has none left in its room (false for any other).
func in_the_dark() -> bool:
	return _snuffed_all if _of != null and _of.detached else (_body.snuffing != null and RoomLights.count(_body, 1) == 0)


## Whether it goes by way of the ground (`FadeAway.is_under`): it sinks and rises, and leaves no glimmers.
func is_under() -> bool:
	return _under if _of != null and _of.detached else (_body.fade != null and _body.fade.is_under())


## Whether it is steered under the ground by a card (`FadeAway.is_tunnelling`): its earth shows where it goes.
func tunnels() -> bool:
	return _tunnels if _of != null and _of.detached else (_body.fade != null and _body.fade.is_tunnelling())


## How far the ground is stirred where it comes up out of it (`FadeAway.stirs`; 0 for one that goes no such way).
func stirs() -> float:
	return _stirs if _of != null and _of.detached else (_body.fade.stirs() if _body.fade != null else 0.0)


## The palette's earth it comes up out of (`BurrowMove.earth`; none: the floor's own).
func burrow_earth() -> StringName:
	return _burrow_earth if _of != null and _of.detached else (_body.fade.earth() if _body.fade != null else &"")


## How far up what it carries before it is (`FrontGuard.up`; 1 for a body that carries nothing).
func guard_up() -> float:
	return _guard_up if _of != null and _of.detached else (_body.front_guard.up if _body.front_guard != null else 1.0)


## How far shut that is (`FrontGuard.shut`: 0 open, gone, or for a body that carries nothing).
func guard_shut() -> float:
	return _guard_shut if _of != null and _of.detached else (_body.front_guard.shut() if _body.front_guard != null else 0.0)


## Whether that is put aside for a cast (`FrontGuard.aside`), the share of its own health left, and how far a new one has
## come up since it broke (0 broken, 1 there; `FrontGuard.risen`).
func guard_aside() -> bool:
	return _guard_aside if _of != null and _of.detached else (_body.front_guard.aside if _body.front_guard != null else false)


func guard_whole() -> float:
	return _guard_whole if _of != null and _of.detached else (_body.front_guard.whole if _body.front_guard != null else 1.0)


func guard_risen() -> float:
	return _guard_risen if _of != null and _of.detached else (_body.front_guard.risen() if _body.front_guard != null else 1.0)


## How many charges the storm gave it (`SkyCall.charges`; -1 for a body that has no call).
func charges() -> int:
	return _charges if _of != null and _of.detached else (_body.sky_call.charges if _body.sky_call != null else -1)


## The cards of the spell it copied last (`Caster.shown_copy`; none for a body that copied none). Read only.
func copied() -> Array[StringName]:
	return _copied if _of != null and _of.detached or _body.caster == null else _body.caster.shown_copy


## Where the body stands whose spell that is (INF: nobody's, not known, or gone).
func copied_from() -> Vector2:
	var id: int = _copied_of if _of != null and _of.detached else (_body.caster.shown_copy_of if _body.caster != null else -1)
	var body: Node2D = _of.node_of(id) as Node2D if _of != null and id >= 0 else null
	return _of.place_of(body) if body != null else Vector2.INF


## Where the nearest prop of the kind `kind` (`PropBase.id`) stands (INF: there is none). It walks every body: asked
## once as something begins, never each frame.
func nearest_prop(kind: StringName) -> Vector2:
	var found := Vector2.INF
	if _of == null:
		return found
	var ids := PackedInt32Array()
	var here: Vector2 = place_seen()
	for at in _of.open_ids(ids):
		var body := _of.node_of(ids[at]) as Actor
		if body == null or body.prop == null or body.prop.id != kind:
			continue
		var place: Vector2 = _of.place_of(body)
		if not found.is_finite() or place.distance_squared_to(here) < found.distance_squared_to(here):
			found = place
	return found


## Where the strike it calls will land (`SkyCall.strikes_at`), INF while it calls none.
func strikes_at() -> Vector2:
	return _strikes_at if _of != null and _of.detached else (_body.sky_call.strikes_at() if _body.sky_call != null else Vector2.INF)


## The kind of prop its fences stand between (`RodFences.rod`; &"" for a body that makes none).
func fence_rod() -> StringName:
	return _fence_rod if _of != null and _of.detached else (_body.rod_fences.rod if _body.rod_fences != null else &"")


## Whether a fence of its may stand on a prop in the state `state` (`RodFences.stands`, which no step writes).
func fences_stand_on(state: StringName) -> bool:
	return _fence_stands.has(state) if _of != null and _of.detached else (_body.rod_fences != null and _body.rod_fences.stands.has(state))


## How many shots that has stopped so far, and where the last was (`FrontGuard.stops`, `stop_at`).
func guard_stops() -> int:
	return _guard_stops if _of != null and _of.detached else (_body.front_guard.stops if _body.front_guard != null else 0)


func guard_stop_at() -> Vector2:
	return _guard_stop_at if _of != null and _of.detached else (_body.front_guard.stop_at if _body.front_guard != null else Vector2.ZERO)


## `Mover.on_void`: a Void Step's wearer standing over the void (false with no Mover).
func is_on_void() -> bool:
	return _on_void if _of != null and _of.detached else (_body.mover != null and _body.mover.on_void)


## `Mover.is_moving`, `is_dashing` and `move_direction` (false and zero with no Mover).
func is_moving() -> bool:
	return _moving if _of != null and _of.detached else (_body.mover != null and _body.mover.is_moving())


func is_dashing() -> bool:
	return _dashing if _of != null and _of.detached else (_body.mover != null and _body.mover.is_dashing())


func move_direction() -> Vector2:
	return _move_direction if _of != null and _of.detached else (_body.mover.move_direction() if _body.mover != null else Vector2.ZERO)


## Its footprint's radius (`Footprint.radius`), below 0 for a body with no footprint.
func foot_radius() -> float:
	return _foot_radius if _of != null and _of.detached else (_body.footprint.radius if _body.footprint != null else -1.0)


## Whether its footprint is solid ground to the bodies that walk (`Footprint.solid`: a prop's
## changes with its state; false with no footprint), and the box round it with its feet at `feet`
## (`Footprint.rect_at`; a point with none).
func foot_solid() -> bool:
	return _foot_solid if _of != null and _of.detached else (_body.footprint != null and _body.footprint.solid)


func foot_box_at(feet: Vector2) -> Rect2:
	if _of != null and _of.detached:
		return Rect2(feet + _foot_offset - _foot_half, _foot_half * 2.0)
	return _body.footprint.rect_at(feet) if _body.footprint != null else Rect2(feet, Vector2.ZERO)


## How far its hurt shape reaches from its centre (`Hurtbox.outer_radius`; below 0 with none), and
## its top in pixels over the feet (`-offset.y + outer_radius`; -INF with none).
func hurt_radius() -> float:
	if _of != null and _of.detached:
		return _hurt_radius
	return _body.hurtbox.outer_radius() if _body.hurtbox != null else -1.0


func hurt_top() -> float:
	if _of != null and _of.detached:
		return _hurt_top
	return -_body.hurtbox.offset.y + _body.hurtbox.outer_radius() if _body.hurtbox != null else -INF


## The top of what is seen of it, in pixels over the feet: the higher of its hurt shape's top and its
## drawn one (`drawn_tall`; -INF with neither). What sits over a head goes by this (the daze's sparks).
func top() -> float:
	return maxf(hurt_top(), drawn_tall * size) if drawn_tall > 0.0 else hurt_top()


## How far from its hand its wind-up is drawn now (`ActorLook.cast_rise`): a tall staff's gathers at its head.
func cast_rise() -> Vector2:
	return cast_look.cast_rise() if cast_look != null and is_instance_valid(cast_look) else Vector2.ZERO


## The state a prop is in (`PropStateTriggers.state_id`; &"" for a body with no states).
func state_id() -> StringName:
	return _state_id if _of != null and _of.detached else (_body.state_triggers.state_id() if _body.state_triggers != null else &"")


## Which row of the stagger rules it takes (`Actor.stagger_kind`): what it is (a boss, an enemy, a
## wizard...), as a boss's telegraph lane is told (`TelegraphLanes.is_boss_kind`).
func stagger_kind() -> StringName:
	return _stagger_kind if _of != null and _of.detached else _body.stagger_kind()


## Whether it is bursting into pieces (`Actor.bursting`) and the sound its burst crumbles with
## (`Actor.burst_sound`), as its death is told.
func bursting() -> bool:
	return _bursting if _of != null and _of.detached else _body.bursting


## Takes the burst as it begins (`Actor.begin_burst`), for its death is told in the same step, before
## the next hand-over.
func take_burst(bursting_now: bool, sound: StringName) -> void:
	_bursting = bursting_now
	_burst_sound = sound


func burst_sound() -> StringName:
	return _burst_sound if _of != null and _of.detached else _body.burst_sound()


## The body (its actor id) it lends an element to or holds, `Actors.NONE` for none, and the element
## card it lends (`Actor.tied_to`, `tied_element`).
func tied_to() -> int:
	return _tied_to if _of != null and _of.detached else _body.tied_to


## The body it fights beside, one that stands (`Actor.partners`; null: none).
func partner() -> Actor:
	if _of != null and _of.detached:
		return _partner
	return _body.partners[0] as Actor if not _body.partners.is_empty() else null


## Whether it is one of two halves now, the whole or what came off it.
func is_parted() -> bool:
	return _parted if _of != null and _of.detached else _is_parted(_body)


static func _is_parted(body: Actor) -> bool:
	return body.half_of != null or _is_halved(body)


## Whether its other half stands beside it (`Actor.half_of`).
func is_halved() -> bool:
	return _halved if _of != null and _of.detached else _is_halved(_body)


static func _is_halved(body: Actor) -> bool:
	return not body.partners.is_empty() and is_instance_valid(body.partners[0]) and (body.partners[0] as Actor).half_of == body


## Where its last partner to fall fell (`Actor.partner_fell_at`).
func partner_fell_at() -> Vector2:
	return _partner_fell_at if _of != null and _of.detached else _body.partner_fell_at


## Where the body that called it stood then (`Actor.called_from`; INF: nobody did).
func called_from() -> Vector2:
	return _called_from if _of != null and _of.detached else _body.called_from


## Whether adds circle it, all of them in their places (`Actor.is_circled`).
func circled() -> bool:
	return _circled if _of != null and _of.detached else _body.is_circled()


func tied_element() -> StringName:
	return _tied_element if _of != null and _of.detached else _body.tied_element


## How far a teammate's revive of it has come, 0 to 1 (its Downed component's `revive_progress`; 0
## with none).
func revive_progress() -> float:
	return _revive if _of != null and _of.detached else (_body.downed.revive_progress() if _body.downed != null else 0.0)


## `Actor.wall_radius`: its footprint's radius, 0 with none.
func wall_radius() -> float:
	return maxf(foot_radius(), 0.0)


## `Health.is_protected` and `protect_left` (false and 0 with no Health).
func is_protected() -> bool:
	return protect_left() > 0.0 or (_held if _of != null and _of.detached else _body.health != null and _body.health.held)


func protect_left() -> float:
	return _protect_left if _of != null and _of.detached else (_body.health.protect_left() if _body.health != null else 0.0)


## `Actor.reach`, `aim_pivot` and `muzzle_position`: the staff's tip from the hand, the hand and the
## tip in the world.
func reach() -> float:
	return _reach if _of != null and _of.detached else _body.reach()


func aim_pivot() -> Vector2:
	return _aim_pivot if _of != null and _of.detached else _body.aim_pivot()


func muzzle_position() -> Vector2:
	return _muzzle if _of != null and _of.detached else _body.muzzle_position()


## `ActorController.is_telegraphing`, `telegraph_progress` and `is_transitioning` of the controller
## driving it (false and 0 with none).
func is_telegraphing() -> bool:
	return _telegraphing if _of != null and _of.detached else (_body.controller != null and _body.controller.is_telegraphing())


func telegraph_progress() -> float:
	return _telegraph_progress if _of != null and _of.detached else (_body.controller.telegraph_progress() if _body.controller != null else 0.0)


func winds_by() -> StringName:
	return _winds_by if _of != null and _of.detached else (_body.controller.winds_by() if _body.controller != null else &"")


## The staff its telegraph is for (`ActorController.telegraph_staff`; 0 while it has none).
func telegraph_staff() -> int:
	return _telegraph_staff if _of != null and _of.detached else (_body.controller.telegraph_staff() if is_telegraphing() else 0)


## `ActorController.opens_by` and `open_progress` of the controller driving it.
func opens_by() -> StringName:
	return _opens_by if _of != null and _of.detached else (_body.controller.opens_by() if _body.controller != null else &"")


func open_progress() -> float:
	return _open_progress if _of != null and _of.detached else (_body.controller.open_progress() if _body.controller != null else 0.0)


func is_transitioning() -> bool:
	return _transitioning if _of != null and _of.detached else (_body.controller != null and _body.controller.is_transitioning())


## `ActorController.is_lying` and `lent` of the controller driving it (false and none with none).
func is_lying() -> bool:
	return _lying if _of != null and _of.detached else (_body.controller != null and _body.controller.is_lying())


func lent() -> StringName:
	return _lent if _of != null and _of.detached else (_body.controller.lent() if _body.controller != null else &"")


## True while a possession holds it (`Actor.possessed_by`); the seconds it has left and lasts
## (`Possession.left`, `seconds`; 0 with none); and whether a seat that is not its own drives it
## through it (the possession ring's bars).
func is_possessed() -> bool:
	return _possessed if _of != null and _of.detached else _body.possessed_by != null


## True while nobody drives it though it has a driver of its own: a player's body whose player is in
## another (`Actor.controller`, `home_controller`).
func is_empty() -> bool:
	return _empty if _of != null and _of.detached else _empty_now()


func _empty_now() -> bool:
	return _body.controller == null and _body.home_controller != null


func possess_left() -> float:
	return _possess_left if _of != null and _of.detached else (_body.possessed_by.left if _body.possessed_by != null else 0.0)


func possess_seconds() -> float:
	return _possess_seconds if _of != null and _of.detached else (_body.possessed_by.seconds if _body.possessed_by != null else 0.0)


## The ramp of whoever drives it through its possession (`Possession.driver_ramp`; the enemies'
## with none).
func possess_ramp() -> int:
	return _possess_ramp if _of != null and _of.detached else (_body.possessed_by.driver_ramp() if _body.possessed_by != null else ActorsScript.RAMP_ENEMY)


func possess_bars() -> bool:
	return _possess_bars if _of != null and _of.detached else _bars_now()


func _bars_now() -> bool:
	var held: Possession = _body.possessed_by
	if held == null or not is_instance_valid(held.driver):
		return false
	return held.driver.seat >= 0 and _body.home_controller != held.driver


## The row takes the body as it is now, whole (`Actor.write_view`: as its id opens, after a snapshot
## restored; see the class doc): every answer above, read from the body and kept. Nothing is
## allocated. What `take_changed` leaves as it was is what this would write again.
func take() -> void:
	var body: Actor = _body
	_take_hot(body, body.velocity)
	_take_staff(body, body.caster.staff_of(body.caster.current) if body.caster != null else null)
	_take_cold(body)
	_aim_pivot = body.aim_pivot()
	_muzzle = _aim_pivot + _aim * _reach


## The row takes what changed of the body since its last take (the hand-over, `Actor.write_views`,
## perf plan T4-11i2), its place and velocity being its row of the body table (`place`, `velocity`:
## the table's columns, as `Actor.place` and `velocity` read them). In three parts:
##
##     hot    what a body changes most ticks (its aim, its walk and moves, its health, its mana, its
##            controller's telegraph): read every hand-over, member by member, as cheaply as each is
##            read (a call only where the answer is worked out).
##     staff  the staff on show, its most mana and the reach to its tip: taken again only when the
##            hand on show, the staff it holds, which hands hold one or the actor's own reach is not
##            what it was last taken at (a staff is never changed in place: one is replaced whole).
##     cold   everything else (its size and hand, spawning, falling, down, dying, its footprint and
##            shape, a possession, a boss's phase, a prop's state, a revive): taken when its body
##            marked it (`cold_due`, `Actor.view_due`: set by the writers of what it holds; see
##            `Actor.view_due`), while one of its clocks runs (spawning, falling, possessed: the
##            row's own copy says so, so the clock's end is taken too) and when its shape is to be
##            taken again (`retake_shape`).
##
## `aim_pivot` and `muzzle_position` are worked out from the row's place, hand and reach, never read.
func take_changed(place: Vector2, velocity: Vector2, cold_due: bool) -> void:
	var body: Actor = _body
	_take_hot(body, velocity)
	var caster: Caster = body.caster
	var shown: StaffBase = caster.staff_of(caster.current) if caster != null else null
	if _is_other_staff(body, caster, shown):
		_take_staff(body, shown)
	if cold_due or _spawning or _falling or _possessed or _shape_size != _size:
		_take_cold(body)
	_aim_pivot = place + _hand_offset
	_muzzle = _aim_pivot + _aim * _reach


## Whether the staff on show (`shown`), its hand or the reach is not what the staff part was last taken at.
func _is_other_staff(body: Actor, caster: Caster, shown: StaffBase) -> bool:
	return shown != _staff or body.staff_reach != _own_reach_at or (caster != null and (caster.current != _staff_current or caster.staff_count != _hands_at or caster.empty_hands != _empty_at))


## Whether the row counts something down or up that nobody marks as it ends (`take_changed`: spawning,
## falling, possessed).
func runs_a_clock() -> bool:
	return _spawning or _falling or _possessed


## Whether of a body that only stands there (a prop: no controller, no Mover, none of the parts that run by
## themselves, `Actor._still_as_taken`) the hot part would take what this row holds.
func holds_still(body: Actor, velocity: Vector2) -> bool:
	if body.aim != _aim or velocity != _velocity or body.intent.move != _intent_move:
		return false
	var caster: Caster = body.caster
	if caster != null:
		# A prop has one for what it bursts into: never stepped, so its mana stands with it.
		var pools: PackedFloat32Array = caster._mana
		var at: int = caster.current
		if (pools[at] if at >= 0 and at < pools.size() else 0.0) != _mana or caster.rests() != _rests or caster.shown_copy != _copied or caster.shown_copy_of != _copied_of:
			return false
		if _is_other_staff(body, caster, caster.staff_of(at)):
			return false
	var life: Health = body.health_hit()
	return life == null or (life.health == _health and life.max_health == _max_health and life._protect_left == _protect_left and life.held == _held)


## The hot part (`take_changed`).
func _take_hot(body: Actor, velocity: Vector2) -> void:
	_aim = body.aim
	_velocity = velocity
	_intent_move = body.intent.move
	var mover: Mover = body.mover
	if mover != null:
		# `Mover.is_moving` and `move_direction` written out (a count and a vector): asked of every
		# body each hand-over. A dash or a jump is a move, so neither is looked for with none.
		var moving: bool = mover._count > 0
		_moving = moving
		_dashing = moving and mover.is_dashing()
		_airborne = moving and mover.is_airborne()
		_on_void = mover.on_void
		_hovers = body.hovers()
		_hover_left = _left_of(body)
		_hover_age = mover.hover_age
		_over_props = mover.over_props
		_move_direction = mover._moved.normalized()
	else:
		_moving = false
		_dashing = false
		_airborne = false
		_on_void = false
		_hovers = false
		_hover_left = INF
		_hover_age = 0.0
		_over_props = false
		_move_direction = Vector2.ZERO
	_air_height = body.air_height() if _airborne else 0.0
	var fade: FadeAway = body.fade
	if fade != null:
		_fade_shown = fade.shown()
		_fade_glow = fade.glow()
		_gone = fade.is_gone()
		_under = fade.is_under()
		_tunnels = fade.is_tunnelling()
		_stirs = fade.stirs()
		_burrow_earth = fade.earth()
	if body.ghost != null:
		_fade_shown = _shown_of(body)
		_ghost_left = body.ghost.left
		_ghost_shown = body.ghost.shown()
	var turned: Polymorph = body.polymorph
	if turned != null:
		_sheep_age = turned.age
		_sheep_left = turned.left
		_sheep_seconds = turned.seconds
		_sheep_warns = turned.is_warning()
	if body.hooks != null:
		_take_hooks(body.hooks)
	if body.ambush != null:
		_ambush_stage = body.ambush.stage
		_ambush_share = body.ambush.share()
		_ambush_way = body.ambush.way
		_ambush_near = body.ambush.is_neared()
	if body.snuffing != null:
		_snuff_stage = body.snuffing.stage
		_snuff_share = body.snuffing.share()
		_snuff_at = body.snuffing.flame
		_snuffed_all = RoomLights.count(body, 1) == 0
	if body.front_guard != null:
		_guard_up = body.front_guard.up
		_guard_shut = body.front_guard.shut()
		_guard_aside = body.front_guard.aside
		_guard_whole = body.front_guard.whole
		_guard_risen = body.front_guard.risen()
		_guard_stops = body.front_guard.stops
		_guard_stop_at = body.front_guard.stop_at
	if body.sky_call != null:
		_charges = body.sky_call.charges
		_strikes_at = body.sky_call.strikes_at()
	if body.caster != null:
		_copied = body.caster.shown_copy
		_copied_of = body.caster.shown_copy_of
	var life: Health = body.health_hit()
	if life != null:
		_health = life.health
		_max_health = life.max_health
		_protect_left = life._protect_left
		_held = life.held
	else:
		_health = 0.0
		_max_health = 0.0
		_protect_left = 0.0
		_held = false
	var caster: Caster = body.caster
	if caster != null:
		var pools: PackedFloat32Array = caster._mana
		var at: int = caster.current
		_mana = pools[at] if at >= 0 and at < pools.size() else 0.0
		_rests = caster.rests()
	else:
		_mana = 0.0
		_rests = false
	var driver: ActorController = body.controller
	_telegraphing = driver != null and driver.is_telegraphing()
	_telegraph_progress = driver.telegraph_progress() if _telegraphing else 0.0
	_winds_by = driver.winds_by() if _telegraphing else &""
	_telegraph_staff = driver.telegraph_staff() if _telegraphing else 0
	_opens_by = driver.opens_by() if driver != null else &""
	_open_progress = driver.open_progress() if _opens_by != &"" else 0.0
	_transitioning = driver != null and driver.is_transitioning()
	_lying = driver != null and driver.is_lying()
	_lent = driver.lent() if _telegraphing else &""


## The rows of its hooks, number by number (a copy of a list would be made anew every tick).
func _take_hooks(hooks: Hooks) -> void:
	if _hook_states.size() != Hooks.MOST:
		_hook_states.resize(Hooks.MOST)
		_hook_ages.resize(Hooks.MOST)
		_hook_at.resize(Hooks.MOST)
		_hook_high.resize(Hooks.MOST)
		_hook_who.resize(Hooks.MOST)
	for row in Hooks.MOST:
		_hook_states[row] = hooks.states[row]
		_hook_ages[row] = hooks.ages[row]
		_hook_at[row] = hooks.at[row]
		_hook_high[row] = hooks.high[row]
		_hook_who[row] = hooks.who[row]


## The staff part (`take_changed`), `shown` being the staff on show (`Caster.staff_of` its current).
func _take_staff(body: Actor, shown: StaffBase) -> void:
	var caster: Caster = body.caster
	_own_reach_at = body.staff_reach
	if caster != null:
		_staff_current = caster.current
		_staff = shown
		_hands_at = caster.staff_count
		_empty_at = caster.empty_hands
		_max_mana = shown.max_mana if caster.holds(_staff_current) else 0.0
		_reach = shown.tip if shown.tip > 0.0 else _own_reach_at
	else:
		_staff_current = 0
		_staff = null
		_hands_at = -1
		_empty_at = -1
		_max_mana = 0.0
		_reach = _own_reach_at


## The cold part (`take_changed`).
func _take_cold(body: Actor) -> void:
	if body.rod_fences != null:
		_fence_rod = body.rod_fences.rod
		_fence_stands = body.rod_fences.stands
	_size = body.size
	_spawn_style = body.spawn_style
	_hand_offset = body.hand_offset
	# The body's small answers written out, as the attached answers above are (`Actor.is_downed`,
	# `is_spawning`, `is_falling`, `is_down`, `is_dying`): no call a body a tick for what is a member.
	_downed = body._down
	_spawning = body.spawn_left > 0.0
	_falling = body.fall_left > 0.0
	_down = _downed or _falling or _spawning
	_dying = body._dying
	_spawn_share = body.spawn_share() if _spawning else 1.0
	_fall_share = body.fall_share() if _falling else 0.0
	var ground: Footprint = body.footprint
	if ground != null:
		_foot_radius = ground.radius
		_foot_solid = ground.solid
	else:
		_foot_radius = -1.0
		_foot_solid = false
	if _size != _shape_size:
		_take_shape()
	var held: Possession = body.possessed_by
	_possessed = held != null
	_empty = _empty_now()
	if held != null:
		_possess_left = held.left
		_possess_seconds = held.seconds
		_possess_bars = _bars_now()
		_possess_ramp = held.driver_ramp()
	else:
		_possess_left = 0.0
		_possess_seconds = 0.0
		_possess_bars = false
		_possess_ramp = ActorsScript.RAMP_ENEMY
	_phase = body.phases.current if body.phases != null else -1
	_stagger_kind = body.stagger_kind()
	_bursting = body.bursting
	_burst_sound = body.burst_sound() if body.bursting else &""
	_tied_to = body.tied_to
	_partner_fell_at = body.partner_fell_at
	_partner = body.partners[0] as Actor if not body.partners.is_empty() else null
	_halved = _is_halved(body)
	_parted = _is_parted(body)
	_circled = body.is_circled()
	_tied_element = body.tied_element
	_called_from = body.called_from
	if body.state_triggers != null:
		_state_id = body.state_triggers.state_id()
	if body.downed != null:
		_revive = body.downed.revive_progress()


## The row takes its body's shape (its hurt shape's reach and top, its footprint's box): set before
## the body is added and scaled by `Actor.set_size` alone, so `take` asks for it only when the
## size is not the one it was last taken at, and `retake_shape` as its id opens and after a
## snapshot restored.
func _take_shape() -> void:
	var body: Actor = _body
	_shape_size = body.size
	var hurt: Hurtbox = body.hurtbox
	_hurt_radius = hurt.outer_radius() if hurt != null else -1.0
	_hurt_top = -hurt.offset.y + _hurt_radius if hurt != null else -INF
	var ground: Footprint = body.footprint
	if ground != null:
		var box: Rect2 = ground.rect_at(Vector2.ZERO)
		_foot_half = box.size * 0.5
		_foot_offset = ground.offset
	else:
		_foot_half = Vector2.ZERO
		_foot_offset = Vector2.ZERO


## The shape is taken anew at the next `take` or hand-over (`take_changed`), whatever the size (see
## `_take_shape`).
func retake_shape() -> void:
	_shape_size = NAN
