extends SceneTree
## Every moment of every body that lists them (`BodyMoments`, tests/body_moments/): a strip a moment
## (`moment_<body>_<id>`), CELLS frames of it side by side, on sand above and in moss green below, with
## no run, so it is quick.
##
## godot --path . --fixed-fps 60 --script res://tests/screenshots/shot_body_moments.gd [-- --only=idle,lunge] [--body=castaway]

const CELLS: int = 8
const CELL: Vector2i = Vector2i(200, 226)
## The body's feet in a cell, and how many screen pixels a world px is.
const FEET: Vector2 = Vector2(100.0, 192.0)
const ZOOM: int = 2
const STEP: float = 1.0 / 60.0
const GROUNDS: Array[Color] = [Color8(207, 163, 97), Color8(52, 74, 52)]


func _initialize() -> void:
	_take.call_deferred()


func _take() -> void:
	var only: PackedStringArray = PackedStringArray()
	var wanted: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
		elif arg.begins_with("--body="):
			wanted = arg.trim_prefix("--body=")
	for layer: Node in root.get_children():
		if layer is CanvasLayer:
			(layer as CanvasLayer).visible = false
	DirAccess.make_dir_recursive_absolute("user://screenshots")
	var view := SubViewport.new()
	view.size = CELL * ZOOM
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.canvas_transform = Transform2D(0.0, Vector2.ONE * ZOOM, 0.0, Vector2.ZERO)
	var ground := ColorRect.new()
	ground.size = CELL + Vector2i(4, 4)
	ground.z_index = -10
	view.add_child(ground)
	var all: Dictionary[StringName, BodyMoments] = BodyMomentsList.found()
	for body: StringName in all:
		if not wanted.is_empty() and body != StringName(wanted):
			continue
		var player := MomentsPlayer.of(all[body])
		view.add_child(player)
		for moment: BodyMoment in all[body].moments:
			if only.is_empty() or only.has(String(moment.id)):
				await _film(view, ground, player, moment, "moment_%s_%s" % [body, moment.id])
		player.free()
	quit()


func _film(view: SubViewport, ground: ColorRect, player: MomentsPlayer, moment: BodyMoment, called: String) -> void:
	var film := Image.create(CELL.x * ZOOM * CELLS, CELL.y * ZOOM * GROUNDS.size(), false, Image.FORMAT_RGB8)
	player.play(moment.id)
	var ticks: int = roundi(moment.seconds / STEP)
	var taken: int = 0
	for tick in ticks:
		player.step(STEP)
		if tick * CELLS < taken * ticks:
			continue
		# The picture goes with the body, on whole pixels.
		view.canvas_transform.origin = ((FEET - player.position) * ZOOM).round()
		ground.position = player.position - FEET - Vector2(2.0, 2.0)
		for at in GROUNDS.size():
			ground.color = GROUNDS[at]
			await process_frame
			await RenderingServer.frame_post_draw
			var image: Image = view.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			film.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(taken * CELL.x, at * CELL.y) * ZOOM)
		taken += 1
	film.save_png("user://screenshots/%s.png" % called)
	print("saved ", called)
