extends "res://tests/support/screenshot.gd"
## A film of the journey with its sound, as the game shows it: `-- --style=painting|ink --from=2 --to=3 --party=4`
## (places by number in the run; `--from=-1`: a run's start). Run it with `--write-movie <file>.avi --fixed-fps 60`: the
## engine writes the picture and the sound.

const EventsScript := preload("res://core/events/events.gd")

const PATH: String = "user://film_journey_settings.cfg"
const HEADS: Array[StaffBase] = [
	preload("res://content/wizard/staffs/curl/curl.tres"), preload("res://content/wizard/staffs/star/star.tres"),
	preload("res://content/wizard/staffs/moon/moon.tres"), preload("res://content/wizard/staffs/crystal/crystal.tres"),
]
## Frames of the dark before it and after it.
const LEAD: int = 20


func _init() -> void:
	warm_first = false
	pin_room = false
	# Every frame is one of the film.
	draw_between = true


func take() -> void:
	var asked: Dictionary[String, String] = {"style": "painting", "from": "2", "to": "3", "party": "4"}
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--") and argument.contains("="):
			asked[argument.get_slice("=", 0).trim_prefix("--")] = argument.get_slice("=", 1)
	var settings := SettingsFile.new(PATH)
	settings.set_setting(JourneyStyles.PIN_KEY, asked["style"])
	var events: EventsScript = root.get_node("Events").get("bus")
	var registry: Node = root.get_node("Registry")
	var layer := CanvasLayer.new()
	layer.layer = 120
	root.add_child(layer)
	var night := ColorRect.new()
	night.color = Color(0.105882, 0.0941176, 0.188235)
	night.size = JourneyRoad.SIZE
	layer.add_child(night)
	var own := EventsScript.new()
	own.ui_sound_requested.connect(func(id: StringName) -> void: events.ui_sound_requested.emit(id))
	var screen := JourneyScreen.new()
	screen.settings = settings
	var party: Array[int] = []
	party.assign(range(int(asked["party"])))
	screen.party = func() -> Array[int]: return party
	screen.staff_of = func(seat: int) -> StaffBase: return HEADS[seat]
	layer.add_child(screen)
	screen.bind(own, registry)
	PictureGrid.keep_fitted(layer)
	var places: Array[StringName] = []
	for place in JourneyRoad.shared().places.slice(1):
		places.append(place.id)
	for frame in LEAD:
		await process_frame
	own.journey_walked_requested.connect(func(_seat: int, _place: int) -> void: own.journey_closed.emit())
	screen.seats_here = func() -> int: return 1
	own.journey_opened.emit(places, int(asked["from"]), int(asked["to"]), true)
	while screen.is_showing():
		await process_frame
		screen.step(1.0 / 60.0)
	for frame in LEAD:
		await process_frame
	DirAccess.remove_absolute(PATH)
