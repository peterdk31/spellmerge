class_name Snuffing
extends ActorComponent
## A body that puts lights out with its cap (`AttackPlan.snuffs`, `LightSnuff`). The actor adds it itself for a body whose
## attacks do (`AIProfile.snuffs_any`).
##
##     LOWERS   its cap is off and comes down over the light. Called off now, the light burns on.
##     COVERS   the cap is down: the light is out (`prop_state_requested`, the state the element's own row names), and the
##              body is open meanwhile (`Combat.open_guard`). Lit again under the cap, it is out again as that is lifted.
##     RAISES   the cap goes back.
##
## A daze, a phase, another driver, a shove that carries it off or the light gone out by itself has the cap go back from
## where it is. Its brain asks `is_busy`. How it is drawn is its body's (`BodyPose.snuff_stage`, by `BodyView`).

enum Stage { NONE, LOWERS, COVERS, RAISES }

const ActorsScript := preload("res://core/actors/actors.gd")
## Farther from its place beside the light than this (px) it has been carried off (more than `AIStation.BESIDE`, from
## which it may start).
const STRAYS: float = 72.0
## How far before a light's foot the light it lost comes out (px).
const BEFORE_IT: float = 14.0

## Scratch: an element as a list, and the ids of a room.
const DERIVED: Array[StringName] = [&"_elements", &"_ids"]

static var _ids: PackedInt32Array = PackedInt32Array()
static var _elements: Array[StringName] = [&""]

var stage: Stage = Stage.NONE
var snuff: LightSnuff = null
## Seconds into its stage.
var age: float = 0.0
## The light it is at (an actor id), where that stands and where its flame is.
var light: int = ActorsScript.NONE
var at: Vector2 = Vector2.ZERO
var flame: Vector2 = Vector2.ZERO
## How long its cap stays down over this one (`LightSnuff.cover_seconds`, `alone_adds`).
var stays: float = 0.0
## How many it has put out so far, and the last of them, the latest at the end (`LightSnuff.leaves`).
var put_out: int = 0
var been: PackedInt32Array = PackedInt32Array()
## Its whole room has been dark since it last went to put one out (`LightSnuff.rekindled`).
var darkened: bool = false


func at_rest() -> bool:
	return stage == Stage.NONE and snuff == null


## Its cap comes off for `target`, by `asked`; but one it could not get near stays on, and that light waits its turn as
## one it has been to does.
func begin(asked: LightSnuff, target: Actor) -> void:
	snuff = asked
	light = target.id
	at = target.place()
	flame = at + target.prop.look_of(target.state_triggers.state_id()).light_at
	if _is_carried_off():
		_note_been()
		return
	darkened = false
	_enter(Stage.LOWERS)
	_tell(snuff.lower_cue, actor.place())


## Whether its cap is off its head.
func is_busy() -> bool:
	return stage != Stage.NONE


## Called off: the cap goes back, from wherever it is.
func cancel() -> void:
	if stage != Stage.LOWERS and stage != Stage.COVERS:
		return
	if stage == Stage.COVERS:
		_bare(0.0)
	_enter(Stage.RAISES)


func step(delta: float) -> void:
	darkened = darkened or RoomLights.count(actor, 1) == 0
	if stage == Stage.NONE:
		return
	if (actor.combat != null and actor.combat.own_dazed(actor, actor.id)) or _is_carried_off():
		cancel()
	# (At its body's own pace: a chill stretches it, a freeze holds the cap where it is; a daze lets it go home.)
	var goes: bool = actor.combat == null or (stage == Stage.RAISES and actor.combat.own_dazed(actor, actor.id))
	age += delta * (1.0 if goes else actor.combat.own_pace(actor, actor.id))
	match stage:
		Stage.LOWERS:
			if not _shines():
				cancel()
			elif age >= snuff.lower_seconds:
				_enter(Stage.COVERS)
				_put_out()
				put_out += 1
				_note_been()
				stays = snuff.cover_seconds + (snuff.alone_adds if _is_one_alone() else 0.0)
				_bare(stays)
				_tell(snuff.cover_cue, flame)
		Stage.COVERS:
			# (As long as its cap is down, however slowly its time goes.)
			_bare(stays - age + delta)
			if age >= stays:
				if _shines():
					_put_out()
				_bare(0.0)
				_enter(Stage.RAISES)
				_tell(snuff.raise_cue, flame)
		Stage.RAISES:
			if age >= snuff.raise_seconds:
				_enter(Stage.NONE)


## Whether staff number `number` of its attack (`AttackPlan.snuffs`), which winds up for `wind_up` seconds, is held now:
## the first so that it begins as the cap is down and until it is lifted, the second so that it leaves as it is.
func holds(number: int, wind_up: float) -> bool:
	match stage:
		Stage.LOWERS:
			return number == 0 and snuff.lower_seconds - age <= wind_up
		Stage.COVERS:
			return number == 0 or stays - age <= wind_up
	return false


## Where its attack's staffs cast from: just before the light's foot, so the light itself is not in their way.
func casts_from() -> Vector2:
	return at + Vector2(0.0, BEFORE_IT)


## How far through its stage it is, 0 to 1. For looks.
func share() -> float:
	match stage:
		Stage.LOWERS:
			return clampf(age / snuff.lower_seconds, 0.0, 1.0)
		Stage.COVERS:
			return clampf(age / stays, 0.0, 1.0)
		Stage.RAISES:
			return clampf(age / snuff.raise_seconds, 0.0, 1.0)
	return 0.0


## The light `asked` has `body` put out next (null: none it could stand at): the one whose place beside it is nearest,
## which stays the nearest as it walks there (by the lights themselves two would take it from each other half way). One
## of the last it put out (`LightSnuff.leaves`), lit again since, only when no other shines; none while too few shine
## again after a dark (`LightSnuff.rekindled`).
static func next(body: Actor, asked: LightSnuff) -> Actor:
	var found: Actor = null
	if body.actors == null or (body.snuffing != null and body.snuffing.darkened and RoomLights.count(body, asked.rekindled) < asked.rekindled):
		return found
	var elements: Array[StringName] = _list(asked.element)
	var best: float = INF
	var again: bool = true
	for n in body.actors.open_ids(_ids):
		if not RoomLights.shines(body, _ids[n], elements):
			continue
		var was_there: bool = body.snuffing != null and body.snuffing.been.has(_ids[n])
		if was_there and not again:
			continue
		var light := body.actors.node_of(_ids[n]) as Actor
		var off: Vector2 = light.place() - body.place()
		# (The nearer side's place at the best: no need to ask the floor about one farther off.)
		if again == was_there and Vector2(absf(off.x) - asked.beside.x, off.y + asked.beside.y).length_squared() >= best:
			continue
		var there: float = spot(body, asked, light).distance_squared_to(body.place())
		if there < best or (again and not was_there and is_finite(there)):
			best = there
			found = light
			again = was_there
	return found


## Where `asked` has `actor` stand to put out the light `target`: on the side of it that is nearer, or the other one if
## nobody could stand there (Vector2.INF: neither).
static func spot(body: Actor, asked: LightSnuff, target: Actor) -> Vector2:
	var from: Vector2 = target.place()
	var side: float = -1.0 if body.place().x < from.x else 1.0
	for way: float in [side, -side]:
		var here: Vector2 = from + Vector2(way * asked.beside.x, asked.beside.y)
		if body.projectiles == null or not (body.projectiles.grid().circle_blocked(here, body.wall_radius(), true, false, body.hovers_on()) or body.would_fall_at(here, 0.0)):
			return here
	return Vector2.INF


func _note_been() -> void:
	var before: int = been.find(light)
	if before >= 0:
		been.remove_at(before)
	been.append(light)
	while been.size() > snuff.leaves:
		been.remove_at(0)


## Bare for `seconds` more: each hit counts for more (0: it is shut).
func _bare(seconds: float) -> void:
	if actor.combat != null:
		actor.combat.open_guard(actor.id, maxf(seconds, 0.0), snuff.takes)


## Whether one player plays, and no more.
func _is_one_alone() -> bool:
	var playing: int = 0
	for seat in ActorsScript.SEATS:
		playing += 1 if actor.actors.actor_of_seat(seat) != ActorsScript.NONE else 0
	return playing == 1


func _is_carried_off() -> bool:
	var off: Vector2 = actor.place() - at
	return Vector2(absf(off.x) - snuff.beside.x, off.y - snuff.beside.y).length_squared() > STRAYS * STRAYS


func _shines() -> bool:
	return RoomLights.shines(actor, light, _list(snuff.element))


func _put_out() -> void:
	var body := actor.actors.node_of(light) as Actor
	if body != null and body.prop != null and body.state_triggers != null and actor.events != null:
		var then: StringName = body.prop.put_out_state(body.state_triggers.current(), _list(snuff.element))
		if then != &"":
			actor.events.prop_state_requested.emit(light, then)


## `element` as a list, until it is asked for another.
static func _list(element: StringName) -> Array[StringName]:
	_elements[0] = element
	return _elements


func _enter(next: Stage) -> void:
	stage = next
	age = 0.0


func _tell(cue: StringName, where: Vector2) -> void:
	if cue != &"" and actor.events != null:
		actor.events.cue_shown.emit(actor.id, cue, where, Vector2.UP, 0.0, Color.WHITE, 0)
