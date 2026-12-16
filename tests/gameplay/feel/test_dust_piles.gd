extends "res://tests/support/suite.gd"
## The piles of Runedust's look (meta progression MP5b, gameplay/feel/dust_piles.gd): a pile said laid
## is drawn, growing in from its foot over frames (never popping in); said again (a restore) it keeps
## how far it had come; said gone it is drawn on as it rises and fades, and then no more.

const EventsScript := preload("res://core/events/events.gd")
const DustPilesScript := preload("res://gameplay/feel/dust_piles.gd")


func test_a_pile_grows_in_and_fades_out() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var look := DustPilesScript.new()
	root.add_child(look)
	own(look)
	look.bind(bus)
	bus.dust_pile_changed.emit(2, Vector2(40, 30), 15, true)
	check_equal([look.count(), look.lying()], [1, 1], "drawn once laid")
	look._process(1.0 / 60.0)
	var come: float = float((look._piles[2] as Array)[1])
	check(come > 0.0 and come < 1.0, "it grows in over frames, never whole at once (%s)" % come)
	for frame in 30:
		look._process(1.0 / 60.0)
	check_equal(float((look._piles[2] as Array)[1]), 1.0, "then whole")
	bus.dust_pile_changed.emit(2, Vector2(40, 30), 15, true)
	check_equal(float((look._piles[2] as Array)[1]), 1.0, "said again (a restore), it stays whole: no pop")
	bus.dust_pile_changed.emit(2, Vector2.ZERO, 0, false)
	check_equal([look.count(), look.lying()], [1, 0], "still drawn as it goes")
	for frame in 5:
		look._process(1.0 / 60.0)
	check_equal(look.count(), 1, "for some frames, rising and fading")
	for frame in 30:
		look._process(1.0 / 60.0)
	check_equal(look.count(), 0, "then no more")
	check(DustPilesScript._ease_back(0.0) == 0.0 and is_equal_approx(DustPilesScript._ease_back(1.0), 1.0), "its growth starts at nothing and ends whole")
