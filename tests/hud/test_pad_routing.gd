extends "res://tests/support/suite.gd"
## How the HUD routes a seat's buttons between the prompts, the panels and the menus, so the pad always
## does what the screen says (hud/panels/panels.gd, `take_owner`; the owner, 2026-12-16: "make them
## easier to navigate using a controller"). One regression test for each hole the audit of 2026-12-16
## found: A in play is the pickup key (`take`) alone, never Space's `accept` (a cast); what A does where
## nothing in the world shows it has a prompt; two A prompts never disagree; A mashed through a boss's
## intro as it leaves takes nothing; Select closes the seat's own menu as Start does; another seat's
## Start over the pause menu is told whose it is.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const BossJoinPromptsScript := preload("res://hud/panels/boss_join_prompts.gd")
const NotePlacesScript := preload("res://hud/panels/note_places.gd")
const IntroBoss := preload("res://tests/support/intro_boss.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const DT: float = 1.0 / 60.0
const ITEM: int = 9
const ITEM_VIEW: Dictionary = {"kind": &"heal", "id": &"", "count": 30, "name": "Heal 30", "icon": null}

var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _hud: HudScript
## Every command the panels sent, by name: [seat, ...].
var _sent: Dictionary = {}
## Where the seats' wizards are drawn (`SeatSpots`, published on the HUD's viewport as Feel does), and
## what was published there before.
var _spots: SeatSpots
var _spots_before: SeatSpots


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_input = own(InputManagerScript.new()) as InputManagerScript
	_input.events = _bus
	_focus = own(UIFocusScript.new()) as UIFocusScript
	_focus.input = _input
	_focus.events = _bus
	_focus._ready()
	for seat in 2:
		_input.add_virtual_device(seat)
	_hud = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	_hud.events = _bus
	_hud.ui_focus = _focus
	_hud.input = _input
	_hud.settings = SettingsFile.new("user://test_pad_routing_save.cfg")
	root.add_child(_hud)
	own(_hud)
	for seat in 2:
		_bus.player_joined.emit(seat)
	_bus.room_entered.emit(&"test_room", 0)
	_spots_before = SeatSpots.on(_hud.get_viewport())
	_spots = SeatSpots.new()
	_spots.set_spot(0, Vector2(400, 400))
	_spots.set_spot(1, Vector2(800, 380))
	SeatSpots.publish(_hud.get_viewport(), _spots)
	_sent.clear()
	_bus.online_open_requested.connect(func(seat: int) -> void: _note(&"online", seat))
	_bus.item_take_requested.connect(func(seat: int, _item: int) -> void: _note(&"take", seat))
	_bus.boss_join_requested.connect(func(seat: int) -> void: _note(&"join", seat))
	_bus.run_requested.connect(func(seat: int) -> void: _note(&"run", seat))


func after_each() -> void:
	var viewport: Viewport = root.get_viewport() if root.get_viewport() != null else root
	SeatSpots.withdraw(viewport, _spots)
	if _spots_before != null:
		SeatSpots.publish(viewport, _spots_before)


func _note(what: StringName, seat: int) -> void:
	var seats: Array = _sent.get(what, [])
	seats.append(seat)
	_sent[what] = seats


func _tap(seat: int, action: StringName) -> void:
	_input.send_virtual(seat, action, 1.0)
	_input.send_virtual(seat, action, 0.0)


## A frame of the HUD as `_process` runs it: the poll, then the prompts.
func _frame() -> void:
	_hud.poll(DT)
	_hud.step_hints(DT)


## An offer of seat `seat`'s rolled while it was away: it lies nowhere.
func _away_offer(seat: int) -> void:
	var choices: Array[Dictionary] = [{"kind": &"coin", "id": &"coin", "count": 5, "name": "5 coins", "icon": null}]
	_bus.rewards_waiting_changed.emit(seat, [{"offer": 3, "here": false, "lying": false, "choices": choices}] as Array[Dictionary])


## Regression: Space is `staff_1` and `accept` on the keyboard, so a cast opened the online room at the
## altar and an offer rolled while away. A in play is the pickup key alone.
func test_a_cast_opens_nothing_and_the_pickup_key_does() -> void:
	_bus.altar_changed.emit(0b01)
	_away_offer(1)
	_frame()
	_tap(0, &"accept")
	_tap(1, &"accept")
	_frame()
	check(not _sent.has(&"online"), "accept alone at the altar opens no room")
	check(not _hud.get_reward(1).is_open(), "nor an offer lying nowhere")
	_tap(0, &"take")
	_tap(1, &"take")
	_frame()
	check_equal(_sent.get(&"online", []), [0], "the pickup key at the altar opens the room")
	check(_hud.get_reward(1).is_open(), "and the offer lying nowhere")


## Regression: A opened an offer rolled while away and the online room with nothing on screen saying
## so. A prompt says it, in the seat's own A glyph.
func test_a_lying_nowhere_has_its_prompt() -> void:
	_bus.altar_changed.emit(0b01)
	_away_offer(1)
	for i in 20:
		_frame()
	var prompts: BossJoinPromptsScript = _hud.get_boss_join_prompts()
	check_equal(_hud.take_owner(0), HudScript.Take.ALTAR, "seat 0's A is the altar's")
	check_equal(prompts.showing(0), BossJoinPromptsScript.NOTE, "and its prompt says so")
	check_equal(prompts.prompt_of(0).row().words(), "%s %s" % [HudScript.ALTAR_VERB, HudScript.ALTAR_NAME], "in words")
	check_equal(_hud.take_owner(1), HudScript.Take.AWAY, "seat 1's A opens its offer")
	check_equal(prompts.prompt_of(1).row().words(), "%s %s" % [HudScript.AWAY_VERB, HudScript.AWAY_NAME], "in words")
	_bus.item_near_changed.emit(1, ITEM, Vector2(40, 40), ITEM_VIEW)
	for i in 20:
		_frame()
	check_equal(_hud.take_owner(1), HudScript.Take.ITEM, "an item in reach comes first")
	check(not prompts.prompt_of(1).visible, "and the note goes: one prompt for one A")


## The owner, 2026-12-17 ("Over the wizard"): each seat's note stands over its own wizard where Feel
## says it is drawn (`SeatSpots` on the viewport), and follows it; two seats' notes each over their own.
func test_each_seat_s_note_follows_its_own_wizard() -> void:
	var spots: SeatSpots = _spots
	var layer: Transform2D = _hud.transform.affine_inverse()
	var prompts: BossJoinPromptsScript = _hud.get_boss_join_prompts()
	_bus.altar_changed.emit(0b01)
	_away_offer(1)
	for step in 3:
		var walk := Vector2(30.0 * step, -10.0 * step)
		spots.set_spot(0, Vector2(400, 400) + walk)
		spots.set_spot(1, Vector2(800, 380) - walk)
		for i in 20:
			_frame()
		for seat in 2:
			var hint: Control = prompts.prompt_of(seat)
			var foot: Vector2 = hint.position + Vector2(hint.size.x * 0.5, hint.size.y)
			var want: Vector2 = layer * spots.at[seat]
			check(hint.visible and absf(foot.x - want.x) <= 1.0 and foot.y < want.y and foot.y >= want.y - NotePlacesScript.GAP - 1.0, "seat %d's note over its wizard at step %d (%s, wizard %s)" % [seat, step, foot, want])


## Regression (2026-12-24): a bottom panel's prompts were put under it too, off the screen: P3 and P4
## never saw the boss's invitation. Each seat's stands by its own panel, on the screen, never over it.
func test_every_seat_s_invitation_is_on_screen_by_its_panel() -> void:
	_four_play()
	for seat in 4:
		_bus.boss_join_offered.emit(seat, 7, 10.0)
	for i in 30:
		_frame()
	for seat in 4:
		var hint: Control = _hud.get_boss_join_prompts().prompt_of(seat)
		check(hint.visible, "P%d's invitation shows" % (seat + 1))
		_check_by_panel(seat, hint)


## A note with no room by its wizard stands by the seat's panel, through the real HUD's scale.
func test_a_note_with_no_room_by_its_wizard_stands_by_its_panel() -> void:
	_four_play()
	for seat in 4:
		_spots.clear()
		_spots.set_spot(seat, Vector2(640, 400), 2.0)
		# Another's face so near the picture that it fills all round the wizard, but not the corners.
		_spots.set_spot((seat + 1) % 4, Vector2(640, 360) - Vector2(0.0, (SeatSpots.OVER_FEET + SeatSpots.FACE.get_center().y) * 14.0), 14.0)
		_away_offer(seat)
		for i in 60:
			_frame()
		var hint: Control = _hud.get_boss_join_prompts().prompt_of(seat)
		check(hint.visible and hint.modulate.a >= 1.0, "P%d's note shows" % (seat + 1))
		_check_by_panel(seat, hint)
		check(not (_hud.transform * hint.get_rect()).intersects(SeatSpots.face_under(_spots.at[(seat + 1) % 4], 14.0)), "off the other's face")
		_bus.rewards_waiting_changed.emit(seat, [] as Array[Dictionary])
		for i in 30:
			_frame()


func _four_play() -> void:
	for seat in [2, 3] as Array[int]:
		_input.add_virtual_device(seat)
		_bus.player_joined.emit(seat)
	for i in 30:
		_frame()


## Seat `seat`'s prompt `hint` is on the screen, beside its panel and not over it.
func _check_by_panel(seat: int, hint: Control) -> void:
	var box: Rect2 = _hud.transform * hint.get_rect()
	var screen := Rect2(Vector2.ZERO, _hud.get_viewport().get_visible_rect().size)
	check(screen.encloses(box), "P%d's is on the screen (%s of %s)" % [seat + 1, box, screen.size])
	var panel: Rect2 = _hud.transform * _hud.get_panel(seat).get_rect()
	check(panel.has_area() and not box.intersects(panel), "P%d's is off its panel (%s, %s)" % [seat + 1, box, panel])


## Regression: an item hint showed "Take" while A joined the boss (or started the run at the lit stone),
## so two prompts named one A and the item's lied.
func test_the_item_hint_hides_while_another_a_comes_first() -> void:
	_bus.item_near_changed.emit(0, ITEM, Vector2(40, 40), ITEM_VIEW)
	_frame()
	check(_hud.get_item_hints().hint_of(0).visible, "the item's hint shows")
	_bus.boss_join_offered.emit(0, 7, 10.0)
	_frame()
	_frame()
	check(not _hud.get_item_hints().hint_of(0).visible, "the invitation wants A: the item's hint hides")
	_tap(0, &"take")
	_frame()
	check_equal(_sent.get(&"join", []), [0], "A joins the boss")
	check(not _sent.has(&"take"), "and takes no item")
	_bus.boss_join_offered.emit(0, -1, 0.0)
	_bus.start_stone_changed.emit(1, 1, true)
	_frame()
	_frame()
	check(not _hud.get_item_hints().hint_of(0).visible, "the lit stone wants A: still hidden")
	_bus.start_stone_changed.emit(1, 1, false)
	_frame()
	check(_hud.get_item_hints().hint_of(0).visible, "nothing before it: the hint is back")


## Regression: a boss's intro is not `is_open` while it leaves (CLOSE_TIME), so an A mashed through it
## took the item underfoot or opened a reward as it went.
func test_a_mashed_through_the_intro_s_leaving_does_nothing() -> void:
	_bus.item_near_changed.emit(0, ITEM, Vector2(40, 40), ITEM_VIEW)
	_bus.boss_intro_opened.emit(7, IntroBoss.NAME, IntroBoss.LORE, IntroBoss.intro(), 0, true)
	_bus.boss_intro_closed.emit(7)
	check(_hud.get_boss_intro().is_showing() and not _hud.get_boss_intro().is_open(), "leaving, still drawn")
	_tap(0, &"take")
	_tap(0, &"accept")
	_tap(0, &"back")
	_frame()
	check(not _sent.has(&"take"), "A as it leaves takes nothing")
	check(not _hud.get_radial(0).is_open(), "B opens no builder")
	for i in 60:
		_hud.get_boss_intro().step(DT)
	check(not _hud.get_boss_intro().is_showing(), "gone")
	_frame()
	_tap(0, &"take")
	_frame()
	check_equal(_sent.get(&"take", []), [0], "then A takes it again")


## Regression (the orchestrator's call, to be confirmed by the owner): Select closed only its own Select
## menu and was ignored in every other; it closes the seat's own menu, as Start does, and opens nothing.
func test_select_closes_the_seat_s_own_menu() -> void:
	_tap(0, &"back")
	_frame()
	_focus.poll()
	check(_hud.get_radial(0).is_open(), "B opens the builder")
	_tap(0, &"inventory")
	_frame()
	_focus.poll()
	check(not _hud.get_radial(0).is_open(), "Select closes it")
	check(not _hud.get_equipment(0).is_open(), "and opens no Select menu on the same press")
	_frame()
	_tap(0, &"inventory")
	_frame()
	_focus.poll()
	check(_hud.get_equipment(0).is_open(), "the next Select opens it")


## Regression: another seat's Start while one works the pause menu did nothing at all; it is told
## whose the menu is, a moment, and the menu stays the owner's.
func test_another_seat_s_start_is_told_whose_the_menu_is() -> void:
	_tap(0, &"pause")
	_frame()
	check(_hud.get_pause_menu().is_open(), "P1 opens the pause menu")
	_tap(1, &"pause")
	_frame()
	check(_hud.get_pause_menu().is_open() and _hud.get_pause_menu().owner_player == 0, "still P1's")
	check_equal(_hud.get_pad_line().note_text(), HudScript.PadLineScript.OWNER_TEXT % 1, "P2 is told")
	check(_hud.get_pad_line().visible, "over the menu")
	for i in ceili(HudScript.PadLineScript.NOTE_SECONDS / DT) + 2:
		_hud.get_pad_line().step(DT)
	check_equal(_hud.get_pad_line().note_text(), "", "then the note goes")
	check(not _hud.get_pad_line().visible, "and the line with it")


## Select opens the Equipment panel and Select closes it (the owner's B3, 2026-12-21: one panel, no
## tabs).
func test_select_opens_and_closes_the_equipment_panel() -> void:
	_tap(0, &"inventory")
	_frame()
	_focus.poll()
	check(_hud.get_equipment(0).is_open(), "the first Select opens the Equipment panel")
	_tap(0, &"inventory")
	_frame()
	_focus.poll()
	_hud.get_equipment(0).step(1.0 / 60.0)
	check(not _hud.get_equipment(0).is_open(), "the next closes it")
