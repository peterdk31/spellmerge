extends MultiMeshInstance2D
## The glow in the air round every flame of the room's (docs/milestones/atmosphere.md, G): each light spot that
## is a flame (`LightSpot.FLAME`: a lantern, a candle, a torch, a fire) has a soft halo in its own colour, which
## breathes and sways a little, each in its own time. A moonbeam's pool or a rune has none.
##
## - **Nearly free:** one batch, whose rows are the spell light's own spot rows (`SpellLight.spot_rows`, laid out
##   as a MultiMesh's). They are handed over when the spots change, and each frame only while a shot or a blast
##   stirs one (`SpotStirs`: the halo ducks and leans with its light); the breath and the sway are the shader's.
## - **Calm:** no flicker, and with the "Flashes" setting off no breath either, eased in and out.
## - With the light: made and freed with the spell light, drawn just over its dark and under the shots.
##
## View only: nothing in the game reads it.

const SHADER: Shader = preload("res://gameplay/feel/lamp_halo.gdshader")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")

## Seconds the breath takes to go or come with the setting.
const CALM_SECONDS: float = 0.5

## How many times rows were handed over (for tests).
var handed: int = 0
## How much of the breath is drawn now (0 to 1). Read only.
var breath: float = 1.0

var _written: int = -1
var _was_moved: bool = false
var _now: float = 0.0


func _init(z: int) -> void:
	name = "LampHalos"
	top_level = true
	z_index = z
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var made: MultiMesh = BatchesScript.multimesh()
	made.use_colors = true
	made.use_custom_data = true
	made.mesh = quad
	multimesh = made
	var shading := ShaderMaterial.new()
	shading.shader = SHADER
	material = shading


## Once a frame, at Feel's clock `now`, after the spots are stirred: `light`'s spots as shown this frame (`moved`:
## a stir moves some), breathing unless not `breathes`.
func step(light: SpellLightScript, moved: bool, breathes: bool, now: float) -> void:
	var delta: float = clampf(now - _now, 0.0, 0.25)
	_now = now
	if light.spots_written != _written or moved or _was_moved:
		_written = light.spots_written
		_was_moved = moved
		_hand(light.spot_rows_shown(), light.spot_count(), light.flame_count())
	if multimesh.visible_instance_count == 0:
		return
	var shading := material as ShaderMaterial
	shading.set_shader_parameter(&"halo_now", now)
	var to: float = move_toward(breath, 1.0 if breathes else 0.0, delta / CALM_SECONDS)
	if to != breath:
		breath = to
		shading.set_shader_parameter(&"halo_breath", breath)


## The first `flames` of the `count` rows are drawn.
func _hand(rows: PackedFloat32Array, count: int, flames: int) -> void:
	if rows.size() != count * SpellLightScript.STRIDE:
		count = 0
		flames = 0
	if multimesh.instance_count != count:
		multimesh.instance_count = count
	if count > 0:
		RenderingServer.multimesh_set_buffer(multimesh.get_rid(), rows)
	multimesh.visible_instance_count = flames
	handed += 1
