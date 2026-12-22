class_name FadeAway
extends ActorComponent
## Fading out and in again elsewhere (graveyard GY13), by the numbers of a `FadeMove`: the actor adds
## this component itself when its data has such a move (`EnemyBase.fades`), as a boss's `Phases`. Its
## AI starts it (`start`, asked between two casts); from there the body runs it to its end by itself,
## whoever drives it.
##
##     OUT   it stands where it is and fades. It casts nothing, and is still hit and touched as ever.
##           The beams it holds end as it starts (`Spells.let_go`): none burns on from a body that is
##           no longer all there. Its time runs at the body's pace (`Combat.own_pace`): a chill stretches it, a freeze or a
##           daze holds it. A phase that begins, or the body going down, calls it off (`cancel`).
##     GONE  its place is picked and it is put there at once, out of everyone's reach
##           (`Actor.is_gone`): nothing hits, touches, homes on or targets it and it touches nothing,
##           as a body in the air (`Actor.is_out_of_reach`), and what is on it (its statuses, its
##           stagger) stands still. What it held (an orbit, a swing) ended quietly as it went.
##           A glow shows where it stands.
##     IN    it is back: hit and touched from the first step, standing and casting nothing until whole.
##     then  it walks, and casts nothing for `FadeMove.quiet_seconds` more.
##
## **Where** (`_find_place`): somewhere else in the room it is in, at least `FadeMove.clearance` from
## every wizard, where its body can stand (no wall, no hole, no void, and no ground of a prop's unless
## it hovers). The spots are the room's squares of SPOT pixels, looked at in an order one roll of the
## run's chance picks, each once: so if any is free it is found. With none it does not start (and asks
## again RETRY seconds later); when the last went while it faded out, it comes back where it was.
##
## All of it is state but nothing here is drawn: the views read `shown` and `glow` through the body's
## view row (`BodyView.fade_shown`, `fade_glow`).

enum Stage { NONE, OUT, GONE, IN }

## The chance its places are picked by (core/sim/README.md, "Chance"), keyed by its actor key.
const PLACE_PURPOSE: StringName = &"fade_place"
## The side of the squares its room is looked at in, pixels.
const SPOT: float = 16.0
## A place nearer than this to where it stands is not elsewhere.
const LEAST_WAY: float = 64.0
## Seconds until it asks again when no place was free.
const RETRY: float = 1.0

var stage: Stage = Stage.NONE
## The move under way or last made, its stage's seconds left, and the seconds in which it still casts
## nothing after it.
var move: FadeMove = null
var left: float = 0.0
var quiet_left: float = 0.0
## Seconds since the last one ended (or since the body came into play); set back when no place was
## free, so it is RETRY seconds short (below 0 for a move made more often).
var rested: float = 0.0
## True while it comes back from one that was called off: no quiet follows it.
var called_off: bool = false
## Its rolls of PLACE_PURPOSE so far.
var rolls: int = 0


## True when it could start `asked` now, a place for it aside. Not while a card moves it, nor while it
## glides where it is led (an add circling its caller).
func ready_for(asked: FadeMove) -> bool:
	if asked == null or stage != Stage.NONE or rested < asked.every or quiet_left > 0.0:
		return false
	return not actor.is_down() and not actor.is_dying() and not actor.is_out_of_reach() and not (actor.mover != null and (actor.mover.is_moving() or actor.mover.gliding))


## Start `asked`: returns false, with nothing changed but the wait, when it may not or no place is free.
func start(asked: FadeMove) -> bool:
	if not ready_for(asked):
		return false
	if not _find_place(asked).is_finite():
		rested = asked.every - RETRY
		return false
	move = asked
	_enter(Stage.OUT, asked.out_seconds)
	_let_go()
	return true


## Call off one that has not gone yet: the body stays, and shows again from as far as it had faded (so
## it never comes back in one jump), with no quiet after. One that is gone or coming back runs to its end.
func cancel() -> void:
	if stage != Stage.OUT:
		return
	var lost: float = 1.0 - shown()
	called_off = true
	_enter(Stage.IN, move.in_seconds * lost)


## The body was placed anew (`Actor.placed`): whatever was under way is over.
func drop() -> void:
	if stage == Stage.NONE:
		return
	var was_gone: bool = is_gone()
	called_off = true
	_end()
	if was_gone:
		actor.air_changed()


## True while the body is nowhere: from when it is faded out until it starts to fade in.
func is_gone() -> bool:
	return stage == Stage.GONE


## True from its start until it is whole again.
func is_fading() -> bool:
	return stage != Stage.NONE


## True while the body may cast nothing: all through a fade, and its quiet after.
func holds_casts() -> bool:
	return stage != Stage.NONE or quiet_left > 0.0


## One step of `delta` seconds: its clocks, and the intent of whoever drives the body while it fades.
func step(delta: float) -> void:
	if stage == Stage.NONE:
		rested += delta
		quiet_left = maxf(quiet_left - delta, 0.0)
		return
	if stage == Stage.OUT and actor.is_down():
		cancel()
		return
	actor.intent.clear()
	if stage == Stage.OUT:
		# A cast that was still winding up may let one out.
		_let_go()
	var pace: float = 1.0
	if stage == Stage.OUT and actor.combat != null:
		pace = 0.0 if actor.combat.own_dazed(actor, actor.id) else actor.combat.own_pace(actor, actor.id)
	left -= delta * pace
	if left > 0.0:
		return
	match stage:
		Stage.OUT:
			_go()
		Stage.GONE:
			_come_back()
		Stage.IN:
			_end()


## How much of the body shows, 0 (gone) to 1 (whole). For looks.
func shown() -> float:
	match stage:
		Stage.OUT:
			return clampf(left / maxf(move.out_seconds, 0.001), 0.0, 1.0)
		Stage.GONE:
			return 0.0
		Stage.IN:
			return clampf(1.0 - left / maxf(move.in_seconds, 0.001), 0.0, 1.0)
	return 1.0


## How far the glow where it will appear has come, 0 to 1 (0 while there is none). For looks.
func glow() -> float:
	return clampf(1.0 - left / maxf(move.glow_seconds, 0.001), 0.0, 1.0) if stage == Stage.GONE else 0.0


## The body's beams end.
func _let_go() -> void:
	if actor.spells != null:
		actor.spells.let_go(actor.id)


func _enter(next: Stage, seconds: float) -> void:
	stage = next
	left = seconds


func _end() -> void:
	stage = Stage.NONE
	left = 0.0
	rested = 0.0
	quiet_left = 0.0 if called_off else move.quiet_seconds
	called_off = false


## Faded out: out of reach first, then put at its new place, or left where it is when none is free.
func _go() -> void:
	_enter(Stage.GONE, move.glow_seconds)
	actor.air_changed()
	var to: Vector2 = _find_place(move)
	if to.is_finite():
		actor.set_place(to)


## The glow has stood its time: it is there. A wall laid on the spot meanwhile (a Wall card's) sends it
## to the nearest clear floor.
func _come_back() -> void:
	if actor.projectiles != null:
		var grid: RoomGrid = actor.projectiles.grid()
		if grid.circle_blocked(actor.place(), actor.wall_radius(), true, false, actor.hovers()):
			actor.set_place(grid.nearest_ground(actor.place(), actor.wall_radius(), actor.hovers()))
	_enter(Stage.IN, move.in_seconds)
	actor.air_changed()


## A place for `asked` (the class doc), or Vector2.INF when none is free.
func _find_place(asked: FadeMove) -> Vector2:
	if actor.projectiles == null:
		return Vector2.INF
	var grid: RoomGrid = actor.projectiles.grid()
	var from: Vector2 = actor.place()
	var area: Rect2 = actor.projectiles.bounds()
	var place: int = grid.place_at(from) if grid.places() > 0 else RoomGrid.NO_PLACE
	if grid.places() > 0:
		if place == RoomGrid.NO_PLACE:
			# On a doorway between two rooms: it waits until it is in one.
			return Vector2.INF
		area = grid.place_rect(place)
	var columns: int = floori(area.size.x / SPOT)
	var spots: int = columns * floori(area.size.y / SPOT)
	if spots <= 0:
		return Vector2.INF
	var game: Sim = actor.sim if actor.sim != null else Sim.found(actor)
	var at: int = game.chance_int(PLACE_PURPOSE, actor.actors.key_of(actor.id) if actor.actors != null else 0, rolls, spots)
	rolls += 1
	# A step with no factor in common with the count goes through every spot once.
	var stride: int = _stride(spots)
	for n in spots:
		var spot: Vector2 = area.position + (Vector2(at % columns, at / columns) + Vector2(0.5, 0.5)) * SPOT
		at = (at + stride) % spots
		if spot.distance_squared_to(from) < LEAST_WAY * LEAST_WAY or not _clear_of_wizards(spot, asked.clearance):
			continue
		if grid.circle_blocked(spot, actor.wall_radius(), true, false, actor.hovers()):
			continue
		if place != RoomGrid.NO_PLACE and grid.place_at(spot) != place:
			continue
		return spot
	return Vector2.INF


## The first number from a golden share of `count` on that shares no factor with it.
static func _stride(count: int) -> int:
	var stride: int = maxi(count * 5 / 8, 1)
	while _shared_factor(stride, count) != 1:
		stride += 1
	return stride


static func _shared_factor(a: int, b: int) -> int:
	while b != 0:
		var rest: int = a % b
		a = b
		b = rest
	return a


## True when `spot` is at least `clearance` from every seat's wizard, standing or downed, and from the
## body it drives.
func _clear_of_wizards(spot: Vector2, clearance: float) -> bool:
	if actor.actors == null:
		return true
	for seat in Actor.ActorsScript.SEATS:
		if _is_near(actor.actors.home_of_seat(seat), spot, clearance) or _is_near(actor.actors.actor_of_seat(seat), spot, clearance):
			return false
	return true


## True when the body `id` (another than this one) stands nearer than `clearance` to `spot`.
func _is_near(id: int, spot: Vector2, clearance: float) -> bool:
	return id != Actor.ActorsScript.NONE and id != actor.id and spot.distance_squared_to(actor.actors.places[id]) < clearance * clearance
