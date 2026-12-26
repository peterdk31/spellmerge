extends SceneTree
## What a full screen of a liquid of the floor (`-- --state=wet`, `oiled`, `burning`, `ice`) costs to draw against the same screen empty (ms a frame, a software renderer: only
## the ratio between two looks means anything). `film_waters.gd`'s companion; run old and new in turn.

const Flat := preload("res://gameplay/feel/cover_flat.gd")
const FLOOR: CoverKind = preload("res://content/cover/floor/floor.tres")
const FRAMES: int = 60


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i in 20:
		await process_frame
	var empty: float = await _time()
	var laid := CoverLayout.new()
	laid.columns = 40
	laid.rows = 23
	laid.size = Vector2(640.0, 368.0)
	laid.kinds = [FLOOR] as Array[CoverKind]
	laid.cells = PackedByteArray()
	laid.cells.resize(laid.columns * laid.rows)
	laid.cells.fill(1)
	var flat := Flat.new()
	flat.lay(laid, 0, 0.0)
	var holder := Node2D.new()
	holder.scale = Vector2(2.0, 2.0)
	root.add_child(holder)
	holder.add_child(flat)
	var shown: StringName = &"wet"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--state="):
			shown = StringName(argument.get_slice("=", 1))
	var wet: int = 0
	for at in FLOOR.states.size():
		if FLOOR.states[at].state_id == shown:
			wet = at
	for cell in laid.cells.size():
		# Puddles with dry floor between, a third of it.
		if (cell % 40) % 6 < 5 and (cell / 40) % 5 < 4:
			flat.show_cell(cell, 40, wet, 0.0)
	flat.hand(3.0)
	for i in 20:
		await process_frame
	for i in 3:
		print("BENCH %s %.2f ms a frame, empty %.2f" % [shown, await _time(), empty])
	quit()


func _time() -> float:
	var from: int = Time.get_ticks_usec()
	for i in FRAMES:
		await process_frame
	return float(Time.get_ticks_usec() - from) / 1000.0 / float(FRAMES)
