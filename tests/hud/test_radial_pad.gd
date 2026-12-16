extends "res://tests/support/suite.gd"
## Tests for the radial builder with a gamepad alone (the owner, 2026-12-16: "easier to navigate
## using a controller"): the d-pad's left and right move the slot marker by the menus' stepper (a
## fresh push wraps round, a held repeat stops at the end), its up and down step the pointed card
## round the ring (a big ring of 87 cards included, where a card's wedge is a few degrees), the card
## the stick pointed at waits RELEASE_HOLD for a press after the stick is let go, A puts as RT does,
## X replaces, or picks a card up for A to drop at the marker (a move or a swap), B backs out a step
## at a time, each staff keeps its marker's slot until the run ends, and the hints say all of it in
## two rows. The builder runs alone on its own bus with made-up cards (`tests/support/fake_cards.gd`);
## a stand-in inventory here answers its requests on four 20-slot staffs.
const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const RadialScript := preload("res://hud/builder/radial_builder.gd")
const MenuStepper := preload("res://core/ui_focus/menu_stepper.gd")
const FakeCards := preload("res://tests/support/fake_cards.gd")
const ActionGlyph := preload("res://hud/widgets/action_glyph.gd")

const STEP: float = 0.0625
const SLOTS: int = 20
## The audit's big ring: a card's wedge about 4 degrees, where a pad's thumb wobbles about 5.
const BIG: int = 87

var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _spells: SpellsScript
var _radial: RadialScript
var _staff: StaffBase
## The stand-in inventory: each staff's cards by slot.
var _rows: Array = []
## Every request as [kind ("one" or "all"), staff, slot or -1, cards].
var _asked: Array = []
var _rumbles: Array = []


func before_each() -> void:
	_asked.clear()
	_rumbles.clear()
	_bus = own(EventsScript.new()) as EventsScript
	_input = own(InputManagerScript.new()) as InputManagerScript
	_input.events = _bus
	_input.vibrator = func(device: int, weak: float, strong: float, seconds: float) -> void: _rumbles.append([device, weak, strong, seconds])
	_input.add_virtual_device(0)
	_focus = own(UIFocusScript.new()) as UIFocusScript
	_focus.input = _input
	_focus.events = _bus
	_focus._ready()
	_spells = own(SpellsScript.new()) as SpellsScript
	_bus.staff_change_requested.connect(_answer_one)
	_bus.staff_cards_requested.connect(_answer_all)


## Open player 1's builder with a bag of the first `count` made-up cards and four 20-slot staffs,
## staff 2 (the one shown) holding `cards` from its first slot.
func _open(count: int, cards: Array[StringName] = []) -> void:
	_spells.registry = own(FakeCards.registry(count))
	_radial = own(RadialScript.new()) as RadialScript
	_radial.index = 0
	root.add_child(_radial)
	_radial.bind(_bus, _focus, _spells, _input)
	FakeCards.announce_bag(_bus, 0, FakeCards.ids(count))
	_staff = StaffBase.new()
	_staff.slots = SLOTS
	_rows.clear()
	var plans: Array[Dictionary] = []
	for at in 4:
		var row: Array[StringName] = []
		row.resize(SLOTS)
		row.fill(&"")
		if at == 1:
			for slot in cards.size():
				row[slot] = cards[slot]
		_rows.append(row)
		plans.append(_spells.staff_view(row, _staff))
	FakeCards.announce_staffs(_bus, 0, plans)
	check(_radial.open_builder(), "the builder opens")
	check_equal(_radial.viewed_staff(), 1, "on staff 2")
	_frame()


func _answer_one(_player: int, staff: int, slot: int, card: StringName, _body: int, _level: int = 1) -> void:
	_asked.append(["one", staff, slot, card])
	(_rows[staff] as Array[StringName])[slot] = card
	_announce(staff)


func _answer_all(_player: int, staff: int, cards: Array[StringName], _body: int, _levels: PackedInt32Array = PackedInt32Array()) -> void:
	_asked.append(["all", staff, -1, cards.duplicate()])
	var row: Array[StringName] = cards.duplicate()
	row.resize(SLOTS)
	for slot in SLOTS:
		if row[slot] == null:
			row[slot] = &""
	_rows[staff] = row
	_announce(staff)


func _announce(staff: int) -> void:
	_bus.owned_staff_changed.emit(0, staff, _spells.staff_view(_rows[staff], _staff))


func _frame() -> void:
	_focus.poll()
	_radial.step(STEP)


func _frames(count: int) -> void:
	for _at in count:
		_frame()


func _tap(action: StringName) -> void:
	_input.send_virtual(0, action, 1.0)
	_input.send_virtual(0, action, 0.0)
	_frame()


## Hold `action` down for `seconds` (a frame at a time), then let it go.
func _hold(action: StringName, seconds: float) -> void:
	_input.send_virtual(0, action, 1.0)
	_frames(ceili(seconds / STEP))
	_input.send_virtual(0, action, 0.0)
	_frame()


func _aim(direction: Vector2) -> void:
	_input.send_virtual_aim(0, direction)
	_frame()


func _ids(words: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for word in words.split(" ", false):
		out.append(&"" if word == "-" else StringName(word))
	return out


## Staff 2's first `count` cards as the stand-in inventory holds them.
func _staff_2(count: int) -> Array[StringName]:
	return (_rows[1] as Array[StringName]).slice(0, count)


func test_the_dpad_moves_the_marker_and_wraps_only_on_a_fresh_push() -> void:
	_open(10)
	check_equal(_radial.marked_slot(), 0, "an empty staff opens on its first slot")
	_tap(&"quick_right")
	check_equal(_radial.marked_slot(), 1, "right moves one slot")
	_tap(&"quick_left")
	_tap(&"quick_left")
	check_equal(_radial.marked_slot(), SLOTS - 1, "a fresh left from the first slot wraps to the last")
	_tap(&"quick_right")
	check_equal(_radial.marked_slot(), 0, "and a fresh right back to the first")
	_radial.mark_slot(SLOTS - 3)
	_hold(&"quick_right", MenuStepper.REPEAT_DELAY + MenuStepper.FAST_AFTER)
	check_equal(_radial.marked_slot(), SLOTS - 1, "held, it repeats to the last slot and stops there")
	_hold(&"quick_left", MenuStepper.REPEAT_DELAY + MenuStepper.REPEAT_EVERY * 2.5)
	check(_radial.marked_slot() <= SLOTS - 4, "held left repeats too")
	check_equal(_radial.pointed_id(), &"", "the d-pad's left and right point at no card")


func test_the_dpad_steps_the_card_round_the_ring() -> void:
	_open(BIG)
	var ring: Array[Dictionary] = _radial.ring_entries()
	check_equal(ring.size(), BIG, "%d cards on the ring" % BIG)
	_rumbles.clear()
	_tap(&"quick_down")
	check_equal(_radial.pointed_id(), ring[0]["id"], "down with nothing pointed points at the ring's first card")
	_tap(&"quick_down")
	check_equal(_radial.pointed_id(), ring[1]["id"], "down steps clockwise")
	_tap(&"quick_up")
	_tap(&"quick_up")
	check_equal(_radial.pointed_id(), ring[BIG - 1]["id"], "a fresh up past the first wraps round to the last")
	check_equal(_rumbles.size(), 4, "each step rumbles as the card is landed on")
	_tap(&"quick_up")
	_hold(&"quick_down", MenuStepper.REPEAT_DELAY + MenuStepper.FAST_AFTER)
	check_equal(_radial.pointed_id(), ring[BIG - 1]["id"], "held, it repeats to the ring's last card and stops there")
	check_equal(_radial.marked_slot(), 0, "the marker stayed")


func test_every_card_of_a_big_ring_is_one_step_from_the_last() -> void:
	_open(BIG)
	var ring: Array[Dictionary] = _radial.ring_entries()
	var seen: Dictionary = {}
	for at in BIG:
		_tap(&"quick_down")
		seen[_radial.pointed_id()] = true
		check_equal(_radial.pointed_id(), ring[at]["id"], "step %d lands on the ring's card %d" % [at + 1, at])
	check_equal(seen.size(), BIG, "every card is reached")


## The stick aims near (a wedge of a few degrees is hard to hold) and the d-pad finishes: the
## stepped card stays pointed however long the stick rests, and A puts it in.
func test_aim_near_then_step_then_a_puts_it_in() -> void:
	_open(BIG)
	var ring: Array[Dictionary] = _radial.ring_entries()
	_aim(_radial.direction_to(ring[30]["id"]))
	check_equal(_radial.pointed_id(), ring[30]["id"], "the stick lands near")
	_aim(Vector2.ZERO)
	_tap(&"quick_down")
	check_equal(_radial.pointed_id(), ring[31]["id"], "a step goes on from it")
	_frames(ceili(1.0 / STEP))
	check_equal(_radial.pointed_id(), ring[31]["id"], "a stepped card stays while the stick rests")
	_tap(&"accept")
	check_equal(_asked.size(), 1, "A asked once")
	check_equal(_staff_2(1), [ring[31]["id"]] as Array[StringName], "A put the stepped card in the marked slot")
	check_equal(_radial.marked_slot(), 1, "and moved the marker on")
	check_equal(_radial.pointed_id(), ring[31]["id"], "the card stays pointed for another put")


func test_the_first_step_starts_at_the_card_picked_last() -> void:
	_open(BIG)
	var ring: Array[Dictionary] = _radial.ring_entries()
	_aim(_radial.direction_to(ring[40]["id"]))
	_aim(Vector2.ZERO)
	_frames(ceili(RadialScript.RELEASE_HOLD / STEP) + 1)
	check_equal(_radial.pointed_id(), &"", "let go long enough, the card is let go")
	_tap(&"quick_down")
	check_equal(_radial.pointed_id(), ring[40]["id"], "the first step points at the card picked last")


## The release timing (the audit: letting go dropped the card at once, so RT had to land mid-aim).
func test_a_press_just_after_letting_go_still_puts_the_card_in() -> void:
	_open(10)
	var ring: Array[Dictionary] = _radial.ring_entries()
	_aim(_radial.direction_to(ring[2]["id"]))
	_aim(Vector2.ZERO)
	_frames(ceili(RadialScript.RELEASE_HOLD / STEP) - 2)
	check_equal(_radial.pointed_id(), ring[2]["id"], "the card waits a moment after the stick is let go")
	_tap(&"staff_2")
	check_equal(_staff_2(1), [ring[2]["id"]] as Array[StringName], "RT just after letting go put it in")
	_aim(_radial.direction_to(ring[3]["id"]))
	_aim(Vector2.ZERO)
	_frames(ceili(RadialScript.RELEASE_HOLD / STEP) + 1)
	_tap(&"accept")
	check_equal(_asked.size(), 1, "A long after letting go asks for nothing")
	check_equal(_radial.note_text(), RadialScript.POINT_NOTE, "and says to point at a card")


func test_moving_the_marker_lets_a_let_go_card_go() -> void:
	_open(10)
	var ring: Array[Dictionary] = _radial.ring_entries()
	_aim(_radial.direction_to(ring[1]["id"]))
	_aim(Vector2.ZERO)
	_tap(&"quick_right")
	check_equal(_radial.pointed_id(), &"", "the card the stick let go of goes as the marker moves")
	_tap(&"quick_down")
	_tap(&"quick_right")
	check_equal(_radial.pointed_id(), ring[1]["id"], "a stepped card stays as the marker moves")


func test_x_replaces_the_marked_card_with_the_pointed_one() -> void:
	_open(10, _ids("card_000 card_001 card_002"))
	var ring: Array[Dictionary] = _radial.ring_entries()
	_radial.mark_slot(1)
	_aim(_radial.direction_to(ring[5]["id"]))
	check_equal(_radial.hint_verbs()[RadialScript.Hint.ALTERNATE], RadialScript.REPLACE_VERB, "X says Replace")
	_tap(&"alternate")
	check_equal(_asked.size(), 1, "X asked once")
	check_equal(_staff_2(4), [&"card_000", ring[5]["id"], &"card_002", &""] as Array[StringName], "X replaced the marked card, pushing nothing on (put is PUSH)")
	check_equal(_radial.marked_slot(), 2, "and moved the marker on")


func test_x_picks_a_card_up_and_a_drops_it_swapped_at_the_marker() -> void:
	_open(10, _ids("card_000 card_001 card_002"))
	_radial.mark_slot(0)
	_frame()
	check_equal(_radial.hint_verbs()[RadialScript.Hint.ALTERNATE], RadialScript.PICK_UP_VERB, "on a card with nothing pointed X says Pick up")
	_tap(&"alternate")
	check_equal(_radial.carried_slot(), 0, "X picked the marked card up")
	check_equal(_radial.hint_verbs()[RadialScript.Hint.PUT], RadialScript.DROP_VERB, "A says Drop")
	check_equal(_radial.hint_verbs()[RadialScript.Hint.BACK], RadialScript.CANCEL_VERB, "B says Cancel")
	_tap(&"quick_down")
	check_equal(_radial.marked_slot(), RadialScript.SLOT_COLUMNS, "carrying, down moves the marker a row (no card to step)")
	check_equal(_radial.pointed_id(), &"", "and points at nothing")
	_radial.mark_slot(2)
	check_equal(_asked.size(), 0, "nothing asked while carrying")
	_tap(&"accept")
	check_equal(_staff_2(3), _ids("card_002 card_001 card_000"), "A dropped it: the two swapped")
	check_equal(_radial.carried_slot(), -1, "nothing carried")
	# A move: picked up and dropped on an empty slot.
	_radial.mark_slot(1)
	_tap(&"alternate")
	_tap(&"quick_right")
	_tap(&"quick_right")
	_tap(&"alternate")
	check_equal(_staff_2(4), _ids("card_002 - card_000 card_001"), "X dropped it on an empty slot: a move")
	# Dropped where it was picked up: nothing changes.
	var asked: int = _asked.size()
	_tap(&"alternate")
	_tap(&"accept")
	check_equal(_asked.size(), asked, "dropped where it was, nothing is asked")
	check_equal(_radial.carried_slot(), -1, "and nothing is carried")


func test_b_backs_out_a_step_at_a_time() -> void:
	_open(10, _ids("card_000 card_001"))
	_radial.mark_slot(0)
	_tap(&"alternate")
	check_equal(_radial.carried_slot(), 0, "a card carried")
	_tap(&"back")
	check(_radial.is_open() and _radial.carried_slot() == -1, "B puts a carried card back, the builder open")
	_tap(&"quick_down")
	check(_radial.pointed_id() != &"", "a stepped card")
	check_equal(_radial.hint_verbs()[RadialScript.Hint.BACK], RadialScript.LET_GO_VERB, "B says Let go")
	_tap(&"back")
	check(_radial.is_open() and _radial.pointed_id() == &"", "B lets a stepped card go, the builder open")
	_tap(&"extra")
	check(_radial.is_tree_open(), "Y opened the tree")
	check_equal(_radial.hint_verbs()[RadialScript.Hint.BACK], RadialScript.BACK_VERB, "B says Back")
	_tap(&"back")
	check(_radial.is_open() and not _radial.is_tree_open(), "B closes the tree first")
	check_equal(_radial.hint_verbs()[RadialScript.Hint.BACK], RadialScript.CLOSE_VERB, "then B says Close")
	_tap(&"back")
	check(not _radial.is_open(), "and B closes the builder")
	check_equal(_asked.size(), 0, "backing out asked for nothing")


func test_each_staff_keeps_its_marker_until_the_run_ends() -> void:
	_open(10, _ids("card_000 card_001 card_002"))
	check_equal(_radial.marked_slot(), 3, "first shown, a staff marks the slot after its last card")
	_radial.mark_slot(1)
	_tap(&"page_next")
	check_equal(_radial.marked_slot(), 0, "another staff, first shown")
	_radial.mark_slot(7)
	_tap(&"page_prev")
	check_equal(_radial.marked_slot(), 1, "back on staff 2, its marker where it was left")
	_tap(&"page_next")
	check_equal(_radial.marked_slot(), 7, "and staff 3's")
	_tap(&"back")
	check(not _radial.is_open(), "closed")
	_frame()
	check(_radial.open_builder(), "opened again")
	check_equal(_radial.marked_slot(), 7, "on the staff shown last, its marker kept")
	_tap(&"back")
	_frame()
	_bus.run_started.emit(1)
	check(_radial.open_builder(), "opened in a new run")
	check_equal(_radial.marked_slot(), 0, "the marks are forgotten: the slot after its last card")


func test_the_hints_say_how_to_move_and_what_each_button_does() -> void:
	_open(10, _ids("card_000"))
	var verbs: Array[String] = _radial.hint_verbs()
	check_equal(verbs.slice(0, 4), [RadialScript.SLOT_VERB, RadialScript.CARD_VERB, RadialScript.AIM_VERB, RadialScript.HOLD_CLEAR_VERB] as Array[String], "the first row: the moves and LT held")
	check_equal(verbs[RadialScript.Hint.PUT], RadialScript.PUT_VERB, "A puts in")
	check_equal(verbs[RadialScript.Hint.TREE], RadialScript.TREE_VERB, "Y the tree")
	check_equal(verbs[RadialScript.Hint.BACK], RadialScript.CLOSE_VERB, "B closes")
	for hint: Array in [["Hint_quick_left", &"quick_left"], ["Hint_quick_up", &"quick_up"], ["Hint_right_stick", &"right_stick"], ["Hint_accept", &"accept"], ["Hint_alternate", &"alternate"]]:
		var glyph := _radial.get_node(String(hint[0])) as ActionGlyph
		check(glyph != null and glyph.action() == hint[1], "a pad's hint shows %s" % hint[1])
	var rows: Rect2 = _radial.layout_parts()["hints"]
	check(rows.size.y > ActionGlyph.slim_height() * 1.5, "the hints make two rows")
	check(rows.end.x <= _radial.layout_parts()["quarter"].end.x, "and fit the quarter")
	_tap(&"extra")
	verbs = _radial.hint_verbs()
	check_equal(verbs[RadialScript.Hint.CARD], RadialScript.ROW_VERB, "in the tree the d-pad's up and down move a row")
	check_equal(verbs[RadialScript.Hint.AIM], RadialScript.SCROLL_VERB, "and the right stick scrolls")


## The strip's tabs carry no hand's button glyph (in the builder RT puts and LT takes out): only the
## paging glyphs beside it are buttons.
func test_the_strip_shows_no_hand_button() -> void:
	_open(10)
	for child in _radial.get_children():
		check(not String(child.name).begins_with("GlyphHand"), "no hand glyph (%s)" % child.name)
	check(_radial.get_node_or_null("GlyphPrev") != null and _radial.get_node_or_null("GlyphNext") != null, "LB and RB page the strip")
	check_equal(_radial.strip_tabs().size(), 4, "a tab a hand")


## The d-pad steps on from the card the stick still holds (the stick need not be let go first); the
## stick landing on another card takes over again.
func test_a_step_wins_over_the_card_the_stick_still_holds() -> void:
	_open(BIG)
	var ring: Array[Dictionary] = _radial.ring_entries()
	_aim(_radial.direction_to(ring[30]["id"]))
	_tap(&"quick_down")
	check_equal(_radial.pointed_id(), ring[31]["id"], "the step went on while the stick holds the card before")
	_frames(4)
	check_equal(_radial.pointed_id(), ring[31]["id"], "and stays while the stick stays")
	_aim(_radial.direction_to(ring[60]["id"]))
	check_equal(_radial.pointed_id(), ring[60]["id"], "the stick on another card takes over")


## LT while carrying puts the card back first (the slots no longer show the drop's swap), then acts.
func test_lt_while_carrying_puts_the_card_back() -> void:
	_open(10, _ids("card_000 card_001"))
	_radial.mark_slot(0)
	_tap(&"alternate")
	_radial.mark_slot(5)
	_frame()
	check(_radial.slot_groups().size() > 0 and _radial.carried_slot() == 0, "carrying to an empty slot")
	_tap(&"staff_4")
	check_equal(_radial.carried_slot(), -1, "LT put the carried card back")
	check_equal(_radial.hint_verbs()[RadialScript.Hint.PUT], RadialScript.PUT_VERB, "A puts again")
	check_equal(_staff_2(2), _ids("card_000 -"), "then did its own work (on an empty slot past the cards: an undo), nothing swapped")
