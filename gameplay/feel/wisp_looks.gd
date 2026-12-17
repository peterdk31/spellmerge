extends MultiMeshInstance2D
## The wisps (the Wisp Swarm card, content/spells/carriers/wisps/; the owner, 2026-12-16: "a loose
## cloud of many tiny, weak motes that drift and flock toward nearby enemies"), drawn by Feel from one
## typed read of them a frame (`SpellsView.wisps`, a `WispView`): nothing here is simulated, and the
## game plays the same without it.
##
## Each wisp is a soft, flickering mote of light, never a straight streak:
## - **its glow**, a soft halo round it (an effect's softness, docs/STYLE.md, "Smooth") in its core
##   colour, breathing and flickering at its own phase;
## - **its body**, a small bright dot in its core colour with a white-hot middle;
## - **its spark**, a speck that circles it, so a hovering cloud swirls even where it stands;
## - **its trail**, its cards' tail motes laid by distance behind it (`births`), as a shot lays its tail.
##
## Nothing pops: a new wisp fades in over FADE_IN seconds from nothing, and a spent one (its row
## FADING, `WispView.fade`) fades out as it swells a little. Its hit is its card's `impact_cue`, its
## end its `end_cue`. Nothing is allocated once its lists are as long as the most wisps seen.
##
## Every wisp is one row of one batch (`Batches.multimesh()`, drawn by `wisp.gdshader`), so a sky
## full of them is one draw (the owner, 2026-12-17: a "nova, Penta, wisp swarm" slowed the game, its
## four circles a wisp thousands of draws a frame).

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const BirthsScript := preload("res://gameplay/feel/births.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const SHADER: Shader = preload("res://gameplay/feel/wisp.gdshader")

const VIEW_ONLY: bool = true

## Where the wisps are drawn among the rest: in the air with the shots.
const AIR_Z: int = ProjectilesScript.DRAW_Z - 1
## Seconds a new wisp takes to fade in.
const FADE_IN: float = 0.18
## Its glow's radius and strength, its body's radius and its white-hot middle's (world pixels).
const GLOW: float = 5.0
const GLOW_ALPHA: float = 0.22
const HALO: float = 2.6
const HALO_ALPHA: float = 0.55
const BODY: float = 1.3
## How much a spent wisp swells as it fades out (a share of its size).
const SWELL: float = 0.6
## Its flicker: how deep (a share of its light) and how fast (radians a second, and a second rate
## beside it so it never repeats plainly).
const FLICKER: float = 0.3
const FLICKER_RATE: float = 17.0
const FLICKER_RATE_2: float = 7.3
## Its spark: how far round it circles, how fast (radians a second) and how big.
const SPARK_RING: float = 3.2
const SPARK_RATE: float = 9.0
const SPARK: float = 0.6
## Pixels of flight for each tail mote of its trail.
const TRAIL_STEP: float = 4.0
## A wisp's square in the batch (world pixels): round its glow at its most swollen, and a pixel more.
const QUAD: float = 2.0 * GLOW * (1.0 + SWELL) + 2.0
## Floats a row holds: its transform (8), its colour (4) and its custom data (4).
const STRIDE: int = 16
## How much of its light its spark has.
const SPARK_ALPHA: float = 0.8

## The wisps drawn this frame (the view read in `step`; the empty one for none).
var _none: WispView = WispView.new()
var _view: WispView = _none
## How many wisps `step` made ready to draw.
var _count: int = 0
## Where each wisp was drawn, by its row of the carrier (`WispView.row`): which wisp it was, in
## which frame, and where; a wisp keeps its row while it lasts, so last frame's place is found at
## once (`_drawn_at`).
var _frame: int = 0
var _row_id: PackedInt64Array = PackedInt64Array()
var _row_frame: PackedInt32Array = PackedInt32Array()
var _row_at: PackedVector2Array = PackedVector2Array()
## Each wisp's colour this frame: its element's, or its caster's ramp's when it has none.
var _colour: PackedColorArray = PackedColorArray()
## Each caster's ramp this frame, asked once a frame (`_ramp_frame` the frame it was asked in).
var _ramp: PackedInt32Array = PackedInt32Array()
var _ramp_frame: PackedInt32Array = PackedInt32Array()
## The batch's rows (STRIDE floats a wisp; grown, never shrunk).
var _rows: PackedFloat32Array = PackedFloat32Array()


func _init() -> void:
	name = "WispLooks"
	z_index = AIR_Z
	z_as_relative = false
	_ramp.resize(ProjectilesScript.ACTORS)
	_ramp_frame.resize(ProjectilesScript.ACTORS)
	_ramp_frame.fill(-1)
	var square := QuadMesh.new()
	square.size = Vector2.ONE
	var made: MultiMesh = BatchesScript.multimesh()
	made.use_colors = true
	made.use_custom_data = true
	made.mesh = square
	made.instance_count = 0
	made.visible_instance_count = 0
	multimesh = made
	var shading := ShaderMaterial.new()
	shading.shader = SHADER
	shading.set_shader_parameter(&"quad", QUAD)
	shading.set_shader_parameter(&"white_hot", Vector3(Palette.WHITE_HOT.r, Palette.WHITE_HOT.g, Palette.WHITE_HOT.b))
	shading.set_shader_parameter(&"glow", GLOW)
	shading.set_shader_parameter(&"glow_alpha", GLOW_ALPHA)
	shading.set_shader_parameter(&"halo", HALO)
	shading.set_shader_parameter(&"halo_alpha", HALO_ALPHA)
	shading.set_shader_parameter(&"body", BODY)
	shading.set_shader_parameter(&"swell", SWELL)
	shading.set_shader_parameter(&"spark_ring", SPARK_RING)
	shading.set_shader_parameter(&"spark", SPARK)
	shading.set_shader_parameter(&"spark_alpha", SPARK_ALPHA)
	material = shading


func _ready() -> void:
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.BATCH)


## Draws the wisps of `view` this frame, their trails into `births` (null: none), in the ramp
## `ramp_of` gives a wisp's caster.
func step(view: WispView, ramp_of: Callable, births: BirthsScript) -> void:
	_view = view if view != null else _none
	_frame += 1
	if _colour.size() < _view.wisps:
		_colour.resize(_view.wisps)
	var rows: int = 0
	for r in _view.wisps:
		var ramp: int = _ramp_for(_view.caster[r], ramp_of)
		_colour[r] = colour_of(_view.core[r], ramp)
		var at: Vector2 = _view.at[r]
		var was: Vector2 = _drawn_at(_view.row[r], _view.id[r], at)
		if births != null and _view.fade[r] <= 0.0:
			_trail(r, was, at, ramp, births)
		if _write_row(rows, r):
			rows += 1
	_count = rows
	multimesh.visible_instance_count = rows
	if rows > 0:
		multimesh.buffer = _rows


## The ramp of `caster` this frame: asked of `ramp_of` once a frame for each caster.
func _ramp_for(caster: int, ramp_of: Callable) -> int:
	if caster < 0 or caster >= _ramp.size():
		return int(ramp_of.call(caster))
	if _ramp_frame[caster] != _frame:
		_ramp_frame[caster] = _frame
		_ramp[caster] = int(ramp_of.call(caster))
	return _ramp[caster]


## Writes wisp `r` of the view as batch row `out` (room made for it), unless it is not seen now
## (false).
func _write_row(out: int, r: int) -> bool:
	var power: float = strength(_view, r)
	if power <= 0.0:
		return false
	if multimesh.instance_count <= out:
		var room: int = maxi(maxi(out + 1, multimesh.instance_count * 2), 64)
		multimesh.instance_count = room
		_rows.resize(room * STRIDE)
	var light: float = power * flicker(_view, r)
	var at: Vector2 = _view.at[r]
	var tint: Color = _colour[r]
	var turn: float = _view.age[r] * SPARK_RATE + float(_view.id[r] % 16) * 0.39
	var i: int = out * STRIDE
	_rows[i] = QUAD
	_rows[i + 1] = 0.0
	_rows[i + 2] = 0.0
	_rows[i + 3] = at.x
	_rows[i + 4] = 0.0
	_rows[i + 5] = QUAD
	_rows[i + 6] = 0.0
	_rows[i + 7] = at.y
	_rows[i + 8] = tint.r
	_rows[i + 9] = tint.g
	_rows[i + 10] = tint.b
	_rows[i + 11] = clampf(light, 0.0, 1.0)
	_rows[i + 12] = clampf(_view.fade[r], 0.0, 1.0)
	_rows[i + 13] = fposmod(turn, TAU) / TAU
	_rows[i + 14] = 0.0
	_rows[i + 15] = 0.0
	return true


## The colour a wisp tinted `tint` (white: no element) of a caster of `ramp` is drawn in: its
## element's, else its caster's ramp's (a seat's hat colour, the enemies' Blight).
static func colour_of(tint: Color, ramp: int) -> Color:
	if not tint.is_equal_approx(Color.WHITE):
		return Color(tint.r, tint.g, tint.b, 1.0)
	return ProjectilesScript.ramp_color(ramp)


## How strongly wisp `r` of `view` is drawn now, 0 to 1: faded in from its birth, out once spent.
static func strength(view: WispView, r: int) -> float:
	return smoothstep(0.0, FADE_IN, view.age[r]) * (1.0 - smoothstep(0.0, 1.0, view.fade[r]))


## Wisp `r`'s flicker now, about 1 (its own phase from its id).
static func flicker(view: WispView, r: int) -> float:
	var phase: float = float(view.id[r] % 64) * 0.731
	var t: float = view.age[r]
	return 1.0 - FLICKER * (0.5 + 0.25 * sin(t * FLICKER_RATE + phase) + 0.25 * sin(t * FLICKER_RATE_2 + phase * 2.1))


## Where the wisp `id` (at carrier row `row`) was drawn last frame, or `now` for one new this frame;
## `now` is kept as where it is drawn this frame.
func _drawn_at(row: int, id: int, now: Vector2) -> Vector2:
	if row >= _row_id.size():
		var was_size: int = _row_id.size()
		var room: int = maxi(row + 1, was_size * 2)
		_row_id.resize(room)
		_row_frame.resize(room)
		_row_at.resize(room)
		for n in range(was_size, room):
			_row_frame[n] = -1
	var was: Vector2 = _row_at[row] if _row_id[row] == id and _row_frame[row] == _frame - 1 else now
	_row_id[row] = id
	_row_frame[row] = _frame
	_row_at[row] = now
	return was


## Wisp `r`'s trail since last frame: its cards' tail motes along the way it came.
func _trail(r: int, was: Vector2, at: Vector2, ramp: int, births: BirthsScript) -> void:
	var length: float = was.distance_to(at)
	if not (length > 0.0):
		return
	var back: Vector2 = (was - at) / length
	var code: int = ProjectilesScript.tail_code(_view.id[r])
	for n in births.roll(length / TRAIL_STEP):
		if not births.add(at.lerp(was, births.dice()), back, code, ramp, _view.look[r], _colour[r], _view.tag[r]):
			return


## How many wisps it drew this frame (tests).
func drawn() -> int:
	return _view.wisps
