extends "res://tests/support/screenshot.gd"
## The journey's picture in each style, by itself: `-- --style=painting|ink` (both when left out), `--from=`, `--to=` a
## stretch of the road (`JourneyRoad`; 0 the hub), `--party=1..4`; `--film`: every frame of the walk, into
## `user://film/<style>_<from>_<to>/`, else five moments of it into `user://screenshots/`.

const MOMENTS: Array[float] = [0.3, 1.6, 2.6, 3.4, 99.0]
const HEADS: Array[StaffBase] = [
	preload("res://content/wizard/staffs/curl/curl.tres"), preload("res://content/wizard/staffs/star/star.tres"),
	preload("res://content/wizard/staffs/moon/moon.tres"), preload("res://content/wizard/staffs/crystal/crystal.tres"),
]


func _init() -> void:
	warm_first = false


func take() -> void:
	var asked: Dictionary[String, String] = {"style": "", "from": "3", "to": "4", "party": "4"}
	var film: bool = false
	for argument: String in OS.get_cmdline_user_args():
		film = film or argument == "--film"
		if argument.begins_with("--") and argument.contains("="):
			asked[argument.get_slice("=", 0).trim_prefix("--")] = argument.get_slice("=", 1)
	for id: StringName in JourneyStyles.ALL:
		if asked["style"] == "" or StringName(asked["style"]) == id:
			await _show(id, int(asked["from"]), int(asked["to"]), int(asked["party"]), film)


func _show(id: StringName, from: int, to: int, party: int, film: bool) -> void:
	var view := JourneyView.new()
	view.road = JourneyRoad.shared()
	for seat in party:
		var staff := JourneyView.Staff.new()
		staff.seat = seat
		staff.base = HEADS[seat]
		view.staffs.append(staff)
	var walk := JourneyWalk.new(view, from, to)
	var layer := CanvasLayer.new()
	layer.layer = 120
	root.add_child(layer)
	var style: JourneyStyle = JourneyStyles.made(id)
	style.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for path in style.pictures():
		style.held[path] = load(path)
	layer.add_child(style)
	style.begin(view)
	var next: int = 0
	var frame: int = 0
	var clock: float = 0.0
	while not walk.is_done():
		walk.step(1.0 / 60.0)
		clock += 1.0 / 60.0
		style.show_view(view, 1.0 / 60.0)
		style.transform = view.framing()
		if film and frame % 2 == 0:
			await _grab_to("user://film/%s_%d_%d" % [id, from, to], "%04d.png" % (frame / 2))
		elif not film and (clock >= MOMENTS[next] or walk.is_done()):
			await shot("journey_%s_%d_%d_%d" % [id, from, to, next])
			next += 1
		frame += 1
	layer.queue_free()


func _grab_to(folder: String, file: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var image: Image = await grab()
	image.save_png(folder.path_join(file))
