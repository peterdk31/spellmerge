extends MultiMeshInstance2D
## The arcs between fenced shots (the Electric Fence card, content/spells/modifiers/fence/), drawn by
## Feel from one typed read of them a frame (`SpellsView.fences`, a `FenceView`): nothing here is
## simulated, and the game plays the same without it.
##
## Each arc is Zap's own lightning (`shot_arc.gdshader`), told to stay (`steady`): in its shots'
## infusions, or its caster's ramp with none (a wizard's hat colour, the enemies' Blight). It grows from
## its older shot to its younger as it forms (SpellLimits.FENCE_GROW, before it can strike), follows
## them between ticks as they are drawn, and draws back into the older one over GOING seconds when it
## breaks. Where many stand at once (past CALM_FROM) all of them calm down over CALM_SECONDS: straighter,
## with no forks, a fainter glow and slower jags, so a fight of four wizards stays readable. As it strikes, the card's cue flashes along it (`fence`, content/cues).
##
## One batch, one row an arc. Nothing is allocated once its lists are as long as the most arcs seen.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const ARC_SHADER: Shader = preload("res://core/projectiles/shot_arc.gdshader")

const VIEW_ONLY: bool = true

## Numbers a row (a 2D transform, a colour, custom data).
const STRIDE: int = 16
## The quad round an arc, as the shader has it (ARC_MARGIN, ARC_ACROSS).
const MARGIN: float = 12.0
const ACROSS: float = 56.0
## How many times a second an arc's jags are rolled anew: calmer than a zap's 30, as it stays.
const ROLLS: float = 15.0
## The same where they are calm; how many arcs stand when they start to calm and when they are; and
## the seconds it takes from the one look to the other.
const CALM_ROLLS: float = 6.0
const CALM_FROM: int = 16
const CALM_AT: int = 28
const CALM_SECONDS: float = 0.5
## Seconds an arc that broke takes to draw back.
const GOING: float = 0.12

var _rows: PackedFloat32Array = PackedFloat32Array()
## The arcs drawn last frame (the first `_shown`, sorted as the view's are): which they are, their
## ends, how far they had grown (0 to 1), colour and core; and this frame's, before they trade places.
var _shown: int = 0
## How calm they are (0 to 1), and how many times their jags were rolled.
var _calm: float = 0.0
var _roll: float = 0.0
var _now: Arcs = Arcs.new()
var _last: Arcs = Arcs.new()


## A list of drawn arcs; `left` is 1 while an arc lives, less as it draws back, `grown` how far it got.
class Arcs:
	extends RefCounted
	var a_seq: PackedInt64Array = PackedInt64Array()
	var b_seq: PackedInt64Array = PackedInt64Array()
	var from: PackedVector2Array = PackedVector2Array()
	var to: PackedVector2Array = PackedVector2Array()
	var grown: PackedFloat32Array = PackedFloat32Array()
	var left: PackedFloat32Array = PackedFloat32Array()
	var colour: PackedColorArray = PackedColorArray()
	var core: PackedColorArray = PackedColorArray()

	func hold(wanted: int) -> void:
		if a_seq.size() >= wanted:
			return
		var room: int = maxi(wanted, a_seq.size() * 2)
		for column: Variant in [a_seq, b_seq, from, to, grown, left, colour, core]:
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
	look.shader = ARC_SHADER
	look.set_shader_parameter(&"steady", 1.0)
	material = look


## Arcs drawn now, those drawing back too (tests).
func shown() -> int:
	return _shown


## How calm the arcs are drawn now, 0 to 1 (tests).
func calm() -> float:
	return _calm


## Draws the arcs of `view` (null: none) at `fraction` between the last two ticks, at Feel's `clock`,
## `seconds` after the last frame, in the ramp `ramp_of` gives an arc's caster.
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
		while old < _shown and (_last.a_seq[old] < a or (_last.a_seq[old] == a and _last.b_seq[old] <= b)):
			if _last.a_seq[old] != a or _last.b_seq[old] != b:
				out = _go(old, out, seconds)
			old += 1
		_now.a_seq[out] = a
		_now.b_seq[out] = b
		_now.from[out] = view.a_was[n].lerp(view.a_at[n], fraction)
		_now.to[out] = view.b_was[n].lerp(view.b_at[n], fraction)
		_now.grown[out] = smoothstep(0.0, SpellLimits.FENCE_GROW, view.age[n])
		_now.left[out] = 1.0
		_now.colour[out] = ProjectilesScript.look_color(int(ramp_of.call(view.caster[n])), 1, view.look[n])
		_now.core[out] = view.core[n]
		out += 1
	while old < _shown:
		out = _go(old, out, seconds)
		old += 1
	var drawn: Arcs = _now
	_now = _last
	_last = drawn
	_shown = out
	_write(clock)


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
	_now.colour[out] = _last.colour[old]
	_now.core[out] = _last.core[old]
	return out + 1


func _write(clock: float) -> void:
	if multimesh.instance_count < _shown:
		multimesh.instance_count = maxi(_shown, maxi(multimesh.instance_count * 2, 32))
		_rows.resize(multimesh.instance_count * STRIDE)
	for n in _shown:
		var from: Vector2 = _last.from[n]
		var way: Vector2 = _last.to[n] - from
		var length: float = way.length()
		way = way / length if length > 0.0 else Vector2.RIGHT
		length *= _last.grown[n] * _last.left[n]
		var along: float = length + 2.0 * MARGIN
		var middle: Vector2 = from + way * length * 0.5
		var colour: Color = _last.colour[n]
		var core: Color = _last.core[n]
		var i: int = n * STRIDE
		_rows[i] = way.x * along
		_rows[i + 1] = -way.y * ACROSS
		_rows[i + 2] = 0.0
		_rows[i + 3] = middle.x
		_rows[i + 4] = way.y * along
		_rows[i + 5] = way.x * ACROSS
		_rows[i + 6] = 0.0
		_rows[i + 7] = middle.y
		_rows[i + 8] = colour.r
		_rows[i + 9] = colour.g
		_rows[i + 10] = colour.b
		_rows[i + 11] = colour.a
		_rows[i + 12] = core.r
		_rows[i + 13] = core.g
		_rows[i + 14] = core.b
		_rows[i + 15] = 1.0
	if _shown > 0:
		multimesh.buffer = _rows
		var look := material as ShaderMaterial
		look.set_shader_parameter(&"sim_time", clock)
		look.set_shader_parameter(&"steady_roll", _roll)
		look.set_shader_parameter(&"calm", _calm)
	multimesh.visible_instance_count = _shown
