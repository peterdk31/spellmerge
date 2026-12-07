extends "res://tests/support/suite.gd"
## Tests for a page menu's flat row (hud/widgets/rail_row.gd; HUD redesign H4a): its words split
## into the label and the value, a choice's chosen cell told by its word, a long value's note, the
## width made for every value it may show, its height following the Text size, the chosen cell
## sliding to its new place over frames by whole art pixels (Smooth), the focus ring easing, a
## greyed row fading, and a track's value read from its slider, its fill easing.

const RailRowScript := preload("res://hud/widgets/rail_row.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

const FRAME: float = 1.0 / 60.0


func _row(words: String, choices: Array[String] = []) -> RailRowScript:
	var row: RailRowScript = own(RailRowScript.new()) as RailRowScript
	root.add_child(row)
	if not choices.is_empty():
		row.set_choices(choices)
	row.show_words(words)
	row.size = Vector2(row.width_for([words]) + 40.0, row.row_height())
	return row


func test_a_plain_row_is_its_words_alone() -> void:
	var row: RailRowScript = _row("Leave game: P2 (no controller)")
	check_equal(row.label(), "Leave game: P2 (no controller)", "all of it the label")
	check_equal(row.value(), "", "no value")


func test_a_choice_splits_at_its_first_separator() -> void:
	var row: RailRowScript = _row("Ring: Kinds: hold", ["Every card", "One kind", "Zoom", "Kinds: hold", "Kinds: depth"] as Array[String])
	check_equal(row.label(), "Ring", "the label")
	check_equal(row.value(), "Kinds: hold", "the value, its own separator kept")
	check_equal(row._chosen_of(row.value()), 3, "the chosen word")
	check(not row._segmented(), "five words: only the chosen one shown")


func test_a_longer_value_is_its_choice_and_a_note() -> void:
	var row: RailRowScript = _row("Effects: Auto (Medium)", ["Auto", "Low", "Medium", "High"] as Array[String])
	check_equal(row._chosen_of(row.value()), 0, "Auto chosen")
	check_equal(row._note_of(row.value()), "(Medium)", "the note")
	check(row._segmented(), "four words: cells")


func test_the_width_holds_every_value() -> void:
	var row: RailRowScript = _row("Fog: On", ["Off", "On"] as Array[String])
	check_equal(row.width_for(["Fog: On"]), row.width_for(["Fog: Off"]), "Off and On: the same cells")
	var note: RailRowScript = _row("Thread: On", ["Off", "On"] as Array[String])
	check(note.width_for(["Thread: On (next start)"]) > note.width_for(["Thread: On"]), "a note needs room")


func test_the_height_follows_the_text_size() -> void:
	var row: RailRowScript = _row("Fog: On", ["Off", "On"] as Array[String])
	var normal: float = row.custom_minimum_size.y
	UiText.apply(TextSize.LARGE)
	row.measure()
	var large: float = row.custom_minimum_size.y
	UiText.apply(TextSize.NORMAL)
	row.measure()
	check(large > normal, "taller at Large: %s to %s" % [normal, large])
	check_equal(normal, roundf(normal), "whole layout pixels")
	check_equal(row.custom_minimum_size.y, normal, "back at Normal")


## A flip slides the chosen cell over several frames, every edge on an art pixel, never in one jump.
func test_the_chosen_cell_slides_to_a_new_choice() -> void:
	var row: RailRowScript = _row("Fog: Off", ["Off", "On"] as Array[String])
	var off: Rect2 = row._cell_rect(0)
	var on: Rect2 = row._cell_rect(1)
	row.show_words("Fog: On")
	check(row.is_moving(), "it moves")
	var lefts: Array[float] = [row._lerp_rect(row._from_cell, on, 0.0).position.x]
	for _frame_at in 20:
		if not row.is_moving():
			break
		row.step(FRAME)
		lefts.append(row._lerp_rect(row._from_cell, on, row._eased(row._move)).position.x)
	check_equal(lefts[0], off.position.x, "from the Off cell")
	check_equal(lefts.back(), on.position.x, "to the On cell")
	check(lefts.size() >= 4, "over at least 3 frames: %s" % [lefts])
	var travel: float = absf(on.position.x - off.position.x)
	for at in range(1, lefts.size()):
		check(absf(lefts[at] - lefts[at - 1]) < travel * 0.75, "no frame jumps most of the way: %s" % [lefts])
	for x: float in lefts:
		check_equal(x / HudArt.A, roundf(x / HudArt.A), "on an art pixel: %s" % x)


func test_a_hidden_row_takes_a_new_value_at_once() -> void:
	var row: RailRowScript = _row("Fog: Off", ["Off", "On"] as Array[String])
	row.visible = false
	row.show_words("Fog: On")
	check(not row.is_moving(), "nothing to watch move")


func test_the_focus_ring_eases_in_and_out() -> void:
	var row: RailRowScript = _row("Resume")
	row.set_focused(true)
	check_equal(row.focus_strength(), 0.0, "unlit as it is focused")
	row.step(FRAME)
	check(row.focus_strength() > 0.0 and row.focus_strength() < 1.0, "part lit a frame on")
	for _frame_at in 20:
		row.step(FRAME)
	check_equal(row.focus_strength(), 1.0, "lit")
	row.set_focused(false)
	row.step(FRAME)
	check(row.focus_strength() < 1.0 and row.focus_strength() > 0.0, "fading")


## A greyed row (`disabled`) fades to grey over frames, never in one jump.
func test_a_greyed_row_fades() -> void:
	var row: RailRowScript = _row("Fog: On", ["Off", "On"] as Array[String])
	row.disabled = true
	check(row.is_moving(), "it moves to grey")
	row.step(FRAME)
	check(row.dim_amount() > 0.0 and row.dim_amount() < 1.0, "part grey a frame on: %s" % row.dim_amount())
	for _frame_at in 20:
		row.step(FRAME)
	check_equal(row.dim_amount(), 1.0, "grey")


## A slider's fill eases to a new value even when its word stays the same.
func test_the_fill_eases_with_its_slider() -> void:
	var row: RailRowScript = _row("Music volume: 50%")
	var bar: Range = row.add_track(0, 100, 10, 50)
	row.show_words("Music volume: 50%")
	row._last_fill = 0.5
	bar.value = 100
	check(row.is_moving(), "the fill moves")
	row.step(FRAME)
	var drawn: float = lerpf(row._from_fill, row._fill_share(), row._eased(row._move))
	check(drawn > 0.5 and drawn < 1.0, "part way a frame on: %s" % drawn)


func test_a_track_reads_its_slider() -> void:
	var row: RailRowScript = _row("Music volume: 50%")
	var bar: Range = row.add_track(0, 100, 10, 50)
	row.show_words("Music volume: 50%")
	check_equal(bar.name, &"Bar", "the slider is the row's Bar")
	check(not bar.visible, "the row draws it")
	check_equal(row.value(), "50%", "its value's word")
	check_equal(row._fill_share(), 0.5, "half filled")
	bar.value = 100
	check_equal(row._fill_share(), 1.0, "full")
