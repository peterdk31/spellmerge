extends "res://tests/support/suite.gd"
## How open a sea is round each place (gameplay/feel/open_water.gd): it comes and goes slowly, falls off
## toward a shore, goes on past the grid's edge, and hands nothing over while nothing changes.

const COLUMNS: int = 24
const ROWS: int = 12


## The left 12 columns under water, all at once at 0, and stood for `seconds`.
func _sea(seconds: float) -> OpenWater:
	var open := OpenWater.new()
	open.lay(COLUMNS, ROWS, false, 0.0)
	for cell in COLUMNS * ROWS:
		if cell % COLUMNS < 12:
			open.change(cell, true)
	var now: float = 0.0
	while now < seconds:
		now += 1.0 / 60.0
		open.hand(now)
	return open


func test_open_far_from_the_shore_and_less_near_it() -> void:
	var open := _sea(3.0)
	var row: int = 5 * COLUMNS
	check(absf(open.shown_at(row) - 1.0) < 0.001, "at the grid's edge the sea goes on: %s" % open.shown_at(row))
	check(absf(open.shown_at(row + 6) - 1.0) < 0.001, "well out: open")
	check(absf(open.shown_at(row + 12) - 0.5) < 0.001, "on the shore: half")
	check(open.shown_at(row + 18) < 0.001, "well inland: shut")


func test_nothing_jumps_as_water_comes_and_goes() -> void:
	var open := _sea(1.0)
	var cell: int = 5 * COLUMNS + 3
	check(absf(open.shown_at(cell) - 1.0 / OpenWater.IN) < 0.02, "half way after half its time: %s" % open.shown_at(cell))
	var now: float = 1.0
	for gone in COLUMNS * ROWS:
		if gone % COLUMNS < 12:
			open.change(gone, false)
	var most: float = 0.0
	while open.is_easing() and now < 10.0:
		var before: float = open.shown_at(cell)
		now += 1.0 / 60.0
		open.hand(now)
		most = maxf(most, absf(open.shown_at(cell) - before))
	check(most <= 1.0 / 60.0 / OpenWater.OUT + 0.001, "never more than a frame's step: %s" % most)
	check(open.shown_at(cell) < 0.001, "shut once it is gone")


func test_a_still_sea_hands_nothing_over() -> void:
	var open := _sea(4.0)
	check(not open.is_easing(), "settled")
	var before: int = TextureUpload.all_uploads
	open.hand(5.0)
	open.hand(6.0)
	check_equal(TextureUpload.all_uploads, before, "no picture handed")


func test_the_shader_knows_the_pitch() -> void:
	var shader: Shader = load("res://gameplay/feel/cover_flat.gdshader")
	check(shader.code.contains("OPEN_PITCH = %.1f;" % OpenWater.PITCH), "cover_flat.gdshader's OPEN_PITCH is OpenWater.PITCH")
