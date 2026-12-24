class_name SeenWorld
extends RefCounted
## Whether a place in the world is in, or near, what this machine shows now: for a look that animates on
## its own (`PropLook`) and need not while nobody can see it (the owner, 2026-12-23: the web build must run
## well; a room's neighbours animated their props unseen). Asked of a viewport: its one picture, or while
## the screen is split each view's own part of the world (`ScreenViews.on`), found once a frame and kept.
##
## The boxes are the ones the last frame was drawn by when Feel has not placed the camera yet this frame,
## so ask with a margin past what the thing draws. View only.

## The viewport and the drawn frame the boxes were found for, and the boxes (world px).
static var _of: int = 0
static var _frame: int = -1
static var _boxes: Array[Rect2] = []


## Whether `point` (world px) is within `margin` of what `viewport` shows. True with no viewport or
## nothing shown: what cannot be told is not left out.
static func shows(viewport: Viewport, point: Vector2, margin: float) -> bool:
	if viewport == null:
		return true
	var frame: int = Engine.get_process_frames()
	if frame != _frame or viewport.get_instance_id() != _of:
		_frame = frame
		_of = viewport.get_instance_id()
		_find(viewport)
	for box in _boxes:
		if point.x >= box.position.x - margin and point.y >= box.position.y - margin and point.x <= box.end.x + margin and point.y <= box.end.y + margin:
			return true
	return _boxes.is_empty()


## Find the boxes again at the next question (a test that moves the picture within a frame).
static func forget() -> void:
	_frame = -1


static func _find(viewport: Viewport) -> void:
	_boxes.clear()
	var split: ScreenViews = ScreenViews.on(viewport)
	if split != null and split.is_split():
		for view in split.count:
			_add(split.view_world_box(view))
	else:
		_add(viewport.get_canvas_transform().affine_inverse() * viewport.get_visible_rect())


static func _add(box: Rect2) -> void:
	if box.has_area():
		_boxes.append(box)
