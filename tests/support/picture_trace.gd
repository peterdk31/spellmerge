extends RefCounted
## What a drawn frame showed, as far as a headless run can tell (perf plan T4-11h,
## docs/milestones/perf-t4-11.md): taken at each drawn frame's start, so it is the last frame's
## work. Two runs of one recording (attached against detached, tests/core/test_views_detached_game.gd)
## are compared frame by frame, part by part.
##
## The parts (`lines`, one a part):
##
## - **flashes:** Feel's flash slots, as tests/gameplay/feel/test_feel_hit_rows_dense.gd reads them.
## - **motes:** the mote pool's rows (its buffers' hashes) and counts.
## - **feel:** the shake, the damage numbers alive, the hit sounds asked.
## - **shots:** the shots' drawing: each batch's rows and counts (`ProjectileManager._buffers`,
##   `_batch_counts`) and the drawn slots (`_drawn_seq`, `_drawn_batch`).
## - **looks:** every drawn node of the game's world and the bodies' looks, in tree order: its place,
##   turn, scale, colour, whether it shows, its frame (a sprite), its points (a line or a polygon).
##   Nodes are named by their place in the tree, never by name (the engine numbers nodes made at
##   run time by a counter of the process).

const FeelScript := preload("res://gameplay/feel/feel.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")

const PARTS: Array[String] = ["flashes", "motes", "feel", "shots", "looks"]


## One line a part (PARTS) of what the frame under `root` has drawn.
static func lines(root: Window) -> PackedStringArray:
	var out := PackedStringArray()
	var feel: FeelScript = root.get_node_or_null(^"Feel") as FeelScript
	var pm: ManagerScript = root.get_node_or_null(^"Projectiles") as ManagerScript
	if feel == null or pm == null:
		return out
	var flashes: Array = []
	for slot in feel._flash_kind.size():
		flashes.append([feel._flash_kind[slot], feel._flash_at[slot], feel._flash_dir[slot], feel._flash_core[slot], feel._flash_ramp[slot], feel._flash_zoom[slot],
				feel._flash_look[slot], feel._flash_age[slot], feel._flash_seconds[slot], feel._flash_length[slot], feel._flash_light[slot], feel._flash_floor[slot], feel._flash_special[slot]])
	out.append("flashes %d %d %d" % [hash(flashes), feel._next_flash, feel._flashes_shown])
	var pool: Object = feel.motes()
	var buffers: Array = pool.get(&"_buffers") if pool != null else []
	out.append("motes %d %s %s" % [hash(buffers), str(pool.get(&"_next")) if pool != null else "", str(pool.get(&"written")) if pool != null else ""])
	out.append("feel %s %s %d %d" % [str(feel._trauma), str(feel.shake_offset), feel.live_labels(), feel._hit_sounds])
	out.append("shots %d %s %d %d" % [hash(pm._buffers), str(pm._batch_counts), hash(pm._drawn_seq), hash(pm._drawn_batch)])
	var looks: Array = []
	for name: String in ["Flow", "Feel", "Entities"]:
		var node: Node = root.get_node_or_null(NodePath(name))
		if node != null:
			_looks(node, looks)
	out.append("looks %d %d" % [looks.size(), hash(looks)])
	return out


## Every drawn node under `node`, depth first, appended to `out` as an array of what shows.
static func _looks(node: Node, out: Array) -> void:
	var item: CanvasItem = node as CanvasItem
	if item != null:
		var row: Array = [node.get_index(), item.visible, item.modulate, item.self_modulate, item.z_index]
		var placed: Node2D = node as Node2D
		if placed != null:
			row.append_array([placed.position, placed.rotation, placed.scale, placed.skew])
		var sprite: Sprite2D = node as Sprite2D
		if sprite != null:
			row.append_array([sprite.frame, sprite.region_rect, sprite.flip_h, sprite.flip_v, sprite.offset])
		var line: Line2D = node as Line2D
		if line != null:
			row.append(line.points)
		var shape: Polygon2D = node as Polygon2D
		if shape != null:
			row.append(shape.polygon)
		out.append(row)
	for child: Node in node.get_children():
		_looks(child, out)
