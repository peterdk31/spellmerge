extends "res://tests/support/suite.gd"
## Tests for the radial builder in hud/builder (owner, 2026-10-26): opened with B when the pause
## menu's Settings page picked it, the right stick picks a card on the ring (with a rumble), RT
## puts it in the marked slot (pushing the rest right, or replacing), LT takes a card out (an
## undo past the last card; held, it clears the staff), LB and RB switch staffs, the left stick
## moves the marker, the numbers show the mana
## share and what RT would change, and one layout for every quarter (bars, card info, the corner
## panel hidden while it is open). The wizards are real (the real registry and spell
## runtime, the 20-slot dev staff), so every request is answered as in the game.
const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const RadialScript := preload("res://hud/builder/radial_builder.gd")
const TreeViewScript := preload("res://hud/builder/tree_view.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const MenuStepper := preload("res://core/ui_focus/menu_stepper.gd")
## Loaded when needed, not preloaded: this scene is also the "Hud" autoload.
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
## A save no test writes, so a Hud never reads the real settings (`user://settings.cfg`).
const NO_SAVE: String = "user://test_no_save.cfg"

const STEP: float = 0.0625
const START: Array = [[&"dash"], [&"fire", &"bolt"], [], []]

var _registry: RegistryScript
var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _mgr: ManagerScript
var _spells: SpellsScript
var _hud: HudScript
## The world the wizards live in (its services are the ones below).
var _world: WizardFixture
var _players: Array[Actor] = []
## Every rumble as [device, weak, strong, seconds].
var _rumbles: Array = []
## Every staff_cards_requested as [player, staff, cards].
var _whole: Array = []
## Every staff_change_requested as [player, staff, slot, id].
var _single: Array = []


func before_each() -> void:
	# The wizard fixture's world: the real registry and spell runtime, its own bus and input.
	_world = WizardFixture.new(root)
	_registry = own(_world.registry) as RegistryScript
	_bus = own(_world.bus) as EventsScript
	_input = own(_world.input) as InputManagerScript
	_input.vibrator = func(device: int, weak: float, strong: float, seconds: float) -> void: _rumbles.append([device, weak, strong, seconds])
	_focus = own(UIFocusScript.new()) as UIFocusScript
	_focus.input = _input
	_focus.events = _bus
	_focus._ready()
	_mgr = own(_world.projectiles) as ManagerScript
	_spells = own(_world.spells) as SpellsScript
	own(_world.combat)
	own(_world.table)
	own(_world.frames)
	_players.clear()
	_rumbles.clear()
	_whole.clear()
	_single.clear()
	_bus.staff_cards_requested.connect(func(player: int, staff: int, cards: Array[StringName], _body: int, _levels: PackedInt32Array = PackedInt32Array()) -> void: _whole.append([player, staff, cards.duplicate()]))
	_bus.staff_change_requested.connect(func(player: int, staff: int, slot: int, id: StringName, _body: int, _level: int = 1) -> void: _single.append([player, staff, slot, id]))
	_hud = own((load(HUD_SCENE_PATH) as PackedScene).instantiate()) as HudScript
	_hud.events = _bus
	_hud.settings = SettingsFile.new(NO_SAVE)
	_hud.ui_focus = _focus
	_hud.input = _input
	_hud.spells = _spells
	root.add_child(_hud)
	# The pause menu's Settings page picked every card on the ring, push.
	_hud.call("_on_builder_options_changed", 0, true)


## `count` players with a virtual device and a wizard (the start cards on the dev staff), in a room.
func _start(count: int) -> void:
	for index in count:
		_input.add_virtual_device(index)
		# A real wizard actor (actors G7), seated as flow seats it and in the tree.
		var player := own(_world.wizard(index, Vector2.ZERO, START, _registry.get_resource(&"wizard", &"dev") as StaffBase)) as Actor
		_players.append(player)
		_bus.player_joined.emit(index)
	_bus.room_entered.emit(&"test_room", 0)


func _tap(player: int, action: StringName) -> void:
	_input.send_virtual(player, action, 1.0)
	_input.send_virtual(player, action, 0.0)


func _frame() -> void:
	_hud.poll()
	_focus.poll()
	for player in 4:
		_radial(player).step(STEP)
	for player in _players:
		_world.step_one(player)


func _radial(player: int) -> RadialScript:
	return _hud.get_radial(player)


func _open(player: int) -> RadialScript:
	_tap(player, &"back")
	_frame()
	return _radial(player)


## Point `player`'s right stick at card `id` and keep holding it there (letting go lets the card go).
func _point(player: int, id: StringName) -> void:
	var direction: Vector2 = _radial(player).direction_to(id)
	check(direction != Vector2.ZERO, "%s is on the ring" % id)
	_input.send_virtual_aim(player, direction)
	_frame()


## Let go of `player`'s right stick, and wait while the card it pointed at waits for a press.
func _let_go(player: int) -> void:
	_input.send_virtual_aim(player, Vector2.ZERO)
	for _i in ceili(RadialScript.RELEASE_HOLD / STEP) + 1:
		_frame()


func _ids(words: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for word in words.split(" ", false):
		out.append(&"" if word == "-" else StringName(word))
	return out


func test_b_opens_the_radial_on_staff_2_after_its_last_card() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	check(radial.is_open(), "B opens the radial builder")
	check_equal(radial.viewed_staff(), 1, "staff 2 (the fire bolt)")
	check_equal(radial.marked_slot(), 2, "the marker sits after the last card")
	check(_input.is_captured(0), "the wizard stands still while building")


func test_the_ring_holds_every_card_once_grouped_by_kind() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	var entries: Array[Dictionary] = radial.ring_entries()
	check_equal(entries.size(), _players[0].inventory.stacks_in(&"cards").size(), "every card of the bag")
	var last: int = 0
	for entry in entries:
		var order: int = RadialScript.KINDS.find(entry["kind"])
		check(order >= last, "%s is in kind order" % entry["id"])
		last = order
		check_equal(int(entry["count"]), _players[0].inventory.count_of(&"cards", entry["id"]), "%s: its copies" % entry["id"])
		check_equal(radial.direction_to(entry["id"]).is_zero_approx(), false, "%s can be pointed at" % entry["id"])


## Every real card in the registry, found by the registry's own scan (so a new card folder is
## checked with no list to edit): on the ring, picked exactly by the stick, with its name, kind
## and at least one line of numbers in the hub.
func test_every_real_card_can_be_picked_and_shows_its_numbers() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	var cards: Array[StringName] = []
	for id: StringName in _registry.get_ids(&"spells"):
		if _registry.get_resource(&"spells", id) is SpellComponent:
			cards.append(id)
	check(cards.size() >= 20, "the registry found the cards (%d)" % cards.size())
	check_equal(radial.ring_entries().size(), cards.size(), "each real card has one place on the ring")
	for id in cards:
		_input.send_virtual_aim(0, radial.direction_to(id))
		_frame()
		check_equal(radial.pointed_id(), id, "the stick picks %s" % id)
		var lines: PackedStringArray = radial.hub_lines()
		check_equal(lines[0], _spells.component_name(id), "%s: its name in the hub" % id)
		check_equal(lines[1], String(RadialScript.KIND_WORDS.get(_spells.component_kind(id), "")), "%s: its kind" % id)
		check(lines.size() > 2, "%s: at least one line of its numbers" % id)
	check_equal(_rumbles.size(), cards.size(), "one rumble per card landed on")


func test_the_right_stick_picks_a_card_with_a_rumble() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	_point(0, &"atom")
	check_equal(radial.pointed_id(), &"atom", "the stick picked the atom")
	check_equal(_rumbles.size(), 1, "landing on it rumbles once")
	check_equal(int(_rumbles[0][0]), InputManagerScript.virtual_device_id(0), "the player's own pad")
	check_equal(radial.hub_lines()[0], "Atom", "the hub shows its name")
	check_equal(radial.hub_lines()[1], "Carrier", "and its kind")
	check(radial.hub_lines().size() > 2 and radial.hub_lines()[2].begins_with("Dmg"), "and its numbers")
	_input.send_virtual_aim(0, radial.direction_to(&"atom"))
	_frame()
	check_equal(_rumbles.size(), 1, "staying on the same card does not rumble again")


## Hysteresis: a wobble just past the border between two cards keeps the card pointed (no
## flicker, no second rumble); the neighbour's middle picks the neighbour, and it holds the same way.
func test_a_wobble_past_the_border_keeps_the_card() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	var entries: Array[Dictionary] = radial.ring_entries()
	var first: StringName = entries[0]["id"]
	var second: StringName = entries[1]["id"]
	check_equal(entries[1]["kind"], entries[0]["kind"], "two neighbours of one kind, no gap between")
	var a: float = radial.direction_to(first).angle()
	var b: float = radial.direction_to(second).angle()
	var border: float = a + angle_difference(a, b) * 0.5
	var nudge: float = signf(angle_difference(a, b)) * 0.02
	_point(0, first)
	_input.send_virtual_aim(0, Vector2.from_angle(border + nudge))
	_frame()
	check_equal(radial.pointed_id(), first, "a wobble just past the border keeps %s" % first)
	check_equal(_rumbles.size(), 1, "and does not rumble again")
	_point(0, second)
	check_equal(radial.pointed_id(), second, "the neighbour's middle picks %s" % second)
	_input.send_virtual_aim(0, Vector2.from_angle(border - nudge))
	_frame()
	check_equal(radial.pointed_id(), second, "and it holds the same way back")


func test_letting_go_of_the_stick_lets_the_card_go_and_shows_the_staff() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	_point(0, &"atom")
	check_equal(radial.pointed_id(), &"atom", "pointed while held")
	_input.send_virtual_aim(0, Vector2.ZERO)
	_frame()
	check_equal(radial.pointed_id(), &"atom", "just let go, the card waits a moment for a press")
	for _i in ceili(RadialScript.RELEASE_HOLD / STEP):
		_frame()
	check_equal(radial.pointed_id(), &"", "then letting go picks nothing")
	check_equal(radial.hub_lines()[0], "Staff 2", "the hub shows the staff's numbers again")
	var asked: int = _single.size() + _whole.size()
	_tap(0, &"staff_2")
	_frame()
	check_equal(_single.size() + _whole.size(), asked, "RT with nothing picked asks for nothing")


func test_rt_puts_the_card_in_and_moves_the_marker_on() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	_point(0, &"atom")
	_tap(0, &"staff_2")
	_frame()
	check_equal(_single, [[0, 1, 2, &"atom"]], "an empty slot takes the card")
	check_equal(radial.cards_of(1).slice(0, 3), _ids("fire bolt atom"), "the player answered")
	check_equal(radial.marked_slot(), 3, "the marker moved on")
	check(_rumbles.size() >= 2, "putting a card in rumbles")
	_tap(0, &"staff_2")
	_frame()
	check_equal(radial.cards_of(1).slice(0, 4), _ids("fire bolt atom atom"), "a held stick keeps the card picked for the next slot")


func test_rt_on_a_card_pushes_the_rest_right_or_replaces_it() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	radial.mark_slot(1)
	_point(0, &"frost")
	_tap(0, &"staff_2")
	_frame()
	check_equal(_whole.size(), 1, "a push is one whole-staff request")
	check_equal(radial.cards_of(1).slice(0, 4), _ids("fire frost bolt -"), "the bolt moved one slot right")
	radial.put = RadialScript.Put.REPLACE
	radial.mark_slot(0)
	_point(0, &"void")
	_tap(0, &"staff_2")
	_frame()
	check_equal(radial.cards_of(1).slice(0, 3), _ids("void frost bolt"), "with replace, the card is swapped out")


func test_a_full_staff_refuses_a_push() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	var full: Array[StringName] = []
	for _slot in _players[0].caster.slot_count():
		full.append(&"bolt")
	_bus.staff_cards_requested.emit(0, 1, full, _world.body_key(0), PackedInt32Array())
	radial.mark_slot(0)
	_point(0, &"fire")
	var asked: int = _whole.size()
	_tap(0, &"staff_2")
	_frame()
	check_equal(_whole.size(), asked, "nothing is asked")
	check_equal(radial.note_text(), RadialScript.FULL_NOTE, "the note says why")


func test_lt_takes_a_card_out_and_closes_the_gap() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	radial.mark_slot(0)
	check_equal(radial.lt_action(), RadialScript.LT_TAKE, "LT takes the fire out")
	_tap(0, &"staff_4")
	_frame()
	check_equal(radial.cards_of(1).slice(0, 2), _ids("bolt -"), "the bolt closed the gap")
	check_equal(radial.marked_slot(), 0, "the marker stays")


func test_lt_past_the_last_card_is_an_undo() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	_point(0, &"atom")
	_tap(0, &"staff_2")
	_frame()
	_point(0, &"plus_two")
	_tap(0, &"staff_2")
	_frame()
	check_equal(radial.marked_slot(), 4, "after two picks the marker is past them")
	check_equal(radial.lt_action(), RadialScript.LT_UNDO, "LT is an undo there")
	check_equal(radial.hint_verbs()[RadialScript.Hint.TAKE], RadialScript.UNDO_VERB, "and the hint says so")
	_tap(0, &"staff_4")
	_frame()
	check_equal(radial.cards_of(1).slice(0, 4), _ids("fire bolt atom -"), "the last card came out")
	check_equal(radial.marked_slot(), 3, "the marker stepped back to it")
	_tap(0, &"staff_4")
	_frame()
	_tap(0, &"staff_4")
	_frame()
	_tap(0, &"staff_4")
	_frame()
	check(radial.cards_of(1).all(func(id: StringName) -> bool: return id == &""), "undo all the way empties the staff")
	check_equal(radial.lt_action(), &"", "and then LT has nothing to do")


func test_holding_lt_clears_the_staff_once() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	radial.mark_slot(0)
	_input.send_virtual(0, &"staff_4", 1.0)
	_frame()
	check_equal(radial.cards_of(1).slice(0, 2), _ids("bolt -"), "the press takes the marked card out at once")
	for _i in ceili(RadialScript.CLEAR_HOLD / STEP) + 1:
		_frame()
	check(radial.cards_of(1).all(func(id: StringName) -> bool: return id == &""), "held long enough, the rest is cleared")
	check_equal(radial.marked_slot(), 0, "the marker goes back to the start")
	var asked: int = _whole.size()
	for _i in 20:
		_frame()
	check_equal(_whole.size(), asked, "one clear per hold")
	_input.send_virtual(0, &"staff_4", 0.0)
	_frame()


func test_y_no_longer_clears() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	_input.send_virtual(0, &"extra", 1.0)
	for _i in ceili(RadialScript.CLEAR_HOLD / STEP) + 2:
		_frame()
	_input.send_virtual(0, &"extra", 0.0)
	_frame()
	check_equal(radial.cards_of(1).slice(0, 2), _ids("fire bolt"), "holding Y leaves the staff")


func test_a_quick_lt_tap_takes_one_card_and_never_clears() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	radial.mark_slot(0)
	_tap(0, &"staff_4")
	for _i in ceili(RadialScript.CLEAR_HOLD / STEP) + 2:
		_frame()
	check_equal(radial.cards_of(1).slice(0, 2), _ids("bolt -"), "only the marked card came out")


func test_lb_rb_switch_staffs_and_the_left_stick_moves_the_marker() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	_tap(0, &"page_prev")
	_frame()
	check_equal(radial.viewed_staff(), 0, "LB shows staff 1")
	check_equal(radial.marked_slot(), 1, "after its dash")
	_tap(0, &"page_next")
	_frame()
	_tap(0, &"page_next")
	_frame()
	check_equal(radial.viewed_staff(), 2, "RB twice shows staff 3")
	check_equal(radial.marked_slot(), 0, "an empty staff starts at its first slot")
	_input.send_virtual(0, &"move_right", 1.0)
	_frame()
	check_equal(radial.marked_slot(), 1, "right moves one slot at once")
	for _i in ceili((MenuStepper.REPEAT_DELAY + MenuStepper.REPEAT_EVERY) / STEP) + 1:
		_frame()
	check(radial.marked_slot() >= 3, "held, it repeats")
	_input.send_virtual(0, &"move_right", 0.0)
	_frame()
	check(not _players[0].caster.has_staff(2), "the move keys never walked or cast anything")


## A hand that holds no staff (items I2) is passed by LB and RB, and its tab is never shown; a
## builder opened on it shows the next staff held.
func test_lb_rb_pass_an_empty_hand() -> void:
	_input.add_virtual_device(0)
	var dev: StaffBase = _registry.get_resource(&"wizard", &"dev") as StaffBase
	var hands: Array[StaffBase] = [dev, null, dev, null]
	var player := own(_world.wizard(0, Vector2.ZERO, START, null, true, hands)) as Actor
	_players.append(player)
	_bus.player_joined.emit(0)
	_bus.room_entered.emit(&"test_room", 0)
	var radial: RadialScript = _open(0)
	check(not radial.holds_staff(1) and not radial.holds_staff(3), "RT and LT hold no staff")
	check(radial.holds_staff(0) and radial.holds_staff(2), "RB and LB do")
	check(radial.holds_staff(radial.viewed_staff()), "it opens on a staff held, got %d" % radial.viewed_staff())
	var seen: Array[int] = []
	for i in 4:
		_tap(0, &"page_next")
		_frame()
		seen.append(radial.viewed_staff())
	check_equal(seen, [2, 0, 2, 0] if seen[0] == 2 else [0, 2, 0, 2], "RB steps between the held staffs only")
	_tap(0, &"page_prev")
	_frame()
	check(radial.holds_staff(radial.viewed_staff()), "LB too")


## The strip of staffs (items I3): the hands first, then the staffs in the bag; RB pages on to a
## staff in the bag, and RT builds it by its number, which leaves the hands' staffs as they were.
func test_the_strip_reaches_a_staff_in_the_bag_and_builds_it_by_number() -> void:
	_start(1)
	var inventory: Inventory = _players[0].inventory
	var curl: StaffBase = _registry.get_resource(&"wizard", &"curl") as StaffBase
	check(inventory.add(ItemStack.of_staff(curl)), "a staff into the bag")
	var number: int = inventory.numbers()[inventory.numbers().size() - 1]
	var radial: RadialScript = _open(0)
	check_equal(radial.strip(), PackedInt32Array([0, 1, 2, 3, number]), "the hands' staffs, then the bag's")
	var tabs: Array[Dictionary] = radial.strip_tabs()
	check_equal([tabs[4]["staff"], tabs[4]["hand"]], [number, RadialScript.NONE], "its tab is after the hands', on no hand")
	check_equal(radial.viewed_staff(), 1, "it opens on RT's staff")
	for _i in 3:
		_tap(0, &"page_next")
		_frame()
	check_equal(radial.viewed_staff(), number, "RB pages on to it past LB and LT")
	tabs = radial.strip_tabs()
	check(tabs[4]["rect"].position.x >= 0.0, "the strip scrolled its tab into view")
	var before: Array[StringName] = _players[0].caster.cards_of(0)
	_point(0, &"atom")
	_tap(0, &"staff_2")
	_frame()
	check_equal(_single.back(), [0, number, 0, &"atom"], "the request names the staff's number")
	check_equal(radial.cards_of(number)[0], &"atom", "the player answered for it")
	check_equal(_players[0].caster.cards_of(0), before, "and no staff on a hand changed")
	_let_go(0)
	check_equal(radial.hub_lines()[0], curl.display_name, "the hub names a staff in the bag by its staff")
	_tap(0, &"page_next")
	_frame()
	check_equal(radial.viewed_staff(), 0, "RB wraps round to the first hand")
	check_equal(radial.hub_lines()[0], "Staff 1", "a hand's staff by its hand")
	# Regression (review): the staff shown goes, and another is shown from its first slot.
	_show_bag_staff(radial, number)
	inventory.take(&"staffs", &"curl")
	_frame()
	check(radial.holds_staff(radial.viewed_staff()), "the builder shows a staff still owned")
	check_equal(radial.strip(), PackedInt32Array([0, 1, 2, 3]), "and the strip lost its tab")


## Page `radial` on to staff `number`.
func _show_bag_staff(radial: RadialScript, number: int) -> void:
	for _i in 8:
		if radial.viewed_staff() == number:
			return
		_tap(0, &"page_next")
		_frame()


## The one-kind ring on a pad: the d-pad's left and right are the marker's, so the kind flips as the
## d-pad's up and down step the card past a kind's end (round from the first to the last kind).
func test_the_one_kind_ring_flips_as_the_dpad_steps_past_a_kind() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	radial.layout = RadialScript.Layout.KIND
	check_equal(radial.shown_kind(), &"carrier", "carriers first")
	check(radial.ring_entries().all(func(entry: Dictionary) -> bool: return entry["kind"] == &"carrier"), "the ring holds only carriers")
	var carriers: int = radial.ring_entries().size()
	var slot: int = radial.marked_slot()
	_tap(0, &"kind_next")
	_tap(0, &"quick_right")
	_frame()
	check_equal(radial.shown_kind(), &"carrier", "on a pad the d-pad's right flips no kind")
	check(radial.marked_slot() != slot, "it moves the marker")
	_tap(0, &"quick_up")
	_frame()
	check(radial.shown_kind() != &"carrier" and radial.pointed_id() != &"", "up from nothing points at the last kind's last card")
	_tap(0, &"quick_down")
	_frame()
	check_equal(radial.shown_kind(), &"carrier", "a fresh down wraps round to the carriers")
	check_equal(radial.pointed_id(), radial.ring_entries()[0]["id"], "at their first")
	for _i in carriers:
		_tap(0, &"quick_down")
		_frame()
	check_equal(radial.shown_kind(), &"modifier", "past the last carrier the modifiers show")
	check_equal(radial.pointed_id(), radial.ring_entries()[0]["id"], "their first pointed at")
	check(radial.direction_to(&"plus_two") != Vector2.ZERO and radial.direction_to(&"bolt") == Vector2.ZERO, "only modifiers can be picked")


func test_the_numbers_show_the_mana_share_and_what_rt_would_change() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	var view: Dictionary = _spells.staff_view(_players[0].caster.cards_of(1), _players[0].caster.staff)
	var mana: float = 0.0
	for cast: Dictionary in view["casts"]:
		mana = maxf(mana, float(cast["mana"]))
	# The viewed staff (2) has its own pool: a pool of 100 here, whatever the build channel gives.
	_bus.staff_mana_changed.emit(0, 1, 100.0, 100.0)
	_bus.staff_mana_changed.emit(0, 0, 5.0, 5.0)
	var share: int = roundi(mana / 100.0 * 100.0)
	check_equal(radial.number_lines()[0], "Mana %d%%" % share, "the dearest cast as a share of the viewed staff's own pool, not another staff's")
	check_equal(radial.hub_lines()[0], "Staff 2", "with nothing pointed at, the hub shows the staff")
	_point(0, &"atom")
	check(radial.number_lines()[1].contains(" > "), "a pointed card shows what RT would make of the damage: %s" % radial.number_lines()[1])
	var dear: Array[StringName] = _ids("plus_three plus_three plus_three plus_three plus_three plus_three plus_three nova bolt")
	_bus.staff_cards_requested.emit(0, 1, dear, _world.body_key(0), PackedInt32Array())
	check(radial.number_lines()[0].get_slice(" > ", 0).ends_with("!"), "a cast dearer than all the mana is marked: %s" % radial.number_lines()[0])
	check(Array(radial.number_lines()).any(func(line: String) -> bool: return line.begins_with("Needs ") and line.ends_with("holds 100!")), "and says what it needs: %s" % radial.number_lines())
	var chain: Array[StringName] = _ids("on_hit nova bolt on_hit nova bolt nova bolt")
	_bus.staff_cards_requested.emit(0, 1, chain, _world.body_key(0), PackedInt32Array())
	check(Array(radial.number_lines()).any(func(line: String) -> bool: return line.contains(" mana: ") and line.ends_with(" spells")), "a long chain says what it costs: %s" % radial.number_lines())


## Cards are counted (items I3): the ring shows each card's copies left, and a card with none left
## is not on it.
func test_the_ring_counts_the_copies_and_a_card_with_none_left_goes() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	_players[0].inventory.give_cards({&"bolt": 3, &"fire": 1})
	check_equal(_counts(radial), {&"bolt": 3, &"fire": 1}, "one place on the ring each, with its copies")
	_bus.staff_change_requested.emit(0, 2, 0, &"fire", _world.body_key(0), 1)
	check_equal(_counts(radial), {&"bolt": 3}, "the last fire is in a staff, so it leaves the ring")
	_bus.staff_change_requested.emit(0, 2, 0, &"bolt", _world.body_key(0), 1)
	check_equal(_counts(radial), {&"bolt": 2, &"fire": 1}, "taken out, it is back; the bolt put in is one less")


## The ring's cards and their counts.
func _counts(radial: RadialScript) -> Dictionary:
	var out: Dictionary = {}
	for entry in radial.ring_entries():
		out[entry["id"]] = int(entry["count"])
	return out


func test_four_radials_open_at_once_each_for_its_own_player() -> void:
	_start(4)
	for player in 4:
		_open(player)
	for player in 4:
		check(_radial(player).is_open(), "player %d's radial is open" % (player + 1))
	_point(2, &"rune")
	_tap(2, &"staff_2")
	_frame()
	for player in 4:
		var expected: Array[StringName] = _ids("fire bolt rune") if player == 2 else _ids("fire bolt -")
		check_equal(_radial(player).cards_of(1).slice(0, 3), expected, "player %d's staff" % (player + 1))
		check_equal(_radial(player).pointed_id(), &"rune" if player == 2 else &"", "player %d's pointer" % (player + 1))
	_tap(1, &"back")
	_frame()
	check(not _radial(1).is_open() and _radial(0).is_open() and _radial(3).is_open(), "B closes only its owner's")


func test_the_slots_frame_each_cast_of_the_cycle() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	# The dev staff draws one carrier a cast: fire bolt, then frost atom.
	_bus.staff_cards_requested.emit(0, 1, _ids("fire bolt frost atom"), _world.body_key(0), PackedInt32Array())
	var groups: PackedInt32Array = radial.slot_groups()
	check_equal(Array(groups.slice(0, 5)), [0, 0, 1, 1, -1], "two casts of two cards, and an empty slot in none")
	_bus.staff_cards_requested.emit(0, 1, _ids("fire bolt"), _world.body_key(0), PackedInt32Array())
	check_equal(Array(radial.slot_groups().slice(0, 3)), [0, 0, -1], "one cast after an edit")


func test_pointing_at_a_card_shows_the_casts_as_rt_would_leave_them() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	radial.mark_slot(1)
	_point(0, &"atom")
	# Pushed in after the fire: the fire now infuses the atom, and the bolt is a cast of its own.
	check_equal(Array(radial.slot_groups().slice(0, 4)), [0, 0, 1, -1], "the preview's casts while pointing")
	check_equal(radial.cards_of(1).slice(0, 3), _ids("fire bolt -"), "the staff itself is unchanged")
	_let_go(0)
	check_equal(Array(radial.slot_groups().slice(0, 3)), [0, 0, -1], "the staff's own casts again after letting go")


## With nothing pointed at and an empty slot marked, X and A have nothing to work on: they ask for
## nothing (no staff code is copied or pasted) and say to point at a card.
func test_x_and_a_with_nothing_pointed_ask_for_nothing() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	var before: Array[StringName] = radial.cards_of(1)
	_tap(0, &"alternate")
	_tap(0, &"accept")
	_frame()
	check_equal(radial.cards_of(1), before, "the staff is unchanged")
	check_equal(_whole.size() + _single.size(), 0, "nothing was asked for")
	check_equal(radial.note_text(), RadialScript.POINT_NOTE, "it says to point at a card")
	check(radial.is_open(), "the builder stays open")


func test_the_corner_panel_hides_while_the_radial_is_open() -> void:
	_start(2)
	check(_hud.get_panel(0).visible and _hud.get_panel(1).visible, "both corner panels show in the room")
	_open(0)
	check(not _hud.get_panel(0).visible, "player 1's corner panel is hidden while their radial is open")
	check(_hud.get_panel(1).visible, "player 2's stays")
	_tap(0, &"back")
	_frame()
	check(not _radial(0).is_open(), "B closed it")
	check(_hud.get_panel(0).visible, "and the corner panel is back")


func test_the_bars_follow_the_players_stats() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	_bus.player_stats_changed.emit(0, 30.0, 120.0, 25.0, 100.0)
	for at in 4:
		# Every staff its own pool: the viewed one (staff 2) is a quarter full, the others full.
		_bus.staff_mana_changed.emit(0, at, 25.0 if at == 1 else 50.0, 100.0 if at == 1 else 50.0)
	check(radial.bar_shares().is_equal_approx(Vector2(0.25, 0.25)), "health and the viewed staff's mana as shares: %s" % radial.bar_shares())
	_bus.player_stats_changed.emit(1, 0.0, 120.0, 0.0, 100.0)
	_bus.staff_mana_changed.emit(1, 1, 0.0, 100.0)
	check(radial.bar_shares().is_equal_approx(Vector2(0.25, 0.25)), "another player's stats change nothing")


func test_the_card_info_shows_the_marked_card() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	radial.mark_slot(1)
	var info: Dictionary = radial.card_info()
	check_equal(info["id"], &"bolt", "the bolt is under the marker")
	check_equal(info["name"], _spells.component_name(&"bolt"), "its name")
	check_equal(info["kind"], "Carrier", "its kind")
	check(not (info["lines"] as PackedStringArray).is_empty(), "its lore line")
	check_equal(info["stats"], _spells.component_stats(&"bolt"), "its numbers")
	_point(0, &"atom")
	check_equal(radial.card_info()["id"], &"bolt", "pointing at a card on the ring does not change it")
	_let_go(0)
	radial.mark_slot(5)
	check_equal(radial.card_info()["name"], RadialScript.EMPTY_SLOT_TEXT, "an empty slot says so")
	check(not (radial.card_info()["stats"] as PackedStringArray).is_empty(), "and shows the staff's numbers")
	_bus.staff_cards_requested.emit(0, 1, _ids("on_hit bolt atom"), _world.body_key(0), PackedInt32Array())
	radial.mark_slot(0)
	check_equal(radial.card_info()["kind"], "Trigger", "a trigger")
	check((radial.card_info()["stats"] as PackedStringArray).is_empty(), "shows no numbers")


## Every card's text is shown whole in the info panel, at both text sizes, at every level, alone and in
## split screen (docs/STORY.md, "What a card says"; `StoryValidator.MAX_DESCRIPTION_CHARS`).
func test_every_card_s_text_fits_the_card_info() -> void:
	_start(1)
	_check_card_notes_fit("alone")
	for player in 3:
		_input.add_virtual_device(player + 1)
		_bus.player_joined.emit(player + 1)
	_check_card_notes_fit("in split screen")


func _check_card_notes_fit(where: String) -> void:
	var kept: int = UiText.text_size
	for size: int in [TextSize.NORMAL, TextSize.LARGE]:
		UiText.apply(size)
		var radial: RadialScript = _open(0)
		var checked: int = 0
		for id: StringName in _registry.get_ids(&"spells"):
			for level in range(CardLevels.FIRST, CardLevels.TOP + 1):
				var note: Dictionary = radial.card_note(id, level)
				var lines: int = (note["lines"] as PackedStringArray).size()
				var room: int = radial.info_room((note["stats"] as PackedStringArray).size())
				check(lines <= room, "%s, level %d, %s, text size %d: %d lines in a room of %d" % [id, level, where, size, lines, room])
				checked += 1
		check(checked > 0, "the cards are found")
		_tap(0, &"back")
		_frame()
	UiText.apply(kept)


## Regression for rolled staffs (run loop RL5a): an empty slot shows the viewed staff's own numbers and
## name as its view holds them, a rolled staff's its roll's.
func test_an_empty_slot_shows_a_rolled_staff_s_numbers() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	var base: StaffBase = StaffBase.new()
	base.id = &"curl"
	base.display_name = "Curl staff"
	var numbers := StaffNumbers.of_base(base)
	numbers.slots = 9
	numbers.max_mana = 215.0
	numbers.mana_regen = 22.5
	numbers.cooldown = 0.45
	numbers.wind_up = 0.1
	numbers.name = "Brimming Curl staff"
	var stack := ItemStack.of_rolled(base, numbers)
	var plan: Dictionary = _spells.staff_view(stack.cards, stack.as_staff())
	var viewed: int = radial.viewed_staff()
	_bus.owned_staff_changed.emit(0, viewed, plan)
	radial.mark_slot(8)
	var info: Dictionary = radial.card_info()
	check_equal(info["name"], RadialScript.EMPTY_SLOT_TEXT, "an empty slot")
	check_equal(info["lines"], PackedStringArray(["Brimming Curl staff"]), "named by its roll")
	check_equal(info["stats"], PackedStringArray(["9 slots, 215 mana", "+22.5/s, cooldown 0.45s", "Wind-up 0.1s"]), "its numbers: %s" % [info["stats"]])
	check_equal(radial.staff_lines(viewed), info["stats"], "as staff_lines says")


func test_four_quarters_are_laid_out_alike_and_fit_the_view() -> void:
	_start(4)
	for player in 4:
		_open(player)
	var view := Rect2(Vector2.ZERO, PictureGrid.layout_of(_radial(0).get_viewport()))
	check_equal(view.size, Vector2(640.0, 360.0), "the game's view")
	var all: Array[Dictionary] = []
	for player in 4:
		all.append(_radial(player).layout_parts())
	for player in 4:
		var parts: Dictionary = all[player]
		var quarter: Rect2 = parts["quarter"]
		for key: String in ["column", "bars", "slots", "info", "ring", "hints"]:
			check(quarter.encloses(parts[key] as Rect2), "player %d's %s is inside its quarter: %s in %s" % [player + 1, key, parts[key], quarter])
		check((parts["column"] as Rect2).position - quarter.position == (all[0]["column"] as Rect2).position - (all[0]["quarter"] as Rect2).position, "player %d's column sits where player 1's does" % (player + 1))
		check((parts["ring"] as Rect2).position.x > (parts["column"] as Rect2).end.x, "player %d's ring is right of the column" % (player + 1))
		check(not (parts["ring"] as Rect2).intersects(parts["column"] as Rect2), "player %d's ring and column do not touch" % (player + 1))
		check(not (parts["hints"] as Rect2).intersects(parts["ring"] as Rect2), "player %d's hints are under the ring" % (player + 1))
		check((parts["info"] as Rect2).size.x >= 100.0 and (parts["info"] as Rect2).size.y >= 70.0, "player %d's card info has room: %s" % [player + 1, parts["info"]])


# --- The tree view (docs/milestones/M2-builder-tree.md, part T5) --------------------------------

func test_y_swaps_the_ring_for_the_tree_and_back() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	check(not radial.is_tree_open(), "the ring shows first")
	check_equal(radial.hint_verbs()[RadialScript.Hint.TREE], RadialScript.TREE_VERB, "Y says Tree")
	_tap(0, &"extra")
	_frame()
	check(radial.is_tree_open() and radial.tree_view().visible, "Y opens the tree")
	check_equal(radial.hint_verbs()[RadialScript.Hint.TREE], RadialScript.RING_VERB, "and then says Ring")
	_tap(0, &"extra")
	_frame()
	check(not radial.is_tree_open() and not radial.tree_view().visible, "Y again shows the ring")
	_tap(0, &"extra")
	_frame()
	_tap(0, &"back")
	_frame()
	check(radial.is_open() and not radial.is_tree_open(), "B in the tree closes the tree first")
	_tap(0, &"extra")
	_frame()
	_tap(0, &"back")
	_frame()
	_tap(0, &"back")
	_frame()
	_frame()
	check(not radial.is_open(), "B again closed it")
	_open(0)
	check(radial.is_open() and not radial.is_tree_open(), "it opens on the ring again")


func test_the_tree_rows_come_from_the_staffs_plan() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	_bus.staff_cards_requested.emit(0, 1, _ids("on_hit on_expire bolt fire atom frost atom"), _world.body_key(0), PackedInt32Array())
	_tap(0, &"extra")
	_frame()
	var rows: Array[Dictionary] = radial.tree_view().rows()
	check_equal(rows.size(), 3, "the bolt and a row for each trigger")
	if rows.size() == 3:
		check_equal(rows[0]["name"], _spells.component_name(&"bolt"), "the carrier row")
		check(bool(rows[0]["first"]) and int(rows[0]["cast"]) == 0, "the cast's first row")
		check_equal([int(rows[1]["depth"]), int(rows[1]["trigger"]), rows[1]["name"]], [1, 0, _spells.component_name(&"on_hit")], "on hit, one level in")
		check_equal([int(rows[2]["depth"]), int(rows[2]["trigger"]), rows[2]["name"]], [1, 1, _spells.component_name(&"on_expire")], "on expire beside it")
	# An edit while the tree is open shows at once.
	_bus.staff_cards_requested.emit(0, 1, _ids("bolt atom"), _world.body_key(0), PackedInt32Array())
	check_equal(radial.tree_view().rows().size(), 2, "two casts, a row each")


func test_the_marked_card_is_marked_in_the_tree_and_a_tile_marks_its_slot() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	_bus.staff_cards_requested.emit(0, 1, _ids("on_hit on_expire bolt fire atom frost atom"), _world.body_key(0), PackedInt32Array())
	_tap(0, &"extra")
	_frame()
	var view: TreeViewScript = radial.tree_view()
	radial.mark_slot(4)
	_frame()
	check_equal(Array(view.marked_rows()), [1], "the fire atom's row is marked for the atom")
	radial.mark_slot(1)
	_frame()
	check_equal(Array(view.marked_rows()), [2], "on expire's own row for its trigger card")
	var at: Vector2 = view.tile_center(6)
	check(at.x >= 0.0, "the last atom has a tile")
	check_equal(view.slot_at(at), 6, "the tile under a point is found, as P1's click finds it")
	check_equal(view.slot_at(view.position - Vector2(5.0, 5.0)), -1, "outside the tree is no tile")


func test_rt_puts_nothing_in_from_the_tree() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	_point(0, &"atom")
	_tap(0, &"extra")
	_frame()
	check_equal(radial.pointed_id(), &"", "the tree has no pointed card")
	var before: Array[StringName] = radial.cards_of(1)
	_tap(0, &"staff_2")
	_frame()
	check_equal(radial.cards_of(1), before, "RT changes nothing")
	check_equal(_whole.size() + _single.size(), 0, "nothing was asked for")
	_let_go(0)


func test_a_tall_tree_scrolls_and_follows_the_marker() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	var many: Array[StringName] = []
	for _at in 20:
		many.append(&"bolt")
	_bus.staff_cards_requested.emit(0, 1, many, _world.body_key(0), PackedInt32Array())
	_tap(0, &"extra")
	_frame()
	var view: TreeViewScript = radial.tree_view()
	check_equal(view.rows().size(), 20, "a cast a bolt")
	check(view.max_scroll() > 0.0, "taller than its space")
	radial.mark_slot(0)
	_frame()
	check_equal(view.scroll(), 0.0, "the first row shows at the top")
	_input.send_virtual_aim(0, Vector2.DOWN)
	for _i in 4:
		_frame()
	check(view.scroll() > 0.0, "the right stick scrolls down: %s" % view.scroll())
	_input.send_virtual_aim(0, Vector2.ZERO)
	_frame()
	view.wheel(-100)
	check_equal(view.scroll(), 0.0, "the wheel scrolls back up, no further than the top")
	radial.mark_slot(19)
	_frame()
	check(is_equal_approx(view.scroll(), view.max_scroll()), "the marker on the last bolt scrolls its row into view")


## A relic's grafted card (run loop RL7a) shows on its carrier's row, after the row's own tiles, with the
## relic's small icon; it is no slot, and a new one opens in stepped frames (the smooth rule).
func test_the_tree_shows_a_relic_s_grafted_card_on_its_carrier_s_row() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	_bus.staff_cards_requested.emit(0, 1, _ids("on_hit bolt atom"), _world.body_key(0), PackedInt32Array())
	_tap(0, &"extra")
	_frame()
	var view: TreeViewScript = radial.tree_view()
	check((view.rows()[0]["grafts"] as Array).is_empty(), "no relic: no graft")
	_players[0].inventory.add(ItemStack.of(ItemKinds.RELIC, &"splitting_seed", 1))
	_frame()
	var rows: Array[Dictionary] = view.rows()
	check_equal(rows.size(), 2, "the bolt and its on hit, as before")
	if rows.size() != 2:
		return
	var grafts: Array = rows[0]["grafts"]
	check_equal(grafts.size(), 1, "the bolt's row shows Splitting Seed's graft")
	if grafts.size() == 1:
		check_equal([(grafts[0] as Dictionary)["card"], (grafts[0] as Dictionary)["relic"]], [&"on_expire", &"splitting_seed"], "on expire, the seed's")
	var atom_grafts: Array = rows[1]["grafts"]
	check_equal(atom_grafts.size(), 1, "the payload's atom is a projectile too: it splits")
	var at: Vector2 = view.graft_center(0, 0)
	check(at.x > view.tile_center(1).x, "after the bolt's own tile")
	check_equal(view.slot_at(at), -1, "a graft is no slot")
	check(view.graft_stage() < TreeViewScript.GRAFT_STAGES, "new: it opens (stage %d)" % view.graft_stage())
	var stages: Array[int] = [view.graft_stage()]
	for beat in TreeViewScript.GRAFT_STAGES:
		view.step(TreeViewScript.GRAFT_BEAT, 0.0)
		if beat == 0:
			# The plan told again mid-opening (an edit): it opens on, neither restarted nor whole at once.
			view.set_plan(_players[0].caster.plan_of(1), 100.0)
		stages.append(view.graft_stage())
	check(stages.size() >= 3 and stages[stages.size() - 1] == TreeViewScript.GRAFT_STAGES, "it opens a stage at a time to whole (%s)" % [stages])
	for i in range(1, stages.size()):
		check(stages[i] - stages[i - 1] <= 1, "never two stages in one beat (%s)" % [stages])
	# The same plan again (an edit elsewhere): the graft is no longer new.
	_bus.staff_cards_requested.emit(0, 1, _ids("on_hit bolt atom"), _world.body_key(0), PackedInt32Array())
	_frame()
	check_equal(view.graft_stage(), TreeViewScript.GRAFT_STAGES, "known: shown whole at once")


## The copy cards (docs/milestones/copy-cards.md, "What the builder shows").
func test_the_builder_shows_what_each_copy_became() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	var cards: Array[StringName] = _ids("triple likewise encore fire bolt encore")
	_bus.staff_cards_requested.emit(0, 1, cards, _world.body_key(0), PackedInt32Array())
	_frame()
	check_equal([radial._badges.card_at(1), radial._badges.card_at(2), radial._badges.card_at(5), radial._badges.card_at(3)], [&"triple", &"bolt", &"bolt", &""], "each copy's slot has the icon of what it became")
	radial.mark_slot(2)
	_frame()
	var said: String = " ".join(radial.card_info()["lines"] as PackedStringArray)
	check(said.contains("Now: %s, %s" % [_spells.component_name(&"fire"), _spells.component_name(&"bolt")]), "the card info names them: %s" % said)
	# One with nothing before it is nothing, and greyed like any other card that does nothing.
	_bus.staff_cards_requested.emit(0, 1, _ids("likewise bolt"), _world.body_key(0), PackedInt32Array())
	radial.mark_slot(0)
	_frame()
	check_equal(radial._badges.card_at(0), &"", "no icon")
	check(" ".join(radial.card_info()["lines"] as PackedStringArray).contains(RadialScript.NO_COPY_TEXT), "and it says so")
	check(0 in _players[0].caster.plan_of(1)["wasted"], "wasted")


func test_the_tree_writes_the_copied_spell_out() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	_bus.staff_cards_requested.emit(0, 1, _ids("encore fire on_hit bolt"), _world.body_key(0), PackedInt32Array())
	_tap(0, &"extra")
	_frame()
	var view: TreeViewScript = radial.tree_view()
	var copied: Array = []
	var trigger_cards: Array = []
	for row: Dictionary in view.rows():
		for graft: Dictionary in row["grafts"]:
			if StringName(graft["relic"]) == &"":
				copied.append(graft["card"])
		if StringName(row["trigger_card"]) != &"":
			trigger_cards.append(row["trigger_card"])
	check(copied.has(&"fire") and copied.has(&"bolt"), "the copied cards have tiles of their own: %s" % [copied])
	check_equal(trigger_cards, [&"on_hit"], "and the copied trigger its row")


func test_a_copy_s_level_that_adds_nothing_is_said() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	var inventory: Inventory = _players[0].inventory
	for held: Array in [[&"bolt", 2], [&"bolt", 3], [&"likewise", 2]]:
		var stack := ItemStack.of(ItemKinds.CARD, held[0])
		stack.level = held[1]
		inventory.add(stack)
	for bolt_level in [2, 3]:
		_bus.staff_cards_requested.emit(0, 1, _ids("bolt likewise"), _world.body_key(0), PackedInt32Array([bolt_level, 2]))
		_frame()
		radial.mark_slot(1)
		_frame()
		var said: String = " ".join(radial.card_info()["lines"] as PackedStringArray)
		check_equal(said.contains("adds nothing"), bolt_level == 3, "a level 2 Likewise of a level %d bolt: %s" % [bolt_level, said])


func test_the_replay_steps_through_the_rows_and_loops() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	_bus.staff_cards_requested.emit(0, 1, _ids("on_hit bolt atom"), _world.body_key(0), PackedInt32Array())
	_tap(0, &"extra")
	_frame()
	var view: TreeViewScript = radial.tree_view()
	check_equal(view.rows().size(), 2, "the bolt and its on hit")
	var seen: Array[int] = [view.replay_row()]
	for _beat in 3:
		view.step(TreeViewScript.TREE_BEAT, 0.0)
		seen.append(view.replay_row())
	check_equal(seen, [0, 1, 0, 1], "a row a beat, round and round")


func test_it_makes_no_sound_and_rumbles_each_action_instead() -> void:
	var sounds: Array[StringName] = []
	_bus.ui_sound_requested.connect(func(id: StringName) -> void: sounds.append(id))
	_start(1)
	var radial: RadialScript = _open(0)
	_rumbles.clear()
	_point(0, &"atom")
	check_equal(_motors(), [UiHaptics.POINT], "pointing at a card rumbles POINT")
	_tap(0, &"staff_2")
	_frame()
	check_equal(_motors(), [UiHaptics.PUT], "RT puts it in: PUT")
	_tap(0, &"staff_4")
	_frame()
	check_equal(_motors(), [UiHaptics.TAKE], "LT takes it out again: TAKE")
	_let_go(0)
	_rumbles.clear()
	_tap(0, &"staff_2")
	_frame()
	check_equal(_motors(), [UiHaptics.REFUSED], "RT with nothing pointed at is refused: REFUSED, once")
	var shown: int = radial.viewed_staff()
	_tap(0, &"page_next")
	_frame()
	check(radial.viewed_staff() != shown, "RB showed another staff")
	check_equal(_motors(), [UiHaptics.POINT], "which rumbles POINT")
	_tap(0, &"extra")
	_frame()
	check(radial.is_tree_open(), "Y opened the tree")
	check_equal(_motors(), [UiHaptics.CHOOSE], "which rumbles CHOOSE")
	_tap(0, &"back")
	_frame()
	check(radial.is_open() and not radial.is_tree_open(), "B closed the tree")
	check_equal(_motors(), [UiHaptics.CHOOSE], "which rumbles CHOOSE too")
	_tap(0, &"back")
	_frame()
	check(not radial.is_open(), "B again closed it")
	_bus.build_refused.emit(0, "late")
	check_equal(_motors(), [] as Array[Vector3], "a refusal after it closed is not felt")
	check_equal(sounds, [] as Array[StringName], "and the builder made no sound at all, B included")


func test_a_held_lt_clear_rumbles_take_then_clear() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	radial.mark_slot(0)
	_rumbles.clear()
	_input.send_virtual(0, &"staff_4", 1.0)
	_frame()
	check_equal(_motors(), [UiHaptics.TAKE], "the press takes one out")
	for _i in ceili(RadialScript.CLEAR_HOLD / STEP) + 1:
		_frame()
	check_equal(_motors(), [UiHaptics.CLEAR], "and the clear rumbles CLEAR")
	_input.send_virtual(0, &"staff_4", 0.0)
	_frame()


## The rumbles asked since the last call, as (weak, strong, seconds), and forget them.
func _motors() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for rumble: Array in _rumbles:
		out.append(Vector3(rumble[1], rumble[2], rumble[3]))
	_rumbles.clear()
	return out


# --- The flat look (HUD redesign H5b) ------------------------------------------------------------

## The builder draws in the menus' "Rail" look: slim chips on its strip, its paging buttons and
## its hints.
func test_the_builder_is_drawn_in_the_flat_look() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	for glyph_name in ["GlyphPrev", "GlyphNext", "KindPrev", "Hint_back", "Hint_accept", "Hint_right_stick"]:
		var glyph := radial.get_node(glyph_name) as ActionGlyphScript
		check(glyph != null and glyph.chip_size() == ActionGlyphScript.Size.SLIM, "%s is a slim chip" % glyph_name)


## Smooth: the focus ring slides to a newly marked slot over several frames, never jumping, and
## lands on it.
func test_the_focus_ring_slides_to_the_marked_slot() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	radial.mark_slot(0)
	for frame in 30:
		radial.step(1.0 / 60.0)
	var from: Rect2 = radial.focus_ring_rect()
	radial.mark_slot(3)
	radial.step(1.0 / 60.0)
	var first: Rect2 = radial.focus_ring_rect()
	for frame in 60:
		radial.step(1.0 / 60.0)
	var landed: Rect2 = radial.focus_ring_rect()
	check(first.position.x > from.position.x, "it moved toward the slot: %s from %s" % [first.position, from.position])
	check(first.position.x < landed.position.x - 1.0, "not there in one frame: %s, lands at %s" % [first.position, landed.position])
	check_equal(landed.size, from.size, "a slot's size all the way")
	check(landed.position.x > from.position.x + 40.0, "it landed three slots on: %s from %s" % [landed.position, from.position])


## The Text size: at Large every part still fits its quarter, the card info keeps room for its lines,
## and the tree's header grows with its label.
func test_large_text_still_fits_the_quarter() -> void:
	_start(1)
	var radial: RadialScript = _open(0)
	var normal_header: float = radial.tree_view().header_height()
	UiText.apply(TextSize.LARGE)
	radial.notification(Control.NOTIFICATION_THEME_CHANGED)
	var parts: Dictionary = radial.layout_parts()
	var large_header: float = radial.tree_view().header_height()
	var line: float = ceilf(UiText.font().get_height(UiText.size_of(UiText.Role.BODY)))
	UiText.apply(TextSize.NORMAL)
	radial.notification(Control.NOTIFICATION_THEME_CHANGED)
	var quarter: Rect2 = parts["quarter"]
	for key: String in ["column", "bars", "slots", "info", "ring", "hints"]:
		check(quarter.encloses(parts[key] as Rect2), "the %s is inside its quarter at Large: %s in %s" % [key, parts[key], quarter])
	check(not (parts["hints"] as Rect2).intersects(parts["ring"] as Rect2), "the hints are under the ring at Large")
	check((parts["info"] as Rect2).size.y >= (line + 1.0) * 6.0, "the card info holds six Large lines: %s" % parts["info"])
	check(large_header > normal_header, "the tree's header grows with its label: %s to %s" % [normal_header, large_header])


## The column's label is the shown staff's name (the owner, 2026-12-08), and a new staff's name
## cross-fades in from the last (Smooth), never in one jump.
func test_the_column_label_is_the_shown_staffs_name_and_cross_fades() -> void:
	_start(1)
	# A staff of another name in the bag (the hands all hold the dev staff).
	var curl: StaffBase = _registry.get_resource(&"wizard", &"curl") as StaffBase
	check(_players[0].inventory.add(ItemStack.of_staff(curl)), "a staff into the bag")
	var second: int = _players[0].inventory.numbers()[_players[0].inventory.numbers().size() - 1]
	var radial: RadialScript = _open(0)
	var first: int = radial.viewed_staff()
	var label: Dictionary = radial.column_label()
	check_equal(label["name"], radial.staff_name(first), "the shown staff's name")
	check(String(label["name"]) != "", "a name to show")
	check_equal(label["share"], 1.0, "shown whole on opening, no fade")
	check_equal(radial.staff_name(second), curl.shown_name(), "a staff's name is its staff's")
	check(radial.staff_name(second) != radial.staff_name(first), "the two staffs are named apart")
	for _i in 2:
		_tap(0, &"page_next")
		_frame()
	_tap(0, &"page_next")
	_frame()
	check_equal(radial.viewed_staff(), second, "RB pages on to the bag's staff")
	label = radial.column_label()
	check_equal(label["name"], radial.staff_name(second), "the label follows the staff shown")
	check_equal(label["before"], radial.staff_name(first), "the last name fading out")
	check(float(label["share"]) < 1.0, "the new name not whole at once: %s" % label["share"])
	for frame in 10:
		radial.step(1.0 / 60.0)
	label = radial.column_label()
	check_equal(label["share"], 1.0, "faded in within LABEL_FADE")
	check_equal(label["before"], "", "the last name gone once the fade is over")
	# Closed mid-fade and opened again: the name shows whole at once, nothing fading out.
	_tap(0, &"page_next")
	_frame()
	check(float(radial.column_label()["share"]) < 1.0, "a fade under way")
	_tap(0, &"back")
	_frame()
	check(not radial.is_open(), "B closes it")
	_frame()
	radial = _open(0)
	check(radial.is_open(), "B opens it again")
	label = radial.column_label()
	check_equal(label["name"], radial.staff_name(radial.viewed_staff()), "reopened on the shown staff's name")
	check_equal(label["share"], 1.0, "whole on opening, though closed mid-fade")
	check_equal(label["before"], "", "nothing fading out on opening")
