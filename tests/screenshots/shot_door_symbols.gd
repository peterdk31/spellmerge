extends "res://tests/support/screenshot.gd"
## Every kind of room with an icon of its own, as a chamber run's door's sign shows it (docs/milestones/chamber-runs.md,
## CH2; gameplay/feel/chamber_door_signs.gd): with its name (door_symbols), and with none, for asking somebody what
## each leads to (door_symbols_blind).
const LooksScript := preload("res://gameplay/feel/chamber_door_looks.gd")
const SignsScript := preload("res://gameplay/feel/chamber_door_signs.gd")
const FrameScript := preload("res://gameplay/feel/chamber_door_frame.gd")
const EventsScript := preload("res://core/events/events.gd")
const COLUMNS: int = 6
const CELL := Vector2(100.0, 86.0)
## The start, and the kinds that share another's icon.
const HIDDEN: Array[StringName] = [&"boss_first", &"boss_second", &"start", &"fountain", &"lair"]


func take() -> void:
	if not need(["Registry"]):
		return
	var kinds: Array[RoomKind] = []
	for kind: RoomKind in root.get_node("Registry").call(&"get_all", &"room_kinds"):
		if kind.icon != null and not HIDDEN.has(kind.id):
			kinds.append(kind)
	var layer := CanvasLayer.new()
	layer.layer = 5
	root.add_child(layer)
	var back := ColorRect.new()
	back.color = Palette.shades_of(&"stone")[1]
	back.size = Vector2(1280.0, 720.0)
	layer.add_child(back)
	var bus := EventsScript.new()
	var looks := LooksScript.new()
	looks.registry = root.get_node("Registry")
	looks.bind(bus)
	root.add_child(looks)
	var signs := SignsScript.new()
	signs.looks = looks
	root.add_child(signs)
	var names := Node.new()
	layer.add_child(names)
	for at in kinds.size():
		var kind: RoomKind = kinds[at]
		var middle: Vector2 = Vector2(70.0, 60.0) + Vector2(at % COLUMNS, floori(float(at) / COLUMNS)) * CELL
		var area := Rect2(Vector2.ZERO, Vector2(40.0, 64.0))
		area.position = middle - FrameScript.doorway_of(area, Vector2.RIGHT)
		bus.chamber_door_shown.emit(at, area, Vector2.RIGHT, kind.id, true, 0)
		var label := Label.new()
		label.text = "%d %s" % [at + 1, kind.display_name]
		label.position = middle * 2.0 + Vector2(-60.0, 52.0)
		names.add_child(label)
	for _frame in 40:
		looks.advance(1.0 / 60.0)
	var views := ScreenViews.new()
	views.set_single(SCREEN, Transform2D.IDENTITY, 1)
	signs.step(1.0, views, null, PackedFloat32Array([0.0, 0.0, 0.0, 0.0]))
	await settle()
	await shot("door_symbols")
	for label: Label in names.get_children():
		label.text = label.text.get_slice(" ", 0)
	await shot("door_symbols_blind")
