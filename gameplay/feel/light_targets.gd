extends "res://gameplay/feel/half_targets.gd"
## The spell light's half-resolution targets (the owner's choice of 2026-12-14, after the drawing
## audit, #1315: the light's pass was 12.8 ms of a 46 ms frame on the web's software renderer, all of it
## per pixel). The light's factor (the room's dark plus the light, in its bands and the rooms' tints;
## `light_factor.gdshader`) is worked out here, at half the picture's resolution each way (a quarter of
## the pixels), by one rect over the world (`material`); the apply rect (`light_apply.gdshader`) only
## reads it back and multiplies the picture by it at the full resolution.
##
## - **A target a view** (half_targets.gd, which fits each to its view, the world on the same texels
##   however the camera moves): TEXTURES view k's, the global uniform the apply rect of view k reads.
## - **Lit for its view:** the factor rect drawn in view k's target reads view k's grid, told by the
##   target's canvas transform (KEYS).
## - **Read back whole** (nearest): a texel lights a 2x2 block of the picture's pixels, so a light's pool
##   steps by 2 px on the floor, on texels fixed to the world, crisp as the art is (docs/STYLE.md,
##   "Smooth": the light may be soft; its bands stay hard steps, as they were a pixel at a time).
##
## View only: the simulation reads nothing here.

const FACTOR_SHADER: Shader = preload("res://gameplay/feel/light_factor.gdshader")
const TEXTURES: Array[StringName] = [&"light_target_0", &"light_target_1", &"light_target_2", &"light_target_3"]
const PLACES: Array[StringName] = [&"light_target_at_0", &"light_target_at_1", &"light_target_at_2", &"light_target_at_3"]
const KEYS: Array[StringName] = [&"light_target_key_0", &"light_target_key_1", &"light_target_key_2", &"light_target_key_3"]
## The global uniform of how much smaller the targets are than their views (`set_downscale`): the apply
## rect's pixel's place in them is its own over it.
const SCALE: StringName = &"light_target_scale"
## The factor rect reaches this far from the origin each way: past any room (SpellLight.REACH).
const REACH: float = 65536.0

## The factor rect's material: every number of the light's look (the ambient, the shade, the bands, the
## tints, the grid's texture) is set on it (SpellLight's `_set_apply`).
var material: ShaderMaterial = ShaderMaterial.new()

var _item: RID = RID()


func _init() -> void:
	super._init("LightTargets", TEXTURES, PLACES, KEYS)
	material.shader = FACTOR_SHADER
	_item = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(_item, canvas())
	RenderingServer.canvas_item_add_rect(_item, Rect2(-REACH, -REACH, REACH * 2.0, REACH * 2.0), Color.WHITE)
	RenderingServer.canvas_item_set_material(_item, material.get_rid())
	RenderingServer.global_shader_parameter_set(SCALE, downscale)


## Half size (true, the game's) or the view's own (false): the performance overlay's "Half-size light"
## part (F3, `feel_dev_parts.gd`), so the owner can compare the two on a real GPU. Asked every drawn
## frame while the part is off: nothing changes while it is the same.
func set_half_size(half: bool) -> void:
	var by: float = DOWNSCALE if half else 1.0
	if by == downscale:
		return
	set_downscale(by)
	RenderingServer.global_shader_parameter_set(SCALE, downscale)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _item.is_valid():
		RenderingServer.free_rid(_item)
		_item = RID()
