extends "res://tests/support/empty_stage.gd"
## How every prop moves (the owner, 2026-12-16: "more fluent and good looking"; docs/STYLE.md,
## "Smooth"): on the empty stage, a sheet a prop (`prop_motion_<id>`), a row a moment of its looks and
## a column a moment of time, `STEP_FRAMES` frames apart. Its first row is its start state at rest (its
## loops, cross-fades and idle motion); each row after enters the next of its states from the one
## before it (that one played to its rest first), as a trigger would: its fade, the strip it plays
## once, its passage. Each prop on a stage of its own, so a barrel's blast never reaches another.

## Pictures a row, the frames between them, and pixels round each prop's art.
const SAMPLES: int = 16
const STEP_FRAMES: int = 4
const PAD: float = 8.0
## How many times bigger than drawn the sheet shows it (whole pixels).
const ZOOM: int = 2
## The screen's middle, and how far down a column of rows runs before the next column starts.
const CENTRE: Vector2 = SCREEN * 0.5
const COLUMN_HEIGHT: float = 330.0


func take() -> void:
	var props: Array[PropBase] = []
	if not await open_stage():
		return
	for resource: Resource in root.get_node("Registry").call("get_all", &"props"):
		if resource is PropBase:
			props.append(resource as PropBase)
	await close_stage()
	var only: String = OS.get_environment("PROP_MOTION_ONLY")
	for data in props:
		if only != "" and not (" %s " % data.id) in (" %s " % only):
			continue
		if not await open_stage():
			return
		await _sheet(data)
		await close_stage()


## `prop_motion_<id>`: its rows (above) side by side in time.
func _sheet(data: PropBase) -> void:
	var states: Array[StringName] = []
	for state in (data.states.list if data.states != null else []):
		states.append(state.state_id)
	if states.is_empty():
		states.append(&"")
	var cell: Vector2 = _art_size(data) + Vector2(PAD, PAD) * 2.0
	var per_column: int = maxi(int(COLUMN_HEIGHT / cell.y), 1)
	var columns: int = ceili(float(states.size()) / float(per_column))
	var size := Vector2(cell.x * float(columns), cell.y * float(mini(states.size(), per_column)))
	var corner: Vector2 = CENTRE - size * 0.5
	var bodies: Array[Actor] = []
	var middles: Array[Vector2] = []
	for row in states.size():
		var body: Actor = PropBody.make(data)
		if body == null:
			return
		var at: Vector2 = corner + Vector2(cell.x * float(row / per_column), cell.y * float(row % per_column))
		var bottom := Vector2(at.x + cell.x * 0.5, at.y + cell.y - PAD)
		stand(body, bottom - _first_offset(data))
		bodies.append(body)
		middles.append(at + cell * 0.5)
		if row > 1:
			# The state before this row's, played to its rest.
			body.state_triggers.enter(states[row - 1])
			(body.get_node("PropLook") as PropLook)._process(5.0)
	await process_frame
	for row in range(1, states.size()):
		bodies[row].state_triggers.enter(states[row])
	var sheet: Image = null
	var picture_cell := Vector2i.ZERO
	for sample in SAMPLES:
		var image: Image = await grab()
		# Picture pixels a screen pixel, and a world unit.
		var to_picture: float = float(image.get_width()) / root.get_visible_rect().size.x
		var unit: float = root.get_canvas_transform().get_scale().x * to_picture
		if sheet == null:
			picture_cell = Vector2i(cell * unit * float(ZOOM))
			sheet = Image.create(picture_cell.x * SAMPLES, picture_cell.y * states.size(), false, Image.FORMAT_RGBA8)
		for row in states.size():
			var corner_at := Vector2i((on_screen(middles[row]) * to_picture - cell * unit * 0.5).round())
			var crop: Image = image.get_region(Rect2i(corner_at, Vector2i(cell * unit)))
			crop.convert(Image.FORMAT_RGBA8)
			crop.resize(picture_cell.x, picture_cell.y, Image.INTERPOLATE_NEAREST)
			sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, crop.get_size()), Vector2i(picture_cell.x * sample, picture_cell.y * row))
		for i in STEP_FRAMES:
			await physics_frame
			await process_frame
	save(sheet, "prop_motion_%s" % data.id)


## The biggest frame of any layer of any of its looks and their passages.
func _art_size(data: PropBase) -> Vector2:
	var most := Vector2(16.0, 16.0)
	for look in data.looks:
		for layer in look.layers:
			if layer != null:
				most = most.max(Vector2(layer.frame_size()))
	return most


## Where its first look's first layer stands from its feet (a slab's is below its middle).
func _first_offset(data: PropBase) -> Vector2:
	for look in data.looks:
		if look != null and not look.layers.is_empty() and look.layers[0] != null:
			return look.layers[0].offset
	return Vector2.ZERO
