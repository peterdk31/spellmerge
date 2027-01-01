extends "res://tests/support/suite.gd"
## The Staffsmith as he is seen (`SmithLooks`, `SmithFigure`; docs/milestones/staffsmith.md, "Who he is"): what lies on his
## anvil, his blows, the card that glows in the wood, and what he says.

const EventsScript := preload("res://core/events/events.gd")
const LINES: SmithLines = preload("res://content/story/staffsmith.tres")
const RACK: Vector2 = Vector2(100.0, 100.0)
const NOBODY: Array[int] = [-1, -1, -1, -1]

var _bus: EventsScript
var _looks: SmithLooks
var _smith: SmithFigure
var _cues: Array[StringName] = []
var _heads: Dictionary[StringName, StaffBase] = {}


func before_each() -> void:
	_cues = []
	_heads = {}
	for id: StringName in [&"moon", &"star"]:
		_heads[id] = root.get_node("Registry").call("get_resource", &"wizard", id) as StaffBase
	_bus = own(EventsScript.new()) as EventsScript
	_looks = own(SmithLooks.new()) as SmithLooks
	_looks.staff_of = func(id: StringName) -> StaffBase: return _heads.get(id)
	_looks.card_of = func(id: StringName) -> SpellComponent: return root.get_node("Registry").call("get_resource", &"spells", id) as SpellComponent
	_looks.play_cue = func(cue: StringName, _at: Vector2) -> void: _cues.append(cue)
	_looks.bind(_bus)
	var world := own(Node2D.new()) as Node2D
	_looks.stand(world, Vector2(50.0, 60.0))
	_smith = _looks.figure()


func _staff(id: StringName, cards: Array[StringName] = []) -> KeptStaff:
	var made := KeptStaff.new()
	made.id = id
	made.numbers = StaffNumbers.new()
	for card: StringName in cards:
		made = made.opened(card, 0)
	return made


func _tell(staffs: Array[KeptStaff]) -> void:
	_bus.rack_told.emit(true, RACK, staffs, PackedInt32Array(NOBODY))
	ViewLater.run()


func _come(seat: int, peg: int = -1) -> void:
	_bus.place_near_changed.emit(seat, Staffsmith.PLACE, Vector2.ZERO)
	_bus.rack_looked.emit(seat, peg)
	ViewLater.run()


func _answer(row: StringName, why: String = "") -> void:
	_bus.place_act_done.emit(0, Staffsmith.PLACE, row, why)
	ViewLater.run()


## Steps until he does `clip` (false: not within `seconds`).
func _until(clip: SmithFigure.Clip, seconds: float = 3.0) -> bool:
	for frame in int(seconds * 60.0):
		if _smith.clip() == clip:
			return true
		_smith.step(1.0 / 60.0)
	return false


func _rest(seconds: float) -> void:
	for frame in int(seconds * 60.0):
		_smith.step(1.0 / 60.0)


func test_the_staff_looked_at_lies_before_him() -> void:
	var staffs: Array[KeptStaff] = [_staff(&"moon"), _staff(&"star")]
	_tell(staffs)
	_bus.rack_looked.emit(1, 0)
	ViewLater.run()
	_rest(0.5)
	check(_smith.staff() == null and _smith.clip() == SmithFigure.Clip.REST, "looked at from the rack: none of his business")
	_come(0, 0)
	check(_until(SmithFigure.Clip.READY), "he reaches for it")
	check_equal(_smith.staff(), _heads[&"moon"].still_head(), "the one looked at")
	_come(1, 1)
	_rest(0.5)
	check_equal(_smith.staff(), _heads[&"star"].still_head(), "the one looked at last")
	_bus.rack_looked.emit(1, -1)
	ViewLater.run()
	_rest(0.5)
	check_equal(_smith.staff(), _heads[&"moon"].still_head(), "the other's again")
	_bus.rack_looked.emit(0, -1)
	ViewLater.run()
	check(_until(SmithFigure.Clip.REST), "his hand back on his hip")
	_rest(0.5)
	check(_smith.staff() == null, "and the staff gone")


func test_a_new_place_takes_his_whole_forehead() -> void:
	_tell([_staff(&"moon")])
	_come(0, 0)
	_until(SmithFigure.Clip.READY)
	_answer(OpenPlaceRow.ID)
	_tell([_staff(&"moon", [&"fire"])])
	check(_until(SmithFigure.Clip.BLOW), "he comes down on it")
	check(_until(SmithFigure.Clip.DAZE), "and is dazed by it")
	check(_cues.has(SmithFigure.BLOW_CUE) and not _cues.has(SmithFigure.KNOCK_CUE), "one hard hit (%s)" % [_cues])
	check(_smith.card() != null, "the card glows in the wood")
	_rest(0.5)
	check(LINES.struck.has(_smith.line()), "he says so (%s)" % _smith.line())
	check(_until(SmithFigure.Clip.READY), "then he is himself")
	_rest(SmithFigure.GLOWS)
	check(_smith.card() == null, "and the glow is gone")


func test_another_card_is_a_knock() -> void:
	_tell([_staff(&"moon", [&"fire"])])
	_come(0, 0)
	_until(SmithFigure.Clip.READY)
	# The staff told before the answer, as an online guest may hear it.
	_tell([_staff(&"moon").opened(&"frost", 0)])
	_answer(AnotherCardRow.ID)
	check(_until(SmithFigure.Clip.KNOCK), "a light one")
	check(_until(SmithFigure.Clip.READY), "over at once")
	check_equal(_cues.count(SmithFigure.KNOCK_CUE), 1, "one knock")
	check(_smith.card() != null, "its card glows")


func test_a_staff_stays_until_he_has_hit_it() -> void:
	_tell([_staff(&"moon")])
	_come(0, 0)
	_until(SmithFigure.Clip.READY)
	_answer(OpenPlaceRow.ID)
	_bus.rack_looked.emit(0, -1)
	ViewLater.run()
	check(_until(SmithFigure.Clip.BLOW), "the menu closed at once: he hits all the same")
	check(_smith.staff() != null, "and not the bare anvil")


func test_he_greets_now_and_then_and_a_refusal_is_no_blow() -> void:
	_come(0)
	_rest(0.1)
	check(LINES.greets.has(_smith.line()), "a word as one steps up (%s)" % _smith.line())
	_bus.place_near_changed.emit(0, &"", Vector2.ZERO)
	_rest(SmithFigure.LINE_SECONDS + 0.1)
	_come(0)
	_rest(0.1)
	check_equal(_smith.line(), "", "not each time")
	_answer(OpenPlaceRow.ID, "Not enough Heartwood")
	check(not _until(SmithFigure.Clip.BLOW, 1.0), "no blow")


func test_his_lines_are_short() -> void:
	for lines: Array[String] in [LINES.greets, LINES.struck]:
		check(not lines.is_empty(), "he has some")
		for line: String in lines:
			check(line.length() <= StoryValidator.MAX_SPEECH_CHARS, "'%s' is %d long" % [line, line.length()])


func test_he_rubs_his_plaster_while_nobody_is_there() -> void:
	check(_until(SmithFigure.Clip.RUB, SmithFigure.RUBS_EVERY + 1.0), "now and then")
	check(_until(SmithFigure.Clip.REST), "and rests again")


## Regression: a second hit within the glow of the first swapped the card and restarted the light in one frame.
func test_a_hit_on_top_of_a_hit_never_jumps() -> void:
	_tell([_staff(&"moon", [&"fire"])])
	_come(0, 0)
	_until(SmithFigure.Clip.READY)
	var was: Array[float] = [0.0, 0.0, 0.0]
	var card: Texture2D = null
	var cards: Array[StringName] = [&"frost", &"homing", &"bigger", &"echo"]
	for frame in 480:
		if frame % 80 == 0 and frame / 80 < cards.size():
			_answer(AnotherCardRow.ID if frame != 80 else OpenPlaceRow.ID)
			_tell([_staff(&"moon").opened(cards[frame / 80], 0)])
		_smith.step(1.0 / 60.0)
		var now: Array[float] = [_smith._light, _smith._shown, _smith._stars]
		for each in now.size():
			check(absf(now[each] - was[each]) <= 0.35, "frame %d: %s after %s" % [frame, now, was])
		if _smith._card != card:
			check(was[1] < 0.05, "frame %d: the card changes only unseen" % frame)
		card = _smith._card
		was = now
	check_equal(_cues.count(SmithFigure.KNOCK_CUE) + _cues.count(SmithFigure.BLOW_CUE), 4, "each paid for is hit")


func test_who_pays_has_their_staff_hit() -> void:
	_tell([_staff(&"moon"), _staff(&"star")])
	_come(0, 0)
	_come(1, 1)
	_rest(1.0)
	check_equal(_smith.staff(), _heads[&"star"].still_head(), "the last looked at")
	_answer(OpenPlaceRow.ID)
	check(_until(SmithFigure.Clip.BLOW), "the first player pays")
	check_equal(_smith.staff(), _heads[&"moon"].still_head(), "and theirs is under his forehead")


func test_he_ends_his_rub_before_he_reaches() -> void:
	_until(SmithFigure.Clip.RUB, SmithFigure.RUBS_EVERY + 1.0)
	_rest(0.2)
	_tell([_staff(&"moon")])
	_come(0, 0)
	_smith.step(1.0 / 60.0)
	check_equal(_smith.clip(), SmithFigure.Clip.RUB, "his hand comes down first")
	check(_until(SmithFigure.Clip.READY, 1.0), "but he is quick about it")


func test_he_stands_at_his_forge_and_goes_with_the_hub() -> void:
	var fixture := preload("res://tests/gameplay/actor/actor_fixture.gd").new(root)
	_looks.figure().free()
	var forge: Actor = fixture.add(PropBody.make(preload("res://content/props/staffsmith/staffsmith.tres")), Vector2(200, 200))
	_looks.step(fixture.table, 0.1)
	check(_looks.figure() == null, "not before the hub is there")
	_bus.hub_changed.emit(true)
	ViewLater.run()
	_looks.step(fixture.table, 0.1)
	check(_looks.figure() != null and _looks.figure().get_parent() == forge.get_parent(), "among the bodies")
	check(_looks.figure() != null and _looks.figure().position.distance_to(Vector2(200, 200)) < 0.1, "at his forge")
	_bus.hub_changed.emit(false)
	ViewLater.run()
	check(_looks.figure() == null, "gone with it")
	fixture.free_all()
