extends "res://tests/support/card_rig.gd"
## The Curl card (content/spells/modifiers/curl/; the owner, 2026-12-22): the next shot flies in a
## curve, always the same way. How a curling shot flies is the engine's (tests/core/
## test_projectiles_bent.gd); here what the card makes of it with the cards beside it. Its combos are
## played by tests/content/spells/test_combos.gd.

const CURL: StringName = &"curl"


## The shots alive now, by slot.
func _flying() -> Array[int]:
	var slots: Array[int] = []
	for slot in _mgr._high:
		if _mgr.is_alive(slot):
			slots.append(slot)
	return slots


func _cast_cards(cards: Array[StringName], player: int = 0, origin: Vector2 = Vector2.ZERO) -> void:
	StaffKit.build(_spells, player, 0, cards)
	_mgr.set_anchor(player, origin)
	check(_spells.cast_staff(player, 0, origin, Vector2.RIGHT, 100.0) != SpellsScript.REFUSED, "%s is cast" % [cards])


func test_the_card() -> void:
	var card := _check_card(CURL, 1) as ModifierBase
	check_equal(card.behaviour, ModifierBase.Behaviour.CURL, "it curls")
	check_equal(card.behaviour_strength, 120.0, "120 degrees a second")
	check(card.description.length() <= StoryValidator.MAX_DESCRIPTION_CHARS, "its description fits the builder")


func test_a_bolt_flies_in_a_curve() -> void:
	_cast_cards([CURL, &"bolt"] as Array[StringName])
	_tick(30)
	check(absf(_mgr.get_velocity_of(_flying()[0]).angle() - deg_to_rad(60.0)) < 0.05, "60 degrees in half a second")


func test_two_curl_twice_as_tightly() -> void:
	_cast_cards([CURL, CURL, &"bolt"] as Array[StringName])
	_tick(30)
	check(absf(_mgr.get_velocity_of(_flying()[0]).angle() - deg_to_rad(120.0)) < 0.05, "120 degrees in half a second")


func test_a_mirrors_copy_curls_the_other_way() -> void:
	_cast_cards([&"mirror", CURL, &"bolt"] as Array[StringName])
	_tick(20)
	var slots: Array[int] = _flying()
	check_equal(slots.size(), 2, "the bolt and its copy")
	var a: Vector2 = _mgr.get_position_of(slots[0])
	var b: Vector2 = _mgr.get_position_of(slots[1])
	check((a * Vector2(-1.0, 1.0)).is_equal_approx(b), "one is the other's image in a glass: %s, %s" % [a, b])


func test_a_mirrored_nova_crosses_its_petals() -> void:
	_cast_cards([&"nova", &"mirror", CURL, &"bolt"] as Array[StringName])
	_tick(20)
	var ways: Array[int] = [0, 0]
	for slot in _flying():
		ways[0 if _mgr.get_curl_of(slot) > 0.0 else 1] += 1
	check_equal(ways, [8, 8] as Array[int], "a flower turning each way")


func test_plus_three_makes_a_claw() -> void:
	_cast_cards([&"plus_three", CURL, &"bolt"] as Array[StringName])
	_tick(20)
	for slot in _flying():
		check(_mgr.get_curl_of(slot) > 0.0, "every shot curls the same way")
	check(_flying().size() >= 4, "all of them")


func test_an_echo_curls_as_its_shot_did() -> void:
	_cast_cards([&"mirror", &"echo", CURL, &"bolt"] as Array[StringName])
	_tick(200)
	_cast_cards([&"mirror", &"echo", CURL, &"bolt"] as Array[StringName])
	var signs: Dictionary = {}
	for n in 60:
		_tick(1)
		for slot in _flying():
			signs[_mgr.get_seq_of(slot)] = signf(_mgr.get_curl_of(slot))
	check(signs.values().count(1.0) >= 1 and signs.values().count(1.0) == signs.values().count(-1.0), "as many each way: %s" % [signs.values()])


func test_a_mirrors_copy_keeps_its_way_through_a_skyfall() -> void:
	_cast_cards([&"mirror", &"skyfall", CURL, &"bolt"] as Array[StringName])
	var signs: Dictionary = {}
	for n in 180:
		_tick(1)
		for slot in _flying():
			if _mgr.get_curl_of(slot) != 0.0:
				signs[_mgr.get_seq_of(slot)] = signf(_mgr.get_curl_of(slot))
	check(signs.size() >= 2 and signs.values().count(1.0) == signs.values().count(-1.0), "as many each way: %s" % [signs.values()])


func test_a_mirrors_black_hole_curls_the_other_way_once_it_flies() -> void:
	_cast_cards([&"mirror", CURL, &"black_hole"] as Array[StringName])
	_tick(90)
	var ways: Array[float] = []
	for slot in _flying():
		ways.append(signf(_mgr.get_curl_of(slot)))
	ways.sort()
	check_equal(ways, [-1.0, 1.0] as Array[float], "one each way")


func test_what_comes_through_a_portal_keeps_its_curl() -> void:
	_cast_cards([&"plus_two", &"portal"] as Array[StringName])
	_tick(2)
	StaffKit.build(_spells, 0, 1, [&"mirror", CURL, &"bolt"] as Array[StringName])
	# The mirror's copy goes the way of the mouth.
	check(_spells.cast_staff(0, 1, Vector2.ZERO, Vector2.LEFT, 100.0) != SpellsScript.REFUSED, "cast")
	var most: int = 0
	for n in 40:
		_tick(1)
		var back: int = 0
		for slot in _flying():
			if _mgr.get_curl_of(slot) < 0.0:
				back += 1
		most = maxi(most, back)
	check(most >= 2, "the copies out of the exits curl as the mirrored bolt did: %d" % most)


func test_a_beams_element_pours_where_its_curve_ends() -> void:
	_cast_cards([CURL, &"fire", &"beam"] as Array[StringName])
	_tick(2)
	var beams := CarrierBeam.of(_spells)
	check_equal(beams.beam_end(0), beams.beam_point(0, beams.beam_point_count(0) - 1), "its end is its curve's")


func test_a_beam_bends_and_a_mirrored_one_bends_the_other_way() -> void:
	_cast_cards([&"mirror", CURL, &"beam"] as Array[StringName])
	_tick(2)
	var beams := CarrierBeam.of(_spells)
	var ends: Array[Vector2] = []
	for at in beams.beam_slots():
		if beams.beam_on(at):
			ends.append(beams.beam_point(at, beams.beam_point_count(at) - 1))
			check(beams.beam_point_count(at) > 8, "it is drawn as a curve")
	check_equal(ends.size(), 2, "two beams")
	check(ends[0].y > 40.0 and (ends[0] * Vector2(-1.0, 1.0)).distance_to(ends[1]) < 0.01, "each other's image: %s" % [ends])


func test_a_curling_beam_strikes_along_its_curve_and_not_its_line() -> void:
	_cast_cards([CURL, &"beam"] as Array[StringName])
	_tick(2)
	var beams := CarrierBeam.of(_spells)
	var on: Node2D = _target(beams.beam_point(0, 10))
	var off: Node2D = _target(Vector2(200.0, 0.0))
	_tick(20)
	check(_hit_targets().has(on), "what stands on the curve is struck")
	check(not _hit_targets().has(off), "what stands on the aim is not")


func test_four_players_at_once() -> void:
	for player in 4:
		_cast_cards([CURL, &"bolt"] as Array[StringName], player, Vector2(-600.0, -600.0 + 400.0 * player))
	_tick(20)
	check_equal(_flying().size(), 4, "each player's bolt")
	for slot in _flying():
		check(_mgr.get_curl_of(slot) > 0.0, "curls")
