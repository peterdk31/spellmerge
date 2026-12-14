extends "res://gameplay/feel/half_targets.gd"
## The mist's half-resolution targets (the owner, 2026-12-14, after #1291's measure: the mist cost 4 to
## 9 ms a frame on the web's renderer, all of it per pixel). Every room's mist (`mist.gd`) works out how
## thick it is into these, at half the picture's resolution each way (a quarter of the pixels), and
## its own rect reads it back with a soft filter and lights it at the full resolution.
##
## - **A target a view** (half_targets.gd, which fits each to its view): TEXTURES view k's, a global
##   uniform every mist reads; their canvas (`canvas`) holds each mist's thickness item alone.
## - **Lit for its view:** a mist drawn in the targets reads the light of the view whose target it is
##   drawn in, told by the target's canvas transform (KEYS, as the light's readers tell theirs).
## - **Following its view** (`follow`, just before every draw, after the camera has moved): its size
##   half the view's and a texel over, its canvas transform the view's at half the scale with its origin
##   on a whole texel, so a world point always falls on the same place in the texels as the camera
##   moves (the mist neither swims nor shimmers); what is left of the origin goes to PLACES[k], which
##   the mist's rect adds to its pixel's half place.
## - **Drawn before its view:** a split view's target is made its child among the viewports
##   (`viewport_set_parent_viewport`), so it draws first; the root draws every SubViewport first.
##
## View only: the simulation reads nothing here. Nothing is made a frame once a view's target is.

## The global uniforms (project.godot, `[shader_globals]`) of view k's target and of where a picture's
## pixel falls in it (xy: the texels its half place is moved by; zw: one over the target's size).
const TEXTURES: Array[StringName] = [&"mist_target_0", &"mist_target_1", &"mist_target_2", &"mist_target_3"]
const PLACES: Array[StringName] = [&"mist_target_at_0", &"mist_target_at_1", &"mist_target_at_2", &"mist_target_at_3"]
## The global uniforms of view k's target's canvas transform (scale, origin x, origin y, 0), by which a
## mist drawn in the targets tells which view's light to read (mist_density.gdshader's `mist_view_of`);
## FAR for a target not drawn.
const KEYS: Array[StringName] = [&"mist_target_key_0", &"mist_target_key_1", &"mist_target_key_2", &"mist_target_key_3"]


func _init() -> void:
	super._init("MistTargets", TEXTURES, PLACES, KEYS)
