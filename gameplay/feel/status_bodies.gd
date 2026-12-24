extends RefCounted
## Where a body is drawn, as a line from its foot to its head and which outline it has round it
## (`body_outlines.gd`): what is drawn on it follows it (`status_looks.gd`): a stray's leaning and
## hopping, a player's pointing where it aims, a boss's, one flying lying down. And where its eyes are,
## which nothing drawn on it may cover. Worked out once a frame a body, from what its look drew.
##
## View only; allocates only a kind's first time.

const ActorsScript := preload("res://core/actors/actors.gd")
const BodyOutlinesScript := preload("res://gameplay/feel/body_outlines.gd")

## So many more known than are drawn on, and what was found of them is let go.
const KNOWN_SPARE: int = 64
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
## What was found of each body the first time it was asked for, by its node's id.
var _known: Dictionary[int, Known] = {}
var _frame: int = 0
var _count: int = 0


## A body's parts, found once: what is asked of it each frame is asked of these.
class Known:
	extends RefCounted
	var body: Actor = null
	var sprite: Sprite2D = null
	## The picture its sprite had then: another (a staff swapped) and it is found anew.
	var art: Texture2D = null
	## What shows its eyes (`_face_of`).
	var bearer: Node2D = null
	## Its kind (`_kind_of`), and whether it is a player's staff, whose sheet has a frame a direction.
	var kind: int = 0
	var points: bool = false
	## The row it is in, in the frame it was last asked for.
	var row: int = 0
	var frame: int = -1


func _init() -> void:
	for each: PackedVector2Array in [feet, tail, head, speed]:
		each.resize(MOST)
	for each: PackedFloat32Array in [radius, widest, shown]:
		each.resize(MOST)
	kind.resize(MOST)
	eyes.resize(MOST)


## A new frame, with things on at most `on` bodies.
func begin_frame(on: int = 0) -> void:
	if _known.size() > on + KNOWN_SPARE or (on == 0 and not _known.is_empty()):
		_known.clear()
	if on == 0:
		outlines.tidy()
	_frame += 1
	_count = 0


## The row `node` is in this frame.
func line_of(node: Node2D) -> int:
	var known: Known = _known.get(node.get_instance_id())
	if known == null or (known.sprite != null and known.sprite.texture != known.art):
		known = _find(node)
		_known[node.get_instance_id()] = known
	if known.frame == _frame:
		return known.row
	known.frame = _frame
	known.row = mini(_count, MOST - 1)
	_count += 1
	_measure(known.row, known, node)
	_find_eyes(known.row, known, node)
	return known.row


func _find(node: Node2D) -> Known:
	var known := Known.new()
	known.body = node as Actor
	known.sprite = node.get_node_or_null(^"Sprite") as Sprite2D
	known.art = known.sprite.texture if known.sprite != null else null
	known.bearer = _face_of(node)
	known.kind = _kind_of(node, known.sprite)
	known.points = known.sprite != null and known.sprite.hframes == StaffLook.DIRECTIONS and known.sprite.vframes == StaffLook.RAMPS
	return known


func _find_eyes(at: int, known: Known, node: Node2D) -> void:
	eyes[at] = Rect2()
	if not is_instance_valid(known.bearer):
		return
	var box: Rect2 = Rect2()
	var face := known.bearer as Face
	if face != null:
		box = face.eyes_box()
		box.position += face.position
	else:
		var part := known.bearer as BodyPart
		var picture: Rect2 = part.get_rect()
		box = Rect2(picture.position + part.eyes.position * picture.size, part.eyes.size * picture.size)
		var up: Node2D = part
		while up != null and up != node:
			box = up.transform * box
			up = up.get_parent() as Node2D
		box.position.y -= known.body.seen.air_height() if known.body != null else 0.0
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


func _measure(at: int, known: Known, node: Node2D) -> void:
	var body: Actor = known.body
	var stands: Vector2 = BodyView.drawn_of(node)
	var up: float = 0.0
	feet[at] = stands
	shown[at] = 1.0
	speed[at] = Vector2.ZERO
	if body != null:
		shown[at] = body.seen.fade_shown() * (1.0 - body.seen.fall_share())
		speed[at] = body.seen.velocity
		up = body.seen.air_height()
	var sprite: Sprite2D = known.sprite
	if not node.is_visible_in_tree() or (sprite != null and not sprite.visible):
		shown[at] = 0.0
	# A player's staff points where it aims.
	var way := Vector2.ZERO
	if known.points:
		way = Vector2.from_angle(float(sprite.frame_coords.x) * TAU / float(StaffLook.DIRECTIONS))
	# (Facing left its hook is drawn on the other side: a kind of its own.)
	var kind_of: int = known.kind * 2 + (1 if way.x < 0.0 else 0)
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


## The kind `node` is (`BodyOutlines.row_of`'s key, all but the way it faces): its scene, its sprite's
## own picture and how many parts it shows as it is first asked.
func _kind_of(node: Node2D, sprite: Sprite2D) -> int:
	var parts: int = 0
	if sprite != null:
		for child in sprite.get_children():
			parts += 1 if child is BodyPart and (child as BodyPart).visible else 0
	return hash([node.scene_file_path, sprite.texture.get_instance_id() if sprite != null and sprite.texture != null else 0, parts])
