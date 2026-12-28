extends Node2D
## A player's biggest shots as they end (on a body, a wall, or their time run out): a globe's glass flies apart and what
## was in it bursts out, a sun flares up and burns away. From the rows the shots' drawing keeps (`ShotView.big_ends`),
## one batch for all of them, a row each in a ring of MOST: written once, its whole flight worked out in the shader
## (`big_shot_burst.gdshader`) from `clock`. With none under way nothing is drawn.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const SHADER: Shader = preload("res://gameplay/feel/big_shot_burst.gdshader")
const VIEW_ONLY: bool = true
## The most at once: past it the oldest gives way.
const MOST: int = 48
## The seconds one takes.
const LASTS: float = 0.55
## A shot's body whose shader says this has the big look.
const BIG_LOOK: String = "#define BIG_LOOK"
const STRIDE: int = ProjectilesScript.DRAW_STRIDE
## Its sounds, and the least seconds between two.
const GLASS_SOUND: StringName = &"reaction_shatter"
const SUN_SOUND: StringName = &"reaction_flare"
const SOUND_EVERY: float = 0.06

## Plays a sound (its id, where): Feel's.
var play: Callable = Callable()
var _batch: MultiMeshInstance2D = null
var _next: int = 0
var _ends: float = -1.0
var _heard: float = -1.0
var _big: Dictionary[int, bool] = {}


func _init() -> void:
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
	_batch.z_index = ProjectilesScript.DRAW_Z
	_batch.visible = false
	add_child(_batch)
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.BATCH)


## Once a frame, at Feel's clock `now`.
func step(now: float, projectiles: ProjectilesScript) -> void:
	if projectiles == null:
		return
	var told: BigShotEnds = projectiles.shot_view.big_ends()
	for n in told.rows:
		if _is_big(told.body[n], projectiles.shot_view):
			_begin(told, n, now)
	told.clear()
	_batch.visible = now < _ends
	if _batch.visible:
		(_batch.material as ShaderMaterial).set_shader_parameter(&"clock", now)


func clear() -> void:
	_ends = -1.0
	_batch.visible = false


## How many are under way at most until when (for tests): the clock's time the last one is over.
func ends() -> float:
	return _ends


func _begin(told: BigShotEnds, n: int, now: float) -> void:
	var at: Vector2 = told.at[n]
	var radius: float = told.radius[n]
	# Its reach in the axes (the shader puts the quad there), its radius and its start in the free numbers.
	_batch.multimesh.set_instance_transform_2d(_next, Transform2D(Vector2(radius, 0.0), Vector2(0.0, radius), at))
	_batch.multimesh.set_instance_color(_next, ProjectilesScript.look_color(told.ramp[n], ProjectilesScript.look_zoom(radius), told.look[n]))
	var core: Color = told.core[n]
	_batch.multimesh.set_instance_custom_data(_next, Color(core.r, core.g, core.b, now))
	_next = (_next + 1) % MOST
	_ends = now + LASTS
	if play.is_valid() and now - _heard >= SOUND_EVERY:
		_heard = now
		play.call(GLASS_SOUND if radius < 48.0 else SUN_SOUND, at)


func _is_big(body: int, view: ShotView) -> bool:
	if not _big.has(body):
		var shader: Shader = view.shader_of(body)
		_big[body] = shader != null and shader.code.contains(BIG_LOOK)
	return _big[body]
