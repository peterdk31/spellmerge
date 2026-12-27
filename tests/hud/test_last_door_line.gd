extends "res://tests/support/suite.gd"
## The line at the door to the run's last boss while the wizard is awake (hud/panels/last_door_line.gd): the circle's own
## words, under the door as a wizard comes near it, fading in and out where it stands.

const EventsScript := preload("res://core/events/events.gd")
const LastDoorLineScript := preload("res://hud/panels/last_door_line.gd")
const PactLineScript := preload("res://hud/panels/pact_line.gd")

## Loaded as it is needed: it is the "Hud" autoload's own scene.
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const NO_SAVE: String = "user://test_no_save.cfg"
const DT: float = 1.0 / 60.0
const DOOR_AT: Vector2 = Vector2(400, 200)


func test_it_says_the_circles_words_at_the_door() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var line := LastDoorLineScript.new()
	root.add_child(line)
	own(line)
	line.bind(bus)
	_frames(line, 30)
	check(not line.visible, "nobody near: none")
	bus.last_fight_door_shown.emit(true, DOOR_AT)
	check_equal(line.words(), "%s %s" % [PactLineScript.AWAKE_LEAD, PactLineScript.AWAKE_WORDS], "the circle's words")
	_frames(line, 1)
	check(line.visible and line.shown() < 1.0, "fading in, never popping")
	_frames(line, 30)
	check(is_equal_approx(line.shown(), 1.0), "then whole")
	check(absf(line.position.x + line.size.x * 0.5 - DOOR_AT.x) <= 1.0 and line.position.y > DOOR_AT.y, "under the door's middle")
	var stood: Vector2 = line.position
	bus.last_fight_door_shown.emit(false, Vector2.ZERO)
	_frames(line, 2)
	check(line.visible and line.position == stood, "fading out where it stood")
	_frames(line, 30)
	check(not line.visible, "gone")


func test_the_hud_has_it() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var hud := own((load(HUD_SCENE_PATH) as PackedScene).instantiate()) as Node
	hud.set("events", bus)
	hud.set("settings", SettingsFile.new(NO_SAVE))
	root.add_child(hud)
	var line := hud.get_node("Root/LastDoorLine") as LastDoorLineScript
	bus.last_fight_door_shown.emit(true, DOOR_AT)
	hud.call("step_hints", DT)
	check(line.visible and line.shown() > 0.0, "fading in at the door")


func _frames(line: LastDoorLineScript, count: int) -> void:
	for i in count:
		line.step(DT, Transform2D.IDENTITY)
