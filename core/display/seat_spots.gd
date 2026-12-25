class_name SeatSpots
extends RefCounted
## Where each seat's wizard is drawn on this machine's screen (the owner, 2026-12-17: the reward's and
## the altar's prompts "over the wizard"): by seat, the screen point (the root viewport's pixels, as
## `ScreenViews`) just over its head and the staff's highest tip, the camera's shake left out, and
## whether it is drawn at all. A seat's wizard is the body the seat plays now (its own, or what it
## possesses).
##
## Feel is the one writer: it publishes one on the root viewport as it enters the tree (`publish`),
## writes it every drawn frame once its camera and views are placed, and takes it back as it leaves
## (`withdraw`). What draws over a wizard by the screen reads it through `on(viewport)` (the HUD's
## prompts over the wizard, `hud/panels/boss_join_prompts.gd`), so it never reaches into gameplay.
## View only: nothing in the simulation reads it, and nothing is allocated after it is made.

## The seats.
const SEATS: int = 4
## The viewport metadata it is kept under.
const META: StringName = &"seat_spots"
## How far over the feet (world pixels) the spot stands: over a 32 px character's head (its top at
## 31) and the staff's tip held straight up (the hand 12 over the feet, a staff's tip at most 18 past
## it), with a little to spare.
const OVER_FEET: float = 36.0
## A wizard's face from its feet (world pixels): its eyes and brows, which stay there however it aims,
## with the hover's few pixels and a little to spare (measured in the hub over every aim, 2026-12-24).
const FACE := Rect2(-11.0, -31.0, 22.0, 22.0)

## By seat: the spot (screen pixels), valid while its bit is in `drawn`.
var at: PackedVector2Array = PackedVector2Array()
## By seat: how many screen pixels a world pixel is where it is drawn (0: not told, so no face).
var zoom: PackedFloat32Array = PackedFloat32Array()
## The seats whose wizard is drawn now (a bit a seat).
var drawn: int = 0


func _init() -> void:
	at.resize(SEATS)
	zoom.resize(SEATS)


## The spots published on `viewport` (`publish`), or null with none.
static func on(viewport: Viewport) -> SeatSpots:
	if viewport == null or not viewport.has_meta(META):
		return null
	return viewport.get_meta(META) as SeatSpots


## Publish `spots` on `viewport` (Feel, as it enters the tree).
static func publish(viewport: Viewport, spots: SeatSpots) -> void:
	if viewport != null:
		viewport.set_meta(META, spots)


## Nothing published on `viewport` any more, if `spots` is what is (Feel, as it leaves the tree).
static func withdraw(viewport: Viewport, spots: SeatSpots) -> void:
	if viewport != null and viewport.has_meta(META) and viewport.get_meta(META) == spots:
		viewport.remove_meta(META)


## Where the world point `world` is drawn on the screen without the camera's shake: `to_screen` the
## view's world to screen transform, its camera's shake `shake` (world pixels, Camera2D's `offset`)
## in it, so `to_screen * (world)` moved back by the shake (none: Vector2.ZERO).
static func unshaken(to_screen: Transform2D, world: Vector2, shake: Vector2) -> Vector2:
	return to_screen * world + to_screen.basis_xform(shake)


## No wizard drawn (the writer's, before a frame's spots).
func clear() -> void:
	drawn = 0


## Seat `seat`'s wizard is drawn with its spot at `point` (screen pixels), a world pixel `scale` of them.
func set_spot(seat: int, point: Vector2, scale: float = 0.0) -> void:
	if seat >= 0 and seat < SEATS:
		at[seat] = point
		zoom[seat] = scale
		drawn |= 1 << seat


## True while seat `seat`'s wizard is drawn.
func has(seat: int) -> bool:
	return seat >= 0 and seat < SEATS and drawn & (1 << seat) != 0


## Where the feet of the wizard whose spot is `spot` are, a world pixel `scale` screen pixels.
static func feet_under(spot: Vector2, scale: float) -> Vector2:
	return spot + Vector2(0.0, OVER_FEET * scale)


## The face of the wizard whose spot is `spot`, a world pixel `scale` screen pixels (none at 0).
static func face_under(spot: Vector2, scale: float) -> Rect2:
	return Rect2(feet_under(spot, scale) + FACE.position * scale, FACE.size * scale)
