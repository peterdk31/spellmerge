extends Node2D
## The hub's folk that call somebody over (`hub_folk.gd`, "Hailing") from out of every view of this machine: at the edge
## of the view nearest one, on the line to it, it is seen waving in a small light, an arrowhead past it pointing the way
## (docs/milestones/rescue-room.md, "The hub"; the owner, 2027-01-02: "The Scribe waves and the place glows until you've
## bought something there", seen from where a wizard lands). Drawn on Feel's marker layer in layout pixels, as the
## teammates' markers are (`teammate_markers.gd`), and faded in and out as its folk leaves the picture and comes into it
## (docs/STYLE.md, "Smooth"). View only.

const HubFolkScript := preload("res://gameplay/feel/hub_folk.gd")
const ScreenViewsScript := preload("res://core/display/screen_views.gd")
const TeammateMarkersScript := preload("res://gameplay/feel/teammate_markers.gd")

## How far inside the screen's edge its middle sits, and how far past it its arrowhead is (layout pixels).
const INSET: float = 38.0
const ARROW_OFF: float = 29.0
## The light it is seen in, and how much of its height is (from its top: a folk to its hands).
const LIGHT: float = 21.0
const SEEN_OF_IT: float = 0.66
## How far inside a view its middle is when it needs no marker, and how long one takes to come and go (seconds).
const SHOWN_MARGIN: float = 6.0
const FADE: float = 0.3

## By islet id, a folk called from out of view: [where (layout pixels), the way to it, how much it shows, its picture
## (`HubFolk.picture_of`), how far into its round it is], as they were when it last called, so one whose hub is left
## fades too.
var _calls: Dictionary[StringName, Array] = {}
var _heads: Array[PixelShape] = PixelShape.arrows(18.0, 6.0, 4.0, TeammateMarkersScript.WAYS)
var _spark: PackedColorArray = Palette.shades_of(&"spark")
var _tones: PackedColorArray = PackedColorArray([Palette.OUTLINE, _spark[2], _spark[1], _spark[0]])


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Each frame: who of `folk` calls from out of every one of `views` (layout pixels), `delta` real seconds on.
func step(delta: float, folk: HubFolkScript, views: ScreenViewsScript) -> void:
	if folk == null or views == null or views.count == 0:
		return
	var calling: Dictionary[StringName, Vector2] = folk.calling()
	if calling.is_empty() and _calls.is_empty():
		return
	for islet: StringName in calling:
		if not _calls.has(islet) and views.view_showing(calling[islet], -SHOWN_MARGIN) < 0:
			_calls[islet] = [Vector2.ZERO, Vector2.UP, 0.0, [], 0.0]
	for islet: StringName in _calls.keys():
		var row: Array = _calls[islet]
		var out_of_view: bool = false
		if calling.has(islet):
			var world: Vector2 = calling[islet]
			var view: int = TeammateMarkersScript.nearest_view(views, world)
			var from: Vector2 = views.anchor[view]
			var to: Vector2 = views.to_screen[view] * world - from
			out_of_view = views.view_showing(world, -SHOWN_MARGIN) < 0
			row[0] = from + to * views.reach_inside(view, from, to, INSET)
			row[1] = to.normalized()
			row[3] = folk.picture_of(islet)
			row[4] = folk.wave_share(islet)
		row[2] = move_toward(float(row[2]), 1.0 if out_of_view else 0.0, delta / FADE)
		if float(row[2]) <= 0.0 and not out_of_view:
			_calls.erase(islet)
	queue_redraw()


## The folk shown now, by islet id: [where (layout pixels), the way to it, how much it shows] (tests, screenshots).
func shown() -> Dictionary[StringName, Array]:
	var out: Dictionary[StringName, Array] = {}
	for islet: StringName in _calls:
		out[islet] = _calls[islet].slice(0, 3)
	return out


func _draw() -> void:
	for islet: StringName in _calls:
		var at: Vector2 = _calls[islet][0]
		var way: Vector2 = _calls[islet][1]
		var share: float = _calls[islet][2]
		var seen: Array = _calls[islet][3]
		var beat: float = sin(float(_calls[islet][4]) * TAU)
		var breath: float = 0.9 + 0.1 * beat
		draw_circle(at, LIGHT * 1.3 * breath, Color(_spark[1], 0.25 * share))
		draw_circle(at, LIGHT, Color(Palette.OUTLINE, 0.75 * share))
		draw_circle(at, LIGHT * 0.7 * breath, Color(_spark[0], 0.3 * share))
		draw_arc(at, LIGHT, 0.0, TAU, 48, Color(_spark[1], share), 1.0)
		var source: Rect2 = seen[1]
		source.size.y *= SEEN_OF_IT
		var size: Vector2 = source.size * 0.5
		draw_texture_rect_region(seen[0], Rect2((at - size * 0.5).round(), size), source, Color(1, 1, 1, share))
		var points: PixelShape = _heads[PixelShape.way_index(way, TeammateMarkersScript.WAYS)]
		for tone in _tones.size():
			_tones[tone].a = share
		points.draw(self, (at + way * (ARROW_OFF + 3.0 * absf(beat))).round(), _tones)
