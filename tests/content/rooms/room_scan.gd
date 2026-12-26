extends RefCounted
## Helpers for tests of a room scene (content/rooms/**): read the markers and the wall
## collision rectangles out of the instantiated scene, and find the rooms a run's map can pick.

const RegistryScript := preload("res://core/registry/registry.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
## The most a crypt room's light is where nothing lights it, and the colour of its dark: a little warm,
## so its bone-coloured stone stays bone in the shade (docs/milestones/crypt-looks.md, "The candle bank"). No least: how dark a room may be is the owner's.
const CRYPT_AMBIENT_MOST: float = 0.6
const CRYPT_SHADE: Color = Color(1.0, 0.93, 0.88, 1.0)
## What a crypt room stands behind its north lip: its foot goes under the slab, so any lip fits it. No backdrop.
const NORTH_WALL: StringName = &"NorthWall"
## The nodes of a crypt room that stand on its north lip and rise over it.
const ON_THE_LIP: Array[StringName] = [NORTH_WALL, &"Bank"]
## What stands past a graveyard room's north edge: its wood and its sky (tools/graveyard_dusk.py; the
## owner's pick of 2026-12-26), checked by tests/content/rooms/test_graveyard_dusk.gd.
const BEHIND: StringName = &"Behind"


## Every room template a run's map can pick (a room that hosts a kind, content/rooms/README.md), by
## id, found by folder: a new template is checked the day it lands. `registry` has been scanned. A
## test's pinned copy of a room (bench/pinned_run.gd) is not one.
static func templates(registry: RegistryScript) -> Array[RoomBase]:
	var found: Array[RoomBase] = []
	for room: RoomBase in registry.run_content().rooms:
		if not room.kinds.is_empty() and not String(room.id).begins_with(PinnedRun.PREFIX):
			found.append(room)
	found.sort_custom(func(a: RoomBase, b: RoomBase) -> bool: return String(a.id) < String(b.id))
	return found


## Every piece a biome lays (the room templates, `templates`, and the walkways between them, seams
## among them), by id. `registry` has been scanned.
static func biome_pieces(registry: RegistryScript) -> Array[RoomBase]:
	var found: Array[RoomBase] = templates(registry)
	for item: Resource in registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room != null and room.walkway and room.scene != null:
			found.append(room)
	found.sort_custom(func(a: RoomBase, b: RoomBase) -> bool: return String(a.id) < String(b.id))
	return found


## The positions of the Marker2D children of `group` (for example "PlayerSpawns").
static func markers(root: Node, group: String) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var parent: Node = root.get_node_or_null(group)
	if parent == null:
		return points
	for child in parent.get_children():
		if child is Marker2D:
			points.append((child as Marker2D).position)
	return points


## True when every child of `group` is a Marker2D (and the group exists).
static func only_markers(root: Node, group: String) -> bool:
	var parent: Node = root.get_node_or_null(group)
	if parent == null:
		return false
	for child in parent.get_children():
		if not child is Marker2D:
			return false
	return true


## The rectangles of the room's walls (RectangleShape2D shapes of its wall-layer bodies, at any depth).
static func wall_rects(root: Node) -> Array[Rect2]:
	# The game's own reader: walls at any depth (a room's ground drawn from a shape keeps its walls
	# in the instanced ground scene, hub rework HR2), each where it really is.
	return RoomPlaces.wall_rects(root)


## The room's extent: the box round its wall rectangles (a crypt room's border holds the rest).
static func wall_bounds(root: Node) -> Rect2:
	var rects: Array[Rect2] = wall_rects(root)
	if rects.is_empty():
		return Rect2()
	var box: Rect2 = rects[0]
	for rect in rects:
		box = box.merge(rect)
	return box


## The area a Sprite2D covers in the world: its region, or a frame of its texture, at its scale (a 2x
## texture is drawn at half: ArtDetail).
static func sprite_rect(sprite: Sprite2D) -> Rect2:
	var size: Vector2 = sprite.region_rect.size if sprite.region_enabled else sprite.texture.get_size() / Vector2(sprite.hframes, sprite.vframes)
	return Rect2(sprite.position, size * sprite.scale.abs())


## The names of what `root` (a room's, a bridge's or a seam's layout) draws under its `Floor`: its
## own children at a lower z (a layout with no `Floor` is named too). A biome's piece draws none (the owner, 2026-11-23: no background of a
## room's own round its edge): what shows off its slab is the world's void, Feel's
## (gameplay/feel/void_backdrop.gd), and a backdrop over the piece's rectangle would hide it. A crypt room's
## NORTH_WALL is none: it stands over the lip. Nor are a graveyard room's wood and its giant (`BEHIND`): they
## stand past the north edge alone.
static func drawn_under_floor(root: Node) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var ground: CanvasItem = root.get_node_or_null("Floor") as CanvasItem
	if ground == null:
		found.append("(no Floor)")
		return found
	for child: Node in root.get_children():
		var item: CanvasItem = child as CanvasItem
		if item != null and item != ground and item.name != NORTH_WALL and not String(item.name).begins_with(BEHIND) and item.visible and item.z_index < ground.z_index:
			found.append(String(item.name))
	return found


## The game scripts in a room's scene: none is allowed. Its placements and zones (`RoomPlacement`,
## `RoomZone`, props W8c), its sockets (`RoomSocket`, connected biomes CB2) and its previews
## (`RoomPreview`, ground cover GC3) are not counted: scripts holding what stands where or showing
## what the game works out, taken out before play.
static func scripts_below(node: Node) -> int:
	if node is RoomPlacement or node is RoomZone or node is RoomSocket or node is CoastSocket or node is RoomPreview:
		return 0
	var count: int = 1 if node.get_script() != null else 0
	for child in node.get_children():
		count += scripts_below(child)
	return count


## What keeps `room` (its layout instanced as `root`) from being a floating crypt room (crypt rework,
## docs/milestones/crypt-rework.md, the owner's second round), one line each: its floor the ground
## drawn from its shape with no wall art (its edge an invisible wall over the dark), nothing of its
## own drawn under its slab (`drawn_under_floor`), a crypt room's `ambient` and `shade` (rule 6; docs/milestones/atmosphere.md, A), its floor-mark and debris colours named (rule
## 9), at least `pillars` `crypt_pillar` props, `sockets` sockets on its lip for the biome's bridges
## (a fight room's two, a way in and a way on; connected biomes CB8) and no exit prop of the row run.
## Its other props (a boss hall's dust heaps) are its own.
static func floating_room_problems(room: RoomBase, root: Node, pillars: int, sockets: int = 2) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var ground: Node = root.get_node_or_null("Floor")
	if ground == null or not ground.has_meta(&"ground_inputs"):
		problems.append("its floor is not a ground drawn from its shape")
	elif ground.get_node_or_null("Walls/WallArt") != null:
		problems.append("its ground draws wall art: a floating room's edge is an invisible wall over the dark")
	for under: String in drawn_under_floor(root):
		problems.append("%s is drawn under its slab, over the void" % under)
	if room.ambient > CRYPT_AMBIENT_MOST:
		problems.append("its ambient is %.2f, over a crypt room's %.2f (rule 6; docs/milestones/crypt-looks.md)" % [room.ambient, CRYPT_AMBIENT_MOST])
	if not room.shade.is_equal_approx(CRYPT_SHADE):
		problems.append("its dark is %s, not a crypt room's %s (crypt-looks.md)" % [room.shade, CRYPT_SHADE])
	if room.floor_mark_colors.is_empty() or room.debris_colors.is_empty():
		problems.append("it does not name its floor-mark and debris colours (rule 9)")
	var ids: Dictionary[StringName, int] = {}
	for prop: Resource in room.places().placed_of(PropBase):
		var id: StringName = (prop as PropBase).id
		ids[id] = ids.get(id, 0) + 1
	if ids.get(&"crypt_pillar", 0) < pillars:
		problems.append("%d crypt_pillar props, not at least %d" % [ids.get(&"crypt_pillar", 0), pillars])
	if room.places().socket_at.size() != sockets:
		problems.append("%d sockets, not its %d" % [room.places().socket_at.size(), sockets])
	if ids.get(&"crypt_gate", 0) + ids.get(&"room_exit", 0) != 0:
		problems.append("an exit of the row run stands in it")
	return problems


## Whether one sees down the shaft of the hole `hole` (a rectangle of a room's cells, `RoomPlaces.
## hole_rects`): the ground scene `ground`'s rock face (`Underside`, its art put on) is drawn over all of
## it but its edge, which a broken stone or corner may take (content/edges/README.md, "shaft").
static func shaft_shown(ground: Node, hole: Rect2) -> bool:
	var under := ground.find_child("Underside", true, false) as Sprite2D
	if under == null or under.texture == null:
		return false
	var image: Image = under.texture.get_image()
	var detail: float = 1.0 / under.scale.x
	var inside := Rect2i(hole.position * detail, hole.size * detail)
	var edge: int = 8
	for y in range(inside.position.y, inside.end.y):
		for x in range(inside.position.x, inside.end.x):
			var out: int = mini(mini(x - inside.position.x, inside.end.x - 1 - x), mini(y - inside.position.y, inside.end.y - 1 - y))
			if out >= edge and image.get_pixel(x, y).a < 1.0:
				return false
	return image.get_pixelv(inside.get_center()).a == 1.0
