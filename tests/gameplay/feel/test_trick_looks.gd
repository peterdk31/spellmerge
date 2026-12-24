extends "res://tests/support/suite.gd"
## The Magician as the view draws him (gameplay/feel/trick_looks.gd, trick_show.gd): the curtain opens as
## somebody comes in and falls at the end, a hat's way through a shuffle never jumps and ends where the
## simulation has it, he says his lines, and once it is over nothing moves.

const LooksScript := preload("res://gameplay/feel/trick_looks.gd")
const ShowScript := preload("res://gameplay/feel/trick_show.gd")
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
	var on: ShowScript = looks.show_of(ROOM)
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
		var on: ShowScript = looks.show_of(ROOM)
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
	var at: Vector3 = looks.show_of(ROOM).hat_at(2)
	check(Vector2(at.x, at.y).distance_to(TrickLook.PLACES[2]) < 0.01, "the second move is not shown before it is told")


func test_a_wrong_round_has_its_line_and_the_end_goes_still() -> void:
	var picks := PackedInt32Array([0, -1, -1, -1])
	_tell(Phase.PICK, 0.0, 0, PackedByteArray(), picks)
	_tell(Phase.REVEAL, 0.0, 0, PackedByteArray(), picks)
	var on: ShowScript = looks.show_of(ROOM)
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
	var on: ShowScript = looks.show_of(ROOM)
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


func test_his_lines_are_short() -> void:
	for id: StringName in looks.registry.get_ids(TrickBase.FOLDER):
		var trick := looks.registry.get_resource(TrickBase.FOLDER, id) as TrickBase
		check_equal(trick.problems(), PackedStringArray(), "%s is fine" % id)
		check(not trick.lines().is_empty(), "%s: he says something" % id)
		for line: String in trick.lines():
			check(line.length() <= 60, "60 characters at most: %s" % line)
