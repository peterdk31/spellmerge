extends RefCounted
## The warp circles' lenses (a hole's, gameplay/feel/hole_looks.gd, through `SpellLight.set_warps`):
## each circle a BackBufferCopy of its lens's rect alone and a rect over it drawn with
## `warp_lens.gdshader`, which shows the floor round the circle drawn in toward it. They are drawn
## just before the light's apply rect (the same z, earlier in the tree), so the light multiplies the
## lens as it does the floor, at the pixel where it is shown. The light's own pass reads no screen
## (the owner, 2026-12-14): only a lens does, and only its rect, so with no circle on screen nothing
## is copied or drawn. This knows nothing of holes or of the light.
##
## A circle shown is one whose lens reaches a view (`follow`). Godot takes a BackBufferCopy's rect
## as the target's own pixels, through no transform of the node's or the canvas's (both renderers,
## Godot 4.7), so each copy is at the origin and its rect is worked out a frame from where the lens is
## drawn in each view: the union of its pixels in every view it reaches (each view is a target of its
## own, so a split copies a little more than its own lens, never less). Lenses that overlap are drawn
## in turn, the later reading the earlier's picture (two holes that close are rare and both pull the
## floor in).

const SHADER: Shader = preload("res://gameplay/feel/warp_lens.gdshader")
## The most circles drawn at once: past them a hole is drawn by its art alone.
const MOST: int = 8
## How far out past the core a lens reaches: REACH of the core's radius, at least REACH_LEAST pixels
## (warp_lens.gdshader's WARP_REACH and WARP_REACH_LEAST).
const REACH: float = 1.5
const REACH_LEAST: float = 6.0
## Pixels past what a lens draws and reads that its copy and rect cover (the art pixel's centre).
const MARGIN: float = 2.0

## Each circle's copy and rect, in turn (MOST of each). Read only.
var copies: Array[BackBufferCopy] = []
var rects: Array[ColorRect] = []
## The circles handed (`set_circles`) and how many, and how many are drawn now (`follow`). Read only.
var circles: PackedVector4Array = PackedVector4Array()
var count: int = 0
var shown: int = 0


## The copies and rects, made under `parent` at z `z`, hidden until a circle is shown.
func _init(parent: Node, z: int) -> void:
	circles.resize(MOST)
	for k in MOST:
		var copy := BackBufferCopy.new()
		copy.name = "LensCopy%d" % k
		copy.copy_mode = BackBufferCopy.COPY_MODE_RECT
		copy.top_level = true
		copy.position = Vector2.ZERO
		copy.z_index = z
		copy.visible = false
		parent.add_child(copy)
		copies.append(copy)
		var rect := ColorRect.new()
		rect.name = "Lens%d" % k
		rect.top_level = true
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.z_index = z
		rect.visible = false
		var material := ShaderMaterial.new()
		material.shader = SHADER
		rect.material = material
		parent.add_child(rect)
		rects.append(rect)


## The circles drawn from the next `follow`: `now` of `given` (each x, y, core radius, depth; MOST at most).
func set_circles(given: PackedVector4Array, now: int) -> void:
	count = clampi(now, 0, mini(MOST, given.size()))
	for k in count:
		circles[k] = given[k]


## How far from its point the lens of `circle` draws and reads (world px).
static func radius_of(circle: Vector4) -> float:
	return circle.z + maxf(maxf(REACH_LEAST, circle.z * REACH), circle.w) + MARGIN


## The lenses placed and shown for the circles handed, each only where it reaches one of the first
## `drawn` of `views` (the viewports the world is drawn in); every other copy and rect hidden.
func follow(views: Array[Viewport], drawn: int) -> void:
	shown = 0
	for k in count:
		var circle: Vector4 = circles[k]
		var r: float = radius_of(circle)
		var box := Rect2(circle.x - r, circle.y - r, r * 2.0, r * 2.0)
		var pixels: Rect2 = _pixels_of(box, views, drawn)
		if not pixels.has_area():
			continue
		var copy: BackBufferCopy = copies[shown]
		var rect: ColorRect = rects[shown]
		copy.rect = pixels
		rect.position = box.position
		rect.size = box.size
		(rect.material as ShaderMaterial).set_shader_parameter(&"warp", circle)
		copy.visible = true
		rect.visible = true
		shown += 1
	for k in range(shown, MOST):
		if rects[k].visible:
			copies[k].visible = false
			rects[k].visible = false


## The target's pixels that the world rect `box` covers in each of the first `drawn` of `views`,
## clipped to each view's picture and joined (grown to whole pixels); none where it reaches none.
static func _pixels_of(box: Rect2, views: Array[Viewport], drawn: int) -> Rect2:
	var joined := Rect2()
	for k in mini(drawn, views.size()):
		var view: Viewport = views[k]
		if view == null or not is_instance_valid(view):
			continue
		var final: Transform2D = view.get_final_transform()
		var clipped: Rect2 = (final * view.global_canvas_transform * view.canvas_transform * box).intersection(final * view.get_visible_rect())
		if not clipped.has_area():
			continue
		var whole := Rect2(clipped.position.floor(), Vector2.ZERO).expand(clipped.end.ceil())
		joined = whole if not joined.has_area() else joined.merge(whole)
	return joined
