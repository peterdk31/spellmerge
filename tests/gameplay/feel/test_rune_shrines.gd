extends "res://tests/support/suite.gd"
## The Rune Hollows' shrines' look (meta progression MP5c, gameplay/feel/rune_shrines.gd): a shrine said
## standing is drawn, rising out of the floor over frames (never popping in), lit while a seat's pick
## waits at it; a pick taken dims it over frames to a spent glow; said again (a restore) it keeps how far
## it had risen and how lit it was; said gone it sinks over frames, and then is drawn no more.

const EventsScript := preload("res://core/events/events.gd")
const RuneShrinesScript := preload("res://gameplay/feel/rune_shrines.gd")
const FRAME: float = 1.0 / 60.0


func _frames(look: RuneShrinesScript, count: int) -> void:
	for frame in count:
		look._process(FRAME)


func test_a_shrine_rises_dims_once_spent_and_sinks_as_it_goes() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var look := RuneShrinesScript.new()
	root.add_child(look)
	own(look)
	look.bind(bus)
	bus.rune_shrine_changed.emit(3, Vector2(40, 30), 0b11, true)
	check_equal(look.count(), 1, "drawn once standing")
	check_equal(look.light_of(3), [1.0, 1.0], "lit: picks wait at it")
	look._process(FRAME)
	var risen: float = float((look._shrines[3] as Array)[1])
	check(risen > 0.0 and risen < 1.0, "it rises over frames, never whole at once (%s)" % risen)
	_frames(look, 60)
	check_equal(float((look._shrines[3] as Array)[1]), 1.0, "then whole")
	bus.rune_shrine_changed.emit(3, Vector2(40, 30), 0, true)
	check_equal(look.light_of(3), [1.0, RuneShrinesScript.SPENT], "every pick taken: it dims toward spent")
	look._process(FRAME)
	var lit: float = float(look.light_of(3)[0])
	check(lit < 1.0 and lit > RuneShrinesScript.SPENT, "over frames (%s)" % lit)
	_frames(look, 60)
	check_equal(look.light_of(3), [RuneShrinesScript.SPENT, RuneShrinesScript.SPENT], "then spent, a faint glow")
	bus.rune_shrine_changed.emit(3, Vector2(40, 30), 0, true)
	check_equal(float((look._shrines[3] as Array)[1]), 1.0, "said again (a restore), it stays risen: no pop")
	bus.rune_shrine_changed.emit(3, Vector2.ZERO, 0, false)
	_frames(look, 5)
	check_equal(look.count(), 1, "it sinks for some frames as its world goes")
	_frames(look, 60)
	check_equal(look.count(), 0, "then no more")
	check(RuneShrinesScript._ease_out(0.0) == 0.0 and RuneShrinesScript._ease_out(1.0) == 1.0, "its rise starts at nothing and ends whole")
