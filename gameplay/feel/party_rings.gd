class_name PartyRings
extends Node2D
## A thin ring at each player's feet in their colour, while a boss far taller than they are stands in the room
## (`StaffBearer`: its staff and its robe can cover a wizard) and brighter in its night (`boss_night.gd`): drawn over
## the light and over the bodies, so nobody has to look for themselves in the middle of it (docs/milestones/wizard-boss.md).
## And anywhere at the feet of a wizard whom a tall prop's drawing hides (`PropTops`: a slingshot's post, a trunk, a pillar).
##
## Drawn only, off the bodies' views and eased, so a machine that joins in the middle has them too.

const ActorsScript := preload("res://core/actors/actors.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const SpectacleScript := preload("res://gameplay/feel/spectacle.gd")
const VIEW_ONLY: bool = true

## Over the light and the motes, under the beams and every flash.
const Z: int = SpectacleScript.MOTE_Z + 1
## Half its width and height (px), how thick it is, and the steps it is drawn in.
const RADII: Vector2 = Vector2(15.0, 8.0)
const THICK: float = 1.5
const STEPS: int = 28
## How strong it is by day and in the whole night, its dark edge's share, and how many shares a second it eases.
const DAY: float = 0.55
const NIGHT: float = 0.95
const EDGE: float = 0.7
const EASE: float = 2.0
const DARK: Color = Color(0.09, 0.07, 0.13)
## A wizard is hidden with HIDDEN of these heights over its feet (px) behind a prop's drawing.
const HEIGHTS: PackedFloat32Array = [8.0, 16.0, 24.0]
const HIDDEN: int = 2

var _shown: PackedFloat32Array = PackedFloat32Array()
var _at: PackedVector2Array = PackedVector2Array()
var _colour: PackedColorArray = PackedColorArray()
var _ring: PackedVector2Array = PackedVector2Array()
var _any: bool = false


func _init() -> void:
	name = "PartyRings"
	z_index = Z
	z_as_relative = false
	_shown.resize(ActorsScript.SEATS)
	_at.resize(ActorsScript.SEATS)
	_colour.resize(ActorsScript.SEATS)
	for n in STEPS + 1:
		_ring.append(Vector2.from_angle(TAU * float(n) / float(STEPS)) * RADII)


## `delta` real seconds on, for the bodies in `table`, with the night `night` (0 to 1) and what the tall props hide (`tops`;
## null: nothing).
func step(table: ActorsView, night: float, delta: float, tops: PropTops = null) -> void:
	var whole: float = lerpf(DAY, NIGHT, night) if table != null and _is_tall_one_up() else 0.0
	var was_any: bool = _any
	_any = false
	for seat in ActorsScript.SEATS:
		var id: int = table.shown_of_seat(seat) if table != null else ActorsScript.NONE
		var body: Actor = table.node_of(id) as Actor if id != ActorsScript.NONE else null
		var want: float = 0.0
		if body != null and body.is_inside_tree() and body.is_visible_in_tree():
			var place: Vector2 = body.seen.place_seen()
			var found: float = DAY if whole < DAY and is_hidden(tops, place, body.hand_offset.y) else whole
			want = found * (1.0 - body.seen.fall_share()) * body.seen.fade_shown()
			_at[seat] = to_local(place)
			_colour[seat] = ProjectileManagerScript.ramp_light(table.ramp_of(table.home_of_seat(seat)))
		_shown[seat] = move_toward(_shown[seat], want, EASE * delta)
		_any = _any or _shown[seat] > 0.0
	if _any or was_any:
		queue_redraw()


func strength_of(seat: int) -> float:
	return _shown[seat]


## Whether a tall prop's drawing hides the wizard with its feet at `place` (global), its hand `hand` from them (px down).
static func is_hidden(tops: PropTops, place: Vector2, hand: float) -> bool:
	if tops == null or tops.count == 0:
		return false
	var behind: int = 0
	for height: float in HEIGHTS:
		if tops.hides(place - Vector2(0.0, height), place.y + hand):
			behind += 1
	return behind >= HIDDEN


func _is_tall_one_up() -> bool:
	return is_inside_tree() and get_tree().get_first_node_in_group(StaffBearer.GROUP) != null


func _draw() -> void:
	for seat in ActorsScript.SEATS:
		if _shown[seat] <= 0.0:
			continue
		draw_set_transform(_at[seat])
		draw_polyline(_ring, Color(DARK, _shown[seat] * EDGE), THICK + 2.0)
		draw_polyline(_ring, Color(_colour[seat], _shown[seat]), THICK)
