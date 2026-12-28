extends MultiMeshInstance2D
## The arcs between fenced shots (the Fence card, content/spells/modifiers/fence/), drawn by Feel from one typed
## read of them a frame (`SpellsView.fences`, a `FenceView`): nothing here is simulated, and the game plays the
## same without it.
##
## Each fence is one row of one batch, drawn by `fence.gdshader` in what its shots carry (ELEMENTS): each end's half
## in that end's elements (the first MOST of them, from the shot inward, its first one outermost), a thread in the
## end's caster's colour with none, the enemies' Blight on both when either end is theirs. It grows from its older
## shot to its younger as it forms (SpellLimits.FENCE_GROW, before it can strike), follows them between ticks as
## they are drawn, flares over STRIKES seconds as an end strikes, and draws back into the older one over GOING
## seconds when it breaks. A shot that takes on another element: its fence shrinks and comes up again in it, TURNS
## seconds each way. Where many stand at once (past CALM_FROM) all of them calm down over CALM_SECONDS, so a fight
## of four wizards stays readable. As an end strikes, its cue plays (`cue_of`): lightning's
## flashes along the whole line.
##
## Nothing is allocated once its lists are as long as the most arcs seen.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const SHADER: Shader = preload("res://gameplay/feel/fence.gdshader")

const VIEW_ONLY: bool = true

## What a fence may be made of, by its cards' look (`ElementBase.look_id`; none: the thread), in the shader's order
## (E_*, from 1). An infusion that is not here is a thread; a test names it.
const ELEMENTS: Array[StringName] = [&"", &"embers", &"flecks", &"sparks", &"pull", &"drops", &"gusts", &"slick", &"motes"]
const PLAIN: int = 1
const LIGHTNING: int = 4
const OIL: int = 8
## The elements of one end that are drawn at most (three digits: a colour channel's ten bits).
const MOST: int = 3
## Numbers a row (a 2D transform, a colour, custom data).
const STRIDE: int = 16
## The quad round a fence: past each end (the shader's FENCE_END), and across it, where it may be lightning and else.
const MARGIN: float = 18.0
const ACROSS: float = 56.0
const ACROSS_LOW: float = 40.0
## How many times a second lightning's jags are rolled anew: calmer than a zap's 30, as it stays.
const ROLLS: float = 15.0
## The same where they are calm; how many arcs stand when they start to calm and when they are; and
## the seconds it takes from the one look to the other.
const CALM_ROLLS: float = 6.0
const CALM_FROM: int = 16
const CALM_AT: int = 28
const CALM_SECONDS: float = 0.5
## Seconds an arc that broke takes to draw back, one that strikes flares, and one that changes takes each way.
const GOING: float = 0.12
const STRIKES: float = 0.28
const TURNS: float = 0.1
## The card a strike is shown as (`carrier_shown`), and the cues of one: a thread's, lightning's and oil's
## (`cue_of`).
const CARD: StringName = &"fence"
const CUE_PLAIN: StringName = &"fence"
const CUE_LIGHTNING: StringName = &"fence_lightning"
const CUE_OIL: StringName = &"fence_oil"
## The most looks remembered (`_codes`).
const CODES_MOST: int = 256

var _rows: PackedFloat32Array = PackedFloat32Array()
## The arcs drawn last frame (the first `_shown`, sorted as the view's are): which they are, their
## ends, how far they had grown (0 to 1) and what they are made of; and this frame's, before they trade places.
var _shown: int = 0
## How calm they are (0 to 1), and how many times their jags were rolled.
var _calm: float = 0.0
var _roll: float = 0.0
var _now: Arcs = Arcs.new()
var _last: Arcs = Arcs.new()
## The elements of a shot's look, by its look bits and core (`code_of`).
var _codes: Dictionary[int, int] = {}


## A list of drawn arcs; `left` is 1 while an arc lives, less as it draws back, `grown` how far it got. `a_code` and
## `b_code` are what its ends are drawn in, `whole` how much of that look there is (1: all), `ramps` its ends' ramps
## and `strike` its last strike, as the shader reads them.
class Arcs:
	extends RefCounted
	var a_seq: PackedInt64Array = PackedInt64Array()
	var b_seq: PackedInt64Array = PackedInt64Array()
	var from: PackedVector2Array = PackedVector2Array()
	var to: PackedVector2Array = PackedVector2Array()
	var grown: PackedFloat32Array = PackedFloat32Array()
	var left: PackedFloat32Array = PackedFloat32Array()
	var a_code: PackedInt32Array = PackedInt32Array()
	var b_code: PackedInt32Array = PackedInt32Array()
	var whole: PackedFloat32Array = PackedFloat32Array()
	var ramps: PackedInt32Array = PackedInt32Array()
	var strike: PackedInt32Array = PackedInt32Array()

	func hold(wanted: int) -> void:
		if a_seq.size() >= wanted:
			return
		var room: int = maxi(wanted, a_seq.size() * 2)
		for column: Variant in [a_seq, b_seq, from, to, grown, left, a_code, b_code, whole, ramps, strike]:
			column.resize(room)


func _init() -> void:
	name = "FenceLooks"
	top_level = true
	z_index = ProjectilesScript.DRAW_Z - 1
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh = BatchesScript.multimesh()
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.visible_instance_count = 0
	var look := ShaderMaterial.new()
	look.shader = SHADER
	material = look
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.BATCH)


## Arcs drawn now, those drawing back too.
func shown() -> int:
	return _shown


## How calm the arcs are drawn now, 0 to 1 (tests).
func calm() -> float:
	return _calm


## What drawn arc `n` is made of now, each end's elements (`code_of`).
func codes(n: int) -> Vector2i:
	return Vector2i(_last.a_code[n], _last.b_code[n])


## Where drawn arc `n` begins, or with `second` ends.
func end_of(n: int, second: bool) -> Vector2:
	return _last.to[n] if second else _last.from[n]


## The cue of a strike by an end of the look bits `look`: lightning's flashes along the whole line, a thread twangs,
## oil slaps; the others are heard by the hit itself (`ElementSounds.hit`, the heal's cue) and seen on the fence (&"").
static func cue_of(look: int) -> StringName:
	if ProjectilesScript.look_has(look, LookNames.layer_of(ELEMENTS[LIGHTNING - 1])):
		return CUE_LIGHTNING
	if ProjectilesScript.look_has(look, LookNames.layer_of(ELEMENTS[OIL - 1])):
		return CUE_OIL
	for at in range(1, ELEMENTS.size()):
		if ProjectilesScript.look_has(look, LookNames.layer_of(ELEMENTS[at])):
			return &""
	return CUE_PLAIN


## The elements a shot of the look bits `look` and the core colour `core` brings to its fence, a digit each (its
## place in ELEMENTS, from 1), the first infusion's (the one its core is of) the ones; PLAIN for none.
func code_of(look: int, core: Color) -> int:
	var key: int = look | (core.to_rgba32() << 31)
	var known: int = _codes.get(key, 0)
	if known > 0:
		return known
	var code: int = 0
	var digit: int = 1
	var first: int = _first_of(look, core)
	if first > 0:
		code = first
		digit = 10
	for at in range(1, ELEMENTS.size()):
		if at + 1 != first and digit < 10 ** MOST and ProjectilesScript.look_has(look, LookNames.layer_of(ELEMENTS[at])):
			code += (at + 1) * digit
			digit *= 10
	if _codes.size() >= CODES_MOST:
		_codes.clear()
	_codes[key] = maxi(code, PLAIN)
	return _codes[key]


## The element of `look` whose colour is `core` (its place in ELEMENTS, from 1), 0 for none.
func _first_of(look: int, core: Color) -> int:
	var tints: PackedColorArray = InfusionTable.published
	for at in range(1, ELEMENTS.size()):
		var layer: int = LookNames.layer_of(ELEMENTS[at])
		if ProjectilesScript.look_has(look, layer) and layer < tints.size() and Color(core, tints[layer].a).is_equal_approx(tints[layer]):
			return at + 1
	return 0


## Draws the arcs of `view` (null: none) at `fraction` between the last two ticks, at Feel's `clock`,
## `seconds` after the last frame, an end with no element in the ramp `ramp_of` gives its caster.
func step(view: FenceView, ramp_of: Callable, clock: float, seconds: float, fraction: float) -> void:
	var arcs: int = view.arcs if view != null else 0
	if arcs == 0 and _shown == 0:
		_calm = 0.0
		return
	_calm = move_toward(_calm, clampf(inverse_lerp(CALM_FROM, CALM_AT, arcs), 0.0, 1.0), seconds / CALM_SECONDS)
	_roll = fposmod(_roll + seconds * lerpf(ROLLS, CALM_ROLLS, _calm), 4096.0)
	_now.hold(arcs + _shown)
	var old: int = 0
	var out: int = 0
	for n in arcs:
		var a: int = view.a_seq[n]
		var b: int = view.b_seq[n]
		# Those of last frame that come before this one and are gone draw back.
		while old < _shown and (_last.a_seq[old] < a or (_last.a_seq[old] == a and _last.b_seq[old] < b)):
			out = _go(old, out, seconds)
			old += 1
		_now.a_seq[out] = a
		_now.b_seq[out] = b
		_now.from[out] = view.a_was[n].lerp(view.a_at[n], fraction)
		_now.to[out] = view.b_was[n].lerp(view.b_at[n], fraction)
		_now.grown[out] = smoothstep(0.0, SpellLimits.FENCE_GROW, view.age[n])
		_now.left[out] = 1.0
		_now.ramps[out] = _ramps(ramp_of.call(view.a_caster[n]), ramp_of.call(view.b_caster[n]))
		_now.strike[out] = roundi(255.0 * clampf(1.0 - view.struck[n] / STRIKES, 0.0, 1.0)) + 256 * view.struck_by_b[n]
		var last: int = -1
		if old < _shown and _last.a_seq[old] == a and _last.b_seq[old] == b:
			last = old
			old += 1
		_make_of(out, last, code_of(view.a_look[n], view.a_core[n]), code_of(view.b_look[n], view.b_core[n]), seconds)
		out += 1
	while old < _shown:
		out = _go(old, out, seconds)
		old += 1
	var drawn: Arcs = _now
	_now = _last
	_last = drawn
	_shown = out
	_write(clock)


## Both ends' ramps as the shader reads them: each its caster's hat's, the enemies' on both where one is theirs.
static func _ramps(a: int, b: int) -> int:
	if not ProjectilesScript.is_hat_ramp(a) or not ProjectilesScript.is_hat_ramp(b):
		return ActorsScript.RAMP_ENEMY * 9
	return a + 8 * b


## Arc `out` is to be made of `a` and `b`: at once if new (`last` -1), else as it was in row `last` until that look has shrunk.
func _make_of(out: int, last: int, a: int, b: int, seconds: float) -> void:
	var whole: float = 1.0
	if last >= 0:
		var same: bool = _last.a_code[last] == a and _last.b_code[last] == b
		whole = move_toward(_last.whole[last], 1.0 if same else 0.0, seconds / TURNS)
		if not same and whole > 0.0:
			a = _last.a_code[last]
			b = _last.b_code[last]
	_now.a_code[out] = a
	_now.b_code[out] = b
	_now.whole[out] = whole


## Arc `old` of last frame has broken: it goes on into this frame's list at `out` a little shorter,
## until none of it is left. Returns the list's new length.
func _go(old: int, out: int, seconds: float) -> int:
	var left: float = _last.left[old] - seconds / GOING
	if left <= 0.0:
		return out
	_now.a_seq[out] = _last.a_seq[old]
	_now.b_seq[out] = _last.b_seq[old]
	_now.from[out] = _last.from[old]
	_now.to[out] = _last.to[old]
	_now.grown[out] = _last.grown[old]
	_now.left[out] = left
	_now.a_code[out] = _last.a_code[old]
	_now.b_code[out] = _last.b_code[old]
	_now.whole[out] = _last.whole[old]
	_now.ramps[out] = _last.ramps[old]
	# Its last strike fades on as it goes: the end that struck, and how fresh it is.
	_now.strike[out] = (_last.strike[old] & 256) + maxi((_last.strike[old] & 255) - ceili(255.0 * seconds / STRIKES), 0)
	return out + 1


func _write(clock: float) -> void:
	if multimesh.instance_count < _shown:
		multimesh.instance_count = maxi(_shown, maxi(multimesh.instance_count * 2, 32))
		_rows.resize(multimesh.instance_count * STRIDE)
	var most: float = float(ProjectilesScript.LOOK_CHANNEL_MAX)
	for n in _shown:
		var from: Vector2 = _last.from[n]
		var way: Vector2 = _last.to[n] - from
		var length: float = way.length()
		way = way / length if length > 0.0 else Vector2.RIGHT
		var along: float = length + 2.0 * MARGIN
		var across: float = ACROSS if _is_lightning(_last.a_code[n]) or _is_lightning(_last.b_code[n]) else ACROSS_LOW
		var middle: Vector2 = from + way * length * 0.5
		var i: int = n * STRIDE
		_rows[i] = way.x * along
		_rows[i + 1] = -way.y * across
		_rows[i + 2] = 0.0
		_rows[i + 3] = middle.x
		_rows[i + 4] = way.y * along
		_rows[i + 5] = way.x * across
		_rows[i + 6] = 0.0
		_rows[i + 7] = middle.y
		_rows[i + 8] = _last.ramps[n] / most
		_rows[i + 9] = _last.a_code[n] / most
		_rows[i + 10] = _last.b_code[n] / most
		_rows[i + 11] = _last.strike[n] / most
		_rows[i + 12] = _last.grown[n] * _last.left[n]
		# Its own as long as it stands, whichever others come and go.
		_rows[i + 13] = float((_last.a_seq[n] * 7 + _last.b_seq[n]) % 61)
		_rows[i + 14] = _last.whole[n]
		_rows[i + 15] = 1.0
	if _shown > 0:
		multimesh.buffer = _rows
		var look := material as ShaderMaterial
		look.set_shader_parameter(&"sim_time", clock)
		look.set_shader_parameter(&"roll", _roll)
		look.set_shader_parameter(&"calm", _calm)
	multimesh.visible_instance_count = _shown


static func _is_lightning(code: int) -> bool:
	@warning_ignore("integer_division")
	return code % 10 == LIGHTNING or code / 10 % 10 == LIGHTNING or code / 100 == LIGHTNING
