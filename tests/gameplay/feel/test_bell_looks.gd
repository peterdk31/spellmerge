extends "res://tests/support/suite.gd"
## How the bells are drawn (gameplay/feel/bell_looks.gd, from a `BellView`): each stage of a bell's look
## begins where the last one ended (docs/STYLE.md, "Smooth"), and its ring is drawn as far as it hurts.

const BellLooksScript := preload("res://gameplay/feel/bell_looks.gd")


## A view of one bell standing quietly, landed `age` seconds ago.
func _view(age: float = 1.0) -> BellView:
	var view := BellView.new()
	view.hold(1)
	view.bells = 1
	view.at[0] = Vector2(100.0, 100.0)
	view.radius[0] = 26.0
	view.fallen[0] = 1.0
	view.age[0] = age
	view.struck[0] = -1.0
	view.core[0] = Color.WHITE
	view.caster[0] = 0
	return view


func test_it_comes_down_onto_its_spot_and_lifts_off_it() -> void:
	var view: BellView = _view(0.0)
	var last: float = INF
	for n in 31:
		view.fallen[0] = float(n) / 30.0
		var height: float = BellLooksScript.height_of(view, 0)
		check(height < last, "it only comes down (%.1f)" % height)
		last = height
	check_equal(last, 0.0, "onto the floor")
	check_equal(BellLooksScript.shown_of(view, 0), 1.0, "all of it there by then")
	view.fallen[0] = 0.0
	check_equal(BellLooksScript.shown_of(view, 0), 0.0, "out of nothing")
	view = _view()
	check_equal(BellLooksScript.height_of(view, 0), 0.0, "standing, it is on the floor")
	view.over[0] = 1.0
	check(BellLooksScript.height_of(view, 0) > 20.0, "ending, it has lifted")
	check_equal(BellLooksScript.shown_of(view, 0), 0.0, "and is gone")


func test_nothing_of_it_jumps() -> void:
	var landing: BellView = _view(0.0)
	check_equal(BellLooksScript.veil_of(landing, 0), 1.0, "as it lands it is as whole as it fell")
	check(absf(BellLooksScript.veil_of(_view(), 0) - BellLooksScript.VEIL) < 0.001, "then who is in it is seen through it")
	var view: BellView = _view()
	check_equal(BellLooksScript.lean_of(view, 0), 0.0, "never struck, it stands straight")
	view.way[0] = Vector2.RIGHT
	view.struck[0] = 0.0
	view.worn[0] = 1.0 / 9.0
	check_equal(BellLooksScript.lean_of(view, 0), 0.0, "struck, it leans from where it stood")
	check_equal(BellLooksScript.cracks_of(view, 0), 0.0, "its cracks open from none")
	check_equal(BellLooksScript.flare_of(view, 0), BellLooksScript.RUNES_LIT, "its runes flare from their quiet glow")
	view.struck[0] = 0.05
	check(BellLooksScript.cracks_of(view, 0) > 0.3 and BellLooksScript.flare_of(view, 0) > 0.6, "then they show")
	check(BellLooksScript.lean_of(view, 0) > 0.03, "away from the blow")
	view.struck[0] = 1.5
	check(absf(BellLooksScript.lean_of(view, 0)) < 0.001, "and comes to rest")


func test_it_draws_what_the_view_holds() -> void:
	var looks: BellLooksScript = own(BellLooksScript.new()) as BellLooksScript
	root.add_child(looks)
	var ramp: Callable = func(_caster: int) -> int: return 0
	var view: BellView = _view()
	looks.step(view, ramp)
	check_equal(looks.drawn(), 1, "a bell")
	# The game refills the one view (`SpellsView.bells`).
	view.bells = 0
	looks.step(view, ramp)
	check_equal(looks.drawn(), 0, "and none once it is gone")
	looks.step(null, ramp)
	check_equal(looks.drawn(), 0, "and none without a view")
