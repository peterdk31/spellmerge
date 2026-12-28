extends Node2D
## A cast that turns whom it hits into a sheep winds up (a cue's `wool` part, `CueBase`): tufts of wool drift in from
## all round to over its caster's staff tip and pile up there, clump on clump, into a ball as big as a head, which
## comes down to the tip, packed tight, a moment before it is thrown. So who sees it from across the room knows what is coming, and from whom.
##
## How far along it is, is the wind-up's own (`Spells.cooldown_left`, asked of the runtime's view as the spirals ask):
## a chill stretches it, a freeze holds it. As the cast leaves or is cancelled the ball shrinks away where it was.
## View only: it reads the runtime's view and keeps nothing the simulation reads.

const BODY: Texture2D = preload("res://art/vfx/sheep/body@2x.png")
const TUFTS_ART: Texture2D = preload("res://art/vfx/sheep/tufts@2x.png")

const VIEW_ONLY: bool = true

## The most wind-ups it shows at once; one more takes the place of the first.
const MOST: int = 8
## The clumps are the sheep's own wool: a frame of its sheet, its rows, and where the wool lies in one (px).
const FRAME: float = 44.0
const ROWS: int = 8
const WOOL: Rect2 = Rect2(8.0, 17.0, 28.0, 22.0)
const TUFT: float = 10.0
const TUFT_KINDS: int = 3
## Each clump: where it lies about the tip (px) and its size, in the order they come; one comes every EVERY of the
## wind-up and takes COMES of it to swell.
const CLUMPS: Array[Vector3] = [Vector3(0.0, 0.0, 0.7), Vector3(-7.0, 2.0, 0.6), Vector3(7.0, 1.0, 0.62), Vector3(-3.0, -7.0, 0.62), Vector3(5.0, -6.0, 0.55), Vector3(0.0, 4.0, 0.72)]
const EVERY: float = 0.12
const COMES: float = 0.16
## From here on in the wind-up it is packed, to this share of its size.
const PACKS_FROM: float = 0.84
const PACKED: float = 0.62
## Where it piles up, from the tip (px): over a stray's eyes, so they are seen under it.
const RAISED: Vector2 = Vector2(0.0, -17.0)
## The tufts drifting in, and how many times each comes in a second.
const TUFTS: int = 12
const TUFT_RATE: float = 1.5
## The seconds the ball takes to be gone once the cast has left.
const GOES: float = 0.12


## One wind-up: whose, how long it is, how far along (0 to 1), its age, and how long it has been over (-1: it winds).
class Wind:
	extends RefCounted
	var caster: int = -1
	var staff: int = -1
	var seconds: float = 0.0
	var through: float = 0.0
	var age: float = 0.0
	var over: float = -1.0
	var tip: Vector2 = Vector2.ZERO
	var reach: float = 0.0


## The spell runtime (`Spells`, or a view of it), asked where a tip is and what its wind-up has left.
var spells: Object = null
## Where the staff tip `tip` of `caster` is drawn: (caster, tip) -> Vector2 (`FeelCasts.drawn_tip`).
var drawn_tip: Callable = Callable()
var _winds: Array[Wind] = []


func _init() -> void:
	name = "WoolWinds"
	top_level = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## `caster`'s staff `staff` winds up for `seconds`, its tip at `at`; tufts come from `reach` px out.
func play(caster: int, staff: int, at: Vector2, seconds: float, reach: float) -> void:
	if caster < 0 or staff < 0 or seconds <= 0.0 or not at.is_finite():
		return
	for wind in _winds:
		if wind.caster == caster and wind.staff == staff and wind.over < 0.0:
			wind.over = 0.0
	if _winds.size() >= MOST:
		_winds.remove_at(0)
	var made := Wind.new()
	made.caster = caster
	made.staff = staff
	made.seconds = seconds
	made.tip = at
	made.reach = reach
	_winds.append(made)
	queue_redraw()


## A frame, `delta` seconds after the last.
func step(delta: float) -> void:
	if _winds.is_empty():
		return
	var seen: Object = SpellsView.seen_of(spells)
	for n in range(_winds.size() - 1, -1, -1):
		var wind: Wind = _winds[n]
		wind.age += delta
		if wind.over < 0.0 and (seen == null or not bool(seen.call(&"is_winding", wind.caster, wind.staff))):
			wind.over = 0.0
		if wind.over >= 0.0:
			wind.over += delta
			if wind.over >= GOES:
				_winds.remove_at(n)
			continue
		var left: float = maxf(float(seen.call(&"cooldown_left", wind.caster, wind.staff)), 0.0)
		wind.through = clampf(1.0 - left / wind.seconds, 0.0, 1.0)
		var tip: Vector2 = seen.call(&"aim_origin_of", wind.caster)
		if tip.is_finite():
			wind.tip = drawn_tip.call(wind.caster, tip) if drawn_tip.is_valid() else tip
	queue_redraw()


## How big clump `n` is, `through` the wind-up (0 to 1, a little past 1 as it swells).
static func swell_of(n: int, through: float) -> float:
	var way: float = clampf((through - EVERY * float(n)) / COMES, 0.0, 1.0)
	return way * (1.0 + 0.8 * (1.0 - way) * way)


## The size of the whole ball `through` the wind-up, for its packing.
static func pack_of(through: float) -> float:
	return lerpf(1.0, PACKED, smoothstep(PACKS_FROM, 1.0, through))


## Where the ball is, from the tip, `through` the wind-up.
static func rise_of(through: float) -> Vector2:
	return RAISED * (1.0 - smoothstep(PACKS_FROM, 1.0, through))


## How many wind-ups show, those still going away too (tests).
func playing() -> int:
	return _winds.size()


func _draw() -> void:
	for wind in _winds:
		_draw_ball(wind)
		_draw_tufts(wind)


func _draw_ball(wind: Wind) -> void:
	var detail: float = float(ArtDetail.of(BODY))
	var whole: float = pack_of(wind.through) * (1.0 - clampf(wind.over / GOES, 0.0, 1.0))
	var middle: Vector2 = wind.tip + rise_of(wind.through)
	for n in CLUMPS.size():
		var size: float = swell_of(n, wind.through) * whole
		if size <= 0.0:
			continue
		var clump: Vector3 = CLUMPS[n]
		var sways := Vector2(sin(wind.age * 5.0 + float(n) * 2.1), cos(wind.age * 4.0 + float(n) * 1.3)) * 0.8
		var box: Vector2 = WOOL.size * clump.z * size
		var from := Vector2(0.0, FRAME * float(n % ROWS)) + WOOL.position
		draw_texture_rect_region(BODY, Rect2(middle + (Vector2(clump.x, clump.y) + sways) * whole - box * 0.5, box), Rect2(from * detail, WOOL.size * detail))


func _draw_tufts(wind: Wind) -> void:
	if wind.over >= 0.0:
		return
	var frame: float = TUFT * float(ArtDetail.of(TUFTS_ART))
	var middle: Vector2 = wind.tip + rise_of(wind.through)
	# None starts out once there is no time left for it to arrive.
	for n in TUFTS:
		var turn: float = wind.age * TUFT_RATE + float(n) * 0.618
		var way: float = fposmod(turn, 1.0)
		var began: float = wind.age - way / TUFT_RATE
		if began < 0.0 or began > wind.seconds - 1.0 / TUFT_RATE:
			continue
		var angle: float = (float(n) * 0.618 + floorf(turn) * 0.37) * TAU + way * 1.4
		var reach: float = wind.reach * (1.0 - way * way)
		var size: float = TUFT * lerpf(1.0, 0.6, way)
		var place: Vector2 = middle + Vector2.from_angle(angle) * Vector2(reach, reach * 0.8) - Vector2.ONE * size * 0.5
		draw_texture_rect_region(TUFTS_ART, Rect2(place, Vector2.ONE * size), Rect2(Vector2(frame * float(n % TUFT_KINDS), 0.0), Vector2.ONE * frame), Color(1.0, 1.0, 1.0, smoothstep(0.0, 0.25, way)))
