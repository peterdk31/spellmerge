class_name StaffStore
extends Sprite2D
## The mana in the glass of a staff's head (`StaffBase.store`; the Wellspring): as high as its pool is full, its
## surface level whichever way the staff points, leaning as the staff is swung about, rippling while it changes. While the
## pool fills, drops of mana stream into it, the faster it fills the faster. It lights the world round it (`BodyLamp`),
## the brighter the fuller.
##
## A child of the body's sprite, drawn over its head (whose glass is empty), so it takes that one's place, stretch and
## light. Its sheet is LEVELS columns, from empty to full, by RIPPLES rows.
##
## Smooth (docs/STYLE.md): its level only ever eases, but for another staff coming on show (`wear`), under the cloud of
## the change. Drawn only; nothing here allocates per frame.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

const LEVELS: int = 21
const RIPPLES: int = 4
## How fast its level follows the pool (a second), and nearer than this it is there.
const FOLLOW: float = 14.0
const NEAR: float = 0.004
## Ripples a second: of one that lies still, and by how fast its level goes (whole pools a second).
const RIPPLE: float = 4.0
const RIPPLE_BY_RATE: float = 10.0
const RIPPLE_MOST: float = 14.0
## The surface's lean: a spring (pull, drag), how far a change of speed (px/s) throws it, and how far it goes (radians).
const LEAN_SPRING: Vector2 = Vector2(120.0, 7.0)
const LEAN_BY_SPEED: float = 0.02
const LEAN_MOST: float = 0.45
const LEAN_STEP: float = 1.0 / 50.0
## What streams in while it fills: how many drops, from how far to how near its middle and how far round on their way
## (art px, radians), their size (art px), how fast they go by how fast the pool fills (trips a second, by pools a
## second), and the seconds in which they come and go.
const DROPS: int = 7
const DROPS_FROM: float = 34.0
const DROPS_TO: float = 7.0
const DROPS_TURN: float = 1.9
const DROP: float = 2.0
const DROPS_PACE: Vector2 = Vector2(0.7, 1.2)
const DROPS_PACE_MOST: float = 2.0
const DROPS_EASE: float = 0.3
## The sides they come from, and the trips after which each comes from the same ones again.
const SIDES: int = 16
## docs/STYLE.md: Mana light and Bone light.
const MANA: Color = Color("6f86f0")
const BRIGHT: Color = Color("f4f1ea")
const LAMP_REACH: float = 78.0
const LAMP_STRENGTH: float = 0.42

## How full it is drawn (0 to 1).
var level: float = 0.0
## The head it is in with its mana drawn in it, for a picture of the staff that has no store of its own (an afterimage, a
## copy); null: none on show.
var whole: Texture2D = null

var _head: Texture2D = null
var _at: float = 0.0
## Pools a second its staff gets back.
var _fills: float = 0.0
var _ripple: float = 0.0
var _lean: float = 0.0
var _lean_speed: float = 0.0
var _velocity: Vector2 = Vector2.ZERO
var _stream: Node2D = null
var _streams: float = 0.0
var _trip: float = 0.0
var _lamp: BodyLamp = null


func _init() -> void:
	name = "Store"
	visible = false
	hframes = LEVELS
	vframes = RIPPLES
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stream = Node2D.new()
	_stream.name = "Stream"
	_stream.visible = false
	_stream.draw.connect(_draw_stream)
	add_child(_stream)


## The staff on show is `staff`, its pool `share` full: its glass as it stands, or none.
func wear(staff: StaffBase, share: float) -> void:
	texture = staff.store if staff != null else null
	whole = staff.worn_head() if texture != null else null
	visible = texture != null
	if texture == null:
		_light(false)
		return
	_head = staff.head
	_at = staff.store_at
	_fills = staff.mana_regen / staff.max_mana if staff.max_mana > 0.0 else 0.0
	level = share
	_streams = 0.0
	_lean = 0.0
	_lean_speed = 0.0
	_light(true)
	_show()


## `delta` seconds on: the pool is `share` full, the head's frame points along `way`, on a body that goes at `velocity`. To
## be called once the sprite stands as the frame shows it.
func step(delta: float, share: float, way: Vector2, velocity: Vector2) -> void:
	if texture == null:
		return
	var before: float = level
	level = share if absf(share - level) < NEAR else lerpf(level, share, 1.0 - exp(-FOLLOW * delta))
	var rate: float = absf(level - before) / delta if delta > 0.0 else 0.0
	_ripple = fposmod(_ripple + minf(RIPPLE + rate * RIPPLE_BY_RATE, RIPPLE_MOST) * delta, float(RIPPLES))
	_swing(delta, velocity)
	var filling: bool = share < 1.0 and _fills > 0.0
	_streams = move_toward(_streams, 1.0 if filling else 0.0, delta / DROPS_EASE)
	_trip = fposmod(_trip + minf(DROPS_PACE.x + DROPS_PACE.y * _fills, DROPS_PACE_MOST) * delta, float(SIDES))
	_stream.visible = _streams > 0.0
	if _streams > 0.0:
		_stream.queue_redraw()
	var body := get_parent() as Sprite2D
	var at: Vector2 = ArtDetail.to_art(_head, way * _at)
	if position != at:
		position = at
	var turn: float = _lean - body.rotation
	if rotation != turn:
		rotation = turn
	if self_modulate.a != body.self_modulate.a:
		# Hidden with its head while the staff is in a form (`StaffForms`).
		self_modulate.a = body.self_modulate.a
		_stream.modulate.a = self_modulate.a
	_show()


## Whether nothing of it moves with its pool `share` full.
func is_still(share: float) -> bool:
	return texture == null or (level == share and share >= 1.0 and _streams <= 0.0 and _lean == 0.0 and _lean_speed == 0.0)


func _show() -> void:
	# An art pixel of mana is left until there is none.
	var at := Vector2i(clampi(ceili(level * float(LEVELS - 1) - 0.001), 0, LEVELS - 1), int(_ripple) % RIPPLES)
	if frame_coords != at:
		frame_coords = at
	if _lamp != null:
		_lamp.level = level


## Its surface: thrown back as the staff sets off, on as it stops, and swinging out.
func _swing(delta: float, velocity: Vector2) -> void:
	_lean_speed += (velocity.x - _velocity.x) * LEAN_BY_SPEED
	_velocity = velocity
	if _lean == 0.0 and _lean_speed == 0.0:
		return
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, LEAN_STEP)
		left -= dt
		_lean_speed -= (_lean * LEAN_SPRING.x + _lean_speed * LEAN_SPRING.y) * dt
		_lean = clampf(_lean + _lean_speed * dt, -LEAN_MOST, LEAN_MOST)
	if absf(_lean) < 0.004 and absf(_lean_speed) < 0.05:
		_lean = 0.0
		_lean_speed = 0.0


## The lamp is made with the first glass shown: few bodies ever hold one.
func _light(on: bool) -> void:
	if on and _lamp == null:
		_lamp = BodyLamp.new()
		_lamp.reach = LAMP_REACH
		_lamp.strength = LAMP_STRENGTH
		_lamp.tint = MANA
		add_child(_lamp)
	if _lamp != null:
		_lamp.visible = on


## Where drop `drop` is, from the store's middle, `trip` trips on (the same again SIDES trips later). Each trip comes from
## another side.
static func _drop_at(drop: int, trip: float) -> Vector2:
	var along: float = trip + float(drop) / float(DROPS)
	var near: float = fposmod(along, 1.0) * fposmod(along, 1.0)
	var from: float = float((drop * 5 + int(along) * 3) % SIDES) * TAU / float(SIDES)
	return Vector2.from_angle(from + DROPS_TURN * near) * lerpf(DROPS_FROM, DROPS_TO, near)


func _draw_stream() -> void:
	for drop in DROPS:
		var way: float = fposmod(_trip + float(drop) / float(DROPS), 1.0)
		var near: float = way * way
		var at: Vector2 = _drop_at(drop, _trip)
		var colour: Color = MANA.lerp(BRIGHT, near * 0.6)
		colour.a = _streams * smoothstep(0.0, 0.25, way) * (1.0 - smoothstep(0.9, 1.0, way))
		_stream.draw_rect(Rect2(at - Vector2.ONE * DROP * 0.5, Vector2.ONE * DROP), colour)
