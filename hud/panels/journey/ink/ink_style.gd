extends JourneyStyle
## The journey as the wizard's own map (tools/journey_art/ink/): pen, ink and washes on old paper by a candle. A place is
## only sketched in pencil until the party comes to it; then the quill draws it, and its colour runs out over it from the
## gate (`ink_sheet.gdshader`). Red dashes ink themselves in behind the party (`ink_trail.gd`). Everything on the paper is
## seen by the candle's light, laid over it all (`ink_light.gdshader`).

const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const PartsScript := preload("res://hud/panels/journey/ink/ink_parts.gd")
const TrailScript := preload("res://hud/panels/journey/ink/ink_trail.gd")
const WaiterScript := preload("res://hud/panels/journey/ink/ink_waiter.gd")
const QuillScript := preload("res://hud/panels/journey/ink/ink_quill.gd")
const NameScript := preload("res://hud/panels/journey/ink/ink_name.gd")

const SHEET_SHADER: Shader = preload("res://hud/panels/journey/ink/ink_sheet.gdshader")
const LIGHT_SHADER: Shader = preload("res://hud/panels/journey/ink/ink_light.gdshader")
const FLAME_SHADER: Shader = preload("res://hud/panels/journey/ink/ink_flame.gdshader")
const RIBBONS_SHADER: Shader = preload("res://hud/panels/journey/ink/ink_ribbons.gdshader")
const FIGURE_SHADER: Shader = preload("res://hud/panels/journey/ink/ink_figure.gdshader")

const SHEET: String = "res://art/journey/ink/sheet.png"
const PENCIL: String = "res://art/journey/ink/pencil.png"
const PLACES: String = "res://art/journey/ink/places.png"
const PARTS: String = "res://art/journey/ink/parts.png"
const SOUNDS: Dictionary[StringName, StringName] = {
	OPENS: &"journey_ink_opens", STEP: &"journey_ink_step", BUMP: &"journey_ink_bump", WAKES: &"journey_ink_wakes",
}

const STRAY: StringName = &"stray"
## The first dash of all lies past the hub's rune circle.
const PAST_RUNES: float = 58.0
const SHAFT: Rect2 = Rect2(579.0, 262.0, 42.0, 342.0)
const LOST: Array[StringName] = [&"lost_slipper", &"lost_cup", &"lost_book", &"lost_hat", &"lost_duck"]
const WICK: Vector2 = Vector2(58.0, 33.0)
const FLAME_SIDE: float = 440.0
## Where a name is written instead of the road's own place for it, by the place's id: clear of what is drawn there.
const NAMES_AT: Dictionary[StringName, Vector2] = {
	&"graveyard": Vector2(372.0, 46.0), &"crypt": Vector2(250.0, 686.0), &"shore": Vector2(960.0, 686.0),
	&"gardens": Vector2(1066.0, 270.0), &"castle": Vector2(908.0, 44.0),
}
## The strokes of the shadow under a staff: from the foot, and how long each is.
const SHADE_LINES: int = 6
const SHADE: Color = Color(0.106, 0.071, 0.149, 0.85)
const MOTES: int = 7
const RUNES: Vector2 = Vector2(616.0, 663.0)

var _parts: PartsScript = null
var _view: JourneyView = null
var _sheet: ShaderMaterial = ShaderMaterial.new()
var _light: ShaderMaterial = ShaderMaterial.new()
var _flame: ShaderMaterial = ShaderMaterial.new()
var _ribbons: ShaderMaterial = ShaderMaterial.new()
var _trails: Array[TrailScript] = []
var _waiters: Array[WaiterScript] = []
var _halos: Array[JourneyFigure] = []
var _figures: Array[JourneyFigure] = []
var _names: Array[NameScript] = []
var _quill: QuillScript = null
var _shadows: Node2D = null
var _motes: Node2D = null
var _moth: Node2D = null
## Those that move by the picture's clock.
var _clocked: Array[ShaderMaterial] = []
var _awake: PackedFloat32Array = PackedFloat32Array()


## Its shaders compiled behind the first loading screen (the HUD asks as it is made).
static func warm() -> void:
	for shader: Shader in [SHEET_SHADER, LIGHT_SHADER, FLAME_SHADER, RIBBONS_SHADER, FIGURE_SHADER, NameScript.WRITING]:
		ShaderWarmupScript.want(shader, ShaderWarmupScript.RECT)


func pictures() -> Array[String]:
	return [SHEET, PENCIL, PLACES, PARTS]


func sound_of(moment: StringName) -> StringName:
	return SOUNDS.get(moment, &"")


func ground() -> Color:
	return Color(0.086, 0.055, 0.102)


func begin(view: JourneyView) -> void:
	_view = view
	_clocked = [_sheet, _light, _flame, _ribbons]
	_parts = PartsScript.new(held[PARTS])
	_lay_sheet()
	_lay_shaft()
	for at in view.road.places.size():
		var place: JourneyRoad.Place = view.road.places[at]
		var trail := TrailScript.new()
		trail.lay(_parts, view.road, place.from + (PAST_RUNES if at == JourneyRoad.HUB else 0.0), place.to)
		_trails.append(trail)
		add_child(trail)
	_motes = _drawn_by(_draw_motes)
	_shadows = _drawn_by(_draw_shadows)
	_stand_actors()
	_lay_names()
	add_child(_parts.made(&"pot"))
	_quill = QuillScript.new()
	_quill.lay(_parts, view.here, view.awake[view.here] < 1.0)
	add_child(_quill)
	_light_candle()
	show_view(view, 0.0)


func show_view(view: JourneyView, delta: float) -> void:
	for material_of in _clocked:
		material_of.set_shader_parameter(&"clock", view.time)
	if view.awake != _awake:
		_awake = view.awake.duplicate()
		_sheet.set_shader_parameter(&"awake", _awake)
	for trail in _trails:
		trail.show_walked(view.walked)
	var party: Vector2 = Vector2.ZERO
	for index in _figures.size():
		_halos[index].wear(view.staffs[index])
		_figures[index].wear(view.staffs[index])
		party += view.staffs[index].foot / float(_figures.size())
	for waiter in _waiters:
		waiter.show_at(view.time, party, delta)
	for index in _names.size():
		_names[index].show_at(view.named if index == view.here - 1 else 1.0)
	_quill.show_at(view.time, view.awake[view.here], delta)
	_shadows.queue_redraw()
	_motes.queue_redraw()
	_moth.queue_redraw()


func _lay_sheet() -> void:
	var gates: PackedVector2Array = PackedVector2Array()
	var reaches: PackedFloat32Array = PackedFloat32Array()
	for at in _view.road.places.size():
		gates.append(_view.road.gate(at))
		reaches.append(maxf(PartsScript.reach_of(at), 1.0))
	_sheet.shader = SHEET_SHADER
	_sheet.set_shader_parameter(&"pencil", held[PENCIL])
	_sheet.set_shader_parameter(&"places", held[PLACES])
	_sheet.set_shader_parameter(&"gates", gates)
	_sheet.set_shader_parameter(&"reaches", reaches)
	var sheet := Sprite2D.new()
	sheet.centered = false
	sheet.texture = held[SHEET]
	# The shader keeps the art's pixels sharp itself.
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sheet.material = _sheet
	add_child(sheet)


## What turns in the shaft, what was caught on its ledges, and the bridge over it.
func _lay_shaft() -> void:
	_ribbons.shader = RIBBONS_SHADER
	_ribbons.set_shader_parameter(&"size", SHAFT.size)
	_rect(SHAFT, _ribbons)
	for name_of: StringName in LOST:
		add_child(_parts.made(name_of))
	add_child(_parts.made(&"bridge"))


func _stand_actors() -> void:
	var actors := Node2D.new()
	actors.y_sort_enabled = true
	add_child(actors)
	for at in _view.road.places.size():
		var place: JourneyRoad.Place = _view.road.places[at]
		if place.figure == &"":
			continue
		for who: Array in [[STRAY, place.mini], [place.figure, place.boss]]:
			var waiter := WaiterScript.new()
			waiter.stand(_parts, who[0] as StringName, _view.road.at(float(who[1])), _view.beaten[at] != 0, _waiters.size())
			_waiters.append(waiter)
			actors.add_child(waiter)
	var pen := ShaderMaterial.new()
	pen.shader = FIGURE_SHADER
	var bare := ShaderMaterial.new()
	bare.shader = FIGURE_SHADER
	bare.set_shader_parameter(&"halo", true)
	for staff in _view.staffs:
		for made: Array in [[bare, _halos], [pen, _figures]]:
			var figure := JourneyFigure.new()
			figure.material = made[0] as ShaderMaterial
			(made[1] as Array[JourneyFigure]).append(figure)
			actors.add_child(figure)


func _lay_names() -> void:
	for at in range(JourneyRoad.HUB + 1, _view.here + 1):
		var place: JourneyRoad.Place = _view.road.places[at]
		var written := NameScript.new()
		written.write(place.name, NAMES_AT.get(place.id, place.label) as Vector2, at)
		_names.append(written)
		add_child(written)


## The light over all of it, then the candle it comes from and the moth that cannot leave it alone.
func _light_candle() -> void:
	_light.shader = LIGHT_SHADER
	_rect(Rect2(Vector2.ZERO, JourneyRoad.SIZE), _light)
	add_child(_parts.made(&"candle"))
	_flame.shader = FLAME_SHADER
	_flame.set_shader_parameter(&"side", FLAME_SIDE)
	_rect(Rect2(WICK - Vector2.ONE * FLAME_SIDE * 0.5, Vector2.ONE * FLAME_SIDE), _flame)
	_moth = _drawn_by(_draw_moth)


## A node that `draws` draws, over all that is there already.
func _drawn_by(draws: Callable) -> Node2D:
	var node := Node2D.new()
	node.draw.connect(draws)
	add_child(node)
	return node


func _rect(box: Rect2, drawn_by: ShaderMaterial) -> void:
	var rect := ColorRect.new()
	rect.position = box.position
	rect.size = box.size
	rect.material = drawn_by
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)


## A few strokes of the pen under each, fewer px of them the higher it hops.
func _draw_shadows() -> void:
	for staff in _view.staffs:
		var much: float = clampf(1.0 - staff.lift / 34.0, 0.3, 1.0)
		for line in SHADE_LINES:
			var share: float = (float(line) + 0.5) / float(SHADE_LINES) * 2.0 - 1.0
			var half: float = 13.0 * sqrt(1.0 - share * share) * much
			var middle: Vector2 = staff.foot + Vector2(5.0 + share * 3.0, share * 5.0 * much)
			_shadows.draw_line(middle - Vector2(half, 0.0), middle + Vector2(half, -1.0), SHADE, 1.0)


## What rises off the hub's runes.
func _draw_motes() -> void:
	for index in MOTES:
		var age: float = fposmod(_view.time * 0.35 + float(index) * 0.377, 1.0)
		var angle: float = float(index) * 2.4 + floorf(_view.time * 0.35 + float(index) * 0.377) * 1.7
		var at: Vector2 = RUNES + Vector2(cos(angle) * 36.0 + 3.0 * sin(age * 7.0 + angle), sin(angle) * 11.0 - 38.0 * age)
		_parts.draw(_motes, &"mote", at, 0.0, Vector2.ONE, Color(1.0, 1.0, 1.0, sin(PI * age)))


func _draw_moth() -> void:
	var time: float = _view.time
	var at: Vector2 = WICK + Vector2(44.0 * sin(time * 1.7) + 12.0 * sin(time * 4.3), -2.0 + 24.0 * sin(time * 2.6 + 0.8) + 5.0 * sin(time * 7.1))
	var wing: float = 0.35 + 0.65 * absf(sin(time * 17.0))
	for side: float in [-1.0, 1.0]:
		_parts.draw(_moth, &"moth", at, 0.25 * sin(time * 1.7), Vector2(side * wing, 1.0))
