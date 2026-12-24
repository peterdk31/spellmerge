extends "res://tests/support/suite.gd"
## The Magician as the view draws him (gameplay/feel/trick_looks.gd, trick_show.gd, hats_show.gd, scarf_show.gd,
## card_show.gd): the curtain opens as
## somebody comes in and falls at the end, a hat's way through a shuffle never jumps and ends where the
## simulation has it, he says his lines, and once it is over nothing moves.

const LooksScript := preload("res://gameplay/feel/trick_looks.gd")
const ShowScript := preload("res://gameplay/feel/hats_show.gd")
const ScarfShowScript := preload("res://gameplay/feel/scarf_show.gd")
const CardShowScript := preload("res://gameplay/feel/card_show.gd")
const Phase := TrickLook.Phase
const ROOM: int = 4
const DT: float = 1.0 / 60.0
## The most a hat may go in a frame (pixels): the widest swap of the fastest round.
const MOST_STEP: float = 14.0

var bus: EventBus
var looks: LooksScript
var rules: HatsTrickBase
var sounds: Array[StringName] = []


func before_each() -> void:
	super.before_each()
	sounds.clear()
	bus = own(EventBus.new()) as EventBus
	looks = own(LooksScript.new()) as LooksScript
	looks.registry = root.get_node("Registry")
	looks.sound = func(id: StringName, _at: Vector2, _volume: float, _pitch: float) -> void: sounds.append(id)
	looks.bind(bus)
	rules = looks.registry.get_resource(TrickBase.FOLDER, &"hats") as HatsTrickBase


func _tell(phase: int, seconds: float = 0.0, number: int = 0, moves: PackedByteArray = PackedByteArray(), picks: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1]), right: PackedByteArray = PackedByteArray([0, 0, 0, 0]), played: PackedByteArray = PackedByteArray([0, 0, 0, 0])) -> void:
	bus.trick_shown.emit(ROOM, &"hats", Vector2(300, 200), phase, seconds, number, 1, moves, picks, right, played)
	ViewLater.run()


func _run(seconds: float) -> void:
	for _i in roundi(seconds / DT):
		looks.advance(DT)


func test_the_curtain_opens_as_somebody_comes_in_and_he_greets_them() -> void:
	_tell(Phase.WAITING)
	var on: ShowScript = looks.show_of(ROOM) as ShowScript
	check(not on.is_open(), "closed until then")
	bus.room_entered.emit(&"crypt_magician", ROOM)
	ViewLater.run()
	_run(0.5)
	check(on.is_open(), "opening")
	check_equal(on.line(), rules.greeting[0], "he greets them")
	check(sounds.has(ShowScript.SOUND_CURTAIN), "with the curtain's sound")
	check(looks.scene_at(Vector2(300, 260)).has_area(), "the camera holds his stage")
	check(not looks.scene_at(Vector2(900, 260)).has_area(), "not for a party elsewhere")


func test_a_hat_never_jumps_and_ends_where_the_trick_has_it() -> void:
	for number in rules.rounds():
		var moves := PackedByteArray([0, 2, 1, TrickLook.RING_ON, TrickLook.RING_BACK])
		_tell(Phase.SHUFFLE, 0.0, number, moves)
		var on: ShowScript = looks.show_of(ROOM) as ShowScript
		var was: Array[Vector3] = [on.hat_at(0), on.hat_at(1), on.hat_at(2)]
		var each: float = rules.move_seconds(number)
		for at in moves.size():
			if at > 0:
				_tell(Phase.SHUFFLE, at * each, number, moves)
			for _i in ceili(each / DT):
				looks.advance(DT)
				for place in TrickLook.HATS:
					check(on.hat_at(place).distance_to(was[place]) < MOST_STEP, "round %d move %d: hat %d glides: %s" % [number, at, place, on.hat_at(place).distance_to(was[place])])
					was[place] = on.hat_at(place)
		_tell(Phase.PICK, 0.0, number, moves)
		for place in TrickLook.HATS:
			var ends: Vector2 = TrickLook.PLACES[TrickLook.place_after(place, moves, moves.size())]
			check(Vector2(on.hat_at(place).x, on.hat_at(place).y).distance_to(ends) < 0.01, "round %d: hat %d stands where the trick has it" % [number, place])


func test_the_view_waits_at_a_moves_end_for_the_trick() -> void:
	_tell(Phase.SHUFFLE, 0.0, 0, PackedByteArray([0, 1]))
	_run(5.0)
	var at: Vector3 = (looks.show_of(ROOM) as ShowScript).hat_at(2)
	check(Vector2(at.x, at.y).distance_to(TrickLook.PLACES[2]) < 0.01, "the second move is not shown before it is told")


func test_a_wrong_round_has_its_line_and_the_end_goes_still() -> void:
	var picks := PackedInt32Array([0, -1, -1, -1])
	_tell(Phase.PICK, 0.0, 0, PackedByteArray(), picks)
	_tell(Phase.REVEAL, 0.0, 0, PackedByteArray(), picks)
	var on: ShowScript = looks.show_of(ROOM) as ShowScript
	_run(1.0)
	check_equal(on.line(), rules.wrong[0], "not that one")
	check(sounds.has(ShowScript.SOUND_MISS), "with its sound")
	_tell(Phase.FINALE)
	_run(rules.finale_seconds)
	_tell(Phase.OVER)
	_run(1.0)
	check_equal(on.line(), rules.after[0], "his last line")
	check(sounds.has(ShowScript.SOUND_CANNON), "the cannons")
	_run(9.0)
	check(not on.is_open(), "the curtain has fallen")
	check(on.is_still(), "and nothing is drawn again")
	check(not looks.scene_at(Vector2(300, 260)).has_area(), "the camera is the players' again")


func test_every_move_of_a_shuffle_sounds() -> void:
	var moves := PackedByteArray([0, 1, 2, 0])
	for at in moves.size():
		_tell(Phase.SHUFFLE, at * rules.move_seconds(0), 0, moves)
		_run(rules.move_seconds(0))
	check_equal(sounds.count(ShowScript.SOUND_SLIDE), moves.size(), "a slide a move")


func test_a_view_a_little_behind_still_has_its_cannons() -> void:
	_tell(Phase.REVEAL)
	_tell(Phase.FINALE)
	_run(rules.finale_seconds - 0.1)
	_tell(Phase.OVER)
	_run(0.1)
	check(sounds.has(ShowScript.SOUND_CANNON), "the cannons are not skipped")


## A game restored while he waits tells no `room_entered`: the party before his stage opens it.
func test_a_party_before_a_closed_stage_opens_it() -> void:
	_tell(Phase.WAITING)
	looks.scene_at(Vector2(900, 260))
	_run(0.5)
	check(not looks.show_of(ROOM).is_open(), "nobody near")
	looks.scene_at(Vector2(300, 260))
	_run(0.5)
	check(looks.show_of(ROOM).is_open(), "somebody before it")


## The coin goes to who the trick says played and had nothing right (a tap each), and to no other: one who
## stood before a hat but stepped off did not play. A show that begins at the end, restored, has it too.
func test_a_coin_is_thrown_to_who_had_nothing_right() -> void:
	var none := PackedInt32Array([-1, -1, -1, -1])
	var right := PackedByteArray([1, 0, 0, 0])
	var played := PackedByteArray([1, 1, 1, 0])
	for restored: bool in [false, true]:
		if restored:
			bus.trick_shown.emit(-1, &"", Vector2.ZERO, 0, 0.0, 0, 0, PackedByteArray(), none, right, played)
			ViewLater.run()
		else:
			_tell(Phase.PICK, 0.0, 0, PackedByteArray(), PackedInt32Array([1, 0, 2, 2]))
			_run(0.5)
		sounds.clear()
		_tell(Phase.FINALE, 0.0, 0, PackedByteArray(), none, right, played)
		_run(rules.finale_seconds)
		_tell(Phase.OVER, 0.0, 0, PackedByteArray(), none, right, played)
		_run(2.0)
		check_equal(sounds.count(ShowScript.SOUND_TAP), 2, "a coin each for the two (restored: %s)" % restored)


## A lamp jumps as it is won, and one won before a restore does not jump again.
func test_a_lamp_jumps_once() -> void:
	var picks := PackedInt32Array([1, -1, -1, -1])
	var played := PackedByteArray([1, 0, 0, 0])
	_tell(Phase.REVEAL, 0.0, 1, PackedByteArray(), picks, PackedByteArray([2, 0, 0, 0]), played)
	var on: ShowScript = looks.show_of(ROOM) as ShowScript
	var least: Array[float] = [on.lamp_at(0, 0).y, on.lamp_at(0, 1).y]
	var floor_: float = least[0]
	for _i in 90:
		looks.advance(DT)
		for lamp in 2:
			least[lamp] = minf(least[lamp], on.lamp_at(0, lamp).y)
	check_equal(least[0], floor_, "the one won before stays")
	check(least[1] < floor_ - 10.0, "this round's jumps")


func test_a_trick_over_is_laid_closed_and_minus_one_forgets_it() -> void:
	_tell(Phase.OVER)
	_run(0.2)
	check(looks.show_of(ROOM).is_still(), "restored after its end: closed, still")
	bus.trick_shown.emit(-1, &"", Vector2.ZERO, 0, 0.0, 0, 0, PackedByteArray(), PackedInt32Array(), PackedByteArray(), PackedByteArray())
	ViewLater.run()
	check(looks.show_of(ROOM) == null, "forgotten")


## The scarf told: its phase, and `out` of nine knots out, the first `open` of them open by seat 1.
func _tell_scarf(phase: int, seconds: float, out: int, open: int) -> ScarfShowScript:
	var none := PackedInt32Array([-1, -1, -1, -1])
	bus.trick_shown.emit(ROOM, &"scarf", Vector2(300, 200), phase, seconds, ceili(out / 3.0), 1, PackedByteArray(), none, PackedByteArray([0, open, 0, 0]), PackedByteArray([0, mini(open, 1), 0, 0]))
	if out > 0:
		var scarf := looks.registry.get_resource(TrickBase.FOLDER, &"scarf") as ScarfTrickBase
		var places := PackedVector2Array()
		var knots := PackedByteArray()
		var openers := PackedInt32Array()
		for at in 9:
			places.append(Vector2(300, 200) + scarf.path[at])
			knots.append(TrickLook.Knot.OPEN if at < open else (TrickLook.Knot.TIED if at < out else TrickLook.Knot.TO_COME))
			openers.append(1 if at < open else -1)
		bus.scarf_shown.emit(ROOM, places, knots, openers)
	ViewLater.run()
	return looks.show_of(ROOM) as ScarfShowScript


func test_the_cloth_runs_out_by_the_time_its_knots_stand_and_never_jumps() -> void:
	var on: ScarfShowScript = _tell_scarf(Phase.ROLL, 0.0, 0, 0)
	_run(4.0)
	_tell_scarf(Phase.SCARF, 0.0, 3, 0)
	var scarf := looks.registry.get_resource(TrickBase.FOLDER, &"scarf") as ScarfTrickBase
	var was: float = on.cloth_out()
	check_equal(was, 0.0, "none of it yet")
	for _i in ceili(scarf.slide_seconds / DT):
		looks.advance(DT)
		check(on.cloth_out() - was < 20.0, "it runs, never jumps: %s" % (on.cloth_out() - was))
		was = on.cloth_out()
	check(on.is_reached(2), "out to the third knot as it can be hit")
	check(not on.is_reached(3), "and not to the next pull's")


func test_a_knot_opened_sounds_and_the_end_pulls_it_all_back() -> void:
	_tell_scarf(Phase.ROLL, 0.0, 0, 0)
	_tell_scarf(Phase.SCARF, 0.0, 3, 0)
	_run(1.0)
	sounds.clear()
	var on: ScarfShowScript = _tell_scarf(Phase.SCARF, 1.0, 3, 1)
	check_equal(sounds.count(ScarfShowScript.SOUND_TAP), 1, "a tap")
	_tell_scarf(Phase.FINALE, 0.0, 9, 9)
	_run(0.2)
	check(on.cloth_out() > 0.0, "still out: the rabbit is seen first")
	_run(1.5)
	_tell_scarf(Phase.OVER, 0.0, 9, 9)
	_run(0.2)
	check_equal(on.cloth_out(), 0.0, "all of it back in the hat")
	check(sounds.has(ScarfShowScript.SOUND_WIN), "and it is won")
	_run(9.0)
	check(on.is_still(), "then nothing is drawn again")


func test_a_scarf_restored_is_out_as_it_was() -> void:
	var on: ScarfShowScript = _tell_scarf(Phase.SCARF, 12.0, 6, 4)
	check(on.is_reached(5), "out to its last pull at once")
	check(sounds.is_empty(), "with no sound of the knots opened before")
	_tell_scarf(Phase.OVER, 0.0, 9, 9)


## Restored with its first knots standing, they are there at once; and at its end, too little open, the coin
## is still thrown.
func test_a_scarf_restored_early_or_at_its_end() -> void:
	var on: ScarfShowScript = _tell_scarf(Phase.SCARF, 2.0, 3, 0)
	check(on.is_reached(2), "the first pull's knots are there")
	bus.trick_shown.emit(-1, &"", Vector2.ZERO, 0, 0.0, 0, 0, PackedByteArray(), PackedInt32Array(), PackedByteArray(), PackedByteArray())
	ViewLater.run()
	_tell_scarf(Phase.FINALE, 0.0, 9, 2)
	_run(3.0)
	check_equal(sounds.count(ScarfShowScript.SOUND_TAP), 1, "a coin for who opened two of nine")


## A knot opened while the next pull's cloth runs out does not hold it up: its knots can be hit on time.
func test_a_knot_opened_does_not_slow_the_cloth() -> void:
	var scarf := looks.registry.get_resource(TrickBase.FOLDER, &"scarf") as ScarfTrickBase
	_tell_scarf(Phase.SCARF, 0.0, 3, 0)
	_run(4.0)
	var on: ScarfShowScript = _tell_scarf(Phase.SCARF, 4.0, 6, 0)
	_run(scarf.slide_seconds * 0.5)
	_tell_scarf(Phase.SCARF, 4.3, 6, 1)
	_run(scarf.slide_seconds * 0.5 + DT)
	check(on.is_reached(5), "out in time")


func _tell_card(phase: int, seconds: float, given: int, right: int, played: int) -> CardShowScript:
	bus.trick_shown.emit(ROOM, &"card", Vector2(300, 200), phase, seconds, given, 1, PackedByteArray(), PackedInt32Array([-1, -1, -1, -1]), PackedByteArray([right & 1, right >> 1 & 1, 0, 0]), PackedByteArray([played & 1, played >> 1 & 1, 0, 0]))
	ViewLater.run()
	return looks.show_of(ROOM) as CardShowScript


func _give_card(seat: int, way: int) -> void:
	bus.card_given.emit(seat, ROOM, &"bolt", 1, way, &"" if way == TrickLook.Way.RABBIT else &"bolt", 1, 1, Vector2(350, 240))
	ViewLater.run()


## A light runs over the board and stops at what was rolled, the lamp lights only then, and the next card waits.
func test_cards_are_shown_one_after_the_other() -> void:
	var trick := looks.registry.get_resource(TrickBase.FOLDER, &"card") as CardTrickBase
	_tell_card(Phase.CARD, 0.0, 0, 0, 0)
	_run(1.0)
	_give_card(0, TrickLook.Way.TWICE)
	_give_card(1, TrickLook.Way.RABBIT)
	var on: CardShowScript = _tell_card(Phase.CARD, 1.0, 2, 1, 3)
	var lit: Dictionary = {}
	for _i in roundi(trick.show_seconds * CardShowScript.OUT_AT / DT) - 1:
		looks.advance(DT)
		for way in TrickLook.WAYS:
			if on.picture_lit(way) > 0.9:
				lit[way] = true
	check_equal(lit.size(), TrickLook.WAYS, "the light runs over all six")
	check(on.picture_lit(TrickLook.Way.TWICE) > 0.9, "and stops at the one that came")
	check_equal(on.showing().seat, 0, "the first first")
	check_equal(on._trick_won(0, false), 0, "its lamp waits until it is seen")
	check(not sounds.has(ShowScript.SOUND_WIN), "no sound of it before")
	_run(trick.show_seconds * 0.5)
	check(sounds.has(ShowScript.SOUND_WIN), "out it came")
	check_equal(on._trick_won(0, false), 1, "and its lamp lights")
	check_equal(on.showing().seat, 1, "then the second")
	_run(trick.show_seconds * 0.6)
	check_equal(on.line(), trick.wrong[0], "the rabbit has his line")
	_run(trick.show_seconds)
	check(on.showing() == null, "done")


## The last card's show is not cut as the end begins, and a trick over goes still.
func test_the_last_card_is_shown_to_its_end() -> void:
	var trick := looks.registry.get_resource(TrickBase.FOLDER, &"card") as CardTrickBase
	_tell_card(Phase.CARD, 0.0, 0, 0, 0)
	_run(1.0)
	_give_card(0, TrickLook.Way.RARER)
	_tell_card(Phase.CARD, 1.0, 1, 1, 1)
	_run(trick.show_seconds - 0.1)
	var on: CardShowScript = _tell_card(Phase.FINALE, 0.0, 1, 1, 1)
	_run(0.2)
	check(on.showing() == null, "shown to its end")
	check_equal(on._trick_won(0, false), 1, "its lamp lit")
	_tell_card(Phase.OVER, 0.0, 1, 1, 1)
	_run(12.0)
	check(on.is_still(), "still")


func test_his_lines_are_short() -> void:
	for id: StringName in looks.registry.get_ids(TrickBase.FOLDER):
		var trick := looks.registry.get_resource(TrickBase.FOLDER, id) as TrickBase
		check_equal(trick.problems(), PackedStringArray(), "%s is fine" % id)
		check(not trick.lines().is_empty(), "%s: he says something" % id)
		for line: String in trick.lines():
			check(line.length() <= 60, "60 characters at most: %s" % line)
