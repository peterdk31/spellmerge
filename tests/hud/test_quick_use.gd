extends "res://tests/support/suite.gd"
## The d-pad's quick-use slots through the HUD (the owner, 2026-11-20: "each D-pad direction can be
## bound to a usable item"): the Equipment screen's quick slots bind an item to an arm, and move it
## (the owner, 2026-12-07: binding is Equipment's); in play the arm drinks one (a command), the corner
## panel's cross shows each bound item's icon and count, greyed with none left and full again as one is
## taken (the cross always shows, its arms empty cells before anything is bound; a bound item with none
## left stays bound; the owner, 2026-11-20); while the Y peek is held the d-pad still drinks and A
## teleports nowhere (the large map's pick: test_map_full.gd). The wizard is real (the real registry and spell runtime).
const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const EquipmentScript := preload("res://hud/menus/equipment/equipment_menu.gd")
const Slots := preload("res://hud/menus/equipment/equipment_slots.gd")
const QuickCrossScript := preload("res://hud/widgets/quick_cross.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const NO_SAVE: String = "user://test_no_save.cfg"

const STEP: float = 0.0625
const POTIONS: StringName = &"potions"

var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _hud: HudScript
var _world: WizardFixture
var _wizard: Actor
## Every map_teleport_requested [player, room] and quick_use_requested [player, slot].
var _teleports: Array = []
var _uses: Array = []


func before_each() -> void:
	_world = WizardFixture.new(root)
	own(_world.registry)
	_bus = own(_world.bus) as EventsScript
	_input = own(_world.input) as InputManagerScript
	_focus = own(UIFocusScript.new()) as UIFocusScript
	_focus.input = _input
	_focus.events = _bus
	_focus._ready()
	own(_world.projectiles)
	own(_world.spells)
	own(_world.combat)
	own(_world.table)
	own(_world.frames)
	_teleports.clear()
	_uses.clear()
	_bus.map_teleport_requested.connect(func(player: int, room: int) -> void: _teleports.append([player, room]))
	_bus.quick_use_requested.connect(func(player: int, slot: int) -> void: _uses.append([player, slot]))
	_hud = own((load(HUD_SCENE_PATH) as PackedScene).instantiate()) as HudScript
	_hud.events = _bus
	_hud.settings = SettingsFile.new(NO_SAVE)
	_hud.ui_focus = _focus
	_hud.input = _input
	_hud.spells = _world.spells
	root.add_child(_hud)
	_input.add_virtual_device(0)
	_wizard = own(_world.wizard(0, Vector2.ZERO)) as Actor
	_bus.player_joined.emit(0)
	_bus.room_entered.emit(&"test_room", 0)


func _tap(action: StringName) -> void:
	_input.send_virtual(0, action, 1.0)
	_input.send_virtual(0, action, 0.0)


func _frame() -> void:
	_hud.poll()
	_focus.poll()
	_hud.get_equipment(0).step(STEP)
	_world.step_one(_wizard)
	var cross: QuickCrossScript = _cross()
	for _step in 4:
		if cross.is_moving():
			cross.advance()


func _cross() -> QuickCrossScript:
	return _hud.get_panel(0).quick_cross()


## Open the Equipment panel (Select) and choose its quick slot `arm` (A: the bag's usable items lit; the
## d-pad's arms are Equipment's to bind: the owner, 2026-12-07).
func _open_arm(arm: int) -> EquipmentScript:
	var screen: EquipmentScript = _hud.get_equipment(0)
	if not screen.is_open():
		_tap(&"inventory")
		_frame()
	check(screen.focus_key("quick%d" % arm), "on quick slot %d" % arm)
	check_equal([screen.cursor_slot().get("kind"), screen.cursor_slot().get("at")], [Slots.Kind.QUICK, arm], "on quick slot %d" % arm)
	_press(&"accept")
	return screen


func _press(action: StringName) -> void:
	_tap(action)
	_frame()


## Step the cursor among the lit items to `id` and put it in the slot chosen (A).
func _choose(screen: EquipmentScript, id: StringName) -> void:
	for _step in screen.targets().size():
		if screen.cursor_cell().get("id") == id:
			break
		_press(&"quick_right")
	check_equal(screen.cursor_cell().get("id"), id, "%s lit and under the cursor" % id)
	_press(&"accept")
	_frame()


func test_equipment_binds_a_potion_to_an_arm_and_moves_it() -> void:
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 2)), "two healing potions")
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.POTION, &"max_health", 1)), "a max health potion")
	check_equal([_wizard.inventory.quick_id(0), _wizard.inventory.quick_id(1)], [&"healing", &"max_health"], "taken, each filled a free arm (the owner, 2026-11-20)")
	_wizard.inventory.bind_quick(0, POTIONS, &"")
	_wizard.inventory.bind_quick(1, POTIONS, &"")
	_frame()
	var screen: EquipmentScript = _open_arm(0)
	_choose(screen, &"healing")
	check_equal(_wizard.inventory.quick_id(0), &"healing", "up: bound to the healing potion")
	_open_arm(0)
	_choose(screen, &"max_health")
	check_equal([_wizard.inventory.quick_id(0), _wizard.inventory.quick_id(1)], [&"max_health", &""], "another potion on up takes its place")
	_open_arm(1)
	_choose(screen, &"max_health")
	check_equal([_wizard.inventory.quick_id(0), _wizard.inventory.quick_id(1)], [&"", &"max_health"], "right: it moved off up")
	check(_uses.is_empty(), "nothing drunk from inside the menu")


func test_in_play_an_arm_drinks_one_and_the_panel_shows_it() -> void:
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 1)), "one healing potion")
	check_equal(_wizard.inventory.bind_quick(2, POTIONS, &"healing"), Inventory.Refusal.NONE, "on down")
	_frame()
	_frame()
	var cross: QuickCrossScript = _cross()
	check(cross.is_bound(2) and not cross.is_bound(0), "the panel's cross: down bound, up not")
	check_equal([cross.stage_of(2), cross.count_of(2)], [QuickCrossScript.FULL, 1], "its icon and its count")
	check_equal(cross.stage_of(0), QuickCrossScript.FRAMED, "an unbound arm an empty cell")
	_world.hurt(_wizard, 50)
	_tap(&"quick_down")
	_frame()
	_frame()
	check_equal(_uses, [[0, 2]], "the press asks once")
	check_equal(_wizard.health.health, 80.0, "drunk: healed")
	check_equal(_wizard.inventory.quick_id(2), &"healing", "none left, the binding stays")
	check_equal([cross.stage_of(2), cross.count_of(2)], [QuickCrossScript.SHADOW, 0], "greyed with 0")
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 1)), "another picked up")
	_frame()
	_frame()
	check_equal([cross.stage_of(2), cross.count_of(2)], [QuickCrossScript.FULL, 1], "full again")
	_wizard.inventory.bind_quick(2, POTIONS, &"healing")
	for _step in 12:
		_frame()
	check(cross.visible and cross.stage_of(2) == QuickCrossScript.FRAMED, "nothing bound: the cross stays, the arm an empty cell")
	check_equal(cross.custom_minimum_size, Vector2(QuickCrossScript.SIDE, QuickCrossScript.SIDE), "and keeps its room")


func test_a_slot_steps_in_and_out_never_jumps() -> void:
	var cross := QuickCrossScript.new()
	own(cross)
	check(cross.visible, "shown before anything is bound")
	check_equal(cross.custom_minimum_size, Vector2(QuickCrossScript.SIDE, QuickCrossScript.SIDE), "its whole room from the start")
	for slot in QuickCrossScript.SLOTS:
		check_equal(cross.stage_of(slot), QuickCrossScript.FRAMED, "arm %d an empty cell" % slot)
	cross.set_slot(1, PlaceholderTexture2D.new(), 3)
	var stages: Array[int] = []
	while cross.is_moving():
		cross.advance()
		stages.append(cross.stage_of(1))
	check_equal(stages.slice(0, 5), [1, 2, 3, 4, 5] as Array[int], "bound: from its empty cell through the shadow and the shades to its icon: %s" % [stages])
	cross.set_slot(1, null, 0)
	stages.clear()
	while cross.is_moving():
		cross.advance()
		stages.append(cross.stage_of(1))
	check_equal(stages.slice(0, 4), [4, 3, 2, 1] as Array[int], "let go: back to its empty cell a shade a frame")
	check_equal(cross.custom_minimum_size, Vector2(QuickCrossScript.SIDE, QuickCrossScript.SIDE), "the room never changes")


func test_greying_and_filling_again_pass_the_shades_between() -> void:
	var cross := QuickCrossScript.new()
	own(cross)
	var icon := PlaceholderTexture2D.new()
	cross.set_slot(0, icon, 1, true)
	check(cross.visible and cross.stage_of(0) == QuickCrossScript.FULL, "drawn as it stands")
	cross.set_slot(0, icon, 0)
	var stages: Array[int] = []
	while cross.is_moving():
		cross.advance()
		stages.append(cross.stage_of(0))
	check_equal(stages.slice(0, 3), [4, 3, 2] as Array[int], "none left: full to shadow a shade a frame (Smooth)")
	cross.set_slot(0, icon, 2)
	stages.clear()
	while cross.is_moving():
		cross.advance()
		stages.append(cross.stage_of(0))
	check_equal(stages.slice(0, 3), [3, 4, 5] as Array[int], "refilled: back through the shades")


func test_an_empty_cross_always_shows_beside_the_staffs() -> void:
	var panel: Control = _hud.get_panel(0)
	var plan: Dictionary = {"cards": [&"bolt"], "casts": [{"slots": PackedInt32Array([0])}]}
	var icons: Array[Texture2D] = [null]
	panel.call("set_staff_plan", 0, plan, icons)
	panel.set("visible", true)
	await process_frame
	var cross: QuickCrossScript = _cross()
	check(cross.is_visible_in_tree(), "nothing bound: the cross shows (the owner, 2026-11-20)")
	for slot in QuickCrossScript.SLOTS:
		check(not cross.is_bound(slot) and cross.stage_of(slot) == QuickCrossScript.FRAMED, "arm %d drawn empty" % slot)
	var staffs := panel.find_child("Staffs", true, false) as Control
	check_equal(cross.size, Vector2(QuickCrossScript.SIDE, QuickCrossScript.SIDE), "its whole size")
	check(cross.position.x >= staffs.position.x + staffs.size.x, "on the staff rows' right")
	check(panel.get_combined_minimum_size().x <= 160.0, "and the panel fits a quarter pane: %s" % panel.get_combined_minimum_size())


func test_a_bound_potion_with_none_left_stays_bound() -> void:
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 1)), "one healing potion, auto-bound up")
	_world.hurt(_wizard, 50)
	_frame()
	_tap(&"quick_up")
	for _step in 4:
		_frame()
	check_equal(_wizard.inventory.count_of(POTIONS, &"healing"), 0, "drunk in play: none left")
	check_equal(_wizard.inventory.quick_id(0), &"healing", "the arm keeps it (the owner, 2026-11-20)")
	var screen: EquipmentScript = _hud.get_equipment(0)
	_tap(&"inventory")
	_frame()
	check_equal(screen.mirror().quick_id(0), &"healing", "Equipment's quick slot shows it bound")


func test_on_the_held_peek_the_dpad_still_drinks_and_a_teleports_nowhere() -> void:
	# The peek picks nothing (the owner, 2026-12-08): the d-pad is the quick slots' and A the world's.
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 2)), "potions")
	_wizard.inventory.bind_quick(3, POTIONS, &"healing")
	_world.hurt(_wizard, 50)
	_bus.teleport_rooms_shown.emit(0, PackedInt32Array([0, 3]), PackedVector2Array([Vector2(500, 500), Vector2(100, 500)]))
	_input.send_virtual(0, &"map", 1.0)
	for _step in 20:
		_hud.poll(0.05)
	check_equal(_hud.get_map_picker().pick_of(0), -1, "held: nothing picked")
	check(not _hud.get_map_full().is_open(0), "a hold is no tap")
	_tap(&"quick_left")
	_frame()
	_frame()
	check_equal(_uses, [[0, 3]], "the d-pad's left drinks, the peek held")
	_tap(&"take")
	_frame()
	check(_teleports.is_empty(), "A on the peek teleports nowhere")
	_input.send_virtual(0, &"map", 0.0)
	_hud.poll(0.05)
	check(not _hud.get_map_full().is_open(0), "let go after a hold: no large map")


func test_the_cross_fits_beside_six_slot_staffs_in_an_equal_pane() -> void:
	var panel: Control = _hud.get_panel(0)
	var plan: Dictionary = {"cards": [&"bolt", &"bolt", &"bolt", &"bolt", &"bolt", &"bolt"], "casts": [{"slots": PackedInt32Array([0, 1, 2, 3, 4, 5])}]}
	var icons: Array[Texture2D] = [null, null, null, null, null, null]
	for staff in 4:
		panel.call("set_staff_plan", staff, plan, icons)
	panel.set("visible", true)
	await process_frame
	var without: Vector2 = panel.get_combined_minimum_size()
	for slot in 4:
		panel.call("set_quick", slot, PlaceholderTexture2D.new(), 12, true)
	await process_frame
	var with: Vector2 = panel.get_combined_minimum_size()
	check_equal(with.y, without.y, "beside four staff rows the cross adds no height: %s, %s" % [without, with])
	check(with.x - without.x <= QuickCrossScript.SIDE + 3.0, "and only its own width: %s, %s" % [without, with])
	# The smallest Equal pane (#875, gameplay/feel/equal_panes.gd): a quarter of the 640 × 360 screen.
	check(with.x <= 160.0 and with.y <= 90.0, "the panel fits a quarter pane's corner: %s" % with)


func test_a_recharging_item_shows_a_shutter_stepping_by_whole_rows() -> void:
	var cross := QuickCrossScript.new()
	own(cross)
	cross.set_slot(0, PlaceholderTexture2D.new(), 1, true)
	cross.set_recharge(0, 2.0, 2.0)
	var rows: Array[int] = []
	while cross.is_moving():
		cross.advance()
		rows.append(cross.recharge_rows(0))
	check_equal(rows, [1, 2, 3, 4, 5, 6, 7, 8] as Array[int], "just used: the shutter drops in a row a frame, never at once (Smooth)")
	cross.set_recharge(0, 1.0, 2.0)
	rows.clear()
	while cross.is_moving():
		cross.advance()
		rows.append(cross.recharge_rows(0))
	check_equal(rows, [7, 6, 5, 4] as Array[int], "told half left: it sinks to half, a row a frame")
	cross.set_recharge(0, 0.0, 2.0)
	for _frame in 8:
		cross.advance()
	check_equal(cross.recharge_rows(0), 0, "ready: open")
	cross.set_recharge(0, 2.0, 2.0, true)
	check_equal(cross.recharge_rows(0), 8, "drawn as it stands when told so (a body shown anew)")
	cross.set_slot(0, PlaceholderTexture2D.new(), 1)
	rows.clear()
	while cross.is_moving():
		cross.advance()
		rows.append(cross.recharge_rows(0))
	check_equal(rows.slice(0, 3), [7, 6, 5] as Array[int], "another item bound: the old shutter steps out with its icon")


func test_a_relic_used_in_play_shows_its_recharge_as_the_simulation_counts_it() -> void:
	var relic := RelicBase.new()
	relic.id = &"test_hud_idol"
	relic.active_use = ItemUse.kept(10.0, 0.0, 4.0)
	check(_world.registry.add(&"relics", relic), "a test-only active relic")
	# The HUD reads the content autoload (an item's use, its look), as in the game.
	var content: Node = root.get_node("Registry")
	content.call("add", &"relics", relic)
	var stack := ItemStack.new()
	stack.kind = ItemKinds.RELIC
	stack.id = relic.id
	check(_wizard.inventory.add(stack), "taken, auto-bound up")
	_world.hurt(_wizard, 50)
	_frame()
	_tap(&"quick_up")
	for _step in 4:
		_frame()
	var cross: QuickCrossScript = _cross()
	check(_wizard.inventory.recharge_left(&"relics", relic.id) > 0.0, "used: recharging")
	check(cross.recharge_rows(0) > 0, "the cross shows its shutter: %d rows" % cross.recharge_rows(0))
	var held: int = cross.recharge_rows(0)
	for _step in 40:
		_hud.poll()
		cross.advance()
	check_equal(cross.recharge_rows(0), held, "the tick stopped (a pause, a hit-stop): the shutter holds, no clock of the HUD's own")
	for _step in 20:
		_frame()
	check(cross.recharge_rows(0) < held, "the tick runs: it sinks as the simulation counts (%d of %d)" % [cross.recharge_rows(0), held])
	_world.registry.remove(&"relics", relic.id)
	content.call("remove", &"relics", relic.id)


## The owner, 2026-12-29: a relic that recharges is told apart from one that does nothing.
func test_a_recharging_slot_says_its_seconds_in_place_of_its_count() -> void:
	var cross := QuickCrossScript.new()
	own(cross)
	cross.set_slot(1, PlaceholderTexture2D.new(), 1, true)
	cross.set_recharge(1, 11.4, 12.0)
	check_equal(cross.seconds_of(1), 0, "not at once: with the next stage's nod")
	cross.advance()
	check_equal(cross.seconds_of(1), 12, "whole seconds, rounded up")
	while cross.is_moving():
		cross.advance()
	cross.set_recharge(1, 11.0, 12.0)
	check(cross.is_moving(), "a second passed: drawn again")
	cross.advance()
	check_equal([cross.seconds_of(1), cross.seconds_of(0)], [11, 0], "counted down, the other arms untouched")
	cross.set_recharge(1, 0.0, 12.0)
	cross.advance()
	check_equal([cross.seconds_of(1), cross.count_of(1)], [0, 1], "ready: its count again")


## The owner, 2026-12-29: a press refused in play said nothing anywhere.
func test_a_press_refused_in_play_says_why_by_the_panel() -> void:
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 1)), "a potion, auto-bound up")
	_frame()
	var notes: Node = _hud.get_refusal_notes()
	check_equal(notes.call("said", 0), "", "nothing said")
	_tap(&"quick_up")
	_frame()
	_frame()
	_hud.step_hints(0.05)
	check_equal(notes.call("said", 0), "You are already at full health.", "why it was not drunk")
	var note := notes.call("note_of", 0) as Control
	check(note.modulate.a > 0.0 and note.modulate.a < 1.0, "fading in")
	_hud.step_hints(0.2)
	check_equal(note.modulate.a, 1.0, "in")
	check(not note.get_rect().intersects(_hud.get_panel(0).get_rect()), "clear of the panel")
	check(Rect2(Vector2.ZERO, _hud.get_panel(0).get_parent_area_size()).encloses(note.get_rect()), "inside the picture")
	_bus.inventory_refused.emit(0, "Other words.")
	_hud.step_hints(0.05)
	check_equal(notes.call("said", 0), "You are already at full health.", "other words wait until these are gone")
	for _step in 4:
		_hud.step_hints(0.1)
	check_equal(notes.call("said", 0), "Other words.", "then they come in")
	for _step in 40:
		_hud.step_hints(0.1)
	check(notes.call("said", 0) == "" and not note.visible, "and go")
	_tap(&"inventory")
	_frame()
	_bus.inventory_refused.emit(0, "Other words.")
	_hud.step_hints(0.1)
	check_equal(notes.call("said", 0), "", "not over the Equipment panel, which says its own")
	_press(&"inventory")
	_hud.step_hints(0.1)
	check_equal(notes.call("said", 0), "", "nor after it")
	# The poll after a menu closed still counts it open: a press in it opens nothing.
	_frame()
	_press(&"back")
	check(_hud.get_radial(0).is_open(), "the builder open")
	_hud.step_hints(0.1)
	_bus.inventory_refused.emit(0, "Other words.")
	_hud.step_hints(3.0)
	check_equal(notes.call("said", 0), "", "another menu open: the words wait")
	_press(&"back")
	_hud.step_hints(0.1)
	check_equal(notes.call("said", 0), "Other words.", "and come as it closes")
	_frame()
	_press(&"inventory")
	for _step in 4:
		_hud.step_hints(0.1)
	check(notes.call("said", 0) == "" and not note.visible, "a menu opened over them: gone")
	_press(&"inventory")
	_hud.step_hints(0.1)
	check_equal(notes.call("said", 0), "", "and not said again as it closes")


## A relic is on an arm only while worn (the owner's bug of 2026-12-29), and worn relics are not in the
## panel's bag: an arm's candidates are the relic slots' own.
func test_equipment_puts_a_worn_relic_on_an_arm_and_offers_no_unworn_one() -> void:
	for id: StringName in [&"glimmer_cape", &"ember_ward", &"thistledown"]:
		check(_wizard.inventory.add(ItemStack.of(ItemKinds.RELIC, id, 1)), "%s taken" % id)
	_frame()
	var screen: EquipmentScript = _open_arm(2)
	check_equal(screen.targets(), ["relic0"] as Array[String], "the worn active relic alone: not the ward, nor the one in the bag")
	_press(&"accept")
	_frame()
	check_equal([_wizard.inventory.quick_id(0), _wizard.inventory.quick_id(2)], [&"", &"glimmer_cape"], "moved to the arm chosen")


func test_the_panel_hears_a_recharge_for_the_slot_bound_to_it() -> void:
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 1)), "a potion, auto-bound up")
	_frame()
	_bus.item_recharging.emit(0, POTIONS, &"healing", 1.0, 2.0)
	var cross: QuickCrossScript = _cross()
	for _step in 3:
		_frame()
	check_equal(cross.recharge_rows(0), 4, "half its cooldown left: half the icon shut")
	check_equal(cross.recharge_rows(1), 0, "another arm untouched")
	_bus.item_recharging.emit(0, POTIONS, &"healing", 0.0, 2.0)
	for _step in 3:
		_frame()
	check_equal(cross.recharge_rows(0), 0, "ready: open")


## The 2x2 block (HUD redesign H3, B "Dock"): every cell inside the block, none over another, and each
## slot's tick on its cell's side its d-pad direction points to, on the block's outside (told by place
## and shape, not colour).
func test_each_slot_sits_in_the_block_with_its_direction_on_the_outside() -> void:
	var block := Rect2(Vector2.ZERO, Vector2(QuickCrossScript.SIDE, QuickCrossScript.SIDE))
	var inside: Rect2 = block.grow(-float(QuickCrossScript.TICK_ROOM))
	for slot in QuickCrossScript.SLOTS:
		var cell := Rect2(Vector2(QuickCrossScript.AT[slot]), Vector2(QuickCrossScript.CELL, QuickCrossScript.CELL))
		check(inside.encloses(cell), "slot %d's cell inside the ticks' room" % slot)
		for other in QuickCrossScript.SLOTS:
			if other != slot:
				check(not cell.intersects(Rect2(Vector2(QuickCrossScript.AT[other]), cell.size)), "slot %d's cell clear of slot %d's" % [slot, other])
		var way: Vector2i = QuickCrossScript.WAYS[slot]
		var edge: float = cell.position.x if way.x < 0 else (cell.end.x if way.x > 0 else (cell.position.y if way.y < 0 else cell.end.y))
		var outer: float = inside.position.x if way.x < 0 else (inside.end.x if way.x > 0 else (inside.position.y if way.y < 0 else inside.end.y))
		check_equal(edge, outer, "slot %d's tick on the block's outside, the way its arm points" % slot)
	check_equal(QuickCrossScript.WAYS, [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)], "the slots are the d-pad's arms: up, right, down, left")


