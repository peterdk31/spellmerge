extends "res://tests/support/suite.gd"
## A biome's gather doors as the view draws them (connected biomes CB7; gameplay/feel/gather_door_looks.gd):
## from the bus alone; Smooth (docs/STYLE.md): a door's bars sink over its frames, never in one jump,
## each lamp steps through its shades, the hole of the way home opens over its own; door -1 forgets them all.

const LooksScript := preload("res://gameplay/feel/gather_door_looks.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const EventsScript := preload("res://core/events/events.gd")

const MOUTH: Rect2 = Rect2(Vector2(96.0, 40.0), Vector2(8.0, 64.0))

var _bus: EventsScript = null
var _looks: LooksScript = null


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_looks = LooksScript.new()
	root.add_child(own(_looks))
	_looks.set_process(false)
	_looks.bind(_bus)


func _advance_until_still(most: int = 40) -> int:
	var frames: int = 0
	while _looks.is_moving() and frames < most:
		_looks.advance()
		frames += 1
	return frames


func test_a_shut_door_shows_a_lamp_for_each_standing_wizard_lit_in_stages() -> void:
	_bus.gather_door_shown.emit(0, RoomKind.DOOR_GATE, MOUTH, 0, 2, false, false)
	check_equal(_looks.doors(), 1, "the door is drawn")
	check_equal(_looks.frame_of(0), 0, "shut: its bars up")
	_advance_until_still()
	check_equal(_looks.lamps_of(0), PackedInt32Array([1, 1]), "two lamps, unlit")
	_bus.gather_door_shown.emit(0, RoomKind.DOOR_GATE, MOUTH, 1, 2, false, false)
	var shades: Array[int] = []
	while _looks.is_moving():
		_looks.advance()
		shades.append(_looks.lamps_of(0)[0])
	check_equal(shades, [2, 3] as Array[int], "the first lights in stages, one shade a frame")
	check_equal(_looks.lamps_of(0)[1], 1, "the second stays unlit")


func test_an_opening_door_sinks_over_its_frames() -> void:
	_bus.gather_door_shown.emit(0, RoomKind.DOOR_GATHER, MOUTH, 1, 1, false, false)
	_advance_until_still()
	_bus.gather_door_shown.emit(0, RoomKind.DOOR_GATHER, MOUTH, 1, 1, false, true)
	var frames: Array[int] = []
	while _looks.is_moving():
		_looks.advance()
		frames.append(_looks.frame_of(0))
	check(frames.size() >= 3, "at least 3 frames between shut and open: %s" % [frames])
	check_equal(frames.slice(0, LooksScript.OPEN_FRAMES), [1, 2, 3, 4, 5, 6] as Array[int], "a frame at a time")
	check_equal(_looks.lamps_of(0), PackedInt32Array(), "its lamps go out with it, in stages")


func test_a_door_first_told_open_is_drawn_open() -> void:
	_bus.gather_door_shown.emit(0, RoomKind.DOOR_GATE, MOUTH, 2, 2, false, true)
	check_equal(_looks.frame_of(0), LooksScript.OPEN_FRAMES, "a door told open before it was drawn shut (a restore) is open")


func test_the_portal_opens_out_over_frames() -> void:
	_bus.gather_door_shown.emit(1, RoomKind.DOOR_PORTAL_HOME, Rect2(200.0, 200.0, 48.0, 48.0), 0, 2, false, true)
	check_equal(_looks.frame_of(1), 0, "the portal starts closed")
	check_equal(_advance_until_still(), LooksScript.OPEN_FRAMES, "it opens over its frames")
	check_equal(_looks.frame_of(1), LooksScript.OPEN_FRAMES, "open")
	check_equal(_looks.lamps_of(1), PackedInt32Array([1, 1]), "with a lamp for each standing wizard")


func test_door_minus_one_forgets_every_door() -> void:
	_bus.gather_door_shown.emit(0, RoomKind.DOOR_GATE, MOUTH, 0, 1, false, false)
	_bus.gather_door_shown.emit(-1, &"", Rect2(), 0, 0, false, false)
	check_equal(_looks.doors(), 0, "every door forgotten")


func test_feel_has_the_gather_doors() -> void:
	var feel: Node = root.get_node("Feel")
	check(feel.call("gather_doors") is LooksScript, "Feel draws the gather doors")


func test_a_held_gate_turns_its_lamps_through_their_shared_out_shade() -> void:
	_bus.gather_door_shown.emit(0, RoomKind.DOOR_GATE, MOUTH, 1, 1, true, false)
	_advance_until_still()
	check_equal(_looks.lamps_of(0), PackedInt32Array([LooksScript.LAMP_STAGES]), "lit, in the held palette")
	_bus.gather_door_shown.emit(0, RoomKind.DOOR_GATE, MOUTH, 1, 1, false, false)
	var shades: Array[int] = [_looks.lamps_of(0)[0]]
	while _looks.is_moving():
		_looks.advance()
		shades.append(_looks.lamps_of(0)[0])
	check_equal(shades, [3, 2, 1, 0, 1, 2, 3] as Array[int], "down to the out shade, where the palettes meet, and up again")


func test_after_a_restore_what_is_told_is_drawn_as_it_stands() -> void:
	_bus.gather_door_shown.emit(-1, &"", Rect2(), 0, 0, false, true)
	_bus.gather_door_shown.emit(0, RoomKind.DOOR_GATE, MOUTH, 1, 2, false, false)
	_bus.gather_door_shown.emit(1, RoomKind.DOOR_PORTAL_HOME, Rect2(200.0, 200.0, 48.0, 48.0), 1, 2, false, true)
	check_equal(_looks.lamps_of(0), PackedInt32Array([LooksScript.LAMP_STAGES, 1]), "the gate's lamps as they stand")
	check_equal(_looks.frame_of(1), LooksScript.OPEN_FRAMES, "the portal open, not opening again")
	check(not _looks.is_moving(), "nothing plays in")


func test_after_a_restore_a_later_change_is_played_in_again() -> void:
	_bus.gather_door_shown.emit(-1, &"", Rect2(), 0, 0, false, true)
	_bus.gather_door_shown.emit(0, RoomKind.DOOR_GATE, MOUTH, 0, 1, false, false)
	check(not _looks.is_moving(), "the restore's door is drawn as it stands")
	# A drawn frame passes; the door opens later: it sinks over its frames, not at once.
	_looks._process(0.0)
	_bus.gather_door_shown.emit(0, RoomKind.DOOR_GATE, MOUTH, 1, 1, false, true)
	check_equal(_looks.frame_of(0), 0, "still shut the moment it is told open")
	check(_looks.is_moving(), "and plays its frames")


# --- The portal home: the hole (torn_hole.gd) ----------------------------------------------------

const HOME: Rect2 = Rect2(200.0, 200.0, 48.0, 48.0)


func _home(gathered: int, standing: int) -> void:
	_bus.gather_door_shown.emit(1, RoomKind.DOOR_PORTAL_HOME, HOME, gathered, standing, false, true)
	_advance_until_still()


## The hole's own frames, `seconds` on.
func _pass(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		_looks.hole()._process(1.0 / 60.0)


func test_the_hole_tears_open_a_frame_at_a_time_and_jolts_once() -> void:
	var jolts: Array[Vector2] = []
	_looks.hole().jolt = func(at: Vector2) -> void: jolts.append(at)
	_home(0, 2)
	check(_looks.hole().is_open() and _looks.hole().visible, "it opens")
	check_equal(_looks.hole().position, HOME.get_center(), "round the portal's middle")
	var last: int = _looks.hole().frame_now()
	check_equal(last, 0, "from its first crack")
	for i in 120:
		_pass(1.0 / 60.0)
		check(_looks.hole().frame_now() - last in [0, 1], "no frame left out: %d after %d" % [_looks.hole().frame_now(), last])
		last = _looks.hole().frame_now()
	check_equal(last, LooksScript.TornHoleScript.FRAMES - 1, "to its whole size")
	check_equal(jolts, [HOME.get_center()] as Array[Vector2], "one jolt")
	# Told again as wizards step in, it does not open anew.
	_home(1, 2)
	check_equal(_looks.hole().frame_now(), last, "still open")


func test_a_candle_takes_flame_as_its_wizard_steps_in() -> void:
	_home(0, 2)
	_pass(2.0)
	check_equal(_looks.hole().flame_of(0), 0.0, "nobody in it: no flame")
	_home(1, 2)
	_pass(1.0 / 30.0)
	var small: float = _looks.hole().flame_of(0)
	check(small > 0.0 and small < 1.0, "it grows: %s" % small)
	_pass(1.0)
	check_equal(_looks.hole().flame_of(0), 1.0, "to a whole flame")
	check_equal(_looks.hole().flame_of(1), 0.0, "the other's stays out")


func test_somebody_passes_the_light_now_and_then() -> void:
	_home(0, 1)
	var most: float = 0.0
	var dark: int = 0
	var last: float = 0.0
	for i in 60 * 60:
		_pass(1.0 / 60.0)
		var dim: float = _looks.hole().dimmed()
		check(absf(dim - last) < 0.12, "it dims smoothly: %s after %s" % [dim, last])
		dark += 1 if dim > 0.0 else 0
		most = maxf(most, dim)
		last = dim
	check(most > 0.6, "it dims: %s" % most)
	check(dark > 60 and dark < 60 * 15, "seldom: %.1f s of a minute" % (dark / 60.0))


func test_the_hole_is_drawn_as_it_stands_after_a_restore_and_goes_with_the_world() -> void:
	_bus.gather_door_shown.emit(-1, &"", Rect2(), 0, 0, false, true)
	_bus.gather_door_shown.emit(1, RoomKind.DOOR_PORTAL_HOME, HOME, 1, 2, false, true)
	check_equal(_looks.hole().frame_now(), LooksScript.TornHoleScript.FRAMES - 1, "open, not opening again")
	check_equal(_looks.hole().flame_of(0), 1.0, "its flame as it stands")
	_bus.gather_door_shown.emit(-1, &"", Rect2(), 0, 0, false, false)
	check(not _looks.hole().is_open() and not _looks.hole().visible, "gone with its world")
	var lights: int = 0
	for spot: Node in root.get_tree().get_nodes_in_group(LightSpot.GROUP):
		lights += 1 if _looks.hole().is_ancestor_of(spot) else 0
	check_equal(lights, 0, "and its light with it")


func test_its_frames_are_its_sheets() -> void:
	var hole := LooksScript.TornHoleScript
	check_equal(hole.HOLE_ART.get_size(), Vector2(152.0 * hole.FRAMES, 128.0), "the hole's (tools/last_gate_art.py, CELL and FRAMES)")
	check_equal(hole.ROOM_ART.get_size(), Vector2(152.0 * 2.0, 128.0), "the room's lies over it")
	check_equal(hole.CANDLE_ART.get_width(), 20 * hole.RAMPS, "the candles'")
	check_equal(hole.FLAME_ART.get_width(), 20 * hole.RAMPS * hole.FLICKERS, "the flames'")
	check_equal(hole.PLANK_ART.get_width(), 40 * hole.PLANKS, "the planks'")
	check_equal(hole.FRAME_AT.size(), hole.FRAMES, "each has its time")
	check(hole.HOLE_ART.get_width() / hole.FRAMES * 0.5 <= FlowScript.PORTAL_HALF.x * float(ArtDetail.DETAIL), "Flow keeps what it covers free")


## A wizard goes down: the candle that was its own becomes another's, but never in one jump.
func test_a_candle_that_changes_hands_sinks_and_comes_up_again() -> void:
	_home(1, 2)
	_pass(3.0)
	var hole := _looks.hole()
	check_equal(hole.standing_of(0), 1.0, "it stands")
	var was: int = hole.ramp_of(0)
	var other: int = (was + 1) % (hole.RAMPS - 1)
	hole.show_candles(PackedFloat32Array([1.0, 0.0]), PackedInt32Array([other, other]))
	check_equal(hole.ramp_of(0), was, "not in one jump")
	var least: float = 1.0
	for i in 90:
		var before: int = hole.ramp_of(0)
		_pass(1.0 / 60.0)
		least = minf(least, hole.standing_of(0))
		check(hole.ramp_of(0) == before or hole.standing_of(0) < 0.1, "it changes colour out of sight")
	check(least < 0.1, "it sank")
	check_equal([hole.ramp_of(0), hole.standing_of(0), hole.flame_of(0)], [other, 1.0, 1.0], "up in the other's colour, burning")


func test_it_is_heard_as_it_is_seen_and_its_tone_ends_with_it() -> void:
	var audio := own(LooksScript.TornHoleScript.AudioScript.new()) as LooksScript.TornHoleScript.AudioScript
	audio.registry = root.get_node("Registry")
	audio.audible = false
	root.add_child(audio)
	var hole := _looks.hole()
	hole.audio = audio
	for id: StringName in hole.SOUNDS + ([hole.ROOM_TONE] as Array[StringName]):
		check(audio.sound(id) != null, "%s is a sound" % id)
	_home(0, 1)
	_pass(0.2)
	check_equal(hole._heard, 1, "the crack alone")
	check(not audio.is_held(hole._tone), "no tone yet")
	_pass(0.15)
	check_equal(hole._heard, 2, "then the knock")
	_pass(0.5)
	check_equal(hole._heard, 3, "then the burst")
	var tone: int = hole._tone
	check(audio.is_held(tone), "then the room's tone")
	audio.clear_world()
	_pass(0.1)
	check(audio.is_held(hole._tone), "held again after every sound was stopped")
	tone = hole._tone
	_bus.gather_door_shown.emit(-1, &"", Rect2(), 0, 0, false, true)
	check(not audio.is_held(tone), "it ends with it")
	_bus.gather_door_shown.emit(1, RoomKind.DOOR_PORTAL_HOME, HOME, 0, 1, false, true)
	check_equal(hole._heard, 3, "as it stands: its opening is not heard again")
	_pass(0.1)
	check(hole._heard == 3 and audio.is_held(hole._tone), "as it stands: the tone alone")
	hole.close()
	hole.audio = null


func test_feel_gives_the_hole_its_audio_and_its_jolt() -> void:
	var feel: Node = root.get_node("Feel")
	var hole := (feel.call(&"gather_doors") as LooksScript).hole()
	check(hole.audio != null and hole.audio == feel.get(&"audio"), "heard on the game's Audio")
	check(hole.jolt.is_valid(), "felt")
