class_name PartyRings
extends Node2D
## A thin ring at each player's feet in their colour, while a boss far taller than they are stands in the room
## (`StaffBearer`: its staff and its robe can cover a wizard) and brighter in its night (`boss_night.gd`): drawn over
## the light and over the bodies, so nobody has to look for themselves in the middle of it (docs/milestones/wizard-boss.md).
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


## `delta` real seconds on, for the bodies in `table`, with the night `night` (0 to 1).
func step(table: ActorsView, night: float, delta: float) -> void:
	var whole: float = lerpf(DAY, NIGHT, night) if table != null and _is_tall_one_up() else 0.0
	if whole <= 0.0 and not _any:
		return
	_any = false
	for seat in ActorsScript.SEATS:
		var id: int = table.shown_of_seat(seat) if table != null else ActorsScript.NONE
		var body: Actor = table.node_of(id) as Actor if id != ActorsScript.NONE else null
		var want: float = 0.0
		if body != null and body.is_inside_tree() and body.is_visible_in_tree():
			want = whole * (1.0 - body.seen.fall_share()) * body.seen.fade_shown()
			_at[seat] = to_local(body.seen.place_seen())
			_colour[seat] = ProjectileManagerScript.ramp_light(table.ramp_of(table.home_of_seat(seat)))
		_shown[seat] = move_toward(_shown[seat], want, EASE * delta)
		_any = _any or _shown[seat] > 0.0
	queue_redraw()


func strength_of(seat: int) -> float:
	return _shown[seat]


func _is_tall_one_up() -> bool:
	return is_inside_tree() and get_tree().get_first_node_in_group(StaffBearer.GROUP) != null


func _draw() -> void:
	for seat in ActorsScript.SEATS:
		if _shown[seat] <= 0.0:
			continue
		draw_set_transform(_at[seat])
		draw_polyline(_ring, Color(DARK, _shown[seat] * EDGE), THICK + 2.0)
		draw_polyline(_ring, Color(_colour[seat], _shown[seat]), THICK)
