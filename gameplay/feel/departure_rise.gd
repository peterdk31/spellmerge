class_name DepartureRise
extends RefCounted
## The departure's rise (hub awakening HA3, docs/milestones/hub-awakening.md, "The great rune
## circle"; the owner, 2026-12-03: "about 1 s of rise on screen"): while the party rises
## (`party_rising`, Flow's departure for a run in its Departure.RISE_TICKS, before the loading screen),
## each seat's wizard is drawn rising into the column of light: lifted, stretched up and thinned a
## step at a time (whole pixels, never a fade), motes of light thrown off it at each step. It holds
## its last step while the loading screen comes down (`run_departure_changed`) and gives each body its
## own look back as the departure ends, or at once when a rise is called off before the cover. A
## departure for the hub (a run's end) never rises, so draws nothing.
##
## It writes the body's `scale` (drawing only, as `FallLook` does; nothing in the simulation reads
## it, its size is `Actor.size`) and lifts its drawn parts (`SpawnMotion.shift_parts`, as `LeapLook`
## does: canvas items only, never a node's place). View only: the steps run on the view's clock (a
## tick's time a frame in the game, `Feel.fixed_view_delta`), the run's start waits only on the
## departure's ticks.

const ActorsScript := preload("res://core/actors/actors.gd")
const SpawnMotionScript := preload("res://gameplay/feel/spawn_motions/spawn_motion.gd")

const VIEW_ONLY: bool = true

## The steps of the rise, and how long each shows (s): all of them inside the departure's rise.
const STEPS: int = 8
const STEP_SECONDS: float = float(Departure.RISE_TICKS) / 60.0 / float(STEPS)
## A wizard's drawn width and height in world pixels, and what each step takes off its width, puts
## on its height and lifts it (whole pixels).
const WIDTH: float = 16.0
const HEIGHT: float = 24.0
const THINNER: float = 1.0
const TALLER: float = 2.0
const LIFT: float = 2.0
## The motes off a rising wizard: how many at each step, and their colour (the column's frost light).
const MOTES_A_STEP: int = 3
const MOTE_COLOUR: Color = Color(0.7686275, 0.9647059, 0.9490196, 1.0)

## The rise under way (drawn), and its clock; whether the loading screen is down over it.
var _rising: bool = false
var _covered: bool = false
var _clock: float = 0.0
## The step last drawn (-1: none), and the bodies drawn rising (by instance id).
var _step_drawn: int = -1
var _drawn: Dictionary[int, bool] = {}


## `party_rising`: the rise starts; called off before the loading screen, it ends at once.
func on_rising(rising: bool) -> void:
	if rising:
		_rising = true
		_covered = false
		_clock = 0.0
		_step_drawn = -1
	elif not _covered:
		_rising = false


## `run_departure_changed`: the loading screen comes down over the rise (held at its last step),
## and as the departure ends the bodies get their own look back.
func on_departure(departing: bool) -> void:
	_covered = departing
	if not departing:
		_rising = false


## The step of the rise `seconds` into it (1 at its start, STEPS at its height).
static func step_at(seconds: float) -> int:
	return clampi(floori(maxf(seconds, 0.0) / STEP_SECONDS) + 1, 1, STEPS)


## The scale a body of `size` is drawn at step `step` of its rise: its width and height moved by
## whole pixels.
static func scale_at(size: float, step: int) -> Vector2:
	var s: int = clampi(step, 0, STEPS)
	return Vector2((WIDTH - THINNER * s) / WIDTH, (HEIGHT + TALLER * s) / HEIGHT) * size


## How high a body is lifted at step `step` (whole pixels).
static func lift_at(step: int) -> float:
	return LIFT * float(clampi(step, 0, STEPS))


## Draw each seat's body as far through its rise as it is; put the bodies back when it is over.
## `throw` (optional: at, count) gives off motes at a step.
func step(actor_table: ActorsScript, real_delta: float, throw: Callable = Callable()) -> void:
	if not _rising:
		if not _drawn.is_empty():
			_put_back()
		return
	_clock += maxf(real_delta, 0.0)
	var now: int = step_at(_clock)
	var stepped: bool = now != _step_drawn
	_step_drawn = now
	var table: ActorsView = actor_table.view if actor_table != null else null
	if table == null:
		return
	for seat in ActorsScript.SEATS:
		var id: int = table.shown_of_seat(seat)
		var body := table.node_of(id) as Actor if id != ActorsScript.NONE else null
		if body == null or not body.is_inside_tree() or body.is_queued_for_deletion():
			continue
		_drawn[body.get_instance_id()] = true
		body.scale = scale_at(body.seen.size, now)
		# Its parts drawn up, in the body's own pixels (its scale counted), re-set each frame.
		SpawnMotionScript.shift_parts(body, Vector2(0.0, -lift_at(now) / maxf(absf(body.scale.y), 0.01)))
		if stepped and throw.is_valid():
			throw.call(body.global_position + body.body_offset + Vector2(0.0, -lift_at(now)), MOTES_A_STEP)


## Every body drawn rising has its own look back (those still there): its size, as `FallLook` puts
## one back, and its parts where they are.
func _put_back() -> void:
	for key: int in _drawn.keys():
		var body := instance_from_id(key) as Actor
		if body != null and is_instance_valid(body):
			body.scale = Vector2.ONE * body.seen.size
			SpawnMotionScript.shift_parts(body, Vector2.ZERO)
	_drawn.clear()
	_step_drawn = -1


## How many bodies it draws rising now (tests).
func drawn() -> int:
	return _drawn.size()


## True while a rise is under way (tests).
func is_rising() -> bool:
	return _rising
