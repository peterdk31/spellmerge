class_name SkyStrikes
extends Node2D
## The strikes a body calls down from the storm (`SkyCall`; docs/milestones/boss-lightning-rod.md, "The call"),
## each drawn as one big `StormStrike` in place of its card's own bolt: Feel hands it the thunderbolts of the
## frame before their look draws them (`take`), and it takes out those whose caster calls the storm.
##
## A strike on the caller comes down on its crown (the node of its look in the group CROWN) and stays on it as it moves; any other on what
## lies low there. Each is made while its caller still winds up (`prepare`), so nothing is made as it lands. The
## light it throws keeps to the room's floor and falls on each slab of that floor by itself, by the floor's own
## numbers (content/grounds), and what stands near throws its shadow.
##
## A cue may bring a strike down too, of no carrier and with no hit (`play_part`: the storm's own, as a phase of
## its caller begins), and a phase of a boss says how far the storm has torn open (`torn`, `PhaseLook.storm_torn`).
##
## View only.

const VIEW_ONLY: bool = true
const RoomHearingScript := preload("res://gameplay/feel/room_hearing.gd")
const CueContextScript := preload("res://gameplay/feel/cue_context.gd")
const CROWN: StringName = &"sky_crown"
## What every strike of the storm sounds like, over its card's own crack.
const STRUCK_CUE: StringName = &"sky_struck"
## The part of the caller's look that stands dark before a strike on it, and how dark.
const SHADE: StringName = &"sky_shade"
const SHADED := Color(0.10, 0.11, 0.2)
## Frames between two looks for a body that calls.
const LOOK_EVERY: int = 15
## A strike this near its caller's feet (px) is on the caller.
const ON_CALLER: float = 12.0
## The top of what lies low, over its place.
const LOW := Vector2(0.0, -10.0)
## How high a body stands in the light, for one of its half width.
const TALL: float = 3.0

## The rooms' templates by place (Feel's room hearing).
var pieces: RoomHearingScript = null
## Plays a cue by its id, for an actor, where, which way and how large (Feel's; unset: none is played).
var play_cue: Callable = Callable()
## The "Flashes" setting.
var flashes: bool = true

## One caller's strikes: what draws them, which bolt it shows (its id, -1 none), and how many it has shown.
class Caller extends RefCounted:
	var strike: StormStrike = StormStrike.new()
	var bolt: int = -1
	var shown: int = 0
	var ready: bool = false
	var on_it: bool = false
	var foot: Vector2 = Vector2.ZERO
	## The body it is, and its crown (null: it has none): an id is handed out again.
	var body: Actor = null
	var crown: Node2D = null
	var shade: CanvasItem = null

	## Whether its body is still there, under the id it had.
	func stands(as_id: Actor) -> bool:
		return is_instance_valid(body) and body == as_id


var _callers: Dictionary[int, Caller] = {}
var _ids: PackedInt32Array = PackedInt32Array()
var _frame: int = 0
## Whom a cue brings a strike down on at the next `take` (actor ids).
var _asked: PackedInt32Array = PackedInt32Array()
## How far the storm is torn, and the body whose phase says so (gone with its room: the storm is whole).
var _torn: float = 0.0
var _tearer: Actor = null
var _brightest: StormStrike = null


func _init() -> void:
	name = "SkyStrikes"


## Once a frame, `delta` real seconds on, before the thunderbolts' own look: the strikes of `view` that a body of
## `table` called down are drawn here and taken out of it.
func take(view: ThunderboltView, table: ActorsView, grid: RoomGrid, delta: float) -> void:
	if table == null:
		return
	_frame += 1
	if _frame % LOOK_EVERY == 1:
		_look(table)
	for id: int in _asked:
		var body: Actor = _body(table, id)
		if body != null:
			_strike(_caller_of(body), table.place_of(body), table, grid)
	_asked.clear()
	if _callers.is_empty():
		return
	if view != null:
		for r in range(view.bolts - 1, -1, -1):
			var caller: Caller = _callers.get(view.caster[r])
			if caller == null or not caller.stands(_body(table, view.caster[r])):
				continue
			if view.id[r] != caller.bolt:
				caller.bolt = view.id[r]
				_strike(caller, view.at[r], table, grid)
			view.drop(r)
	_brightest = null
	for id: int in _callers:
		var caller: Caller = _callers[id]
		if caller.strike.age >= StormStrike.SECONDS:
			continue
		if caller.on_it and caller.stands(_body(table, id)):
			caller.strike.follow(_crown(caller, caller.strike.tip()))
		caller.strike.step(delta)
		if is_instance_valid(caller.shade):
			caller.shade.modulate = Color.WHITE.lerp(SHADED, caller.strike.darkens() if caller.on_it else 0.0)
		if _brightest == null or caller.strike.light() > _brightest.light():
			_brightest = caller.strike


## How bright the brightest strike lights things now (0 to 1), and where it struck.
func light() -> float:
	return _brightest.light() if _brightest != null else 0.0


## How far the storm has torn open (0 to 1), as the phase of the boss that stands says.
func torn() -> float:
	return _torn if is_instance_valid(_tearer) else 0.0


## The player of a cue's `sky_strike` part (`CueBase.PART_TYPES`): the storm strikes its caster.
func play_part(_part: Dictionary, cue: CueContextScript) -> void:
	_asked.append(cue.caster)


func lit_at() -> Vector2:
	return _brightest.global_position if _brightest != null else Vector2.ZERO


## Who calls now: each gets its strike made. A caller that is gone is let go once its last strike is over.
func _look(table: ActorsView) -> void:
	for id: int in _callers.keys():
		if not _callers[id].stands(_body(table, id)) and _callers[id].strike.age >= StormStrike.SECONDS:
			_callers[id].strike.queue_free()
			_callers.erase(id)
	_torn = 0.0
	for n in table.open_ids(_ids):
		var body: Actor = _body(table, _ids[n])
		if body == null:
			continue
		if body.seen.has_phases and not body.seen.is_dying():
			var by: float = torn_by(body)
			if by > _torn:
				_torn = by
				_tearer = body
		# Made while it calls, and through a change of phase, which may bring one down (`play_part`).
		if body.seen.charges() < 0 or not (body.seen.strikes_at().is_finite() or body.seen.is_transitioning()):
			continue
		var caller: Caller = _caller_of(body)
		if not caller.ready and caller.stands(body):
			caller.ready = true
			caller.strike.prepare(_key(body.id, caller))


## How far `body`'s phases have torn the storm open: the latest that says so.
static func torn_by(body: Actor) -> float:
	var phases: Array[EnemyPhase] = body.data.phases if body.data != null else ([] as Array[EnemyPhase])
	for at in range(mini(body.seen.phase, phases.size() - 1), -1, -1):
		var look: PhaseLook = phases[at].look if phases[at] != null else null
		if look != null and look.storm_torn >= 0.0:
			return look.storm_torn
	return 0.0


## What draws the strikes of `body`, made at its first.
func _caller_of(body: Actor) -> Caller:
	var caller: Caller = _callers.get(body.id)
	if caller != null and not caller.stands(body):
		# Its id was another's, whose last strike may still be on.
		caller.strike.queue_free()
		caller = null
	if caller == null:
		caller = Caller.new()
		caller.body = body
		caller.crown = _part_of(body, CROWN) as Node2D
		caller.shade = _part_of(body, SHADE)
		_callers[body.id] = caller
		add_child(caller.strike)
	return caller


## The node of `body`'s look in `group` (null: none).
static func _part_of(body: Actor, group: StringName) -> CanvasItem:
	for node: Node in body.find_children("*", "CanvasItem", true, false):
		if node.is_in_group(group):
			return node as CanvasItem
	return null


static func _key(id: int, caller: Caller) -> int:
	return id * 1009 + caller.shown


func _strike(caller: Caller, at: Vector2, table: ActorsView, grid: RoomGrid) -> void:
	caller.foot = at
	var body: Actor = caller.body
	caller.on_it = table.place_of(body).distance_to(at) <= ON_CALLER
	caller.strike.flashes = flashes
	_lay(caller.strike, at, grid)
	caller.strike.strike(at, _crown(caller, LOW) if caller.on_it else LOW, _key(body.id, caller), _standing(at, body, table))
	caller.shown += 1
	caller.ready = false
	if play_cue.is_valid():
		play_cue.call(STRUCK_CUE, body.id, at, Vector2.ZERO, 0.0)


## The caller's crown from where the strike landed, `other` when it has none.
static func _crown(caller: Caller, other: Vector2) -> Vector2:
	return caller.crown.global_position - caller.foot if is_instance_valid(caller.crown) else other


## Whoever stands in the light at `at` but `but`, nearest or not: each its foot, half its width and its height.
func _standing(at: Vector2, but: Actor, table: ActorsView) -> PackedVector4Array:
	var found := PackedVector4Array()
	for n in table.open_ids(_ids):
		var body: Actor = _body(table, _ids[n])
		if body == null or body == but or found.size() >= StormStrike.MOST_STANDING:
			continue
		var foot: Vector2 = table.place_of(body)
		var far: float = foot.distance_to(at)
		if far > ON_CALLER and far < StormStrike.REACH:
			var half: float = body.seen.foot_radius()
			if half > 0.0:
				found.append(Vector4(foot.x, foot.y, half, half * TALL))
	return found


## The floor `strike` at `at` lights: its room's, inside its walls, and its slabs.
func _lay(strike: StormStrike, at: Vector2, grid: RoomGrid) -> void:
	var place: int = grid.place_at(at) if grid != null and grid.places() > 0 else RoomGrid.NO_PLACE
	var room: RoomBase = pieces.room_of(place) if pieces != null and place != RoomGrid.NO_PLACE else null
	if room == null or room.ground_shape == null or not (room.ground_shape.data is Dictionary):
		strike.lies_on(Rect2())
		return
	var shape: Dictionary = room.ground_shape.data
	var rect: Rect2 = grid.place_rect(place)
	var inset: Variant = (shape.get("frame", {}) as Dictionary).get("inset", 0.0)
	var from: Vector2 = rect.position
	if inset is float or inset is int:
		rect = rect.grow(-float(inset))
	if room.weather != null and room.weather.slate.x > 0.0:
		strike.lies_on(rect, room.weather.slate, from)
		return
	var slabs: Dictionary = _slabs(StringName(shape.get("ground", "")))
	var wide: float = float(slabs.get("size", 0.0))
	strike.lies_on(rect, Vector2(wide, wide * float(slabs.get("squash", 1.0))), from)


func _slabs(ground: StringName) -> Dictionary:
	var registry: Node = get_node_or_null(^"/root/Registry")
	if registry == null or ground == &"":
		return {}
	return (registry.call(&"get_data", &"grounds", ground, "ground.json") as Dictionary).get("slabs", {})


static func _body(table: ActorsView, id: int) -> Actor:
	return table.node_of(id) as Actor
