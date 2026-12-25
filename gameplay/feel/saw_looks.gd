extends MultiMeshInstance2D
## The saw discs rolling (the Saw Disc card, content/spells/carriers/saw/; the owner, 2026-12-16: "A
## spinning disc that rolls along the floor and hugs walls round corners, grinding anything it passes
## with quick repeated hits"), drawn by Feel from one typed read of them a frame (`SpellsView.saws`, a
## `SawView`): nothing here is simulated, and the game plays the same without it.
##
## Each disc is a toothed steel blade seen from above, turning as fast as it rolls (`SawView.turned`):
## an outline, TEETH raked teeth in its core colour (its element's, else its caster's ramp's), a steel
## face with a darker groove and a hub in its core colour, crisp, at whole art pixels. Where it grinds
## a wall (`SawView.grind`) it throws sparks off the wall, back along the way it came (`births`, the
## plain sparks), SPARK_RATE a second; and its cards' tail motes trail it as a shot's tail does. A disc
## new this frame grows in over GROW seconds and one near the end of its life fades a little
## (`FADE_FROM`), so neither jumps; its stop is its card's `end_cue`. Drawn with the shots, over the
## bodies it grinds. Nothing is allocated once its lists are as long as the most discs seen.
##
## Every disc is one row of one batch (`Batches.multimesh()`, drawn by `saw.gdshader`), so a floor
## full of them is one draw (drawn a call a tooth and a circle, 490 discs were thousands of draws a
## frame).
##
## The loop of `step` runs in the native module where it is built (`MoteKernel.saw_rows`,
## native/src/saw_looks.cpp; the owner, 2026-12-17: "Anything that can be moved into native code and
## yield better performance should do so"): it hands back each disc that needs this script (its
## caster's ramp not yet asked this frame), drawn here by `_one`, about one a caster a frame. The
## GDScript stays the reference and the fallback (`native`; tests/gameplay/feel/test_native_saw_looks.gd
## compares the two).

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const NativeScript := preload("res://core/native/native.gd")
const BirthsScript := preload("res://gameplay/feel/births.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const SHADER: Shader = preload("res://gameplay/feel/saw.gdshader")

const VIEW_ONLY: bool = true

## Drawn with the shots.
const DRAW_Z: int = ProjectilesScript.DRAW_Z - 1
## Its teeth: how many, how far past its rim each tip stands (world pixels) and how far it is raked
## round (radians, the way it turns), at size 1: as many times as long as its spell grew
## (`SawView.grown`), as its radius is.
const TEETH: int = 8
const TOOTH: float = 2.5
const RAKE: float = 0.3
## Its groove and hub, shares of its radius.
const GROOVE: float = 0.6
const HUB: float = 0.32
## Sparks a second where it grinds a wall, and pixels of rolling for each tail mote of its trail.
const SPARK_RATE: float = 70.0
const TRAIL_STEP: float = 4.0
## Seconds a new disc grows in over, from GROW_FROM of its size.
const GROW: float = 0.08
const GROW_FROM: float = 0.4
## The share of its life past which it fades, and how faint it is at its end.
const FADE_FROM: float = 0.85
const FADE_TO: float = 0.45
## How far past its rim a disc's square in the batch reaches (world pixels) at size 1: its outlined
## teeth's tips, and a pixel more (times its size, `SawView.grown`).
const PAD: float = TOOTH + 2.0
## Floats a row holds: its transform (8), its colour (4) and its custom data (4).
const STRIDE: int = 16
## The ramps' slot for a caster past the actors' table (`_ramp_for`).
const SPARE: int = ProjectilesScript.ACTORS

## The discs drawn this frame (the view read in `step`; the empty one for none).
var _none: SawView = SawView.new()
var _view: SawView = _none
## The discs drawn last frame: how many, their ids, where each was and how long each has been drawn;
## and this frame's. `_hint` is where the next disc's search of last frame's lists starts (`_last_of`):
## just past the last one found, as the discs come in the same order frame after frame.
var _last_count: int = 0
var _hint: int = 0
var _last_id: PackedInt64Array = PackedInt64Array()
var _last_at: PackedVector2Array = PackedVector2Array()
var _last_shown: PackedFloat32Array = PackedFloat32Array()
var _next_id: PackedInt64Array = PackedInt64Array()
var _next_at: PackedVector2Array = PackedVector2Array()
var _next_shown: PackedFloat32Array = PackedFloat32Array()
## Each caster's ramp this frame and its colour, asked once a frame (`_ramp_frame` the frame it was
## asked in, `_frame` this one); the last slot (SPARE) is for a caster past the table (none, -1,
## mostly), the one in `_spare_caster`.
var _frame: int = 0
var _ramp: PackedInt32Array = PackedInt32Array()
var _ramp_frame: PackedInt32Array = PackedInt32Array()
var _ramp_colour: PackedColorArray = PackedColorArray()
var _spare_caster: int = -1
## The batch's rows (STRIDE floats a disc; grown, never shrunk).
var _rows: PackedFloat32Array = PackedFloat32Array()
## Whether the loop runs in the native module when it is loaded (`set_native`); the kernel (a
## `MoteKernel`), or null for the GDScript.
var native: bool = true
var _kernel: Object = null
## The discs the kernel handed back to `_one` this frame (tests).
var handed: int = 0


func _init() -> void:
	name = "SawLooks"
	z_index = DRAW_Z
	z_as_relative = false
	_ramp.resize(SPARE + 1)
	_ramp_frame.resize(SPARE + 1)
	_ramp_frame.fill(-1)
	_ramp_colour.resize(SPARE + 1)
	var square := QuadMesh.new()
	square.size = Vector2.ONE
	var made: MultiMesh = BatchesScript.multimesh()
	made.use_colors = true
	made.use_custom_data = true
	made.mesh = square
	made.instance_count = 0
	made.visible_instance_count = 0
	multimesh = made
	# Its steel: Bone's shades (shadow, base, light).
	var steel: PackedColorArray = Palette.shades_of(&"bone")
	var shading := ShaderMaterial.new()
	shading.shader = SHADER
	shading.set_shader_parameter(&"pad", PAD)
	shading.set_shader_parameter(&"teeth", float(TEETH))
	shading.set_shader_parameter(&"tooth", TOOTH)
	shading.set_shader_parameter(&"rake", RAKE)
	shading.set_shader_parameter(&"groove", GROOVE)
	shading.set_shader_parameter(&"hub", HUB)
	shading.set_shader_parameter(&"outline", _rgb(Palette.OUTLINE))
	shading.set_shader_parameter(&"face", _rgb(steel[1]))
	shading.set_shader_parameter(&"shadow", _rgb(steel[0]))
	shading.set_shader_parameter(&"white_hot", _rgb(Palette.WHITE_HOT))
	material = shading


func _ready() -> void:
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.BATCH)
	set_native(native)


## Runs the loop in the native kernel when `on` and the module is loaded, else in GDScript. The
## kernel is handed the numbers it needs and checks the members it reads.
func set_native(on: bool) -> void:
	native = on
	_kernel = null
	var kernel: Object = NativeScript.mote_kernel() if on else null
	if kernel == null:
		return
	var wrong: PackedStringArray = kernel.call(&"check_saw_fields", self, _none, BirthsScript.new())
	if not kernel.call(&"configure_saws", native_numbers()):
		wrong.append("its numbers")
	if not wrong.is_empty():
		push_error("SawLooks: the native MoteKernel does not match this script (%s); running the GDScript" % ", ".join(wrong))
		return
	_kernel = kernel


## The numbers the native loop is handed (`MoteKernel.configure_saws`).
static func native_numbers() -> Dictionary:
	return {
		"STRIDE": STRIDE, "PAD": PAD, "GROW": GROW, "GROW_FROM": GROW_FROM, "FADE_FROM": FADE_FROM,
		"FADE_TO": FADE_TO, "SPARK_RATE": SPARK_RATE, "TRAIL_STEP": TRAIL_STEP,
		"BIRTH_STRIDE": BirthsScript.STRIDE, "BIRTHS_MAX": BirthsScript.MOST,
		"SPARK_X": ProjectilesScript.SPARK_X, "SPARK_Y": ProjectilesScript.SPARK_Y,
		"SPARK_BACK_X": ProjectilesScript.SPARK_BACK_X, "SPARK_BACK_Y": ProjectilesScript.SPARK_BACK_Y,
		"SPARK_KIND": ProjectilesScript.SPARK_KIND, "SPARK_RAMP": ProjectilesScript.SPARK_RAMP,
		"SPARK_LOOK": ProjectilesScript.SPARK_LOOK, "SPARK_CORE": ProjectilesScript.SPARK_CORE,
		"SPARK_TAG": ProjectilesScript.SPARK_TAG, "SPARK_TAG_BITS": ProjectilesScript.SPARK_TAG_BITS,
		"SPARK_FLAG_STEP": ProjectilesScript.SPARK_FLAG_STEP, "SPARK_FLAG_SHIFT": ProjectilesScript.SPARK_FLAG_SHIFT,
		"SPARK_LAYER_MASK": ProjectilesScript.SPARK_LAYER_MASK, "SPARK_TAIL": ProjectilesScript.SPARK_TAIL,
		"TAIL_KINDS": ProjectilesScript.TAIL_KINDS,
	}


## Draws the discs of `view` this frame, `real_delta` seconds after the last, their sparks and trails
## into `births` (null: none), in the ramp `ramp_of` gives a disc's caster.
func step(view: SawView, ramp_of: Callable, births: BirthsScript, real_delta: float) -> void:
	_view = view if view != null else _none
	_frame += 1
	_hold(_view.discs)
	_hint = 0
	handed = 0
	var r: int = 0
	while r < _view.discs:
		if _kernel != null:
			r = int(_kernel.call(&"saw_rows", self, _view, births, r, real_delta))
			if r >= _view.discs:
				break
			handed += 1
		_one(r, ramp_of, births, real_delta)
		r += 1
	var ids: PackedInt64Array = _last_id
	var ats: PackedVector2Array = _last_at
	var shown: PackedFloat32Array = _last_shown
	_last_id = _next_id
	_last_at = _next_at
	_last_shown = _next_shown
	_next_id = ids
	_next_at = ats
	_next_shown = shown
	_last_count = _view.discs
	multimesh.visible_instance_count = _view.discs
	if _view.discs > 0:
		multimesh.buffer = _rows


## Room for `discs` discs: in the batch and in this frame's lists.
func _hold(discs: int) -> void:
	if _next_id.size() < discs:
		_next_id.resize(discs)
		_next_at.resize(discs)
		_next_shown.resize(discs)
	if multimesh.instance_count >= discs:
		return
	var room: int = maxi(maxi(discs, multimesh.instance_count * 2), 16)
	multimesh.instance_count = room
	_rows.resize(room * STRIDE)


## Disc `r` of the view: its row, and its trail and sparks into `births` (null: none).
func _one(r: int, ramp_of: Callable, births: BirthsScript, real_delta: float) -> void:
	var ramp: int = _ramp_for(_view.caster[r], ramp_of)
	var colour: Color = colour_of(_view.core[r], ramp)
	var at: Vector2 = _view.at[r]
	var last: int = _last_of(_view.id[r])
	var was: Vector2 = _last_at[last] if last >= 0 else at
	_next_id[r] = _view.id[r]
	_next_at[r] = at
	_next_shown[r] = (_last_shown[last] if last >= 0 else 0.0) + real_delta
	_write_row(r, _next_shown[r], colour)
	if births != null:
		_trail(r, was, at, ramp, colour, births)
		if _view.grind[r] != 0:
			_sparks(r, ramp, colour, births, real_delta)


## The ramp of `caster` this frame: asked of `ramp_of` once a frame for each caster (a caster past
## the table in the SPARE slot, again whenever another such caster comes between).
func _ramp_for(caster: int, ramp_of: Callable) -> int:
	var slot: int = caster
	if caster < 0 or caster >= SPARE:
		slot = SPARE
		if _spare_caster != caster:
			_spare_caster = caster
			_ramp_frame[SPARE] = -1
	if _ramp_frame[slot] != _frame:
		_ramp_frame[slot] = _frame
		_ramp[slot] = int(ramp_of.call(caster))
		_ramp_colour[slot] = ProjectilesScript.ramp_color(_ramp[slot])
	return _ramp[slot]


## The colour a disc tinted `tint` (white: no element) of a caster of `ramp` is drawn in: its
## element's, else its caster's ramp's (a seat's hat colour, the enemies' Blight).
static func colour_of(tint: Color, ramp: int) -> Color:
	if not tint.is_equal_approx(Color.WHITE):
		return Color(tint.r, tint.g, tint.b, 1.0)
	return ProjectilesScript.ramp_color(ramp)


## How big disc `shown` seconds old is drawn (a share of its size): it grows in over GROW.
static func grown(shown: float) -> float:
	return lerpf(GROW_FROM, 1.0, smoothstep(0.0, GROW, shown))


## How strong a disc `share` through its life is drawn: whole, then fading toward FADE_TO at its end.
static func strength(share: float) -> float:
	return lerpf(1.0, FADE_TO, smoothstep(FADE_FROM, 1.0, share))


## Writes disc `r` of the view, `shown` seconds old, in `tint` as batch row `r` (room made for it,
## `_hold`): at its place snapped to half pixels, its square round its size grown in, its colour and
## strength, and how far it has turned.
func _write_row(r: int, shown: float, tint: Color) -> void:
	var at: Vector2 = (_view.at[r] * 2.0).round() * 0.5
	var size: float = _view.radius[r] * grown(shown)
	var big: float = _view.grown[r]
	var side: float = 2.0 * (size + PAD * big)
	var i: int = r * STRIDE
	_rows[i] = side
	_rows[i + 1] = 0.0
	_rows[i + 2] = 0.0
	_rows[i + 3] = at.x
	_rows[i + 4] = 0.0
	_rows[i + 5] = side
	_rows[i + 6] = 0.0
	_rows[i + 7] = at.y
	_rows[i + 8] = tint.r
	_rows[i + 9] = tint.g
	_rows[i + 10] = tint.b
	_rows[i + 11] = clampf(strength(_view.share[r]), 0.0, 1.0)
	_rows[i + 12] = size
	_rows[i + 13] = fposmod(_view.turned[r], TAU) / TAU
	_rows[i + 14] = big
	_rows[i + 15] = 0.0


## A colour's red, green and blue, for the shader.
static func _rgb(colour: Color) -> Vector3:
	return Vector3(colour.r, colour.g, colour.b)


## Row of last frame's lists that drew the disc `id`, or -1 for one new this frame: searched from
## `_hint` round to it (the discs keep their order, so mostly found at once; ids are never shared).
func _last_of(id: int) -> int:
	for n in _last_count:
		var i: int = _hint + n
		if i >= _last_count:
			i -= _last_count
		if _last_id[i] == id:
			_hint = i + 1
			return i
	return -1


## Disc `r`'s trail since last frame: its cards' tail motes along the way it rolled.
func _trail(r: int, was: Vector2, at: Vector2, ramp: int, colour: Color, births: BirthsScript) -> void:
	var length: float = was.distance_to(at)
	# Not from or to infinity (no count of motes to roll).
	if not (length > 0.0) or not is_finite(length):
		return
	var back: Vector2 = (was - at) / length
	var code: int = ProjectilesScript.tail_code(_view.id[r])
	for n in births.roll(length / TRAIL_STEP):
		if not births.add(at.lerp(was, births.dice()), back, code, ramp, _view.look[r], colour, _view.tag[r]):
			return


## Disc `r` grinds its wall: sparks in `colour` where it touches it, thrown back along its way and
## off the wall.
func _sparks(r: int, ramp: int, colour: Color, births: BirthsScript, real_delta: float) -> void:
	var off: Vector2 = -_view.wall_way(r)
	var back: Vector2 = -_view.dir[r]
	var at: Vector2 = _view.contact(r)
	for n in births.roll(SPARK_RATE * real_delta):
		var way: Vector2 = (back + off * (0.3 + 0.9 * births.dice())).normalized()
		if not births.add(at, way, 0, ramp, _view.look[r], colour, _view.tag[r]):
			return


## How many discs it drew this frame (tests).
func drawn() -> int:
	return _view.discs
