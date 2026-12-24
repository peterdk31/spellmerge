extends RefCounted
## Where a body is drawn, as a line from its foot to its head and which outline it has round it
## (`body_outlines.gd`): what is drawn on it follows it (`status_looks.gd`): a stray's leaning and
## hopping, a player's pointing where it aims, a boss's, one flying lying down. And where its eyes are,
## which nothing drawn on it may cover. Worked out once a frame a body, from what its look drew.
##
## View only; allocates only a kind's first time.

const ActorsScript := preload("res://core/actors/actors.gd")
const BodyOutlinesScript := preload("res://gameplay/feel/body_outlines.gd")

## The most bodies in a frame.
const MOST: int = ActorsScript.ACTORS

## This frame's bodies, a row each: the feet (on the floor), the line's ends, half its common width and
## its widest, the outline's row, how much of the body shows (0 to 1) and how fast it goes (px/s).
var feet: PackedVector2Array = PackedVector2Array()
var tail: PackedVector2Array = PackedVector2Array()
var head: PackedVector2Array = PackedVector2Array()
var radius: PackedFloat32Array = PackedFloat32Array()
var widest: PackedFloat32Array = PackedFloat32Array()
var kind: PackedInt32Array = PackedInt32Array()
var shown: PackedFloat32Array = PackedFloat32Array()
var speed: PackedVector2Array = PackedVector2Array()
## The box its eyes are drawn in (empty: it has none).
var eyes: Array[Rect2] = []
var outlines: BodyOutlinesScript = BodyOutlinesScript.new()
## The row of each body this frame, by its node's id, and what shows each body's eyes.
var _row: Dictionary[int, int] = {}
var _faces: Dictionary[int, Node2D] = {}
## The kind each body is (`BodyOutlines.row_of`'s key).
var _kinds: Dictionary[int, int] = {}
var _count: int = 0


func _init() -> void:
	for each: PackedVector2Array in [feet, tail, head, speed]:
		each.resize(MOST)
	for each: PackedFloat32Array in [radius, widest, shown]:
		each.resize(MOST)
	kind.resize(MOST)
	eyes.resize(MOST)


func begin_frame() -> void:
	if _count == 0 and not _faces.is_empty():
		# Nobody has a status: what was found of the last ones is let go.
		_faces.clear()
		_kinds.clear()
		outlines.tidy()
	_row.clear()
	_count = 0


## The row `node` is in this frame.
func line_of(node: Node2D) -> int:
	var id: int = node.get_instance_id()
	var at: int = _row.get(id, -1)
	if at >= 0:
		return at
	at = mini(_count, MOST - 1)
	_count += 1
	_row[id] = at
	_measure(at, id, node)
	_find_eyes(at, id, node)
	return at


func _find_eyes(at: int, id: int, node: Node2D) -> void:
	if not _faces.has(id):
		_faces[id] = _face_of(node)
	eyes[at] = Rect2()
	var bearer: Node2D = _faces[id]
	if bearer == null or not is_instance_valid(bearer):
		return
	var box: Rect2 = Rect2()
	if bearer is Face:
		box = (bearer as Face).eyes_box()
		box.position += bearer.position
	else:
		var part := bearer as BodyPart
		var picture: Rect2 = part.get_rect()
		box = Rect2(picture.position + part.eyes.position * picture.size, part.eyes.size * picture.size)
		var up: Node2D = part
		while up != null and up != node:
			box = up.transform * box
			up = up.get_parent() as Node2D
		box.position.y -= (node as Actor).seen.air_height() if node is Actor else 0.0
	if box.has_area():
		eyes[at] = Rect2(feet[at] + box.position * node.scale.y, box.size * node.scale.y)


## What shows `node`'s eyes: its face, or the part they are drawn on; null for none.
func _face_of(node: Node2D) -> Node2D:
	for child in node.get_children():
		if child is Face:
			return child as Face
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(node.get_node_or_null(^"Sprite"), parts)
	for part in parts:
		if part.eyes.has_area():
			return part
	return null


func _measure(at: int, id: int, node: Node2D) -> void:
	var body := node as Actor
	var stands: Vector2 = BodyView.drawn_of(node)
	var up: float = 0.0
	feet[at] = stands
	shown[at] = 1.0
	speed[at] = Vector2.ZERO
	if body != null:
		shown[at] = body.seen.fade_shown() * (1.0 - body.seen.fall_share())
		speed[at] = body.seen.velocity
		up = body.seen.air_height()
	var sprite := node.get_node_or_null(^"Sprite") as Sprite2D
	if not node.is_visible_in_tree() or (sprite != null and not sprite.visible):
		shown[at] = 0.0
	# A player's staff points where it aims: its sheet has a frame a direction.
	var way := Vector2.ZERO
	if sprite != null and sprite.hframes == StaffLook.DIRECTIONS and sprite.vframes == StaffLook.RAMPS:
		way = Vector2.from_angle(float(sprite.frame_coords.x) * TAU / float(StaffLook.DIRECTIONS))
	var kind_of: int = _kind_of(id, node, sprite, way.x < 0.0)
	var row: int = outlines.row_of(kind_of)
	if row < 0:
		row = outlines.measure(kind_of, sprite, way)
	var low: Vector2 = outlines.tail[row]
	var high: Vector2 = outlines.head[row]
	if way != Vector2.ZERO:
		# (Its row was measured in the frame it was first seen in.)
		low = way * -low.length()
		high = way * high.length()
	var drawn: Transform2D = sprite.transform if sprite != null else Transform2D.IDENTITY
	var from: Vector2 = stands - Vector2(0.0, up)
	tail[at] = from + (drawn * low) * node.scale.y
	head[at] = from + (drawn * high) * node.scale.y
	var tall: float = tail[at].distance_to(head[at])
	kind[at] = row
	radius[at] = maxf(outlines.common[row] * tall, 3.0)
	widest[at] = outlines.widest[row] * tall


## The kind `node` is: its scene, its sprite's own picture and how many parts it shows as it is first
## asked, and for a player's staff which side it faces (its hook is drawn on the other side then).
func _kind_of(id: int, node: Node2D, sprite: Sprite2D, faces_left: bool) -> int:
	if not _kinds.has(id):
		var parts: int = 0
		if sprite != null:
			for child in sprite.get_children():
				parts += 1 if child is BodyPart and (child as BodyPart).visible else 0
		_kinds[id] = hash([node.scene_file_path, sprite.texture.get_instance_id() if sprite != null and sprite.texture != null else 0, parts])
	return _kinds[id] * 2 + (1 if faces_left else 0)
