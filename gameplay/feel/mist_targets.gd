extends Node
## The mist's half-resolution targets (the owner, 2026-12-14, after #1291's measure: the mist cost 4 to
## 9 ms a frame on the web's renderer, all of it per pixel). Every room's mist (`mist.gd`) works out how
## thick it is into these, at half the picture's resolution each way (a quarter of the pixels), and
## its own rect reads it back with a soft filter and lights it at the full resolution.
##
## - **A target a view:** a SubViewport (TEXTURES: view k's, a global uniform every mist reads) for the
##   one picture (the root) or for each view of the split screen (`use_views`), up to VIEWS_MOST. All
##   share one World2D, whose canvas (`canvas`) holds each mist's thickness item alone: nothing else is
##   drawn there.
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

const VIEWS_MOST: int = 4
## The global uniforms (project.godot, `[shader_globals]`) of view k's target and of where a picture's
## pixel falls in it (xy: the texels its half place is moved by; zw: one over the target's size).
const TEXTURES: Array[StringName] = [&"mist_target_0", &"mist_target_1", &"mist_target_2", &"mist_target_3"]
const PLACES: Array[StringName] = [&"mist_target_at_0", &"mist_target_at_1", &"mist_target_at_2", &"mist_target_at_3"]
## The global uniforms of view k's target's canvas transform (scale, origin x, origin y, 0), by which a
## mist drawn in the targets tells which view's light to read (mist_density.gdshader's `mist_view_of`);
## FAR for a target not drawn.
const KEYS: Array[StringName] = [&"mist_target_key_0", &"mist_target_key_1", &"mist_target_key_2", &"mist_target_key_3"]
const FAR: Vector4 = Vector4(1.0e9, 1.0e9, 1.0e9, 0.0)
## How much smaller a target is than its view, each way.
const DOWNSCALE: float = 2.0

## Each view's target as made (none until its view is drawn). Read only.
var targets: Array[SubViewport] = []

var _world: World2D = World2D.new()
## The views drawn (the split screen's, in order; empty: the one picture, the root).
var _views: Array[Viewport] = []
## What was set last for each target: its view's viewport (the parent among the viewports) and where a
## picture's pixel falls in it.
var _parents: Array[RID] = []
var _places: Array[Vector4] = []
var _keys: Array[Vector4] = []


func _init() -> void:
	name = "MistTargets"


func _enter_tree() -> void:
	if not RenderingServer.frame_pre_draw.is_connected(follow):
		RenderingServer.frame_pre_draw.connect(follow)


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(follow):
		RenderingServer.frame_pre_draw.disconnect(follow)


## The canvas the mists draw their thickness in (`Mist.draw_into`).
func canvas() -> RID:
	return _world.canvas


## The views drawn from now on (`views`, the split screen's in its order; empty: the one picture).
## Called every drawn frame; nothing changes while it is the same.
func use_views(views: Array[Viewport]) -> void:
	if views.size() == _views.size():
		var same: bool = true
		for k in views.size():
			same = same and views[k] == _views[k]
		if same:
			return
	_views = views.slice(0, VIEWS_MOST)


## Just before every draw: each drawn view's target fitted to it and drawn, the rest left undrawn.
func follow() -> void:
	if not is_inside_tree():
		return
	var count: int = 0
	if _views.is_empty():
		_fit(0, get_viewport())
		count = 1
	else:
		for k in _views.size():
			var view: Viewport = _views[k]
			if view == null or not is_instance_valid(view):
				break
			_fit(k, view)
			count += 1
	for k in range(count, targets.size()):
		_key(k, FAR)
		if targets[k].render_target_update_mode != SubViewport.UPDATE_DISABLED:
			targets[k].render_target_update_mode = SubViewport.UPDATE_DISABLED


## Target `k` fitted to `view`: sized, moved, drawn before it, and its place handed to the mists.
func _fit(k: int, view: Viewport) -> void:
	var target: SubViewport = _target(k)
	var shown: Vector2 = view.get_visible_rect().size
	var fitted := Vector2i(ceili(shown.x / DOWNSCALE) + 1, ceili(shown.y / DOWNSCALE) + 1)
	if target.size != fitted:
		target.size = fitted
	var full: Transform2D = view.global_canvas_transform * view.canvas_transform
	var moved: Transform2D = transform_of(full)
	if target.canvas_transform != moved:
		target.canvas_transform = moved
	_key(k, Vector4(moved.x.x, moved.origin.x, moved.origin.y, 0.0))
	var off: Vector2 = moved.origin - full.origin / DOWNSCALE
	var place := Vector4(off.x, off.y, 1.0 / float(fitted.x), 1.0 / float(fitted.y))
	if place != _places[k]:
		_places[k] = place
		RenderingServer.global_shader_parameter_set(PLACES[k], place)
	var parent: RID = view.get_viewport_rid()
	if parent != _parents[k]:
		_parents[k] = parent
		RenderingServer.viewport_set_parent_viewport(target.get_viewport_rid(), parent)
	if target.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		target.render_target_update_mode = SubViewport.UPDATE_ALWAYS


## Target `k`'s key (KEYS) handed over when it changed.
func _key(k: int, key: Vector4) -> void:
	if key != _keys[k]:
		_keys[k] = key
		RenderingServer.global_shader_parameter_set(KEYS[k], key)


## A target's canvas transform for a view drawn through `full` (world to the view's pixels): `full` at
## 1 / DOWNSCALE with its origin floored and a texel on, so a world point falls on the same place in
## the texels however the view moves, at least a texel in from the target's edge. What its origin is
## moved by (`origin - full.origin / DOWNSCALE`, 0 to 1 a way) is what the mist's rect moves its
## pixel's half place by.
static func transform_of(full: Transform2D) -> Transform2D:
	var origin: Vector2 = (full.origin / DOWNSCALE).floor() + Vector2.ONE
	return Transform2D(full.x / DOWNSCALE, full.y / DOWNSCALE, origin)


## View `k`'s target, made the first time it is asked (and the ones before it).
func _target(k: int) -> SubViewport:
	while targets.size() <= k:
		var made := SubViewport.new()
		made.name = "MistTarget%d" % targets.size()
		made.disable_3d = true
		made.transparent_bg = true
		made.snap_2d_transforms_to_pixel = false
		made.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		made.render_target_update_mode = SubViewport.UPDATE_DISABLED
		made.size = Vector2i.ONE
		add_child(made)
		made.world_2d = _world
		RenderingServer.global_shader_parameter_set(TEXTURES[targets.size()], made.get_texture())
		targets.append(made)
		_parents.append(RID())
		_places.append(Vector4(-1.0, -1.0, -1.0, -1.0))
		_keys.append(Vector4.ZERO)
		_key(targets.size() - 1, FAR)
	return targets[k]
