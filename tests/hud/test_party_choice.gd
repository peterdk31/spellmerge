extends "res://tests/support/suite.gd"
## Who plays which wizard of a saved run (hud/menus/party/party_choice.gd; the owner, 2026-12-30).

const ChoiceScript := preload("res://hud/menus/party/party_choice.gd")
const AWAY: int = ChoiceScript.AWAY


func _of(seats: Array) -> ChoiceScript:
	var wizards: Array[KeptWizard] = []
	for seat in 4:
		wizards.append(KeptWizard.new() if seats.has(seat) else null)
	return ChoiceScript.new(wizards)


func _free(choice: ChoiceScript) -> Array:
	return range(4).filter(func(at: int) -> bool: return choice.to_be_had()[at] != null)


func test_a_picked_wizard_is_no_other_s() -> void:
	var choice := _of([0, 1, 2])
	choice.join(0)
	choice.join(1)
	check(choice.pick(0, 2), "picked")
	check_equal(_free(choice), [0, 1], "gone for the rest")
	check(not choice.pick(1, 2) and not choice.has_picked(1), "the first press has it")
	check(not choice.can_start(), "one still chooses")
	check(choice.pick(1, 0) and choice.can_start(), "a part of the party may start")
	check_equal(choice.seats(), PackedInt32Array([2, 0, AWAY, AWAY]), "each on its wizard's seat")


func test_with_none_left_a_player_gets_a_new_one_at_once() -> void:
	var choice := _of([1])
	choice.join(0)
	choice.join(1)
	check(not choice.has_picked(1), "one wizard, two who choose")
	choice.pick(0, 1)
	check_equal(choice.picked[1], ChoiceScript.NEW, "the last gets a new one")
	check(choice.can_start(), "ready")
	check_equal(choice.seats(), PackedInt32Array([1, 0, AWAY, AWAY]), "on a seat no saved wizard has")
	choice.join(3)
	check_equal(choice.seats()[3], 3, "its own seat where it is free")


func test_back_frees_and_back_again_leaves() -> void:
	var choice := _of([0, 1])
	choice.join(0)
	choice.pick(0, 0)
	choice.back(0)
	check(choice.is_in(0) and _free(choice) == [0, 1], "free again")
	choice.back(0)
	check(not choice.is_in(0) and not choice.is_anybody_in() and not choice.can_start(), "left")


func test_back_from_a_new_wizard_chooses_when_one_is_free_again() -> void:
	var choice := _of([0])
	choice.join(0)
	choice.pick(0, 0)
	choice.join(1)
	choice.join(2)
	choice.back(1)
	check(not choice.is_in(1), "with none to be had it leaves")
	choice.back(0)
	check(choice.has_picked(2), "a new wizard stays its player's")
	choice.back(2)
	check(choice.is_in(2) and not choice.has_picked(2), "until they go back to choose")


## Every way three players can pick among one to four saved wizards seats each somewhere of its own.
func test_everybody_has_a_seat_whatever_is_picked() -> void:
	for saved: Array in [[3], [0, 1], [1, 3], [0, 2, 3], [0, 1, 2, 3]]:
		for turn in 4:
			var choice := _of(saved)
			for seat in 4:
				choice.join(seat)
			for step in 4:
				var seat: int = (turn + step) % 4
				if not choice.has_picked(seat):
					choice.pick(seat, _free(choice)[-1])
			var seats: Array = Array(choice.seats())
			check(choice.can_start(), "all have one: %s" % [saved])
			seats.sort()
			check_equal(seats, [0, 1, 2, 3], "four seats: %s, from %d" % [saved, turn])
