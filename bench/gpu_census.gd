extends RefCounted
## What a frame asks of the GPU, by counts that hold on any GPU (the web's WebGL drawn in software on
## a cloud machine included): the owner's report of 2026-12-13, 25-30 fps in a run on the web against
## 120 in the hub. A full-screen pass costs the same on every machine in pixels shaded, whatever one
## machine's clock says, so these are counted, not timed:
##  - **render targets**: the viewports drawn this frame (the window's, every SubViewport updating),
##    each a target switch and a clear of its pixels;
##  - **screen reads**: shown items whose shader reads the screen (`hint_screen_texture`): each copies
##    the picture so far on the Compatibility path (the web's) before it draws;
##  - **fill**: the pixels shaded by every shown rect (a Control, a Sprite2D) with a shader, clipped
##    to its viewport, in screens (1.0: one whole picture), by shader;
##  - **lights**: 2D lights and occluders shown (Compatibility draws each lit item again a light),
##    CanvasGroups and BackBufferCopy nodes (each a render target of its own);
##  - **uploads**: the pictures the game handed the GPU a frame and their bytes (TextureUpload, the
##    one way the game updates a texture it keeps writing);
##  - **video memory**: the renderer's count, the render targets the SubViewports hold by owner
##    (`targets_held`: a floor's bake, a cached panel; the bakes kept out of the tree, `kept_bakes`), the textures the tree names, and the rest
##    (content loaded and held outside the tree, by the registry above all: every room's ground art).
##
## `begin()` notes the upload counts; `report(tree, label, frames)` frames later prints
## `BENCH: gpu census <label> ...` lines and returns the counts (tests/benchmark/test_gpu_census.gd
## holds the run's to a ceiling).

const TOP: int = 12

static var _uploads_at: int = 0
static var _bytes_at: int = 0


## Notes the uploads so far: the next `report` counts those after.
static func begin() -> void:
	_uploads_at = TextureUpload.all_uploads
	_bytes_at = TextureUpload.all_bytes


## Prints the census of `tree`'s frame under `label` (uploads a frame over the `frames` since
## `begin`) and returns its counts: targets, target_names (each drawn target's path, as the census line
## names it, without its size), target_pixels, screen_reads, fill (screens),
## fill_by_shader, lights, occluders, groups, back_buffer_copies, uploads, upload_bytes (a frame).
static func report(tree: SceneTree, label: String, frames: int) -> Dictionary:
	var root: Viewport = tree.root
	var picture: Vector2 = root.get_visible_rect().size
	var screen_pixels: float = maxf(picture.x * picture.y, 1.0)
	var targets: PackedStringArray = PackedStringArray()
	var target_names: PackedStringArray = PackedStringArray()
	var target_pixels: int = 0
	var viewports: Array[Node] = root.find_children("*", "SubViewport", true, false)
	viewports.push_front(root)
	for node in viewports:
		var viewport := node as Viewport
		var sub := viewport as SubViewport
		if sub != null and (sub.render_target_update_mode == SubViewport.UPDATE_DISABLED or sub.render_target_update_mode == SubViewport.UPDATE_ONCE or not _drawn(sub)):
			# Drawn when asked (a floor's bake, a cached HUD panel): the node keeps ONCE after its one
			# draw, so it says nothing of this frame.
			continue
		var size: Vector2i = Vector2i(picture) if sub == null else sub.size
		target_pixels += size.x * size.y
		targets.append("%s %dx%d" % [_short_path(viewport), size.x, size.y])
		target_names.append(_short_path(viewport))
	var fill: Dictionary[String, float] = {}
	var reads: Dictionary[String, int] = {}
	var unsized: Dictionary[String, int] = {}
	var plain: Dictionary[String, float] = {}
	var lights: int = 0
	var occluders: int = 0
	var groups: int = 0
	var copies: int = 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children(true):
			stack.append(child)
		var item := node as CanvasItem
		if item == null or not item.is_visible_in_tree():
			continue
		if item is Light2D:
			lights += 1
		elif item is LightOccluder2D:
			occluders += 1
		elif item is CanvasGroup:
			groups += 1
		elif item is BackBufferCopy:
			copies += 1
		var shader: Shader = _shader_of(item)
		if shader == null:
			var bounds: float = _shaded_pixels(item)
			if bounds > 0.0:
				var kind: String = _kind_of(item)
				plain[kind] = plain.get(kind, 0.0) + bounds / screen_pixels
			continue
		var name: String = shader.resource_path.get_file() if shader.resource_path != "" else "(inline shader)"
		var shaded: float = _shaded_pixels(item)
		if shaded < 0.0:
			unsized[name] = unsized.get(name, 0) + 1
		else:
			fill[name] = fill.get(name, 0.0) + shaded / screen_pixels
		if shader.code.contains("hint_screen_texture"):
			reads[name] = reads.get(name, 0) + 1
	var total_fill: float = 0.0
	for key: String in fill:
		total_fill += fill[key]
	var screen_reads: int = 0
	for key: String in reads:
		screen_reads += reads[key]
	var frames_counted: int = maxi(frames, 1)
	var uploads: float = float(TextureUpload.all_uploads - _uploads_at) / frames_counted
	var upload_bytes: float = float(TextureUpload.all_bytes - _bytes_at) / frames_counted
	print("BENCH: gpu census %s targets: %d (%.2f screens of pixels): %s" % [label, targets.size(), target_pixels / screen_pixels, ", ".join(targets)])
	print("BENCH: gpu census %s screen reads: %d (%s)" % [label, screen_reads, _top_int(reads)])
	print("BENCH: gpu census %s fill of shaded rects: %.2f screens (%s); shaded items of no known rect: %s" % [label, total_fill, _top_float(fill), _top_int(unsized)])
	print("BENCH: gpu census %s fill of unshaded items (bounds): %.2f screens (%s)" % [label, _sum(plain), _top_float(plain)])
	print("BENCH: gpu census %s lights %d, occluders %d, canvas groups %d, back buffer copies %d" % [label, lights, occluders, groups, copies])
	print("BENCH: gpu census %s uploads a frame: %.2f pictures, %.0f bytes" % [label, uploads, upload_bytes])
	var video_mb: float = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0
	var texture_mb: float = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0
	var buffer_mb: float = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0
	var found: Dictionary[String, float] = {}
	var by_size: String = _textures_by_size(root, found)
	var found_mb: float = _sum(found)
	print("BENCH: gpu census %s video memory: %.1f MB (textures %.1f, buffers %.1f), %d SubViewports alive; textures by size: %s" % [label, video_mb, texture_mb, buffer_mb, viewports.size() - 1, by_size])
	var held: Dictionary[String, float] = targets_held(viewports)
	# The floors' bakes let go and kept out of the tree for a later bake (floor_bake.gd's pool): no
	# node of the tree names them, but their targets hold their memory.
	for sub: SubViewport in kept_bakes(root):
		held["FloorBake kept"] = held.get("FloorBake kept", 0.0) + sub.size.x * sub.size.y * 8.0 / 1048576.0
	var held_mb: float = _sum(held)
	print("BENCH: gpu census %s render targets held: %.1f MB (%s)" % [label, held_mb, _top_float(held)])
	print("BENCH: gpu census %s textures the tree names: %.1f MB; held outside the tree and its targets (content loaded: every room's ground art, the registry's; fonts; the renderer's own): %.1f MB" % [label, found_mb, maxf(texture_mb - held_mb - found_mb, 0.0)])
	return {
		&"targets": targets.size(), &"target_names": target_names, &"target_pixels": target_pixels, &"screen_reads": screen_reads,
		&"fill": total_fill, &"fill_by_shader": fill, &"lights": lights, &"occluders": occluders,
		&"groups": groups, &"back_buffer_copies": copies, &"uploads": uploads, &"upload_bytes": upload_bytes, &"video_mb": video_mb,
		&"targets_held_mb": held_mb, &"targets_held": held,
	}


## The textures the shown tree draws or keeps (each SubViewport's target, every texture a node or
## its shader names, each once), grouped by size and where it comes from, the largest groups by
## bytes (4 a pixel; a guide to what fills the video memory, not the renderer's own count). Fills
## `textures_mb` with the textures but the viewports' (their targets are `targets_held`'s), as the
## renderer counts them.
static func _textures_by_size(root: Node, textures_mb: Dictionary[String, float]) -> String:
	var bytes: Dictionary[String, float] = {}
	var counts: Dictionary[String, int] = {}
	var seen: Dictionary[RID, bool] = {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children(true):
			stack.append(child)
		var held: Array[Texture2D] = []
		var sub := node as SubViewport
		if sub != null:
			held.append(sub.get_texture())
		# Every texture a property names (a node's own, its script's members, arrays of them).
		for property: Dictionary in node.get_property_list():
			var type: int = int(property["type"])
			if type != TYPE_OBJECT and type != TYPE_ARRAY and type != TYPE_DICTIONARY:
				continue
			var value: Variant = node.get(StringName(property["name"]))
			if type == TYPE_OBJECT and not is_instance_valid(value):
				continue
			if value is Texture2D:
				held.append(value as Texture2D)
			elif value is Array:
				for entry: Variant in value as Array:
					if typeof(entry) == TYPE_OBJECT and is_instance_valid(entry) and entry is Texture2D:
						held.append(entry as Texture2D)
			elif value is Dictionary:
				for entry: Variant in (value as Dictionary).values():
					if typeof(entry) == TYPE_OBJECT and is_instance_valid(entry) and entry is Texture2D:
						held.append(entry as Texture2D)
		var item := node as CanvasItem
		var shader_material := item.material as ShaderMaterial if item != null else null
		if shader_material != null and shader_material.shader != null:
			for uniform: Dictionary in shader_material.shader.get_shader_uniform_list():
				var value: Variant = shader_material.get_shader_parameter(StringName(uniform["name"]))
				if value is Texture2D:
					held.append(value as Texture2D)
		for texture in held:
			var rid: RID = texture.get_rid()
			if not rid.is_valid() or seen.has(rid):
				continue
			seen[rid] = true
			var key: String = "%s %dx%d" % [_owner_kind(node, texture), texture.get_width(), texture.get_height()]
			bytes[key] = bytes.get(key, 0.0) + texture.get_width() * texture.get_height() * 4.0 / 1048576.0
			counts[key] = counts.get(key, 0) + 1
			if not (texture is ViewportTexture):
				# As the renderer counts a texture: a third more than its pixels (measured 2026-12-13).
				textures_mb[key] = textures_mb.get(key, 0.0) + texture.get_width() * texture.get_height() * 4.0 * 4.0 / 3.0 / 1048576.0
	var total: float = 0.0
	for key: String in bytes:
		total += bytes[key]
	var keys: Array = bytes.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return bytes[a] > bytes[b])
	var parts := PackedStringArray()
	for key: String in keys.slice(0, TOP):
		parts.append("%s x%d %.1f MB" % [key, counts[key], bytes[key]])
	return "%.1f MB found: %s" % [total, ", ".join(parts)]


## The video memory the SubViewports alive hold, by owner (a floor's bake, a cached HUD panel, ...), in
## MB: each its pixels times 8 bytes, its colour and its depth buffer (a 2D SubViewport has both
## whatever its settings, measured on the Compatibility renderer, 2026-12-13). Drawn or not, a target
## holds its memory until it is freed or resized; the window's own is not counted. Headless runs have
## no video memory, but the nodes' sizes are the same, so a test can hold a run to these.
static func targets_held(viewports: Array[Node]) -> Dictionary[String, float]:
	var held: Dictionary[String, float] = {}
	for node in viewports:
		var sub := node as SubViewport
		if sub == null:
			continue
		var key: String = _target_owner(sub)
		held[key] = held.get(key, 0.0) + sub.size.x * sub.size.y * 8.0 / 1048576.0
	return held


## The floors' bake viewports kept out of the tree for a later bake (Feel's ground part's; none
## without it).
static func kept_bakes(root: Node) -> Array[SubViewport]:
	var ground: Node = root.get_node_or_null("Feel/Ground")
	var bake: Object = ground.get(&"bake") as Object if ground != null else null
	if bake == null or not bake.has_method(&"kept_viewports"):
		return []
	return bake.call(&"kept_viewports")


## Whose `viewport` is: a tile of a floor's bake by the bake's name (floor_tiles.gd), one kept for a later tile alike, any other by its name and its
## parent's kind (a cached HUD panel's `View` on `cached_view`).
static func _target_owner(viewport: SubViewport) -> String:
	var parent: Node = viewport.get_parent()
	if parent == null:
		return String(viewport.name)
	if parent.name == &"FloorBake":
		return String(parent.name)
	return "%s on %s" % [viewport.name, _kind_of(parent)]


static func _owner_kind(node: Node, texture: Texture2D) -> String:
	if texture.resource_path != "":
		return texture.resource_path.get_file()
	if node is SubViewport:
		return "SubViewport %s" % node.name
	var script: Script = node.get_script() as Script
	if script != null and script.resource_path != "":
		return "made by %s" % script.resource_path.get_file().get_basename()
	return "made, on %s %s" % [node.get_class(), node.name]


## Whether `viewport` is drawn: its own update mode, and its picture shown (a SubViewport drawn into a
## container that is hidden is still drawn; one whose update mode is "when visible" only if shown).
static func _drawn(viewport: SubViewport) -> bool:
	if viewport.render_target_update_mode != SubViewport.UPDATE_WHEN_VISIBLE and viewport.render_target_update_mode != SubViewport.UPDATE_WHEN_PARENT_VISIBLE:
		return true
	var parent := viewport.get_parent() as CanvasItem
	return parent == null or parent.is_visible_in_tree()


## The pixels `item`'s rect covers in its viewport (clipped to it), or -1 for an item drawn by its own
## commands (no rect known).
static func _shaded_pixels(item: CanvasItem) -> float:
	var local := Rect2()
	var control := item as Control
	var sprite := item as Sprite2D
	if control != null:
		local = Rect2(Vector2.ZERO, control.size)
	elif sprite != null and sprite.texture != null:
		local = sprite.get_rect()
	elif item is MultiMeshInstance2D:
		# A batch's box is the world (Batches.multimesh): its bounds say nothing of its pixels.
		return -1.0
	else:
		# Drawn by its own commands: the rect the renderer holds for them (their bounds: a guide).
		local = RenderingServer.debug_canvas_item_get_rect(item.get_canvas_item())
		if local.size == Vector2.ZERO:
			return -1.0
	var shown: Rect2 = item.get_global_transform_with_canvas() * local
	var visible: Rect2 = item.get_viewport().get_visible_rect()
	var clipped: Rect2 = shown.intersection(visible)
	return clipped.get_area()


static func _shader_of(item: CanvasItem) -> Shader:
	var material: Material = item.material
	if material == null and item.use_parent_material:
		var parent := item.get_parent() as CanvasItem
		while parent != null and material == null:
			material = parent.material
			if not parent.use_parent_material:
				break
			parent = parent.get_parent() as CanvasItem
	var shader_material := material as ShaderMaterial
	return shader_material.shader if shader_material != null else null


static func _sum(counts: Dictionary[String, float]) -> float:
	var total: float = 0.0
	for key: String in counts:
		total += counts[key]
	return total


static func _kind_of(node: Node) -> String:
	var script: Script = node.get_script() as Script
	if script != null and script.resource_path != "":
		return script.resource_path.get_file().get_basename()
	return node.get_class()


static func _top_int(counts: Dictionary[String, int]) -> String:
	var keys: Array = counts.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return counts[a] > counts[b])
	var parts := PackedStringArray()
	for key: String in keys.slice(0, TOP):
		parts.append("%s %d" % [key, counts[key]])
	return ", ".join(parts)


static func _top_float(counts: Dictionary[String, float]) -> String:
	var keys: Array = counts.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return counts[a] > counts[b])
	var parts := PackedStringArray()
	for key: String in keys.slice(0, TOP):
		parts.append("%s %.2f" % [key, counts[key]])
	return ", ".join(parts)


static func _short_path(viewport: Viewport) -> String:
	if viewport.get_parent() == null:
		return "root"
	return "%s/%s" % [viewport.get_parent().name, viewport.name]
