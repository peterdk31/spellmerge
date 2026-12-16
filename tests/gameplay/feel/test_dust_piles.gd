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


## MP5d (the owner's "Bigger + glow"): the heap is drawn 1.5 times the first one's (30 × 24 pixels, its
## art at 2x detail), its foot on its art's last row and its glints on its own pixels, and its motes'
## numbers a fixed few (`MOTES` a pile, for at most `MOST_MOTE_PILES`): the art and the constants only;
## the drawing itself is seen in tests/screenshots/shot_dust_pile.gd.
func test_the_pile_s_art_is_bigger_and_its_motes_numbers_bounded() -> void:
	var art: Image = DustPilesScript.ART.get_image()
	check_equal(DustPilesScript.ART.get_size() / DustPilesScript.DETAIL, Vector2(30.0, 24.0), "1.5 times the first heap's 20 × 16")
	var foot: Vector2i = Vector2i(DustPilesScript.FOOT)
	check(art.get_pixelv(foot).a > 0.5 and (foot.y + 1 >= art.get_height() or art.get_pixelv(foot + Vector2i(0, 1)).a < 0.5), "the foot is on the heap's last row")
	for glint: Vector2 in DustPilesScript.GLINTS:
		check(art.get_pixelv(Vector2i(glint)).a > 0.5, "a glint on the heap's own pixels (%s)" % glint)
	check(DustPilesScript.MOTES * DustPilesScript.MOST_MOTE_PILES <= 64, "a bounded few motes")
	var bus := own(EventsScript.new()) as EventsScript
	var look := DustPilesScript.new()
	root.add_child(look)
	own(look)
	look.bind(bus)
	for pile in 12:
		bus.dust_pile_changed.emit(pile, Vector2(pile * 40, 0), 5, true)
	look._process(0.5)
	check_equal(look.count(), 12, "many piles are kept and stepped at once")
