extends "res://tests/support/suite.gd"
## The run switch's sign (hud/panels/run_switch_sign.gd; chamber runs CH1c, deleted after the trial):
## over the switch it says the run the circle starts and the one a hit gives, by name; it fades in and
## out, crosses its words over on a change, and is gone while the party departs.

const EventsScript := preload("res://core/events/events.gd")
const SignScript := preload("res://hud/panels/run_switch_sign.gd")

const DT: float = 1.0 / 60.0
const AT: Vector2 = Vector2(200, 150)

var _bus: EventsScript
var _sign: SignScript


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_sign = SignScript.new()
	root.add_child(_sign)
	own(_sign)
	_sign.bind(_bus, root.get_node("Registry"))


func _frames(count: int) -> void:
	for i in count:
		_sign.step(DT, Transform2D.IDENTITY)


func test_it_says_the_run_and_what_a_hit_gives() -> void:
	_frames(5)
	check(not _sign.visible, "none with no switch")
	_bus.run_switch_changed.emit(true, AT, &"crypt", &"other_run")
	check_equal(_sign.words(), "Next run: The Crypt\nHit the stone for Other Run", "by their names")
	_frames(1)
	check(_sign.visible and _sign.shown() < 1.0, "fading in, never popping")
	_frames(30)
	check(is_equal_approx(_sign.shown(), 1.0), "then whole")
	check(absf(_sign.position.x + _sign.size.x * 0.5 - AT.x) <= 1.0 and _sign.position.y + _sign.size.y < AT.y, "centred over the stone")


func test_a_change_crosses_over() -> void:
	_bus.run_switch_changed.emit(true, AT, &"crypt", &"other_run")
	_frames(30)
	_bus.run_switch_changed.emit(true, AT, &"other_run", &"crypt")
	_frames(2)
	check(_sign.drawn_words().begins_with("Next run: The Crypt"), "the old words fade out first")
	_frames(30)
	check_equal(_sign.drawn_words(), "Next run: Other Run\nHit the stone for The Crypt", "then the new")
	check(is_equal_approx(_sign.shown(), 1.0), "the sign itself stays")


func test_it_goes_as_the_party_departs_or_the_hub_is_left() -> void:
	_bus.run_switch_changed.emit(true, AT, &"crypt", &"other_run")
	_frames(30)
	_bus.party_rising.emit(true)
	_frames(2)
	check(_sign.visible and _sign.drawn_words() != "", "fading out with its words")
	_frames(30)
	check(not _sign.visible, "gone as the party rises")
	_bus.party_rising.emit(false)
	_bus.run_switch_changed.emit(false, Vector2.ZERO, &"", &"")
	_frames(5)
	check(not _sign.visible, "none once the hub is left")
