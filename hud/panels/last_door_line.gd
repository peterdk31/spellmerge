extends "res://hud/panels/placed_line.gd"
## The line at the door to the run's last boss while the wizard is awake (docs/milestones/wizard-boss.md, "So nobody loses
## a win by surprise"; node Root/LastDoorLine, made by `panels.gd`): the circle's line's own words again, as a wizard comes
## near that door (`last_fight_door_shown`).
##
##     line.bind(events)
##     line.step(delta, to_screen, views, layer)    # every frame

const EventsScript := preload("res://core/events/events.gd")
const PactLineScript := preload("res://hud/panels/pact_line.gd")

const WORDS: String = PactLineScript.AWAKE_LEAD + "\t" + PactLineScript.AWAKE_WORDS

var _near: bool = false


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.last_fight_door_shown, _on_door_shown)


func wants() -> bool:
	return _near


func _lines_now() -> String:
	return WORDS


func _on_door_shown(standing: bool, at: Vector2) -> void:
	_near = standing
	if standing:
		# Kept as it goes, so it fades out where it was.
		_at = at
