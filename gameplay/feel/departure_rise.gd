class_name DepartureRise
extends RefCounted
## The departure's rise (hub awakening HA3, docs/milestones/hub-awakening.md, "The great rune
## circle"): as the party departs for a run from the lit circle (`run_departure_changed` while the
## stone's count says lit, `start_stone_changed`), each seat's wizard is drawn rising into the column
## of light, stretched up and thinned a step at a time (whole pixels of its art, never a fade), a mote
## of light thrown off it at each step, until the loading screen is down (a departure is
## Departure.TICKS, a fifth of a second). A departure for the hub (a run's end) has no circle lit and
## draws nothing.
##
## It writes the body's `scale` (drawing only, as `FallLook` does; nothing in the simulation reads
## it, its size is `Actor.size`) and puts it back as the departure ends or is called off. View only:
## the rise runs on the frame's real time, and a body made again (a snapshot, the next world) is
## simply drawn as it is.

const ActorsScript := preload("res://core/actors/actors.gd")

const VIEW_ONLY: bool = true

## The steps of the rise, and how long each shows (s): all of them inside a departure.
const STEPS: int = 5
const STEP_SECONDS: float = 0.035
## A wizard's drawn width and height in world pixels, and what each step takes off its width and
## puts on its height (whole pixels: two narrower, three taller a step).
const WIDTH: float = 16.0
const HEIGHT: float = 24.0
const THINNER: float = 2.0
const TALLER: float = 3.0
## The motes off a rising wizard: how many at each step, and their colour (the column's frost light).
const MOTES_A_STEP: int = 3
const MOTE_COLOUR: Color = Color(0.7686275, 0.9647059, 0.9490196, 1.0)

## The circle's last count said lit (everyone in), and the rise under way with its clock.
var _lit: bool = false
var _rising: bool = false
var _clock: float = 0.0
## The step last drawn (-1: none), and the bodies drawn rising (by instance id).
var _step_drawn: int = -1
var _drawn: Dictionary[int, bool] = {}


## `start_stone_changed`: whether everyone stands in the lit circle.
func on_stone(_standing: int, _wizards: int, lit: bool) -> void:
	_lit = lit


## `run_departure_changed`: a departure from the lit circle starts the rise; its end puts the bodies
## back. The count's lit is spent as the departure starts: the hub is not counted in a run, so a
## run's end (a departure for the hub) finds it false and draws nothing.
func on_departure(departing: bool) -> void:
	if departing and _lit:
		_rising = true
		_clock = 0.0
		_step_drawn = -1
	elif not departing:
		_rising = false
	_lit = false


## The step of the rise `seconds` into it (0 at its start, STEPS at its height).
static func step_at(seconds: float) -> int:
	return clampi(floori(seconds / STEP_SECONDS) + 1, 0, STEPS) if seconds >= 0.0 else 0


## The scale a body of `size` is drawn at step `step` of its rise: its width and height moved by
## whole pixels of its art.
static func scale_at(size: float, step: int) -> Vector2:
	var s: int = clampi(step, 0, STEPS)
	return Vector2((WIDTH - THINNER * s) / WIDTH, (HEIGHT + TALLER * s) / HEIGHT) * size


## Draw each seat's body as far through its rise as the departure is; put the bodies back when it is
## over. `throw` (optional: at, count) gives off motes at a step.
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
		var key: int = body.get_instance_id()
		_drawn[key] = true
		body.scale = scale_at(body.seen.size, now)
		if stepped and throw.is_valid():
			throw.call(body.global_position + body.body_offset, MOTES_A_STEP)


## Every body drawn rising has its own scale back (those still there): its size, as `FallLook` puts
## one back, never a scale another look had written as the rise began.
func _put_back() -> void:
	for key: int in _drawn.keys():
		var body := instance_from_id(key) as Actor
		if body != null and is_instance_valid(body):
			body.scale = Vector2.ONE * body.seen.size
	_drawn.clear()
	_step_drawn = -1


## How many bodies it draws rising now (tests).
func drawn() -> int:
	return _drawn.size()


## True while a rise is under way (tests).
func is_rising() -> bool:
	return _rising
