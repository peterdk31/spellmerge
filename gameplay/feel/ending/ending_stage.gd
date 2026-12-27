extends CanvasLayer
## The ending's near pictures, over the whole screen (docs/milestones/wizards-castle.md, "The ending"): the one he took goes
## up past his robe and his beard to his face; and, after he let the Favourite go, the shaft it falls down behind the
## credits (the HUD's, hud/panels/ending/), and the bottom, where it lies as all of them come after it. The same shaft the
## intro's staffs fell down. Drawn in the art's own pixels, a function of the ending's seconds (`EndingClock`).
##
## In the farewell nobody lifts anybody: the party itself falls behind the credits, and lands on its feet at the bottom.
##
## Between the room and these the dark closes and opens (`iris.gdshader`), and one picture always follows the other the
## same way: up to him, down again. View only.

const DoubleScript := preload("res://gameplay/feel/ending/staff_double.gd")
const FallenScript := preload("res://gameplay/feel/ending/fallen_favourite.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const ArtScript := preload("res://gameplay/feel/ending/ending_art.gd")
const IRIS: Shader = preload("res://gameplay/feel/ending/iris.gdshader")
const KEEPER: Texture2D = preload("res://content/props/runekeeper/smoulder@2x.png")

const VIEW_ONLY: bool = true

## Over the world, its split views, their fades and signs and the party map (9, before it in the tree), under the HUD (10).
const LAYER: int = 9
## The picture, in the art's pixels; a layout pixel is two of them.
const SIZE: Vector2 = Vector2(1280.0, 720.0)
const ART: float = 0.5
const DARK := Color(0.02, 0.016, 0.04)

## Him, once we are up there: his picture's corner, where on it his eyes, brows and moustache are, and how far up he is
## while we still pass his knees.
const HE_AT: Vector2 = Vector2(470.0, -6.0)
const EYES_AT: Vector2 = Vector2(170.0, 276.0)
const BROW_AT: Array[Vector2] = [Vector2(166.0, 254.0), Vector2(302.0, 254.0)]
const MOUSTACHE_AT: Vector2 = Vector2(172.0, 404.0)
const BELOW: float = -760.0
## His hand up: a frame's corner, and where in it the grip of the one he holds is: its stem before his thumb, behind his
## fingertip. Its frames: finger and thumb slid past each other, from the one side to the other (tools/castle_art/hand.py,
## ROLLS), so what they hold rolls, at most HAND_ROLLS radians either way.
const HAND_AT: Vector2 = Vector2(-124.0, 78.0)
const HAND_PINCH: Vector2 = Vector2(574.0, 226.0)
const HAND_FRAMES: int = 5
const HAND_ROLLS: float = 0.24
## Seconds into the beat LIFTS his hand comes up out of the dark, and how far from its place it goes up with us till we
## are at his face.
const HAND_COMES: float = 2.0
const HAND_WITH_US: Vector2 = Vector2(196.0, 74.0)
## How much bigger than in play the one he holds is drawn: we are as near as he is (whole pixels, as the boss intros'
## portraits).
const NEAR: float = 2.0
## How high the dark at the picture's foot is there.
const FOOT: float = 170.0
## His candle's light (its middle, how far it reaches).
const CANDLE_AT: Vector2 = Vector2(150.0, 700.0)
const CANDLE_REACH: float = 620.0
## His eyes' frames.
enum { AT_IT, LOWER, NARROW, SHUT, WIDE, BEFORE_HIM, TO_THE_HOLE, AWAY }
## Seconds into the beat FACE: he blinks, it does, he says it, he has said it.
const HE_BLINKS: float = 1.35
const IT_BLINKS: float = 2.55
const SAYS: float = EndingBeats.HE_SAYS
const SAID: float = 4.1
## When he blinks, and his words: when each begins after SAYS and how long it is.
const BLINKS: Array[float] = [HE_BLINKS, 4.62]
const WORDS: Array[Vector2] = [Vector2(0.0, 0.22), Vector2(0.52, 0.20), Vector2(0.76, 0.28)]

## The shaft: how fast it goes by (px a second), where the walls stand, and the Favourite before them.
const RUSH: float = 620.0
const RIGHT_WALL_X: float = 890.0
const FALLS_AT: Vector2 = Vector2(826.0, 372.0)
## The eyes in its walls: where each is (x, and how far down the walls' round), its row and its look.
const WATCHERS: Array[Vector4] = [Vector4(214, 160, 3, 5), Vector4(130, 900, 4, 5), Vector4(1050, 420, 4, 3), Vector4(1130, 1240, 3, 3), Vector4(236, 1500, 5, 5), Vector4(1010, 1720, 4, 3)]
const WATCHERS_ROUND: float = 2100.0
## The bottom: the floor's far edge, where the Favourite lies on it, the Runekeeper's feet, and the middle of the light
## that falls down the shaft.
const FLOOR_Y: float = 450.0
const LIES_AT: Vector2 = Vector2(716.0, 566.0)
const KEEPER_AT: Vector2 = Vector2(430.0, 552.0)
const BEAM_X: float = 700.0
## Seconds into the beat BOTTOM: it lands; the first of the party comes, the next after each, the one he took last.
const LANDS: float = 0.35
const FIRST_COMES: float = 1.7
const EACH_COMES: float = 0.2
const LAST_WAITS: float = 0.35
const COMES_FOR: float = 0.85
const COMES_TO: Array[Vector2] = [Vector2(548.0, 690.0), Vector2(664.0, 704.0), Vector2(792.0, 698.0), Vector2(900.0, 684.0)]
## The farewell: where each of the party falls before the shaft's right side, never over the credits, by the order they went; the seconds between
## two that come into the picture, and between two that land.
const PARTY_AT: Array[Vector2] = [Vector2(796.0, 290.0), Vector2(868.0, 440.0), Vector2(780.0, 570.0), Vector2(872.0, 150.0)]
## Where each looks in turn as it falls: down, at the others (mirrored on the right), down, up to where they came from.
const GLANCES: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const EACH_ENTERS: float = 0.35
const EACH_LANDS: float = 0.22
## Seconds the last yards to the floor take.
const LAST_YARDS: float = 0.8
## Seconds the lid takes to close at the end, and (skipped) at once; how long it stays, and to open.
const SHUTS: float = 0.7
const SHUTS_NOW: float = 0.25
const STAYS: float = 1.2
const OPENS: float = 0.5

## How far the picture shakes now (the art's pixels).
var shake: Vector2 = Vector2.ZERO

var _page: Node2D = Node2D.new()
var _iris: ColorRect = ColorRect.new()
var _iris_paint: ShaderMaterial = ShaderMaterial.new()
var _near: Node2D = Node2D.new()
var _study: Sprite2D = null
var _he: Node2D = Node2D.new()
var _eyes: Sprite2D = null
var _brows: Array[Sprite2D] = []
var _moustache: Sprite2D = null
var _hand: Sprite2D = null
var _thumb: Sprite2D = null
var _glow: Sprite2D = null
var _double: DoubleScript = DoubleScript.new()
var _shaft: Node2D = Node2D.new()
var _back: Sprite2D = null
var _walls: Array[Sprite2D] = []
var _watchers: Array[Sprite2D] = []
var _beam: Polygon2D = Polygon2D.new()
var _motes: Node2D = Node2D.new()
var _floor: Sprite2D = null
var _keeper: Sprite2D = null
var _ember: Sprite2D = null
var _comers: Array[DoubleScript] = []
var _lid: ColorRect = ColorRect.new()
## The Favourite, once the room let it go.
var _fallen: FallenScript = null
## The seats that come down after it, the one he took last.
var _coming: PackedInt32Array = PackedInt32Array()
## The sprites that show the ending's own pictures, and which.
var _dressed: Dictionary[Sprite2D, String] = {}
## How dark the lid is, and the seconds since the ending closed (-1: it is on).
var _dark: float = 0.0
var _closed_for: float = -1.0
var _seconds: float = 0.0
var _rushed: float = 0.0


func _init() -> void:
	layer = LAYER
	visible = false
	ShaderWarmupScript.want(IRIS, ShaderWarmupScript.RECT)


func _ready() -> void:
	_page.scale = Vector2.ONE * ART
	add_child(_page)
	_iris_paint.shader = IRIS
	_iris_paint.set_shader_parameter(&"size", SIZE)
	_iris_paint.set_shader_parameter(&"dark", DARK)
	_iris.material = _iris_paint
	_iris.size = SIZE
	_page.add_child(_iris)
	_make_near()
	_make_shaft()
	_lid.color = DARK
	_lid.size = SIZE
	_page.add_child(_lid)
	for rect: ColorRect in [_iris, _lid]:
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PictureGrid.keep_fitted(self)


func _make_near() -> void:
	_page.add_child(_near)
	_study = _drawn(ArtScript.STUDY, _near)
	_near.add_child(_he)
	_drawn(ArtScript.WIZARD, _he)
	_eyes = _drawn(ArtScript.EYES, _he, EYES_AT)
	_eyes.vframes = AWAY + 1
	for side in 2:
		var brow: Sprite2D = _drawn(ArtScript.BROWS, _he, BROW_AT[side])
		brow.hframes = 2
		brow.frame = side
		_brows.append(brow)
	_moustache = _drawn(ArtScript.MOUSTACHE, _he, MOUSTACHE_AT)
	_glow = _light(_near, Color(1.0, 0.52, 0.20), CANDLE_REACH)
	_thumb = _drawn(ArtScript.THUMB, _near)
	_near.add_child(_double)
	_double.scale = Vector2.ONE * NEAR / ART
	_hand = _drawn(ArtScript.HAND_UP, _near)
	_thumb.hframes = HAND_FRAMES
	_hand.hframes = HAND_FRAMES
	# The light is his candle's: under it all goes off into the dark, where his words are.
	var foot: Sprite2D = _picture(_fade_down(), _near, Vector2(-20.0, SIZE.y - FOOT))
	foot.scale = Vector2(SIZE.x + 40.0, FOOT + 20.0) / foot.texture.get_size()
	foot.modulate.a = 0.92


func _make_shaft() -> void:
	_page.add_child(_shaft)
	_back = _drawn(ArtScript.BACK, _shaft, Vector2(300.0, 0.0))
	_back.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_back.region_enabled = true
	_beam.polygon = PackedVector2Array([Vector2(-60.0, 0.0), Vector2(60.0, 0.0), Vector2(210.0, 700.0), Vector2(-210.0, 700.0)])
	_beam.vertex_colors = PackedColorArray([Color(0.44, 0.36, 0.28, 0.75), Color(0.44, 0.36, 0.28, 0.75), Color(0.3, 0.26, 0.3, 0.0), Color(0.3, 0.26, 0.3, 0.0)])
	var adds := CanvasItemMaterial.new()
	adds.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_beam.material = adds
	for side in 2:
		var wall: Sprite2D = _drawn(ArtScript.WALL, _shaft, Vector2(0.0 if side == 0 else RIGHT_WALL_X, 0.0))
		wall.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		wall.region_enabled = true
		wall.flip_h = side == 1
		_walls.append(wall)
	for watcher in WATCHERS:
		var eyes: Sprite2D = _picture(Face.EYES_SHEET, _shaft)
		eyes.hframes = Face.EYES_SHEET.get_width() / Face.FRAME.x
		eyes.vframes = Face.EYES_SHEET.get_height() / Face.FRAME.y
		eyes.frame_coords = Vector2i(int(watcher.w), int(watcher.z))
		_watchers.append(eyes)
	_floor = _drawn(ArtScript.BOTTOM, _shaft)
	_shaft.add_child(_beam)
	_keeper = _picture(KEEPER, _shaft)
	_keeper.hframes = 8
	_ember = _light(_shaft, Color(1.0, 0.5, 0.16), 90.0)
	_motes.draw.connect(_draw_motes)
	_shaft.add_child(_motes)
	for seat in COMES_TO.size():
		var comer := DoubleScript.new()
		comer.scale = Vector2.ONE / ART
		comer.visible = false
		_shaft.add_child(comer)
		_comers.append(comer)


## The sprite of the ending's picture at `path` (`ArtScript`), bare until `wear`.
func _drawn(path: String, parent: Node, at: Vector2 = Vector2.ZERO) -> Sprite2D:
	var made: Sprite2D = _picture(null, parent, at)
	_dressed[made] = path
	return made


## Its pictures put on (null: taken off).
func wear(art: ArtScript) -> void:
	for sprite: Sprite2D in _dressed:
		sprite.texture = art.picture(_dressed[sprite]) if art != null else null


## `art`'s size (1 without one).
static func _size_of(art: Texture2D) -> Vector2:
	return art.get_size() if art != null else Vector2.ONE


func _picture(art: Texture2D, parent: Node, at: Vector2 = Vector2.ZERO) -> Sprite2D:
	var made := Sprite2D.new()
	made.texture = art
	made.centered = false
	made.position = at
	made.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(made)
	return made


## A soft round of light `reach` px far, added to what is under it.
func _light(parent: Node, tint: Color, reach: float) -> Sprite2D:
	var run := Gradient.new()
	run.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	run.colors = PackedColorArray([Color(tint, 0.55), Color(tint, 0.20), Color(tint, 0.0)])
	var round_light := GradientTexture2D.new()
	round_light.gradient = run
	round_light.width = 128
	round_light.height = 128
	round_light.fill = GradientTexture2D.FILL_RADIAL
	round_light.fill_from = Vector2(0.5, 0.5)
	round_light.fill_to = Vector2(1.0, 0.5)
	var made := Sprite2D.new()
	made.texture = round_light
	made.scale = Vector2.ONE * reach / 64.0
	var adds := CanvasItemMaterial.new()
	adds.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	made.material = adds
	parent.add_child(made)
	return made


static func _fade_down() -> GradientTexture2D:
	var run := Gradient.new()
	run.colors = PackedColorArray([Color(DARK, 0.0), DARK])
	var fade := GradientTexture2D.new()
	fade.gradient = run
	fade.width = 4
	fade.height = 128
	fade.fill_to = Vector2(0.0, 1.0)
	return fade


## A new ending.
func open() -> void:
	visible = true
	_closed_for = -1.0
	_dark = 0.0
	_rushed = 0.0
	shake = Vector2.ZERO


## The seats `coming` down at its end, in their order, with every seat's ramp and body (null: a plain staff).
func cast(coming: PackedInt32Array, ramps: PackedInt32Array, bodies: Array[Actor]) -> void:
	_coming = coming
	for i in coming.size():
		if bodies[coming[i]] != null:
			_comers[i].copy(bodies[coming[i]])
		else:
			_comers[i].wear(ramps[coming[i]])


## The one he holds up to his face (null: a plain staff).
func take(taken: Actor) -> void:
	if taken != null:
		_double.copy(taken)
	else:
		_double.wear(0)


## The Favourite falls here now.
func let_fall(fallen: FallenScript) -> void:
	if _fallen != null:
		_fallen.queue_free()
	_fallen = fallen
	if _fallen != null:
		_shaft.add_child(_fallen)
		_shaft.move_child(_fallen, _motes.get_index())
		_fallen.scale = Vector2.ONE / ART
		_fallen.z_index = 0


## The ending is over (or skipped): the lid shuts, stays a moment, and opens on whatever is there then.
func close() -> void:
	if visible and _closed_for < 0.0:
		_closed_for = 0.0


func is_closing() -> bool:
	return _closed_for >= 0.0


## The lid is over everything, or there is nothing to cover.
func is_shut() -> bool:
	return not visible or _closed_for >= SHUTS_NOW


## Gone at once, with no lid.
func drop() -> void:
	let_fall(null)
	visible = false
	_closed_for = -1.0


func is_shut_down() -> bool:
	return not visible


## The picture is all its own: nothing of the room is seen.
func covers(clock: EndingClock) -> bool:
	return visible and (_closed_for >= 0.0 or clock.since(EndingBeats.LIFTS) > 3.0 and clock.since(EndingBeats.DROPS) < 0.0 or clock.beat() >= EndingBeats.CREDITS)


## A drawn frame of `clock`, `delta` seconds on; `on_hand` and `on_hole` are where those are drawn (layout pixels).
func step(clock: EndingClock, on_hand: Vector2, on_hole: Vector2, delta: float) -> void:
	if not visible:
		return
	_seconds += delta
	if _closed_for >= 0.0:
		_step_closed(delta)
		return
	_step_iris(clock, on_hand, on_hole)
	_step_near(clock, delta)
	_step_shaft(clock, delta)
	_dark = clock.eased(EndingBeats.BOTTOM, EndingBeats.SECONDS[EndingBeats.BOTTOM] - SHUTS - 0.1, EndingBeats.SECONDS[EndingBeats.BOTTOM] - 0.1)
	_lid.color.a = _dark
	_page.position = shake * ART


func _step_closed(delta: float) -> void:
	_closed_for += delta
	_dark = maxf(_dark, smoothstep(0.0, SHUTS_NOW, _closed_for))
	_lid.color.a = _dark
	if _closed_for < SHUTS_NOW:
		return
	# Shut: what was under it goes.
	for part: CanvasItem in [_iris, _near, _shaft]:
		part.visible = false
	let_fall(null)
	_lid.color.a = 1.0 - smoothstep(STAYS, STAYS + OPENS, _closed_for - SHUTS_NOW)
	if _closed_for > SHUTS_NOW + STAYS + OPENS:
		visible = false
		_closed_for = -1.0


func _step_iris(clock: EndingClock, on_hand: Vector2, on_hole: Vector2) -> void:
	var lifts: float = clock.since(EndingBeats.LIFTS)
	var drops: float = clock.since(EndingBeats.DROPS)
	var middle: Vector2 = on_hand
	var reach: float = lerpf(1100.0, 330.0, smoothstep(0.2, 1.7, lifts))
	reach = lerpf(reach, -160.0, smoothstep(1.7, 2.7, lifts))
	if drops > 0.0:
		middle = on_hole
		reach = lerpf(-160.0, 1100.0, 1.0 if clock.farewell else smoothstep(0.35, 1.6, drops))
		reach = lerpf(reach, -160.0, smoothstep(3.1, 4.3, drops))
	_iris.visible = reach < 1090.0
	_iris_paint.set_shader_parameter(&"middle", middle / ART)
	_iris_paint.set_shader_parameter(&"reach", reach)


## Up past him to his face, and what he does there.
func _step_near(clock: EndingClock, delta: float) -> void:
	var lifts: float = clock.since(EndingBeats.LIFTS)
	var on: float = clock.since(EndingBeats.FACE)
	var off: float = clock.since(EndingBeats.DROPS)
	_near.visible = lifts > 1.5 and off < 0.5 and not clock.farewell
	if not _near.visible:
		return
	# Up (he comes down the picture) and, at the end, down again.
	var up: float = smoothstep(2.3, EndingBeats.SECONDS[EndingBeats.LIFTS] + 1.1, lifts)
	var down: float = pow(clampf((on - EndingBeats.SECONDS[EndingBeats.FACE] + 0.5) / 0.9, 0.0, 1.0), 2.0)
	var breath: float = sin(_seconds * 1.7) * 2.0
	_he.position = (HE_AT + Vector2(0.0, lerpf(BELOW, 0.0, up) - 900.0 * down + breath)).round()
	_study.position = Vector2(0.0, lerpf(-240.0, -30.0, up) - 200.0 * down).round()
	var flicker: float = 0.90 + 0.06 * sin(_seconds * 11.0) + 0.04 * sin(_seconds * 23.0 + 1.0)
	_study.modulate = Color(0.34, 0.25, 0.26).lerp(Color(0.40, 0.29, 0.27), flicker) * Color(1.0, 1.0, 1.0, smoothstep(2.3, 3.3, lifts))
	_he.modulate = Color(1.0, 0.95, 0.90) * Color(flicker, flicker, flicker, 1.0) if up > 0.99 else Color(1.0, 0.95, 0.90).lerp(Color(0.62, 0.55, 0.60), 1.0 - up)
	# Out of the dark, never seen through.
	_he.modulate = DARK.lerp(_he.modulate, smoothstep(2.4, 3.2, lifts))
	_he.modulate.a = smoothstep(2.2, 2.5, lifts)
	_glow.position = CANDLE_AT + Vector2(0.0, -500.0 * down)
	_glow.modulate = Color(flicker, flicker, flicker, up)
	# Off into the dark, never seen through; then the dark opens on his room.
	var lit: float = 1.0 - smoothstep(-0.05, 0.36, off)
	_near.modulate = Color(lit, lit, lit, 1.0 - smoothstep(0.36, 0.48, off))
	_step_face(on, up)
	# The hand comes up out of the dark with the one it holds, and we go up with them.
	var rises: float = smoothstep(HAND_COMES, HAND_COMES + 1.2, lifts)
	var with_us: Vector2 = HAND_WITH_US * (1.0 - smoothstep(-0.8, 1.1, on))
	var sway := Vector2(sin(_seconds * 0.9) * 3.0, sin(_seconds * 1.3 + 1.0) * 4.0)
	# He holds it a little nearer, to look.
	var nearer: Vector2 = Vector2(34.0, -22.0) * smoothstep(1.6, 2.5, on)
	_hand.position = (HAND_AT + with_us + nearer + sway + Vector2(0.0, 760.0 * (1.0 - rises) - 900.0 * down)).round()
	_thumb.position = _hand.position
	# He turns it a little, to see it from both sides.
	var rolled: float = -smoothstep(0.5, 1.1, on) + 2.0 * smoothstep(1.45, 2.15, on) - smoothstep(2.75, 3.3, on)
	_hand.frame = clampi(roundi((rolled + 1.0) * 0.5 * float(HAND_FRAMES - 1)), 0, HAND_FRAMES - 1)
	_thumb.frame = _hand.frame
	_double.look = Vector2i(1, -1) if on < 4.7 else Vector2i(1, 0)
	_double.mood = Face.Mood.RAISED if on < IT_BLINKS + 0.2 else Face.Mood.NEUTRAL
	_double.shut = on > IT_BLINKS and on < IT_BLINKS + 0.14 or on > IT_BLINKS + 0.28 and on < IT_BLINKS + 0.40
	_double.lay(_hand.position + HAND_PINCH, HAND_ROLLS * rolled + 0.02 * sin(_seconds * 1.1), delta)


func _step_face(on: float, up: float) -> void:
	var eyes: int = BEFORE_HIM
	if on > 4.72:
		eyes = TO_THE_HOLE
	elif on > SAID + 0.35:
		eyes = LOWER
	elif on > IT_BLINKS + 0.24:
		eyes = WIDE if on < SAID else AT_IT
	elif on > 1.95:
		eyes = NARROW
	elif on > 1.8:
		eyes = LOWER
	elif on > HE_BLINKS:
		eyes = AT_IT
	for blink: float in BLINKS:
		var into: float = absf(on - blink)
		if into < 0.06:
			eyes = SHUT
		elif into < 0.11:
			eyes = NARROW
	_eyes.frame = eyes
	var knit: float = smoothstep(1.7, 2.0, on) - smoothstep(IT_BLINKS + 0.2, IT_BLINKS + 0.34, on)
	var lifted: float = smoothstep(IT_BLINKS + 0.2, IT_BLINKS + 0.36, on) - 0.6 * smoothstep(SAID, SAID + 0.6, on)
	_brows[0].position = (BROW_AT[0] + Vector2(3.0 * knit, 9.0 * knit - 12.0 * lifted)).round()
	_brows[1].position = (BROW_AT[1] + Vector2(-3.0 * knit, 6.0 * knit - 7.0 * lifted)).round()
	# "Huh. Still works.": a breath, then two words.
	var talk: float = 0.0
	for word: Vector2 in WORDS:
		var into: float = (on - SAYS - word.x) / word.y
		if into > 0.0 and into < 1.0:
			talk = sin(into * PI)
	_moustache.position = (MOUSTACHE_AT + Vector2(0.0, -7.0 * talk)).round()
	_moustache.visible = up > 0.0


## Down the shaft behind the credits, and what is at its bottom.
func _step_shaft(clock: EndingClock, delta: float) -> void:
	var drops: float = clock.since(EndingBeats.DROPS)
	var on: float = clock.since(EndingBeats.CREDITS)
	var bottom: float = clock.since(EndingBeats.BOTTOM)
	_shaft.visible = drops > EndingBeats.SECONDS[EndingBeats.DROPS] - 0.2
	if not _shaft.visible:
		return
	_shaft.modulate.a = smoothstep(-0.2, 1.0, on)
	var slows: float = 1.0 - smoothstep(-0.5, LANDS, bottom)
	_rushed += RUSH * slows * delta
	# The floor comes up under it, and the walls end over it.
	var floor_y: float = FLOOR_Y + 560.0 * (1.0 - _eases_out((bottom + 0.9) / (0.9 + LANDS)))
	var walls_end: float = minf(floor_y - 250.0, SIZE.y) if bottom > -0.9 else SIZE.y
	for wall in _walls:
		wall.region_rect = Rect2(0.0, roundf(fmod(_rushed, _size_of(wall.texture).y)), _size_of(wall.texture).x, maxf(walls_end, 1.0))
	_back.region_rect = Rect2(0.0, roundf(fmod(_rushed * 0.8, _size_of(_back.texture).y)), 680.0, maxf(walls_end, 1.0))
	for i in _watchers.size():
		var y: float = fposmod(WATCHERS[i].y - _rushed, WATCHERS_ROUND) - 60.0
		_watchers[i].position = Vector2(WATCHERS[i].x, y).round()
		_watchers[i].visible = y < walls_end - 40.0
	_floor.position = Vector2(0.0, roundf(floor_y))
	_floor.visible = floor_y < SIZE.y
	_floor.modulate = Color(0.62, 0.58, 0.70)
	_step_keeper(floor_y)
	# The light from where it came from: less and less of it; at the bottom, the hole far up.
	var far: float = smoothstep(0.0, 9.0, on)
	_beam.position = Vector2(lerpf(660.0, BEAM_X, far), 0.0)
	_beam.modulate.a = lerpf(1.0, 0.45, far)
	_step_fallen(on, bottom)
	if clock.farewell:
		_step_party(on, bottom, delta)
	else:
		_step_comers(bottom, delta)
	_motes.queue_redraw()


func _step_keeper(floor_y: float) -> void:
	var cell := Vector2(KEEPER.get_width() / 8.0, KEEPER.get_height())
	_keeper.frame = posmod(floori(_seconds * 2.0), 8)
	_keeper.position = (KEEPER_AT + Vector2(-cell.x * 0.5, -cell.y + floor_y - FLOOR_Y)).round()
	_keeper.modulate = Color(0.66, 0.60, 0.76)
	_keeper.visible = _floor.visible
	_ember.visible = _floor.visible
	_ember.position = KEEPER_AT + Vector2(7.0, -90.0 + floor_y - FLOOR_Y)
	_ember.modulate = Color.WHITE * (0.75 + 0.25 * sin(_seconds * PI))


func _step_fallen(on: float, bottom: float) -> void:
	if _fallen == null:
		return
	_fallen.hopes = 1.0
	_fallen.look = Vector2i(0, -1) if on < 7.0 else (Vector2i(-1, 0) if on < 15.0 else Vector2i(0, 1))
	# It comes in from above, and turns over slowly, as one who has time to.
	var comes: float = _eases_out(on / 2.2)
	var turn: float = lerpf(0.1, PI + 0.5, smoothstep(0.0, 8.0, on)) + 0.16 * sin(on * 1.3) * smoothstep(1.0, 4.0, on)
	var at: Vector2 = FALLS_AT + Vector2(26.0 * sin(on * 0.8), -640.0 * (1.0 - comes) + 16.0 * sin(on * 1.7))
	var flat: float = PI * 1.5
	# The last yard.
	var lands: float = clampf((bottom + 0.45) / (LANDS + 0.45), 0.0, 1.0)
	at = at.lerp(LIES_AT, lands * lands)
	turn = lerpf(turn, flat, lands * lands)
	var after: float = bottom - LANDS
	if after > 0.0:
		var hop: float = absf(sin(after * 9.0)) * exp(-after * 5.0)
		at = LIES_AT - Vector2(0.0, 26.0 * hop)
		turn = flat + 0.05 * sin(after * 14.0) * exp(-after * 5.0)
		_fallen.look = Vector2i(0, 0) if after < 0.9 else Vector2i(1, -1)
	_fallen.modulate = Color(0.90, 0.85, 0.95).lerp(Color(0.74, 0.69, 0.84), lands)
	_fallen.tumble(at, turn)
	shake = Vector2(sin(after * 71.0), cos(after * 63.0)) * 9.0 * exp(-after * 9.0) if after > 0.0 else Vector2.ZERO


## "Oops.": and here are the others.
func _step_comers(bottom: float, delta: float) -> void:
	for i in _comers.size():
		var comer: DoubleScript = _comers[i]
		var into: float = bottom - comes_at(i, _coming.size())
		comer.visible = i < _coming.size() and into > 0.0
		if not comer.visible:
			continue
		var share: float = minf(into / COMES_FOR, 1.0)
		var to: Vector2 = COMES_TO[i]
		var after: float = maxf(into - COMES_FOR, 0.0)
		var hop: float = absf(sin(after * 11.0)) * exp(-after * 7.0) * 22.0
		var at := Vector2(lerpf(BEAM_X - 40.0 + 28.0 * i, to.x, share), lerpf(-70.0, to.y - 20.0, share * share) - hop)
		comer.look = Vector2i(0, -1) if after <= 0.35 else Vector2i(0, 0)
		comer.mood = Face.Mood.RAISED if after <= 0.35 else Face.Mood.WORRIED
		comer.shut = after > 0.0 and after < 0.3
		comer.modulate = Color(0.92, 0.88, 0.96)
		comer.lay(at, 0.5 * sin(into * 7.0 + i * 2.0) * (1.0 - share * share), delta)


## The farewell: they fall behind the credits, each in its own way and as one who has time to, and land on their feet.
func _step_party(on: float, bottom: float, delta: float) -> void:
	for i in _comers.size():
		var comer: DoubleScript = _comers[i]
		comer.visible = i < _coming.size()
		if not comer.visible:
			continue
		var own: float = float(i)
		var comes: float = _eases_out((on - EACH_ENTERS * own) / 2.4)
		var over: float = smoothstep(4.0 + own * 3.7, 6.4 + own * 3.7, on)
		var at: Vector2 = PARTY_AT[i] + Vector2(18.0 * sin(on * 0.7 + own * 1.9), -760.0 * (1.0 - comes) + 22.0 * sin(on * 1.1 + own * 2.3))
		var turn: float = 0.22 * sin(on * 0.9 + own * 1.7) + TAU * over * (1.0 if i % 2 == 0 else -1.0)
		var lands: float = clampf((bottom - lands_at(i)) / LAST_YARDS + 1.0, 0.0, 1.0)
		var after: float = bottom - lands_at(i)
		at = at.lerp(COMES_TO[i] - Vector2(0.0, 20.0), lands * lands)
		if after > 0.0:
			at.y -= absf(sin(after * 10.0)) * exp(-after * 7.0) * 18.0
		# Round is as it was: only what is left of its sway straightens.
		turn = lerpf(turn, TAU * roundf(turn / TAU), lands * lands)
		comer.look = GLANCES[posmod(floori((on + own * 1.3) / 2.6), GLANCES.size())]
		if PARTY_AT[i].x > 800.0:
			comer.look.x = -comer.look.x
		comer.mood = Face.Mood.RAISED if over > 0.0 and over < 1.0 else Face.Mood.NEUTRAL
		var blink: float = fposmod(on + own * 0.9, 3.4)
		comer.shut = blink < 0.12
		if lands > 0.0:
			# Down, it looks at whoever sits there.
			comer.look = Vector2i(0, 1) if after < 0.5 else Vector2i(-1, -1)
			comer.shut = after > 0.0 and after < 0.18
		comer.modulate = Color(0.92, 0.88, 0.96)
		comer.lay(at, turn, delta)


## When the `i`th of the party lands in the farewell (seconds into the beat BOTTOM).
static func lands_at(i: int) -> float:
	return LANDS + EACH_LANDS * float(i)


## When the `i`th of `count` that come down is let go (seconds into the beat): the last after a moment.
static func comes_at(i: int, count: int) -> float:
	return FIRST_COMES + EACH_COMES * float(i) + (LAST_WAITS if i == count - 1 and count > 1 else 0.0)


## The air that goes by, and the dust where things land: little squares, as all dust here.
func _draw_motes() -> void:
	var slows: float = _rushed
	for i in 34:
		var each: float = fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0)
		var x: float = 372.0 + fposmod(each * 977.0, 1.0) * 550.0
		var speed: float = 0.7 + each * 0.9
		var y: float = SIZE.y - fposmod(each * 1600.0 + slows * speed, 1600.0)
		var long: float = 10.0 + 46.0 * each
		if _floor.visible:
			long *= clampf((_floor.position.y - FLOOR_Y) / 560.0, 0.0, 1.0)
		if long > 3.0 and y > -60.0:
			_motes.draw_rect(Rect2(roundf(x), roundf(y), 2.0, roundf(long)), Color(0.62, 0.55, 0.50, 0.10 + 0.22 * each))


static func _eases_out(share: float) -> float:
	var left: float = 1.0 - clampf(share, 0.0, 1.0)
	return 1.0 - left * left * left
