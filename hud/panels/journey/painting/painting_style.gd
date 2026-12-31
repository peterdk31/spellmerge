extends JourneyStyle
## The journey as a painting under the moon (tools/journey_art/painting/). A place asleep is moonlight and mist
## (`painting.gdshader`), its road's stones pale; it wakes from its gate on into its own colours, its lamps lit. The stones
## the party has hopped over are gold. What moves: `painting_life.gd` (behind and before the road) and `painting_waiter.gd`
## (who waits on it).

const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const LifeScript := preload("res://hud/panels/journey/painting/painting_life.gd")
const WaiterScript := preload("res://hud/panels/journey/painting/painting_waiter.gd")
const PAINTING: Shader = preload("res://hud/panels/journey/painting/painting.gdshader")
const RIBBONS: Shader = preload("res://hud/panels/journey/painting/ribbons.gdshader")
const PARTS: JSON = preload("res://art/journey/painting/parts.json")

const WORLD: String = "res://art/journey/painting/world.png"
const LAMPS: String = "res://art/journey/painting/lamps.png"
const PLACES: String = "res://art/journey/painting/places.png"
const PARTS_SHEET: String = "res://art/journey/painting/parts.png"
const NOISE: String = "res://art/menu/noise.png"
const SOUNDS: Dictionary[StringName, StringName] = {
	OPENS: &"journey_painting_opens", STEP: &"journey_painting_step", BUMP: &"journey_painting_bump", WAKES: &"journey_painting_wakes",
}

## The first of the five places in the shader's lists, and the shaft the ribbons wind down.
const FIRST: int = 1
const SHAFT: Rect2 = Rect2(560.0, 272.0, 80.0, 346.0)
## Px between two stones of the road, and how long one takes to turn gold.
const STONES_APART: float = 19.0
const TURN_TIME: float = 0.28
## The names' letters: gold-white on the night, one after another.
const NAME_COLOUR: Color = Color(1.0, 0.953, 0.816)
const NAME_DARK: Color = Color(0.043, 0.035, 0.082)
const NAME_SIZE: int = 14
const NAME_SCALE: float = 2.0
## The dusk behind a name: its rows (of the name's own pixels), and px from its top to the name's foot.
const NAME_DUSK: int = 17
const NAME_RISE: float = 27.0

var _world: ShaderMaterial = ShaderMaterial.new()
var _swirl: ShaderMaterial = ShaderMaterial.new()
var _behind: LifeScript = null
var _before: LifeScript = null
var _stones: Node2D = null
var _shadows: Node2D = null
var _names: Node2D = null
var _figures: Array[JourneyFigure] = []
var _waiters: Array[WaiterScript] = []
var _view: JourneyView = null
var _sheet: Texture2D = null
## Every stone: where it lies, how far along the whole road, and which stretch's it is.
var _stone_at: PackedVector2Array = PackedVector2Array()
var _stone_along: PackedFloat32Array = PackedFloat32Array()
var _stone_of: PackedByteArray = PackedByteArray()
## How awake each place was shown last.
var _awake: PackedFloat32Array = PackedFloat32Array()
## The stones gold already, and when the last one began to turn (the picture's clock).
var _gold: int = 0
var _turned: float = 0.0


static func part(name: StringName) -> Rect2:
	var box: Array = (PARTS.data as Dictionary)[String(name)]
	return Rect2(float(box[0]), float(box[1]), float(box[2]), float(box[3]))


## Its shaders compiled behind the first loading screen (the HUD asks as it is made).
static func warm() -> void:
	ShaderWarmupScript.want(PAINTING, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(RIBBONS, ShaderWarmupScript.RECT)


func pictures() -> Array[String]:
	return [WORLD, LAMPS, PLACES, PARTS_SHEET, NOISE]


func sound_of(moment: StringName) -> StringName:
	return SOUNDS.get(moment, &"")


func ground() -> Color:
	return Color(0.028, 0.024, 0.055)


func begin(view: JourneyView) -> void:
	_view = view
	_sheet = held[PARTS_SHEET]
	_world.shader = PAINTING
	_world.set_shader_parameter(&"lamps", held[LAMPS])
	_world.set_shader_parameter(&"places", held[PLACES])
	_world.set_shader_parameter(&"noise", held[NOISE])
	_world.set_shader_parameter(&"gate", view.road.gate(view.here))
	_world.set_shader_parameter(&"reach", view.road.places[view.here].reach)
	var world := Sprite2D.new()
	world.centered = false
	world.texture = held[WORLD]
	# The shader keeps the art's pixels sharp itself.
	world.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	world.material = _world
	add_child(world)
	_swirl.shader = RIBBONS
	_swirl.set_shader_parameter(&"noise", held[NOISE])
	_swirl.set_shader_parameter(&"size", SHAFT.size)
	var ribbons := ColorRect.new()
	ribbons.position = SHAFT.position
	ribbons.size = SHAFT.size
	ribbons.material = _swirl
	ribbons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ribbons)
	_behind = _life(LifeScript.Layer.BEHIND)
	_lay_stones()
	_stones = _drawn_by(_draw_stones)
	_shadows = _drawn_by(_draw_shadows)
	var actors := Node2D.new()
	actors.y_sort_enabled = true
	add_child(actors)
	for at in range(FIRST, view.road.places.size()):
		var place: JourneyRoad.Place = view.road.places[at]
		if place.figure == &"":
			continue
		actors.add_child(_waiter(&"stray", view.road.at(place.mini), at))
		actors.add_child(_waiter(place.figure, view.road.at(place.boss), at))
	for staff in view.staffs:
		var figure := JourneyFigure.new()
		_figures.append(figure)
		actors.add_child(figure)
	_before = _life(LifeScript.Layer.BEFORE)
	_names = _drawn_by(_draw_names)
	show_view(view, 0.0)


## A layer of its own that `drawing` draws.
func _drawn_by(drawing: Callable) -> Node2D:
	var layer := Node2D.new()
	layer.draw.connect(drawing)
	add_child(layer)
	return layer


func _life(layer: LifeScript.Layer) -> LifeScript:
	var life := LifeScript.new()
	life.layer = layer
	life.sheet = _sheet
	add_child(life)
	return life


func _waiter(figure: StringName, at: Vector2, place: int) -> WaiterScript:
	var waiter := WaiterScript.new()
	waiter.stand(_sheet, figure, at, place, _waiters.size())
	_waiters.append(waiter)
	return waiter


func show_view(view: JourneyView, _delta: float) -> void:
	_world.set_shader_parameter(&"clock", view.time)
	_swirl.set_shader_parameter(&"clock", view.time)
	_show_awake(view)
	var party: Vector2 = Vector2.ZERO
	for index in _figures.size():
		_figures[index].wear(view.staffs[index])
		party += view.staffs[index].foot
	_world.set_shader_parameter(&"party", party / maxf(float(_figures.size()), 1.0) - Vector2(0.0, 24.0) if not _figures.is_empty() else Vector2(-500.0, 0.0))
	for waiter in _waiters:
		waiter.show_at(view.time, view.beaten[waiter.place] != 0, view.awake[waiter.place])
	_behind.show_view(view)
	_before.show_view(view)
	_count_gold(view)
	_shadows.queue_redraw()
	if view.named < 1.0 or view.time < 1.0:
		_names.queue_redraw()


func _show_awake(view: JourneyView) -> void:
	if view.awake == _awake:
		return
	_awake = view.awake.duplicate()
	var whole: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
	var waking: PackedFloat32Array = whole.duplicate()
	for at in 5:
		var awake: float = view.awake[FIRST + at]
		if awake >= 1.0:
			whole[at] = 1.0
		elif awake > 0.0:
			waking[at] = 1.0
	_world.set_shader_parameter(&"awake_low", Vector3(whole[0], whole[1], whole[2]))
	_world.set_shader_parameter(&"awake_high", Vector2(whole[3], whole[4]))
	_world.set_shader_parameter(&"waking_low", Vector3(waking[0], waking[1], waking[2]))
	_world.set_shader_parameter(&"waking_high", Vector2(waking[3], waking[4]))
	_world.set_shader_parameter(&"waking", fposmod(view.awake[view.here], 1.0))


func _lay_stones() -> void:
	for at in range(FIRST, _view.road.places.size()):
		var place: JourneyRoad.Place = _view.road.places[at]
		var count: int = int((place.to - place.from) / STONES_APART)
		for stone in count:
			var along: float = lerpf(place.from, place.to, (float(stone) + 0.5) / float(count))
			_stone_at.append(_view.road.at(along).floor())
			_stone_along.append(along)
			_stone_of.append(at)


func _count_gold(view: JourneyView) -> void:
	var gold: int = _stone_along.bsearch(view.walked)
	if gold != _gold:
		_gold = gold
		_turned = view.time
	# Redrawn as one turns, and for the shimmer that runs along what is still to walk.
	_stones.queue_redraw()


func _draw_stones() -> void:
	var gold: Rect2 = part(&"stone_gold")
	var near: Rect2 = part(&"stone_near")
	var far: Rect2 = part(&"stone_far")
	for index in _stone_at.size():
		var from: Rect2 = gold if index < _gold else near if _stone_of[index] == _view.here else far
		var box := Rect2(_stone_at[index] - from.size * 0.5, from.size)
		var colour: Color = Color.WHITE
		if index == _gold - 1:
			# The newest springs up as it is stepped on.
			var since: float = clampf((_view.time - _turned) / TURN_TIME, 0.0, 1.0)
			box.position.y -= roundf(4.0 * sin(PI * since))
		elif index >= _gold:
			var wave: float = fposmod(float(index - _gold) - _view.time * 9.0, 26.0)
			colour = Color.WHITE * (1.0 + 0.55 * maxf(1.0 - absf(wave - 3.0) / 3.0, 0.0))
			colour.a = 1.0
		_stones.draw_texture_rect_region(_sheet, box, from, colour)


func _draw_shadows() -> void:
	for staff in _view.staffs:
		var wide: float = 13.0 - staff.lift * 0.3
		_shadows.draw_set_transform(staff.foot, 0.0, Vector2(1.0, 0.32))
		_shadows.draw_circle(Vector2.ZERO, wide, Color(0.05, 0.035, 0.10, 0.55 - staff.lift * 0.012))
	_shadows.draw_set_transform(Vector2.ZERO)


## The names of the places come to: the ones behind stand, the new one's letters rise into place one after another.
func _draw_names() -> void:
	for at in range(FIRST, _view.here + 1):
		_draw_name(_view.road.places[at], _view.named if at == _view.here else 1.0, at == _view.here)


func _draw_name(place: JourneyRoad.Place, share: float, here: bool) -> void:
	var font: Font = UiText.font()
	var wide: float = font.get_string_size(place.name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, NAME_SIZE).x
	var corner: Vector2 = (place.label - Vector2(wide * NAME_SCALE * 0.5, 0.0)).round()
	# A dusk behind it, so that it reads over whatever is painted there.
	var dusk: float = smoothstep(0.0, 0.5, share) * (0.78 if here else 0.62)
	for row in NAME_DUSK:
		var thin: float = absf(float(row) + 0.5 - float(NAME_DUSK) * 0.5) / (float(NAME_DUSK) * 0.5)
		var half: float = wide * NAME_SCALE * 0.5 + 20.0 - 14.0 * thin * thin
		_names.draw_rect(Rect2(place.label.x - half, corner.y - NAME_RISE + float(row) * NAME_SCALE, half * 2.0, NAME_SCALE).abs(), Color(NAME_DARK, dusk * (1.0 - thin * thin * thin)))
	var letters: int = place.name.length()
	var along: float = 0.0
	for index in letters:
		var letter: String = place.name.substr(index, 1)
		var risen: float = smoothstep(0.0, 1.0, clampf(share * float(letters + 5) / 5.0 - float(index) / 5.0, 0.0, 1.0))
		_names.draw_set_transform(corner + Vector2(along * NAME_SCALE, roundf(8.0 * (1.0 - risen))), 0.0, Vector2.ONE * NAME_SCALE)
		var alpha: float = risen * (1.0 if here else 0.8)
		for off: Vector2 in [Vector2(-1.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, -1.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.5, 0.0), Vector2(1.5, 1.0)]:
			_names.draw_string(font, off, letter, HORIZONTAL_ALIGNMENT_LEFT, -1.0, NAME_SIZE, Color(NAME_DARK, alpha))
		# Twice, a picture's pixel apart: the thin face is too thin on a picture.
		for off: Vector2 in [Vector2.ZERO, Vector2(0.5, 0.0)]:
			_names.draw_string(font, off, letter, HORIZONTAL_ALIGNMENT_LEFT, -1.0, NAME_SIZE, Color(NAME_COLOUR, alpha))
		along += font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1.0, NAME_SIZE).x
	_names.draw_set_transform(Vector2.ZERO)
