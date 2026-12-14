extends Node
## Half-resolution targets a view (the mist's of 2026-12-14, `mist_targets.gd`; the spell light's of the
## owner's choice of 2026-12-14, `light_targets.gd`): an effect worked out per pixel is drawn into these,
## at half the picture's resolution each way (a quarter of the pixels), and a rect of its own in the
## world reads it back at the full resolution. What is drawn into them and how it is read back is the
## owner's (a subclass); this keeps the targets fitted to the views.
##
## - **A target a view:** a SubViewport (`textures`: view k's, a global uniform the reading rect reads)
##   for the one picture (the root) or for each view of the split screen (`use_views`), up to VIEWS_MOST.
##   All share one World2D, whose canvas (`canvas`) holds the effect's items alone: nothing else is
##   drawn there.
## - **Which view an item is drawn for** is told by the target's canvas transform (`keys`: its scale and
##   origin, FAR for a target not drawn; half_targets.gdshaderinc's `half_target_view_of`).
## - **Following its view** (`follow`, just before every draw, after the camera has moved): its size
##   half the view's and a texel over, its canvas transform the view's at half the scale with its origin
##   on a whole texel, so a world point always falls on the same place in the texels as the camera
##   moves (the effect neither swims nor shimmers); what is left of the origin goes to `places`[k], which
##   the reading rect adds to its pixel's half place.
## - **Drawn before its view:** a split view's target is made its child among the viewports
##   (`viewport_set_parent_viewport`), so it draws first; the root draws every SubViewport first.
## - **Drawn only for its readers, when it has them** (`add_reader`; the mist's, the owner's answer of
##   2026-12-14 on #1325): a view's target is drawn only while a reader shown in the tree (the rect that
##   reads the target back) lies in that view's part of the world; with none there (or none left) it is
##   left undrawn (its key FAR), and a reader shown there always finds it drawn. Without readers told (the light's,
##   whose apply rect covers every view) every view's target is drawn.
##
## View only: the simulation reads nothing here. Nothing is made a frame once a view's target is.

const VIEWS_MOST: int = 4
## A target not drawn: no item's canvas transform comes near it.
const FAR: Vector4 = Vector4(1.0e9, 1.0e9, 1.0e9, 0.0)
## How much smaller a target is than its view, each way, by default (`downscale`).
const DOWNSCALE: float = 2.0

## Each view's target as made (none until its view is drawn). Read only.
var targets: Array[SubViewport] = []
## How much smaller a target is than its view now (DOWNSCALE; 1: the view's own size, `set_downscale`).
## Read only.
var downscale: float = DOWNSCALE

## The global uniforms (project.godot, `[shader_globals]`) of view k's target, of where a picture's
## pixel falls in it (xy: the texels its half place is moved by; zw: one over the target's size) and of
## its canvas transform (scale, origin x, origin y, 0). Set by the subclass's `_init`.
var _textures: Array[StringName] = []
var _place_names: Array[StringName] = []
var _key_names: Array[StringName] = []
## The name each target's node takes (with its view's number).
var _target_name: String = "HalfTarget"
var _world: World2D = World2D.new()
## The views drawn (the split screen's, in order; empty: the one picture, the root).
var _views: Array[Viewport] = []
## What was set last for each target: its view's viewport (the parent among the viewports) and where a
## picture's pixel falls in it.
var _parents: Array[RID] = []
var _places: Array[Vector4] = []
var _keys: Array[Vector4] = []
## The rects that read the targets back (`add_reader`), and whether any was told (false: every view's
## target is drawn; true: only for its readers, none drawn once every reader is gone).
var _readers: Array[CanvasItem] = []
var _for_readers: bool = false


## `textures`, `places`, `keys`: the global uniforms of each view's target (VIEWS_MOST each); `named`:
## the node's name, and its targets' (with their view's number).
func _init(named: String, textures: Array[StringName], places: Array[StringName], keys: Array[StringName]) -> void:
	name = named
	_target_name = named.trim_suffix("s")
	_textures = textures
	_place_names = places
	_key_names = keys


func _enter_tree() -> void:
	if not RenderingServer.frame_pre_draw.is_connected(follow):
		RenderingServer.frame_pre_draw.connect(follow)


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(follow):
		RenderingServer.frame_pre_draw.disconnect(follow)


## The canvas the effect's items are drawn in (every view's target draws it).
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


## `reader` reads the targets back (a rect in the world, a Control or a Node2D with a rect): from now on
## a view's target is drawn only while a reader shown lies in its view (the class doc). Forgotten as it
## is freed.
func add_reader(reader: CanvasItem) -> void:
	if reader != null and not _readers.has(reader):
		_readers.append(reader)
		_for_readers = true


## How many targets are drawn now (the views followed at the last `follow`).
func drawn_count() -> int:
	var count: int = 0
	for target: SubViewport in targets:
		if target.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			count += 1
	return count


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


## Target `k` fitted to `view`: sized, moved, drawn before it, and its place handed to the readers; left
## undrawn when it has readers and none is in `view` (`_read_in`).
func _fit(k: int, view: Viewport) -> void:
	var target: SubViewport = _target(k)
	var shown: Vector2 = view.get_visible_rect().size
	if _for_readers and not _read_in(view, shown):
		_key(k, FAR)
		if target.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			target.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var fitted := Vector2i(ceili(shown.x / downscale) + 1, ceili(shown.y / downscale) + 1)
	if target.size != fitted:
		target.size = fitted
	var full: Transform2D = view.global_canvas_transform * view.canvas_transform
	var moved: Transform2D = transform_of(full, downscale)
	if target.canvas_transform != moved:
		target.canvas_transform = moved
	_key(k, Vector4(moved.x.x, moved.origin.x, moved.origin.y, 0.0))
	var off: Vector2 = moved.origin - full.origin / downscale
	var place := Vector4(off.x, off.y, 1.0 / float(fitted.x), 1.0 / float(fitted.y))
	if place != _places[k]:
		_places[k] = place
		RenderingServer.global_shader_parameter_set(_place_names[k], place)
	var parent: RID = view.get_viewport_rid()
	if parent != _parents[k]:
		_parents[k] = parent
		RenderingServer.viewport_set_parent_viewport(target.get_viewport_rid(), parent)
	if target.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		target.render_target_update_mode = SubViewport.UPDATE_ALWAYS


## True when a reader shown in the tree lies in `view`'s part of the world (`shown` its size in pixels);
## readers freed are forgotten. Nothing is made.
func _read_in(view: Viewport, shown: Vector2) -> bool:
	var world: Rect2 = (view.global_canvas_transform * view.canvas_transform).affine_inverse() * Rect2(Vector2.ZERO, shown)
	var found: bool = false
	for at in range(_readers.size() - 1, -1, -1):
		var reader: CanvasItem = _readers[at]
		if not is_instance_valid(reader):
			_readers.remove_at(at)
		elif not found and reader.is_visible_in_tree() and _box_of(reader).intersects(world, true):
			found = true
	return found


## A reader's box in the world: a Control's rect, else its own place alone.
static func _box_of(reader: CanvasItem) -> Rect2:
	var control := reader as Control
	if control != null:
		return control.get_global_rect()
	var node := reader as Node2D
	return Rect2(node.global_position, Vector2.ZERO) if node != null else Rect2()


## Target `k`'s key handed over when it changed.
func _key(k: int, key: Vector4) -> void:
	if key != _keys[k]:
		_keys[k] = key
		RenderingServer.global_shader_parameter_set(_key_names[k], key)


## A target's canvas transform for a view drawn through `full` (world to the view's pixels): `full` at
## 1 / `by` (DOWNSCALE unless told) with its origin floored and a texel on, so a world point falls on
## the same place in the texels however the view moves, at least a texel in from the target's edge.
## What its origin is moved by (`origin - full.origin / by`, 0 to 1 a way) is what the reading rect
## moves its pixel's half place by.
static func transform_of(full: Transform2D, by: float = DOWNSCALE) -> Transform2D:
	var origin: Vector2 = (full.origin / by).floor() + Vector2.ONE
	return Transform2D(full.x / by, full.y / by, origin)


## The targets `by` times smaller than their views from now on (at least 1: the view's own size),
## fitted at the next `follow`.
func set_downscale(by: float) -> void:
	downscale = maxf(by, 1.0)


## View `k`'s target, made the first time it is asked (and the ones before it).
func _target(k: int) -> SubViewport:
	while targets.size() <= k:
		var made := SubViewport.new()
		made.name = "%s%d" % [_target_name, targets.size()]
		made.disable_3d = true
		made.transparent_bg = true
		made.snap_2d_transforms_to_pixel = false
		made.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		made.render_target_update_mode = SubViewport.UPDATE_DISABLED
		made.size = Vector2i.ONE
		add_child(made)
		made.world_2d = _world
		RenderingServer.global_shader_parameter_set(_textures[targets.size()], made.get_texture())
		targets.append(made)
		_parents.append(RID())
		_places.append(Vector4(-1.0, -1.0, -1.0, -1.0))
		_keys.append(Vector4.ZERO)
		_key(targets.size() - 1, FAR)
	return targets[k]
