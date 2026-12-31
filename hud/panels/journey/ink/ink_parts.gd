extends RefCounted
## The map's small pictures (`art/journey/ink/parts.png`, tools/journey_art/ink/parts.py): where each lies in their sheet,
## and its anchor, the point of it that is put where it is drawn.

const DATA: JSON = preload("res://art/journey/ink/parts.json")

var sheet: Texture2D = null

var _regions: Dictionary[StringName, Rect2] = {}
var _anchors: Dictionary[StringName, Vector2] = {}


func _init(of: Texture2D) -> void:
	sheet = of
	var parts: Dictionary = (DATA.data as Dictionary)["parts"]
	for name: String in parts:
		var row: Array = parts[name]
		_regions[StringName(name)] = Rect2(float(row[0]), float(row[1]), float(row[2]), float(row[3]))
		_anchors[StringName(name)] = Vector2(float(row[4]), float(row[5]))


## `name` on `item`, its anchor at `at`.
func draw(item: CanvasItem, name: StringName, at: Vector2, turned: float = 0.0, scaled: Vector2 = Vector2.ONE, colour: Color = Color.WHITE) -> void:
	item.draw_set_transform(at, turned, scaled)
	var region: Rect2 = _regions[name]
	item.draw_texture_rect_region(sheet, Rect2(-_anchors[name], region.size), region, colour)
	item.draw_set_transform(Vector2.ZERO)


## A node that shows `name`, its anchor at its origin.
func made(name: StringName) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = sheet
	sprite.region_enabled = true
	sprite.region_rect = _regions[name]
	sprite.centered = false
	sprite.offset = -_anchors[name]
	return sprite


## The middle of `name` from its anchor.
func middle_of(name: StringName) -> Vector2:
	return _regions[name].size * 0.5 - _anchors[name]


## The middle of the stars round a beaten one, from its foot.
func stars_of(figure: StringName) -> Vector2:
	return _point((DATA.data as Dictionary)["stars"][String(figure)])


## How far stretch `place` of the road reaches from its gate, and where the quill goes over it as it wakes.
static func reach_of(place: int) -> float:
	return float((DATA.data as Dictionary)["reach"][place])


static func strokes_of(place: int) -> PackedVector2Array:
	var strokes: PackedVector2Array = PackedVector2Array()
	for pair: Array in (DATA.data as Dictionary)["strokes"][place]:
		strokes.append(_point(pair))
	return strokes


static func _point(pair: Array) -> Vector2:
	return Vector2(float(pair[0]), float(pair[1]))
