extends Node2D
## A player's biggest shots, the suns, as they end (on a body, a wall, or their time run out): one flares up, opens to a
## ring and burns away. From the rows the shots' drawing keeps (`ShotView.giants`), one batch for all of them, a row each in a ring of MOST: written once, its whole flight worked out in the shader
## (`big_shot_burst.gdshader`) from `clock`. With none under way nothing is drawn.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const SHADER: Shader = preload("res://gameplay/feel/big_shot_burst.gdshader")
const VIEW_ONLY: bool = true
## The most at once: past it the oldest gives way.
const MOST: int = 48
## The seconds the shader's clock runs before it starts over: a row's start travels as a half float on the web, a 1/128 of a second
## there at most.
const CLOCK_MOST: float = 8.0
## The seconds one takes.
const LASTS: float = ShotGiants.BURST
## A shot's body whose shader says this has the big look.
const BIG_LOOK: String = "#define BIG_LOOK"
const STRIDE: int = ProjectilesScript.DRAW_STRIDE
## Its sound, and the least seconds between two.
const SOUND: StringName = &"reaction_flare"
const SOUND_EVERY: float = 0.06

## Plays a sound (its id, where): Feel's.
var play: Callable = Callable()
var _batch: MultiMeshInstance2D = null
## Each row's core and the second it began, Feel's clock: written again as the shader's clock starts over, at `_from`.
var _cores: PackedColorArray = PackedColorArray()
var _began: PackedFloat64Array = PackedFloat64Array()
var _from: float = -INF
## The ended ones as last read, forgotten with the room.
var _told: ShotGiants = null
var _next: int = 0
var _ends: float = -1.0
var _heard: float = -1.0
var _big: Dictionary[int, bool] = {}


func _init() -> void:
	_cores.resize(MOST)
	_began.resize(MOST)
	_began.fill(-INF)
	_batch = MultiMeshInstance2D.new()
	_batch.multimesh = BatchesScript.multimesh()
	_batch.multimesh.use_colors = true
	_batch.multimesh.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_batch.multimesh.mesh = quad
	_batch.multimesh.instance_count = MOST
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"lasts", LASTS)
	_batch.material = material
	_batch.top_level = true
	# Under every shot: an enemy's is seen over it.
	_batch.z_index = ProjectilesScript.DRAW_Z - 1
	_batch.visible = false
	add_child(_batch)
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.BATCH)


## Once a frame, at Feel's clock `now`.
func step(now: float, projectiles: ProjectilesScript) -> void:
	if projectiles == null:
		return
	var told: ShotGiants = projectiles.shot_view.giants()
	_told = told
	for n in told.rows:
		if told.look[n] & ProjectilesScript.LOOK_CLOD == 0 and _is_big(told.body[n], projectiles.shot_view):
			_begin(told, n, now)
	told.clear()
	_batch.visible = now < _ends
	if _batch.visible:
		(_batch.material as ShaderMaterial).set_shader_parameter(&"clock", now - _from)


func clear() -> void:
	if _told != null:
		_told.forget()
	_began.fill(-INF)
	_from = -INF
	_ends = -1.0
	_batch.visible = false


## How many are under way at most until when (for tests): the clock's time the last one is over.
func ends() -> float:
	return _ends


func _begin(told: ShotGiants, n: int, now: float) -> void:
	var at: Vector2 = told.at[n]
	var radius: float = told.radius[n]
	# Its reach in the axes (the shader puts the quad there), its radius and its start in the free numbers.
	_batch.multimesh.set_instance_transform_2d(_next, Transform2D(Vector2(radius, 0.0), Vector2(0.0, radius), at))
	_batch.multimesh.set_instance_color(_next, ProjectilesScript.look_color(told.ramp[n], ProjectilesScript.look_zoom(radius), told.look[n]))
	_cores[_next] = told.core[n]
	_began[_next] = now
	if now - _from >= CLOCK_MOST:
		_start_over(now)
	else:
		_write_start(_next)
	_next = (_next + 1) % MOST
	_ends = now + LASTS
	if play.is_valid() and now - _heard >= SOUND_EVERY:
		_heard = now
		play.call(SOUND, at)


## The shader's clock begins at 0 again: every row's start by it.
func _start_over(now: float) -> void:
	_from = now
	for row in MOST:
		_write_start(row)


func _write_start(row: int) -> void:
	var core: Color = _cores[row]
	# (One long over begins just too long ago to be seen.)
	_batch.multimesh.set_instance_custom_data(row, Color(core.r, core.g, core.b, maxf(_began[row] - _from, -2.0 * LASTS)))


func _is_big(body: int, view: ShotView) -> bool:
	if not _big.has(body):
		var shader: Shader = view.shader_of(body)
		_big[body] = shader != null and shader.code.contains(BIG_LOOK)
	return _big[body]
