extends "res://tests/support/suite.gd"
## The puzzle gates' looks (open-world OW6; gameplay/feel/puzzle_looks.gd), on a bus of its own: a
## puzzle told is drawn as it stands; a rune stepped in order lights over its seconds, never at once
## (docs/STYLE.md, "Smooth"); a wrong step's reset sweeps across and the lit runes fade back; a stone
## pushed a cell eases there, and one lifted for a reset fades and glides home; solved, its border
## glows; -1 forgets them all. A puzzle's seal is drawn by the band gates' looks, fading as it lifts.

const LooksScript := preload("res://gameplay/feel/puzzle_looks.gd")
const BandLooksScript := preload("res://gameplay/feel/gate_band_looks.gd")

var events: EventBus
var looks: LooksScript


func before_each() -> void:
	super.before_each()
	events = own(EventBus.new()) as EventBus
	looks = own(LooksScript.new()) as LooksScript
	root.add_child(looks)
	looks.set_process(false)
	looks.bind(events)


func _show(gate: StringName, pieces: PackedVector2Array, order: PackedInt32Array, progress: int, resetting: float = 0.0, solved: bool = false) -> void:
	events.puzzle_shown.emit(0, gate, Rect2(0, 0, 96, 64), pieces, order, progress, 0.0, resetting, solved, 2)
	ViewLater.run()


func test_a_rune_lights_over_its_seconds_and_a_reset_sweeps_it_dark() -> void:
	var runes := PackedVector2Array([Vector2(16, 40), Vector2(40, 40), Vector2(64, 40), Vector2(88, 40)])
	var order := PackedInt32Array([2, 0, 3, 1])
	_show(GateRule.GATE_RUNES, runes, order, 0)
	check_equal(looks.count(), 1, "one puzzle drawn")
	check_equal(looks.light_of(0, 2), 0.0, "nothing lit")
	_show(GateRule.GATE_RUNES, runes, order, 1)
	check_equal(looks.light_of(0, 2), 0.0, "the first rune stepped: not lit at once")
	looks.advance(LooksScript.LIGHT_SECONDS * 0.5)
	check(looks.light_of(0, 2) > 0.0 and looks.light_of(0, 2) < 1.0, "half lit halfway")
	looks.advance(LooksScript.LIGHT_SECONDS)
	check_equal(looks.light_of(0, 2), 1.0, "lit")
	check_equal(looks.light_of(0, 0), 0.0, "the next not yet")
	_show(GateRule.GATE_RUNES, runes, order, 0, Puzzles.RESET_SECONDS)
	check(looks.is_resetting(0), "a wrong step: the sweep under way")
	looks.advance(LooksScript.LIGHT_SECONDS * 0.5)
	check(looks.light_of(0, 2) > 0.0 and looks.light_of(0, 2) < 1.0, "the lit rune fading back")
	looks.advance(Puzzles.RESET_SECONDS)
	check(not looks.is_resetting(0) and looks.light_of(0, 2) == 0.0, "dark again, the sweep over")
	check(not looks.is_moving(), "nothing moving")
	_show(GateRule.GATE_RUNES, runes, order, 4, 0.0, true)
	looks.advance(LooksScript.SOLVE_SECONDS * 0.5)
	check(looks.glow_of(0) > 0.0 and looks.glow_of(0) < 1.0, "solved: its border glowing up")
	looks.advance(LooksScript.SOLVE_SECONDS)
	check_equal(looks.glow_of(0), 1.0, "and lit")
	events.puzzle_shown.emit(-1, &"", Rect2(), PackedVector2Array(), PackedInt32Array(), 0, 0.0, 0.0, false, -1)
	ViewLater.run()
	check_equal(looks.count(), 0, "forgotten")


func test_a_stone_eases_a_cell_and_glides_home_after_a_reset() -> void:
	var home := Vector2(32, 32)
	var plates := PackedVector2Array([Vector2(16, 8), Vector2(80, 8), Vector2(48, 56), home, Vector2(64, 32)])
	_show(GateRule.GATE_PLATES, plates, PackedInt32Array(), 0)
	check_equal(looks.drawn_of(0, 3), home, "a stone drawn where it lies")
	check_equal(looks.light_of(0, 3), 1.0, "set down")
	var moved: PackedVector2Array = plates.duplicate()
	moved[3] = home + Vector2(-8, 0)
	_show(GateRule.GATE_PLATES, moved, PackedInt32Array(), 0)
	looks.advance(LooksScript.SLIDE_SECONDS * 0.5)
	check(looks.drawn_of(0, 3).x < home.x and looks.drawn_of(0, 3).x > home.x - 8.0, "sliding, between the cells")
	looks.advance(LooksScript.SLIDE_SECONDS)
	check_equal(looks.drawn_of(0, 3), moved[3], "there")
	_show(GateRule.GATE_PLATES, moved, PackedInt32Array(), 0, Puzzles.RESET_SECONDS)
	looks.advance(LooksScript.LIGHT_SECONDS * 0.5)
	check(looks.light_of(0, 3) < 1.0 and looks.light_of(0, 3) > 0.0, "a reset: the stone lifting (fading)")
	_show(GateRule.GATE_PLATES, plates, PackedInt32Array(), 0)
	looks.advance(0.05)
	check(looks.drawn_of(0, 3) != home, "it glides home, never jumps")
	looks.advance(LooksScript.GLIDE_SECONDS + LooksScript.LIGHT_SECONDS)
	check_equal(looks.drawn_of(0, 3), home, "home")
	check_equal(looks.light_of(0, 3), 1.0, "set down again")
	_show(GateRule.GATE_PLATES, plates, PackedInt32Array(), 1)
	looks.advance(LooksScript.LIGHT_SECONDS * 2.0)
	check_equal(looks.light_of(0, 0), 1.0, "a plate held sinks and glows")


func test_a_puzzles_seal_fades_as_it_lifts() -> void:
	var bands := own(BandLooksScript.new()) as BandLooksScript
	root.add_child(bands)
	bands.set_process(false)
	bands.bind(events)
	events.gate_band_shown.emit(0, GateRule.GATE_RUNES, Rect2(0, 0, 16, 32), Vector2.RIGHT, 0, 2)
	ViewLater.run()
	check_equal(bands.count(), 1, "the seal drawn")
	events.gate_band_shown.emit(0, GateRule.GATE_RUNES, Rect2(0, 0, 16, 32), Vector2.RIGHT, 1, 2)
	ViewLater.run()
	check_equal(bands.burn_of(0), 0.0, "lifted: not gone at once")
	bands.advance(BandLooksScript.SEAL_SECONDS * 0.5)
	check(bands.burn_of(0) > 0.0 and bands.burn_of(0) < 1.0, "fading")
	bands.advance(BandLooksScript.SEAL_SECONDS)
	check_equal(bands.burn_of(0), 1.0, "gone")
