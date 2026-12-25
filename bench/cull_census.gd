extends RefCounted
## What a frame draws or steps outside the picture (the owner, 2026-12-14: "Are we not culling the
## things outside the cameras correctly?"). Godot culls a canvas item by the rect of its own draw
## commands (`RenderingServer.debug_canvas_item_get_rect`, put through the item's transform), so an
## item whose rect misses the picture costs nothing to draw; one whose rect is the world (a batch's
## box, `Batches.multimesh`; a look that draws the whole world on one item) is drawn whole wherever
## the picture is, its primitives sent and its pixels clipped by the GPU. The census counts, for the
## root viewport's world (not the HUD's screen layers, not a SubViewport's own drawing):
##  - **items**: the shown canvas items with draw commands, those culled (their rect off the picture),
##    those drawn, and of the drawn the "big" ones (a rect over BIG screens: culling never skips them),
##    by kind, with how much of their rect is in the picture;
##  - **batches**: each shown MultiMesh's instances drawn and how many of them lie off the picture
##    (their place over MARGIN pixels outside it): sent to the GPU, never seen;
##  - **steps**: the nodes that process every frame (`_process`) placed off the picture by more than a
##    screen, by kind: work a frame for what nobody sees (Godot culls drawing, never processing).
## Printed as `BENCH: cull census <label> ...` lines by `--census` (biome_frames_runner.gd); returns
## its counts (tests/benchmark/test_gpu_census.gd).

const TOP: int = 12
## A drawn item whose rect is this many screens or more is "big" (culled only when it misses whole).
const BIG: float = 2.0
## How far outside the picture (picture pixels) an instance's place must be to count as off it.
const MARGIN: float = 64.0


## Prints the census of `tree`'s root viewport under `label` and returns its counts: items, culled,
## drawn, big (drawn), batch_instances, instances_off, steps, steps_off.
static func report(tree: SceneTree, label: String) -> Dictionary:
	var root: Viewport = tree.root
	var view: Rect2 = root.get_visible_rect()
	var screen: float = maxf(view.get_area(), 1.0)
	var items: int = 0
	var culled: int = 0
	var drawn: int = 0
	var big: Dictionary[String, float] = {}
	var big_seen: Dictionary[String, float] = {}
	var culled_by: Dictionary[String, int] = {}
	var instances: int = 0
	var instances_off: int = 0
	var off_by: Dictionary[String, int] = {}
	var steps: int = 0
	var steps_off: Dictionary[String, int] = {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is SubViewport:
			# Its own picture: drawn (or not) as a whole, counted by the GPU census.
			continue
		if node is CanvasLayer and not (node as CanvasLayer).follow_viewport_enabled:
			# The HUD's and the markers' screen layers: in the picture by making.
			continue
		for child in node.get_children(true):
			stack.append(child)
		var item := node as CanvasItem
		if item == null or not item.is_visible_in_tree():
			continue
		var at: Vector2 = item.get_global_transform_with_canvas().origin
		if item.is_processing() and not view.grow(view.size.x).has_point(at):
			steps_off[_kind_of(item)] = steps_off.get(_kind_of(item), 0) + 1
		if item.is_processing():
			steps += 1
		var batch := item as MultiMeshInstance2D
		if batch != null and batch.multimesh != null:
			var count: int = batch.multimesh.visible_instance_count
			if count < 0:
				count = batch.multimesh.instance_count
			var to_screen: Transform2D = item.get_global_transform_with_canvas()
			var grown: Rect2 = view.grow(MARGIN)
			var off: int = 0
			for index in count:
				if not grown.has_point(to_screen * batch.multimesh.get_instance_transform_2d(index).origin):
					off += 1
			instances += count
			instances_off += off
			if off > 0:
				off_by[_kind_of(item)] = off_by.get(_kind_of(item), 0) + off
		var local: Rect2 = RenderingServer.debug_canvas_item_get_rect(item.get_canvas_item())
		if local.size == Vector2.ZERO:
			continue
		items += 1
		var shown: Rect2 = item.get_global_transform_with_canvas() * local
		var kind: String = _kind_of(item)
		if not shown.intersects(view):
			culled += 1
			culled_by[kind] = culled_by.get(kind, 0) + 1
			continue
		drawn += 1
		var screens: float = shown.get_area() / screen
		if screens >= BIG:
			var name: String = "%s (%s)" % [item.name, kind]
			big[name] = big.get(name, 0.0) + screens
			big_seen[name] = shown.intersection(view).get_area() / maxf(shown.get_area(), 1.0)
	var big_parts := PackedStringArray()
	var big_keys: Array = big.keys()
	big_keys.sort_custom(func(a: String, b: String) -> bool: return big[a] > big[b])
	for key: String in big_keys.slice(0, TOP):
		big_parts.append("%s %.1f screens, %.0f%% in the picture" % [key, big[key], 100.0 * big_seen[key]])
	var steps_count: int = 0
	for key: String in steps_off:
		steps_count += steps_off[key]
	print("BENCH: cull census %s items: %d with draw commands, %d culled (rect off the picture: %s), %d drawn, %d of them big (%.0f+ screens, culled only when off whole): %s" % [label, items, culled, _top_int(culled_by), drawn, big.size(), BIG, "; ".join(big_parts)])
	print("BENCH: cull census %s batches: %d instances drawn, %d of them off the picture (%s)" % [label, instances, instances_off, _top_int(off_by)])
	print("BENCH: cull census %s steps: %d nodes process a frame, %d of them over a screen off the picture (%s)" % [label, steps, steps_count, _top_int(steps_off)])
	return {&"items": items, &"culled": culled, &"drawn": drawn, &"big": big.size(), &"batch_instances": instances, &"instances_off": instances_off, &"steps": steps, &"steps_off": steps_count}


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
