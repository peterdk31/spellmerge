extends "res://tests/support/suite.gd"
## Parts that come undone in a phase (`PhaseLook.undoes`): a curl that springs open (`CoilPart`) and cloth that
## tears off (`ShedPart`), at once after a snapshot; the cards a body copied, pinned to it (`PinnedCards`); and a
## body that falls over whole as it dies (`PartToppling`), its parts hung from one that has no art too.

const DT: float = 1.0 / 60.0


func test_a_curl_springs_open_in_its_phase() -> void:
	var coil: CoilPart = _coil()
	var pose := BodyPose.new()
	_run(coil, pose, 1.0)
	check(absf(coil.undone_by()) < 0.1, "wound as it is made")
	var made: Vector2 = coil.free_end()
	LookCues.clear()
	coil.take_phase(_undoes(&"Coil"))
	_run(coil, pose, 0.4)
	check(absf(coil.undone_by()) < 0.1, "still wound before its time")
	check_equal(LookCues.waiting(), 0, "and no cue")
	_run(coil, pose, 4.0)
	check(coil.undone_by() > 0.8, "undone (%s)" % coil.undone_by())
	check(coil.free_end().distance_to(made) > 20.0, "its free end hangs elsewhere")
	check_equal(LookCues.waiting(), 1, "its cue came once")
	LookCues.clear()
	coil.forget_phases()
	_run(coil, pose, 2.0)
	check(absf(coil.undone_by()) < 0.1, "made anew it is wound again")


func test_it_strains_then_whips_round_with_a_gust() -> void:
	var coil: CoilPart = _coil()
	coil.whips_for = 0.8
	coil.whips_out = 0.3
	coil.gust = 400.0
	var pose := BodyPose.new()
	_run(coil, pose, 0.5)
	var near := Gusts.Felt.new()
	var far := Gusts.Felt.new()
	coil.take_phase(_undoes(&"Coil"))
	var longest: float = 0.0
	var jump: float = 0.0
	var was: Vector2 = coil.free_end()
	var pushed: Vector2 = Vector2.ZERO
	var nearly: Vector2 = Vector2.ZERO
	# (Quarter steps: what is only fast is a quarter as far in one, a jump is as far as ever.)
	for n in roundi(3.0 / DT) * 4:
		pose.time += DT * 0.25
		coil.show_pose(pose)
		longest = maxf(longest, coil.free_end().length())
		jump = maxf(jump, coil.free_end().distance_to(was))
		was = coil.free_end()
		pushed += near.step(DT * 0.25, coil.global_position + Vector2(200.0, 0.0))
		nearly += far.step(DT * 0.25, coil.global_position + Vector2(900.0, 0.0))
	check(longest > 130.0, "out straight on its way round (%s)" % longest)
	check(jump < 40.0, "and never a jump (%s px in a frame)" % jump)
	check(coil.undone_by() > 0.8, "undone when it is over")
	check(pushed.x > 0.1 and pushed.length() <= 1.0, "a thing near it is pushed away, once (%s)" % pushed)
	check_equal(nearly, Vector2.ZERO, "one out of its reach is not")


func test_it_takes_the_colour_of_what_its_body_copied() -> void:
	var coil: CoilPart = _coil()
	coil.takes_element = true
	var pose := BodyPose.new()
	_run(coil, pose, 0.2)
	check_equal(coil.element_share(), 0.0, "its own colour")
	pose.copied = [&"frost", &"bolt"]
	_run(coil, pose, 0.1)
	var some: float = coil.element_share()
	check(some > 0.0 and some < CoilPart.TAKEN.x, "it eases in")
	_run(coil, pose, 1.0)
	check(absf(coil.element_share() - CoilPart.TAKEN.x) < 0.01, "and stays")
	pose.copied = []
	_run(coil, pose, 1.0)
	check_equal(coil.element_share(), 0.0, "and leaves with the spell")


## The last trace of an element is gone before the next spell's shades, or none, take its place.
func test_a_spell_of_no_element_lets_the_last_colour_fade_out() -> void:
	var coil: CoilPart = _coil()
	coil.takes_element = true
	var pose := BodyPose.new()
	pose.copied = [&"frost", &"bolt"]
	_run(coil, pose, 1.0)
	pose.copied = [&"bolt"]
	for n in 400:
		pose.time += 0.004
		coil.show_pose(pose)
		check(coil.element_share() <= 0.0 or not coil._shades.is_empty(), "a colour with no shades (%s)" % coil.element_share())
	check_equal(coil.element_share(), 0.0, "its own colour again")


func test_a_snapshot_shows_it_undone_at_once() -> void:
	var coil: CoilPart = _coil()
	var shed: ShedPart = _shed()
	LookCues.clear()
	coil.take_phase(_undoes(&"Coil"), true)
	shed.take_phase(_undoes(&"Shed"), true)
	var pose := BodyPose.new()
	_run(coil, pose, DT * 2.0)
	check(coil.undone_by() > 0.8, "the curl hangs undone")
	check_equal(LookCues.waiting(), 0, "with no cue: it was long ago")
	check(not shed.has_picture(), "the cloth is gone")


func test_cloth_tears_off_and_falls() -> void:
	var shed: ShedPart = _shed()
	var pose := BodyPose.new()
	pose.floor_y = 100.0
	_run(shed, pose, 0.5)
	check(shed.has_picture(), "it hangs there")
	shed.take_phase(_undoes(&"Other"))
	_run(shed, pose, 1.0)
	check(shed.has_picture(), "a phase that undoes another part leaves it")
	shed.take_phase(_undoes(&"Shed"))
	_run(shed, pose, shed.after + shed.falls_for + 0.1)
	check(not shed.has_picture() and shed.visible, "it let go, and is still seen")
	check(absf(shed.global_position.y - (100.0 - shed.lies_over)) < 1.0, "on the floor (%s)" % shed.global_position.y)
	_run(shed, pose, shed.lies_for + 0.2)
	check(not shed.visible, "and faded")


func test_copied_cards_are_pinned() -> void:
	var pinned := own(PinnedCards.new()) as PinnedCards
	root.add_child(pinned)
	var pose := BodyPose.new()
	_run(pinned, pose, 0.2)
	check_equal(pinned.shown(), 0, "none copied, none shown")
	pose.copied = [&"plus_two", &"bolt"]
	_run(pinned, pose, 0.2)
	check_equal(pinned.shown(), 2, "a card each")
	pose.copied = [&"faster", &"faster", &"faster", &"faster", &"faster", &"faster", &"bolt"]
	_run(pinned, pose, 0.2)
	check_equal(pinned.shown(), PinnedCards.MOST, "at most so many")
	pose.copied = []
	_run(pinned, pose, 0.2)
	check_equal(pinned.shown(), 0, "it holds none any more")


func test_a_copied_card_flies_from_its_wizard() -> void:
	var pinned := own(PinnedCards.new()) as PinnedCards
	root.add_child(pinned)
	var pose := BodyPose.new()
	_run(pinned, pose, 0.2)
	pose.copied = [&"bolt"]
	pose.copied_from = Vector2(-200.0, 40.0)
	_run(pinned, pose, 0.2)
	check(pinned.flying(), "on its way")
	_run(pinned, pose, 1.0)
	check(not pinned.flying() and pinned.shown() == 1, "and pinned on")


func test_each_moment_asks_for_its_cue_once() -> void:
	LookCues.clear()
	var coil: CoilPart = _coil()
	coil.leaves_at = PackedFloat32Array([0.3, 0.6])
	coil.leaves_go = PackedFloat32Array([0.2, 0.5])
	coil.leaf_cue = &"a_leaf"
	var shed: ShedPart = _shed()
	shed.sheds_cue = &"a_tear"
	var pinned := own(PinnedCards.new()) as PinnedCards
	root.add_child(pinned)
	pinned.takes_cue = &"taken"
	pinned.pins_cue = &"pinned"
	var pose := BodyPose.new()
	for part: BodyPart in [coil, shed, pinned]:
		_run(part, pose, 0.2)
	coil.take_phase(_undoes(&"Coil"))
	shed.take_phase(_undoes(StringName(shed.name)))
	pose.copied = [&"plus_two", &"bolt"]
	pose.copied_from = Vector2(-200.0, 40.0)
	for part: BodyPart in [coil, shed, pinned]:
		_run(part, pose, 3.0)
	var heard: Dictionary[StringName, int] = {}
	LookCues.play(func(cue: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void: heard[cue] = heard.get(cue, 0) + 1)
	check_equal(heard.get(&"a_leaf", 0), 2, "each leaf as it goes")
	check_equal(heard.get(&"a_tear", 0), 1, "the cloth as it tears")
	check_equal(heard.get(&"taken", 0), 1, "a spell taken")
	check_equal(heard.get(&"pinned", 0), 2, "each card pinned on")


func test_it_falls_over_whole() -> void:
	var shaft := own(BodyPart.new()) as BodyPart
	shaft.texture = _art()
	shaft.topples = 4.0
	shaft.lies_for = 3.0
	var head := BodyPart.new()
	head.goes_along = true
	shaft.add_child(head)
	var plate := BodyPart.new()
	plate.texture = _art()
	plate.goes_along = true
	head.add_child(plate)
	var left := BodyPart.new()
	left.texture = _art()
	shaft.add_child(left)
	root.add_child(shaft)
	for part: BodyPart in [shaft, head, plate, left] as Array[BodyPart]:
		part.take_rest()
	var going := own(shaft.depart()) as PartToppling
	check_equal(going.get_child_count(), 1, "what goes along, and no more")
	check(going.get_child(0).get_child_count() == 1, "with what hangs from it, though it has no art itself")
	root.add_child(going)
	var lasted: float = 0.0
	while lasted < 12.0 and going.step(DT):
		lasted += DT
	check(absf(absf(going.rotation) - PI * 0.5) < 0.01, "it lies")
	check(lasted > 3.0 and lasted < 8.0, "as long as it says (%s s)" % lasted)


func _run(part: BodyPart, pose: BodyPose, seconds: float) -> void:
	for n in roundi(seconds / DT):
		pose.time += DT
		part.show_pose(pose)


func _undoes(part: StringName) -> PhaseLook:
	var look := PhaseLook.new()
	look.undoes = [part]
	return look


func _coil() -> CoilPart:
	var coil := own(CoilPart.new()) as CoilPart
	coil.name = "Coil"
	coil.wound = PackedVector2Array([Vector2(0, 0), Vector2(-30, -20), Vector2(-20, -60), Vector2(20, -60), Vector2(20, -25)])
	coil.undone = PackedVector2Array([Vector2(0, 0), Vector2(-30, -30), Vector2(-20, -80), Vector2(40, -80), Vector2(60, -20)])
	coil.opens_after = 0.6
	coil.opens_cue = &"a_cue"
	root.add_child(coil)
	return coil


func _shed() -> ShedPart:
	var shed := own(ShedPart.new()) as ShedPart
	shed.name = "Shed"
	shed.texture = _art()
	root.add_child(shed)
	return shed


func _art() -> Texture2D:
	return ImageTexture.create_from_image(Image.create_empty(8, 16, false, Image.FORMAT_RGBA8))
