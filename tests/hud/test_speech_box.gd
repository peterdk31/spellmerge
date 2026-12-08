extends "res://tests/support/suite.gd"
## The speech box (hub awakening HA-N, docs/milestones/hub-awakening.md, "The Runekeeper": "How it
## talks"; hud/panels/speech_box.gd): one box for the party over the guide (the owner, 2026-12-03),
## opened when any seat comes near and shut once every seat has walked off; any seat's A moves it on,
## and its lines move on by themselves; the stir lines at pulses 1 and 2, the full intro after pulse 3
## once a landing for the party (A beside it says it again), and nothing before the first hit; it
## tells the guide's look each line and the box shut (`speech_changed`). In the panels: A is the box's
## last of all (the lit stone, an item, an offer and the altar first), it is off under automation and
## pauses nothing; the hub's old top-of-screen prompt is gone.

const EventsScript := preload("res://core/events/events.gd")
const SpeechBoxScript := preload("res://hud/panels/speech_box.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const LINES: GuideLines = preload("res://content/story/runekeeper.tres")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const SAVE_PATH: String = "user://test_speech_box_save.cfg"

const GUIDE: int = 7
const AT: Vector2 = Vector2(320, 120)
const DT: float = 1.0 / 60.0
const NO_MENUS: Array[bool] = [false, false, false, false]

var _bus: EventsScript
var _box: SpeechBoxScript
## Every `speech_changed` heard: [speaker, line].
var _said: Array[Array] = []


func before_each() -> void:
	_said.clear()
	_bus = own(EventsScript.new()) as EventsScript
	_bus.speech_changed.connect(func(speaker: int, line: String) -> void: _said.append([speaker, line]))
	_box = SpeechBoxScript.new()
	root.add_child(own(_box) as Node)
	_box.enabled = true
	_box.bind(_bus)


## The hub as it starts: the guide placed with its lines, asleep (level 0), `near` seats in reach.
func _land(near: int) -> void:
	_bus.guide_placed.emit(GUIDE, AT, LINES)
	_bus.awakening_level.emit(0)
	_bus.guide_near_changed.emit(near)


func _frames(seconds: float) -> void:
	for i in ceili(seconds / DT):
		_box.step(DT, NO_MENUS, Transform2D.IDENTITY)


## Pulse 3 told and the guide settled awake (the intro starts on the next frames).
func _wake() -> void:
	_bus.awakening_pulsed.emit(1, AT)
	_bus.awakening_pulsed.emit(2, AT)
	_bus.awakening_pulsed.emit(3, AT)
	_frames(SpeechBoxScript.WAKE_SECONDS + 0.1)


func _lines_said() -> Array[String]:
	var lines: Array[String] = []
	for said: Array in _said:
		if said[1] != "":
			lines.append(said[1])
	return lines


func test_nothing_is_said_before_the_first_hit() -> void:
	_land(0b0001)
	_frames(5.0)
	check_equal(_box.line(), "", "asleep, nothing said")
	check(not _box.wants_accept(0), "and A beside it is not the box's")
	_box.press(0)
	check(_said.is_empty(), "a press says nothing: %s" % [_said])


func test_the_stir_lines_at_pulses_1_and_2_with_any_seat_near() -> void:
	_land(0)
	_bus.awakening_pulsed.emit(1, AT)
	check_equal(_box.line(), "", "nobody near: nothing said")
	_frames(DT)
	check_equal(_box.line(), "", "nor on the next frame")
	_bus.guide_near_changed.emit(0b0100)
	_bus.awakening_pulsed.emit(1, AT)
	_frames(DT)
	check_equal(_box.line(), LINES.stirs[0], "seat 2 near: pulse 1's line, on the next frame")
	_frames(SpeechBoxScript.STIR_SECONDS + 0.1)
	check_equal(_box.line(), "", "gone after its time")
	_bus.awakening_pulsed.emit(2, AT)
	_frames(DT)
	check_equal(_box.line(), LINES.stirs[1], "pulse 2's line")


func test_the_full_intro_after_pulse_3_moves_on_by_itself() -> void:
	_land(0b0001)
	_wake()
	check_equal(_box.line(), LINES.intro[0], "the intro starts once it settles awake")
	_frames(SpeechBoxScript.LINE_SECONDS * LINES.intro.size() + 0.5)
	check_equal(_box.line(), "", "and shuts after its last line")
	var intro: Array[String] = LINES.intro.duplicate()
	check_equal(_lines_said(), intro, "every line, in order (the stirs skipped: all three pulses on one frame)")
	_frames(5.0)
	check_equal(_box.line(), "", "said once: not again by itself")


## Regression (the owner's playtest, 2026-12-04: no cooldown): pulses told on one frame never stack
## their lines: pulses 1 and 2 together show only pulse 2's line; pulse 3 on the same frame as a stir
## skips it, and one already open shuts at pulse 3; the intro still starts WAKE_SECONDS after pulse 3.
func test_fast_pulses_skip_the_stir_lines_and_the_intro_still_comes() -> void:
	_land(0b0001)
	_bus.awakening_pulsed.emit(1, AT)
	_bus.awakening_pulsed.emit(2, AT)
	_frames(DT)
	check_equal(_lines_said(), [LINES.stirs[1]] as Array[String], "pulses 1 and 2 together: only pulse 2's line")
	_bus.awakening_pulsed.emit(3, AT)
	check_equal(_box.line(), "", "pulse 3 shuts the stir line open")
	_frames(SpeechBoxScript.WAKE_SECONDS - 0.1)
	check_equal(_box.line(), "", "nothing until the guide settles awake")
	_frames(0.2)
	check_equal(_box.line(), LINES.intro[0], "then the intro, WAKE_SECONDS after pulse 3")
	_said.clear()
	_land(0b0001)
	_bus.awakening_pulsed.emit(1, AT)
	_frames(DT)
	_said.clear()
	_bus.awakening_pulsed.emit(2, AT)
	_bus.awakening_pulsed.emit(3, AT)
	_frames(SpeechBoxScript.WAKE_SECONDS + 0.1)
	check_equal(_lines_said(), [LINES.intro[0]] as Array[String], "pulse 2's line skipped when pulse 3 comes on its frame, the intro after")


func test_any_seats_a_moves_the_one_box_on() -> void:
	_land(0b0011)
	_wake()
	check_equal(_box.line(), LINES.intro[0], "one box for both")
	_box.press(1)
	check_equal(_box.line(), LINES.intro[1], "seat 1's A: the next line")
	check(_box.wants_accept(3), "the box open: even a seat away moves it on")
	_box.press(3)
	check_equal(_box.line(), LINES.intro[2], "seat 3's A too")
	for i in LINES.intro.size() - 2:
		_box.press(0)
	check_equal(_box.line(), "", "A past the last line shuts it")
	check(_box.wants_accept(0), "beside the awake guide, A is still the box's")
	check(not _box.wants_accept(3), "but not for a seat away from it, the box shut")
	_box.press(0)
	check_equal(_box.line(), LINES.intro[0], "A beside it says the intro again")


func test_it_stays_while_any_seat_is_near_and_shuts_when_all_walk_off() -> void:
	_land(0b0011)
	_wake()
	_bus.guide_near_changed.emit(0b0010)
	check_equal(_box.line(), LINES.intro[0], "one seat walks off: it stays")
	_bus.guide_near_changed.emit(0)
	check_equal(_box.line(), "", "every seat walked off: it shuts")
	_bus.guide_near_changed.emit(0b0001)
	_frames(1.0)
	check_equal(_box.line(), "", "heard once a landing: back beside it, nothing by itself")
	check(_box.wants_accept(0), "but A says it again")


func test_the_intro_waits_for_the_first_seat_to_come_near() -> void:
	_land(0)
	_wake()
	check_equal(_box.line(), "", "nobody near: not yet")
	_bus.guide_near_changed.emit(0b1000)
	_frames(DT)
	check_equal(_box.line(), LINES.intro[0], "seat 3 comes near: the party is told")


func test_every_landing_tells_the_intro_again() -> void:
	_land(0b0001)
	_wake()
	_frames(SpeechBoxScript.LINE_SECONDS * LINES.intro.size() + 0.5)
	_bus.guide_placed.emit(-1, Vector2.ZERO, null)
	_bus.guide_near_changed.emit(0)
	_land(0b0001)
	_frames(1.0)
	check_equal(_box.line(), "", "a new landing: asleep again, nothing said")
	_wake()
	check_equal(_box.line(), LINES.intro[0], "the intro in full again after its pulse 3")


func test_a_restore_awake_tells_no_stir_and_no_ring() -> void:
	_bus.guide_placed.emit(GUIDE, AT, LINES)
	_bus.guide_near_changed.emit(0b0001)
	_bus.awakening_level.emit(3)
	_frames(DT)
	check_equal(_box.line(), LINES.intro[0], "a machine joining an awake hub: the intro, no stir line first")


func test_a_level_told_mid_intro_shuts_it() -> void:
	_land(0b0001)
	_wake()
	_bus.awakening_level.emit(3)
	check_equal(_said.back(), [GUIDE, ""], "a restore mid-intro shuts the box")
	_frames(1.0)
	check_equal(_box.line(), "", "heard already: not said again by itself")


func test_a_during_a_stir_line_shuts_it() -> void:
	_land(0b0001)
	_bus.awakening_pulsed.emit(1, AT)
	_frames(DT)
	check(_box.wants_accept(2), "a stir line open: any seat's A is the box's")
	_box.press(2)
	check_equal(_box.line(), "", "A shuts it")
	check(not _box.wants_accept(0), "asleep again for A: not the box's")


func test_another_guide_shuts_the_box_and_forgets_it_was_awake() -> void:
	_land(0b0001)
	_wake()
	_bus.guide_placed.emit(GUIDE + 1, AT, LINES)
	check_equal(_box.line(), "", "another guide: the box shut")
	_frames(1.0)
	check_equal(_box.line(), "", "and nothing said until its own level is told")
	_bus.guide_placed.emit(-1, Vector2.ZERO, null)
	check(not _box.wants_accept(0), "no guide: A is never the box's")


func test_each_line_and_the_shut_are_told_to_the_guides_look() -> void:
	_land(0b0001)
	_bus.awakening_pulsed.emit(1, AT)
	_frames(DT)
	check_equal(_said.back(), [GUIDE, LINES.stirs[0]], "the line, by its speaker")
	_bus.guide_near_changed.emit(0)
	check_equal(_said.back(), [GUIDE, ""], "the box shut")


func test_off_it_says_nothing() -> void:
	_box.enabled = false
	_land(0b0001)
	_wake()
	check_equal(_box.line(), "", "off: no intro")
	check(not _box.wants_accept(0), "and A is never its")
	check(_said.is_empty(), "nothing told")


func test_a_box_opens_and_shuts_over_three_frames_and_writes_its_words_out() -> void:
	_land(0b0001)
	_bus.awakening_pulsed.emit(1, AT)
	var bubble: Control = _box.box()
	var heights: Array[float] = []
	for i in 8:
		_box.step(SpeechBoxScript.STAGE_SECONDS, NO_MENUS, Transform2D.IDENTITY)
		heights.append(bubble.size.y)
	check(heights[0] < heights[1] and heights[1] < heights[2], "it grows a stage at a time: %s" % [heights])
	check_equal(heights[2], heights[7], "and stands at its size after %d stages" % SpeechBoxScript.STAGES)
	for h: float in heights:
		check_equal(h, roundf(h), "by whole pixels")
	check(bubble.call(&"letters") < LINES.stirs[0].length(), "its words are being written out")
	_frames(1.0)
	check_equal(bubble.call(&"letters"), LINES.stirs[0].length(), "then all of them")
	var full: float = bubble.size.y
	_box.press(0)
	var shrinking: Array[float] = []
	for i in 4:
		_box.step(SpeechBoxScript.STAGE_SECONDS, NO_MENUS, Transform2D.IDENTITY)
		shrinking.append(bubble.size.y if bubble.visible else 0.0)
	check(full > shrinking[0] and shrinking[0] > shrinking[1], "it shrinks a stage at a time: %s from %s" % [shrinking, full])
	check(not bubble.visible, "and is gone after %d stages" % SpeechBoxScript.STAGES)


func test_one_box_over_the_guide_hidden_only_when_every_view_is_covered() -> void:
	_land(0b0011)
	_bus.awakening_pulsed.emit(1, AT)
	_frames(0.5)
	var bubble: Control = _box.box()
	check(bubble.visible, "the box shows")
	check(bubble.position.y + bubble.size.y <= AT.y, "over the guide")
	check_equal(_box.get_child_count(), 1, "one box for the party")
	_box.step(DT, [true, false, false, false], Transform2D.IDENTITY)
	check(bubble.visible, "one seat's menu leaves it")
	_box.step(DT, [true, true, true, true], Transform2D.IDENTITY)
	check(not bubble.visible, "covered for everyone (the pause menu): hidden")


# --- In the panels: A's order, automation, no pause --------------------------------------------


var _hud: HudScript
var _input: InputManagerScript
var _focus: UIFocusScript


func after_each() -> void:
	for node: Node in [_hud, _focus, _input]:
		if node != null and is_instance_valid(node):
			if node.is_inside_tree():
				node.get_parent().remove_child(node)
			node.free()
	_hud = null
	_focus = null
	_input = null


## The panels scene with two seats in a room, its speech box on, on the test's bus.
func _panels() -> SpeechBoxScript:
	_input = InputManagerScript.new()
	_input.events = _bus
	_focus = UIFocusScript.new()
	_focus.input = _input
	_focus.events = _bus
	_focus._ready()
	for index in 2:
		_input.add_virtual_device(index)
	_hud = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	_hud.events = _bus
	_hud.ui_focus = _focus
	_hud.input = _input
	_hud.settings = SettingsFile.new(SAVE_PATH)
	root.add_child(_hud)
	for index in 2:
		_bus.player_joined.emit(index)
	_bus.room_entered.emit(&"hub", 0)
	var box: SpeechBoxScript = _hud.get_speech_box()
	box.enabled = true
	return box


func _a(player: int) -> void:
	_input.send_virtual(player, &"accept", 1.0)
	_input.send_virtual(player, &"accept", 0.0)
	_input.send_virtual(player, &"take", 1.0)
	_input.send_virtual(player, &"take", 0.0)
	_hud.poll()
	_focus.poll()


func _wake_in(box: SpeechBoxScript) -> void:
	_land(0b0011)
	_bus.awakening_pulsed.emit(3, AT)
	for i in ceili((SpeechBoxScript.WAKE_SECONDS + 0.1) / DT):
		box.step(DT, [false, false, false, false], Transform2D.IDENTITY)


func test_the_panels_make_it_off_under_automation() -> void:
	_panels()
	_hud.free()
	_hud = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	_hud.events = _bus
	_hud.settings = SettingsFile.new(SAVE_PATH)
	root.add_child(_hud)
	check(not _hud.get_speech_box().enabled, "a test is the main loop: off until a test turns it on")


func test_a_in_the_panels_moves_the_box_on_last_of_all() -> void:
	var box: SpeechBoxScript = _panels()
	_wake_in(box)
	check_equal(box.line(), LINES.intro[0], "the party is told")
	_a(1)
	check_equal(box.line(), LINES.intro[1], "seat 1's A: the next line")
	_a(0)
	check_equal(box.line(), LINES.intro[2], "seat 0's A too: any seat moves it on")
	check(not _hud.get_tree().paused, "nothing paused")
	var runs: Array[int] = []
	var takes: Array[int] = []
	var rooms: Array[int] = []
	_bus.run_requested.connect(func(player: int) -> void: runs.append(player))
	_bus.item_take_requested.connect(func(player: int, _item: int) -> void: takes.append(player))
	_bus.online_open_requested.connect(func(player: int) -> void: rooms.append(player))
	# The altar first.
	_bus.altar_changed.emit(0b0010)
	_a(1)
	check_equal(rooms, [1] as Array[int], "on the altar: A opens the room")
	check_equal(box.line(), LINES.intro[2], "and the box keeps its line")
	_bus.altar_changed.emit(0)
	# An item in reach first.
	_bus.item_near_changed.emit(1, 5, Vector2(40, 40), {"kind": &"card", "id": &"bolt", "name": "Bolt"})
	_hud.step_hints(DT)
	_a(1)
	check_equal(takes, [1] as Array[int], "an item in reach: A takes it")
	check_equal(box.line(), LINES.intro[2], "the box keeps its line")
	_bus.item_near_changed.emit(1, -1, Vector2.ZERO, {})
	# The lit stone first of all.
	_bus.start_stone_changed.emit(2, 2, true)
	_a(1)
	check_equal(runs, [1] as Array[int], "the lit stone: A starts the run")
	check_equal(box.line(), LINES.intro[2], "the box keeps its line")
	_bus.start_stone_changed.emit(0, 2, false)
	_a(1)
	check_equal(box.line(), LINES.intro[3], "nothing else for A: the box's next line")


func test_an_offer_lying_nowhere_comes_before_the_box() -> void:
	var box: SpeechBoxScript = _panels()
	_wake_in(box)
	var choices: Array[Dictionary] = [{"kind": ItemKinds.CARD, "id": &"fire", "count": 5, "name": "Fire", "icon": null, "description": "Hot."}]
	_bus.reward_rolled.emit(1, 3, choices, false)
	_bus.rewards_waiting_changed.emit(1, [{"offer": 3, "here": false, "lying": false, "choices": choices}] as Array[Dictionary])
	check(box.wants_accept(1), "the box would take A")
	_a(1)
	check(_hud.get_reward(1).is_open(), "an offer lying nowhere: A opens it")
	check_equal(box.line(), LINES.intro[0], "and the box keeps its line")


## The owner, 2026-12-03 (#1145): the hub's top-of-screen prompt was a developer's text and is gone;
## the Runekeeper's intro says how to start. The rule stays: A on the lit circle starts the run.
func test_no_prompt_tells_the_circle_on_screen() -> void:
	_panels()
	_bus.start_stone_changed.emit(1, 2, false)
	_bus.start_stone_changed.emit(2, 2, true)
	for node: Node in _hud.find_children("*", "Label", true, false):
		var label := node as Label
		check(not (label.visible and label.text.to_lower().contains("circle")), "no line about the circle: %s" % label.text)
	var runs: Array[int] = []
	_bus.run_requested.connect(func(player: int) -> void: runs.append(player))
	_a(0)
	check_equal(runs, [0] as Array[int], "A on the lit circle still starts the run")


## The flat look (HUD redesign H5a): an open box follows the Text size, stepping to its line's new
## size over its stages, never in one jump.
func test_an_open_box_follows_the_text_size() -> void:
	_land(0b0001)
	_bus.awakening_pulsed.emit(1, AT)
	var bubble: Control = _box.box()
	for i in 8:
		_box.step(SpeechBoxScript.STAGE_SECONDS, NO_MENUS, Transform2D.IDENTITY)
	var normal: Vector2 = bubble.size
	UiText.apply(TextSize.LARGE)
	bubble.notification(Control.NOTIFICATION_THEME_CHANGED)
	var sizes: Array[Vector2] = []
	var shown: bool = true
	for i in SpeechBoxScript.STAGES + 1:
		_box.step(SpeechBoxScript.STAGE_SECONDS, NO_MENUS, Transform2D.IDENTITY)
		sizes.append(bubble.size)
		shown = shown and bool(bubble.call(&"_words_shown"))
	UiText.apply(TextSize.NORMAL)
	bubble.notification(Control.NOTIFICATION_THEME_CHANGED)
	check(sizes[-1].y > normal.y, "taller at Large: %s to %s" % [normal, sizes[-1]])
	check(sizes[0] != sizes[-1], "stepping there, not in one jump: %s" % [sizes])
	for at in sizes.size():
		check(sizes[at].y >= normal.y and sizes[at].y <= sizes[-1].y, "each stage between the two sizes: %s" % [sizes])
	check(shown, "its words stay shown while it steps")
