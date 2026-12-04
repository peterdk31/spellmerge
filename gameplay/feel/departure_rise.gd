class_name DepartureRise
extends Node2D
## The departure's beams of light (the owner, 2026-12-04, replacing hub awakening HA3's rise into the
## rune circle's column; docs/milestones/hub-awakening.md, "The departure"): while the party departs
## for a run (`party_rising`, Flow's departure in its Departure.RISE_TICKS), each seat's wizard turns
## into a narrow vertical shaft of light and shoots up off the top of the view, leaving motes, as the
## HUD's darkening closes in to black (hud/panels/loading/departure_dark.gd).
##
## **Smooth** (docs/STYLE.md): it plays LOOKS, each LOOK_FRAMES frames (at least 3), each ending where
## the next begins: the body thins and stretches up (its `scale`, by whole pixels) while a shaft of
## light grows over it from a line until the shaft covers it (COVERED_LOOK on; the hidden body is
## tucked up inside it, `tuck_of`), then the shaft narrows and stretches up; then it shoots up, a whole pixel lift a frame that grows each frame (SHOOT_PULL),
## the thinned body lifted with it behind it (`SpawnMotion.shift_parts`: canvas items only, never a
## node's place), until both are off the top of the view (MAX_LIFT). Whole pixels, never a fade.
##
## It goes on under the HUD's cover (`run_departure_changed`), held at its last look once over, and
## gives each body its own look back as the departure ends, or at once when a rise is called off
## before the cover. A departure for the hub (a run's end) never rises, so draws nothing.
##
## A child of Feel, top level (world space), over the bodies as `TeleportLooks` is. It writes the
## body's `scale` (drawing only, as `FallLook` does; nothing in the simulation reads it, its size is
## `Actor.size`) and its parts' canvas items. View only: it runs on the view's clock (a tick's time a
## frame in the game, `Feel.fixed_view_delta`), and the run's start waits only on the departure's ticks.

const ActorsScript := preload("res://core/actors/actors.gd")
const SpawnMotionScript := preload("res://gameplay/feel/spawn_motions/spawn_motion.gd")

const VIEW_ONLY: bool = true

## Over the bodies, under the unseen dark (as `TeleportLooks`).
const Z: int = 19
## Its frames' rate: the view's (a tick's time a frame).
const FPS: float = 60.0
## A wizard's drawn width and height in world pixels at its size 1 (its art, 2x detail: twice these
## in art pixels).
const WIDTH: float = 16.0
const HEIGHT: float = 24.0
## An art pixel in world pixels (2x detail: docs/STYLE.md, "The picture and the art's detail").
const ART: float = 0.5
## Its looks before it shoots, each shown LOOK_FRAMES frames, in art pixels: the body's drawn width
## and height, and the shaft's width and height (its foot on the feet). The shaft grows over the body
## from a line, covers it from COVERED_LOOK on, then narrows and stretches up.
const LOOK_FRAMES: int = 3
const LOOKS: Array[Vector4i] = [
	Vector4i(32, 48, 2, 48),
	Vector4i(28, 52, 4, 52),
	Vector4i(24, 56, 8, 56),
	Vector4i(20, 60, 12, 60),
	Vector4i(16, 64, 16, 64),
	Vector4i(12, 68, 14, 88),
	Vector4i(8, 72, 12, 120),
	Vector4i(6, 76, 10, 160),
	Vector4i(4, 80, 8, 208),
]
const COVERED_LOOK: int = 4
## How far the shaft reaches below the feet (world pixels): over a wizard's art under its feet (its
## staff's foot, TIP_BELOW at its size 1), which the body's parts are lifted to keep as it stretches.
const FOOT_BELOW: float = 4.0
const TIP_BELOW: float = 3.0
## The shoot: its lift (world pixels) `f` frames in is SHOOT_PULL * f * f, rounded, up to MAX_LIFT
## (past the top of any view: the picture is 360 world pixels tall, the shaft 104). Motes are left
## along its trail every LOOK_FRAMES frames while it is lower than TRAIL_REACH.
const SHOOT_PULL: float = 0.8
const MAX_LIFT: float = 720.0
const TRAIL_REACH: float = 360.0
## The motes off a wizard: how many at each look and each trail drop, and their colour (frost light).
const MOTES_A_STEP: int = 3
const MOTE_COLOUR: Color = Color(0.7686275, 0.9647059, 0.9490196, 1.0)
## The shaft's edge (frost base) and its white-hot heart (Bone light).
const EDGE_COLOUR: Color = Color(0.30980393, 0.8392157, 0.8627451, 1.0)
const HEART_COLOUR: Color = Palette.WHITE_HOT
const SEATS: int = 4

## The rise under way (drawn), and its clock; whether the HUD's cover is over it.
var _rising: bool = false
var _covered: bool = false
var _clock: float = 0.0
## The frame last drawn (-1: none), and the bodies drawn (by instance id).
var _frame_drawn: int = -1
var _drawn: Dictionary[int, bool] = {}
## By seat: where its shaft's foot stands (world pixels) and whether it is drawn.
var _feet: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _shown: PackedByteArray = PackedByteArray([0, 0, 0, 0])


func _ready() -> void:
	top_level = true
	z_index = Z


## `party_rising`: the beams start; called off before the cover, they end at once.
func on_rising(rising: bool) -> void:
	if rising:
		_rising = true
		_covered = false
		_clock = 0.0
		_frame_drawn = -1
	elif not _covered:
		_rising = false


## `run_departure_changed`: the HUD's cover is over the beams (they go on, held once over), and as
## the departure ends the bodies get their own look back.
func on_departure(departing: bool) -> void:
	_covered = departing
	if not departing:
		_rising = false


## The frame of the beams `seconds` into them (0 at their start).
static func frame_at(seconds: float) -> int:
	return floori(maxf(seconds, 0.0) * FPS + 0.0001)


## The look at frame `frame` (the last of LOOKS once it shoots).
static func look_of(frame: int) -> Vector4i:
	return LOOKS[clampi(frame / LOOK_FRAMES, 0, LOOKS.size() - 1)]


## Frames before it shoots.
static func shoot_from() -> int:
	return LOOKS.size() * LOOK_FRAMES


## How high the shaft (and the body behind it) is lifted at frame `frame`, in whole world pixels.
static func lift_at(frame: int) -> float:
	var f: int = frame - shoot_from()
	if f <= 0:
		return 0.0
	return minf(roundf(SHOOT_PULL * float(f * f)), MAX_LIFT)


## Frames until it is past the top of any view (MAX_LIFT reached).
static func frames_to_leave() -> int:
	var frame: int = shoot_from()
	while lift_at(frame) < MAX_LIFT:
		frame += 1
	return frame


## The scale a body of `size` is drawn at in look `look` (its width and height in whole art pixels).
static func scale_of(size: float, look: Vector4i) -> Vector2:
	return Vector2(float(look.x) * ART / WIDTH, float(look.y) * ART / HEIGHT) * size


## The shaft's rect at `feet` in look `look` lifted by `lift` (world pixels), by whole art pixels:
## its foot FOOT_BELOW under the feet, its height the look's over them.
static func shaft_rect(feet: Vector2, look: Vector4i, lift: float) -> Rect2:
	var foot := Vector2(roundf(feet.x / ART) * ART, roundf(feet.y / ART) * ART - lift + FOOT_BELOW)
	var size := Vector2(look.z, look.w) * ART + Vector2(0.0, FOOT_BELOW)
	return Rect2(foot.x - float(look.z / 2) * ART, foot.y - size.y, size.x, size.y)


## How far a body drawn at `stretch` (its height's scale over its size) in look `look` is lifted
## inside its shaft (world pixels): by what its stretch adds under its feet, and once the shaft
## covers it, to the middle of the shaft's room above it, so nothing of it shows past the shaft.
static func tuck_of(look: Vector4i, stretch: float) -> float:
	var under: float = TIP_BELOW * maxf(stretch - 1.0, 0.0)
	if look.z < look.x:
		return under
	return under + maxf(float(look.w - look.y) * ART * 0.5, 0.0)


## Draw each seat's body as far through its beam as it is; put the bodies back when it is over.
## `throw` (optional: at, count) leaves motes.
func step(actor_table: ActorsScript, real_delta: float, throw: Callable = Callable()) -> void:
	if not _rising:
		if not _drawn.is_empty() or _any_shown():
			_put_back()
		return
	_clock += maxf(real_delta, 0.0)
	var now: int = frame_at(_clock)
	var last: int = _frame_drawn
	_frame_drawn = now
	var table: ActorsView = actor_table.view if actor_table != null else null
	if table == null:
		_shown.fill(0)
		queue_redraw()
		return
	var look: Vector4i = look_of(now)
	var lift: float = lift_at(now)
	for seat in SEATS:
		_shown[seat] = 0
		var id: int = table.shown_of_seat(seat)
		var body := table.node_of(id) as Actor if id != ActorsScript.NONE else null
		if body == null or not body.is_inside_tree() or body.is_queued_for_deletion():
			continue
		_drawn[body.get_instance_id()] = true
		_shown[seat] = 1
		# Where the body is drawn this frame (its row of the table's view), as Feel draws it.
		_feet[seat] = table.place_of(body)
		body.scale = scale_of(body.seen.size, look)
		# Its parts lifted with the shaft, and by what its stretch adds under its feet, in the body's
		# own pixels (its scale counted), re-set each frame.
		var sy: float = maxf(absf(body.scale.y), 0.01)
		SpawnMotionScript.shift_parts(body, Vector2(0.0, -roundf((lift + tuck_of(look, sy / maxf(body.seen.size, 0.01))) / ART) * ART / sy))
		if throw.is_valid() and now != last:
			_leave_motes(throw, _feet[seat], last, now)
	queue_redraw()


## Motes off a beam between frames `last` and `now`: at each new look, then along its trail.
func _leave_motes(throw: Callable, feet: Vector2, last: int, now: int) -> void:
	if last < 0 or now / LOOK_FRAMES != last / LOOK_FRAMES:
		var lift: float = lift_at(now)
		if lift < TRAIL_REACH:
			var rect: Rect2 = shaft_rect(feet, look_of(now), lift)
			throw.call(Vector2(rect.get_center().x, rect.end.y - minf(rect.size.y, HEIGHT) * 0.5), MOTES_A_STEP)


func _draw() -> void:
	if not _rising:
		return
	var look: Vector4i = look_of(_frame_drawn)
	var lift: float = lift_at(_frame_drawn)
	for seat in SEATS:
		if _shown[seat] == 0:
			continue
		var rect: Rect2 = shaft_rect(_feet[seat], look, lift)
		draw_rect(rect, EDGE_COLOUR)
		# Its frost light inside its edge, and a white-hot heart once it is wide enough.
		if look.z >= 4:
			draw_rect(rect.grow_individual(-ART, -ART, -ART, 0.0), MOTE_COLOUR)
		if look.z >= 8:
			var heart: float = float(look.z / 4) * ART
			draw_rect(Rect2(rect.get_center().x - heart * 0.5, rect.position.y + ART * 2.0, heart, rect.size.y - ART * 2.0), HEART_COLOUR)


func _any_shown() -> bool:
	for seat in SEATS:
		if _shown[seat] != 0:
			return true
	return false


## Every body drawn has its own look back (those still there): its size, as `FallLook` puts one
## back, and its parts where they are; the shafts go.
func _put_back() -> void:
	for key: int in _drawn.keys():
		var body := instance_from_id(key) as Actor
		if body != null and is_instance_valid(body):
			body.scale = Vector2.ONE * body.seen.size
			SpawnMotionScript.shift_parts(body, Vector2.ZERO)
	_drawn.clear()
	_frame_drawn = -1
	_shown.fill(0)
	queue_redraw()


## How many bodies it draws now (tests).
func drawn() -> int:
	return _drawn.size()


## How many shafts it draws now (tests).
func shafts() -> int:
	var count: int = 0
	for seat in SEATS:
		count += _shown[seat]
	return count


## True while the beams are under way (tests).
func is_rising() -> bool:
	return _rising
