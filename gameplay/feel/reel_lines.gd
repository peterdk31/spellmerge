extends Node2D
## The line a body hangs on while the Reel card draws it in (docs/CARRIERS.md, "Reel"): thin and taut, in the
## spell's colour, from the body to the staff that draws it, short lights running along it the way it is drawn. It fades in
## as the body is caught and out as it is let go (docs/STYLE.md, "Smooth").
##
## A body that hooks whom it draws in (`BodyView.hooks_hold`) shows a line of its own, so none is drawn here.
##
## It reads Combat's view (`CombatView.reeled`, `reeler_of`, `node_of_row`) once a frame, and hears the
## colour of a caster's spell with its hit (`reel_requested`). A child of Feel, top level (world space). View
## only; with nobody on a line it does nothing, and it allocates nothing after it is made.

const ActorsScript := preload("res://core/actors/actors.gd")
const FlownPointsScript := preload("res://gameplay/feel/flown_points.gd")
const EventsScript := preload("res://core/events/events.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")

## Under the damage numbers and the stagger bars, over the bodies.
const Z: int = 20
## How fast a line comes and goes (a share of the way a second, eased).
const FADE_RATE: float = 16.0
## Where on a body it is tied: this share of the way up to its top, or so high over its feet where it has none.
const TIED_AT: float = 0.5
const TIED_HIGH: float = 14.0
## The lights: how far apart (px), how long, and how fast they run (px/s).
const LIGHT_GAP: float = 22.0
const LIGHT_LONG: float = 6.0
const LIGHT_PACE: float = 420.0
const OUTLINE_COLOR: Color = Color("14121f")
const LIGHT_COLOR: Color = Color("f4f1ea")

## The Combat whose view it reads (Feel's `combat`).
var combat: Node = null
## The ramp of an actor's plain spells (Feel's `_ramp_of`): a white tint is drawn in it, as its shots are.
var ramp_of: Callable = Callable()

## Lines shown (a fading one too), and each row's drawn numbers: how much of its line shows, its two ends, its
## colour.
var count: int = 0
var _rows: PackedInt32Array = PackedInt32Array()
var _shown_at: PackedInt32Array = PackedInt32Array()
var _alpha: PackedFloat32Array = PackedFloat32Array()
var _body_end: PackedVector2Array = PackedVector2Array()
var _caster_end: PackedVector2Array = PackedVector2Array()
var _color: PackedColorArray = PackedColorArray()
## Who holds each row's line, and how far its far end still is from that staff: a body caught by another caster
## on its way has its line slide over, never jump.
var _by: PackedInt32Array = PackedInt32Array()
var _slide: PackedVector2Array = PackedVector2Array()
## The colour of each caster's last spell that drew somebody in.
var _spell_color: PackedColorArray = PackedColorArray()
var _run: float = 0.0
## Scratch: the rows Combat's view names this frame.
var _found: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	var rows: int = ActorsScript.ACTORS
	_rows.resize(rows)
	_shown_at.resize(rows)
	_shown_at.fill(-1)
	_alpha.resize(rows)
	_body_end.resize(rows)
	_caster_end.resize(rows)
	_color.resize(rows)
	_by.resize(rows)
	_slide.resize(rows)
	_spell_color.resize(rows)
	_spell_color.fill(LIGHT_COLOR)
	_found.resize(rows)


func _ready() -> void:
	top_level = true
	z_index = Z
	material = FlownPointsScript.between()


func bind(bus: EventsScript) -> void:
	ViewLater.hear(bus.reel_requested, _on_reel_requested)


func _on_reel_requested(caster: int, _target: Node, _strength: float, tint: Color, _look: int) -> void:
	if caster >= 0 and caster < _spell_color.size():
		var plain: bool = tint.r > 0.99 and tint.g > 0.99 and tint.b > 0.99
		_spell_color[caster] = ProjectileManagerScript.ramp_light(int(ramp_of.call(caster))) if plain and ramp_of.is_valid() else tint


## Once a frame, `delta` real seconds on: a line for each body drawn in now, and the others fading out.
func step(delta: float) -> void:
	var view: CombatView = combat.get(&"view") as CombatView if combat != null else null
	var found: int = view.reeled(_found) if view != null else 0
	if found == 0 and count == 0:
		return
	for i in found:
		var row: int = _found[i]
		if _shown_at[row] < 0 and _place_ends(view, row, 1.0):
			_shown_at[row] = count
			_rows[count] = row
			count += 1
			_alpha[row] = 0.0
	_run = fposmod(_run + delta * LIGHT_PACE, LIGHT_GAP)
	var ease_by: float = minf(delta * FADE_RATE, 1.0)
	var at: int = 0
	while at < count:
		var row: int = _rows[at]
		var held: bool = _place_ends(view, row, ease_by)
		_alpha[row] = lerpf(_alpha[row], 1.0 if held else 0.0, ease_by)
		if not held and _alpha[row] < 0.02:
			_drop(at)
			continue
		at += 1
	queue_redraw()


## How much of the line on the body of `row` shows (0: none), for tests.
func alpha_of(row: int) -> float:
	return _alpha[row] if _shown_at[row] >= 0 else 0.0


## The two ends of the line on the body of `row`: the body's, then its caster's.
func ends_of(row: int) -> PackedVector2Array:
	return PackedVector2Array([_body_end[row], _caster_end[row]])


## Puts the ends of the line of `row` where its body and its caster's staff tip are drawn. False when nobody draws it now:
## the ends stay where they were, for the line to fade there. A change of caster or colour is eased by `ease_by`
## (1: a new line, there at once).
func _place_ends(view: CombatView, row: int, ease_by: float) -> bool:
	var caster: int = view.reeler_of(row) if view != null else ActorsScript.NONE
	if caster == ActorsScript.NONE:
		return false
	var body: Node2D = view.node_of_row(row)
	var by: Node2D = view.node_of_row(caster)
	if body == null or by == null or not body.is_inside_tree() or not by.is_inside_tree():
		return false
	var staff := by as Actor
	if staff != null and staff.seen.hooks_hold(row):
		return false
	_body_end[row] = _tied_to(body)
	var tip: Vector2 = staff.seen.muzzle_position().round() if staff != null else _tied_to(by)
	if caster != _by[row]:
		_by[row] = caster
		_slide[row] = _caster_end[row] - tip
	_slide[row] = _slide[row].lerp(Vector2.ZERO, ease_by)
	_caster_end[row] = tip + _slide[row]
	_color[row] = _color[row].lerp(_spell_color[caster], ease_by)
	return true


static func _tied_to(node: Node2D) -> Vector2:
	var body := node as Actor
	var top: float = body.seen.top() if body != null else -INF
	return (BodyView.drawn_of(node) - Vector2(0.0, top * TIED_AT if is_finite(top) else TIED_HIGH)).round()


func _drop(at: int) -> void:
	_shown_at[_rows[at]] = -1
	count -= 1
	if at < count:
		_rows[at] = _rows[count]
		_shown_at[_rows[at]] = at


func _draw() -> void:
	for at in count:
		var row: int = _rows[at]
		var from: Vector2 = _body_end[row]
		var to: Vector2 = _caster_end[row]
		var far: float = from.distance_to(to)
		if far < 1.0:
			continue
		var way: Vector2 = (to - from) / far
		var shows: float = _alpha[row]
		draw_line(from, to, Color(OUTLINE_COLOR, shows), 3.0)
		draw_line(from, to, Color(_color[row], shows), 1.0)
		# From behind the body's end, so a light grows out of it.
		var along: float = _run - LIGHT_GAP
		while along < far:
			if along + LIGHT_LONG > 0.0:
				draw_line(from + way * maxf(along, 0.0), from + way * minf(along + LIGHT_LONG, far), Color(LIGHT_COLOR, shows), 1.0)
			along += LIGHT_GAP
