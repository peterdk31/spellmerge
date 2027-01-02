extends "res://tests/support/suite.gd"
## The save keeper (hud/panels/save_keeper.gd; save slots, the owner's decisions of 2026-12-04): the
## playtime is counted while a slot is in play and written at a run's end, back at the main menu and
## when another slot is chosen, never while paused or unfocused, and shown on the slot's card; a run's
## stats are written from `run_summary_told` after the tick's steps (a summary told inside the steps
## is kept until `ViewLater.run`), never by a machine playing a replay, never to an unused slot. The
## meta progression's changes (MP5: `deed_done`, `currency_changed` of Runedust) are written the same
## way, as changes, never totals; the slot's Runedust balance is told as it changes and a slot is chosen
## (MP5d, the hub's counter).

const EventsScript := preload("res://core/events/events.gd")
const KeeperScript := preload("res://hud/panels/save_keeper.gd")
const CardScript := preload("res://hud/menus/save_picker/save_slot_card.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const PREFIX: String = "user://test_save_keeper_slot_"


## A frames service that plays a replay (a guest's machine, a replay watched).
class PlayingFrames extends FramesScript:
	func is_playing() -> bool:
		return true

var _bus: EventsScript
var _slots: SaveSlots
var _keeper: KeeperScript


func before_each() -> void:
	_slots = SaveSlots.new(PREFIX)
	_clean()
	_bus = own(EventsScript.new()) as EventsScript
	_keeper = KeeperScript.new()
	root.add_child(own(_keeper))
	_keeper.bind(_bus, null, root.get_node_or_null("Registry") as KeeperScript.RegistryScript, _slots)
	_keeper.set_process(false)


func after_each() -> void:
	_clean()


func _clean() -> void:
	for slot in SaveSlots.COUNT:
		_slots.delete(slot)


func _rows(rooms: Array, victory: bool) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for seat in rooms.size():
		rows.append({"seat": seat, "victory": victory, "run": &"crypt", "stats": {"rooms": rooms[seat]}})
	return rows


func test_playtime_is_counted_saved_and_shown() -> void:
	_slots.create(0)
	_bus.save_slot_chosen.emit(0)
	for frame in 100:
		_keeper._process(0.1)
	check_equal(_slots.open(0).playtime(), 0.0, "not written every frame")
	_bus.main_menu_requested.emit(0)
	check(is_equal_approx(_slots.open(0).playtime(), 10.0), "written back at the main menu (%.2f s)" % _slots.open(0).playtime())
	for frame in 10:
		_keeper._process(1.0)
	check_equal(_keeper.unsaved, 0.0, "nothing counted at the menu")
	_bus.save_slot_chosen.emit(0)
	_keeper._process(5.0)
	check(is_equal_approx(_keeper.unsaved, KeeperScript.MAX_FRAME), "a long frame adds at most MAX_FRAME")
	_slots.create(1)
	_bus.save_slot_chosen.emit(1)
	check(is_equal_approx(_slots.open(0).playtime(), 10.0 + KeeperScript.MAX_FRAME), "another slot chosen writes the first's")
	_slots.open(0).add_playtime(3.0 * 3600.0 + 20.0 * 60.0 - _slots.open(0).playtime())
	check(CardScript.words_of(_slots.summary(0)).contains("\n3h 20m · played "), "the card shows it: %s" % CardScript.words_of(_slots.summary(0)))
	check_equal(CardScript.time_of(45.0 * 60.0), "45m", "under an hour in minutes")
	check(not CardScript.words_of(_slots.summary(1)).contains("0m"), "under a minute, none shown")


func test_playtime_is_not_counted_while_paused_or_unfocused() -> void:
	_slots.create(0)
	_bus.save_slot_chosen.emit(0)
	check_equal(_keeper.process_mode, Node.PROCESS_MODE_PAUSABLE, "the keeper stops with the paused tree")
	_keeper.set_process(true)
	paused = true
	for frame in 5:
		await process_frame
	check_equal(_keeper.unsaved, 0.0, "nothing counted while paused")
	paused = false
	_keeper.set_process(false)
	_keeper._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_keeper._process(0.2)
	check_equal(_keeper.unsaved, 0.0, "nor while the window has lost the focus")
	_keeper._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_keeper._process(0.2)
	check(_keeper.unsaved > 0.0, "counted again with the focus back")


func test_a_runs_stats_are_written_after_the_steps() -> void:
	_slots.create(0)
	_bus.save_slot_chosen.emit(0)
	_keeper._process(0.2)
	ViewLater.holding = true
	_bus.run_summary_told.emit(_rows([2, 3], true))
	check_equal(_slots.open(0).runs(), 0, "told inside the steps, nothing is written yet")
	ViewLater.run()
	var save: SaveFile = _slots.open(0)
	check_equal(save.runs(), 1, "after the steps the run is counted")
	check_equal(save.wins(), 1, "a win")
	check_equal(save.best_rooms(), 3, "the most rooms a seat cleared")
	check_equal(save.best_place(), "The Crypt", "with the run's name")
	check(save.playtime() > 0.0, "and the playtime is written with it")
	_bus.run_summary_told.emit(_rows([1], false))
	save = _slots.open(0)
	check_equal([save.runs(), save.wins(), save.best_rooms()], [2, 1, 3], "a worse loss is counted and keeps the best")


func test_no_stats_without_a_used_slot() -> void:
	_bus.save_slot_chosen.emit(SaveSlots.NONE)
	_bus.run_summary_told.emit(_rows([2], true))
	_bus.save_slot_chosen.emit(1)
	_bus.run_summary_told.emit(_rows([2], true))
	check(not _slots.is_used(1), "an unused slot is never written, nor made")


func test_a_deed_done_and_runedust_are_written_as_changes_after_the_steps() -> void:
	_slots.create(0)
	_bus.save_slot_chosen.emit(0)
	_slots.open(0).add_runedust(40)
	ViewLater.holding = true
	_bus.deed_done.emit(&"old_broom_downed")
	_bus.currency_changed.emit(&"runedust", 15)
	check(not _slots.open(0).meta().has(SaveMeta.DEEDS, &"old_broom_downed"), "told inside the steps, nothing is written yet")
	ViewLater.run()
	var meta: SaveMeta = _slots.open(0).meta()
	check(meta.has(SaveMeta.DEEDS, &"old_broom_downed"), "after the steps the deed is the save's")
	check_equal(meta.runedust, 55, "Runedust added to what the save held, never a total over it")
	_bus.currency_changed.emit(&"runedust", -20)
	_bus.currency_changed.emit(&"coins", 99)
	_bus.deed_done.emit(&"old_broom_downed")
	meta = _slots.open(0).meta()
	check_equal(meta.runedust, 35, "a payment's minus is a change too; another currency is none the save keeps")
	check_equal(meta.ids(SaveMeta.DEEDS), [&"old_broom_downed"] as Array[StringName], "a deed told again is kept once")


func test_no_meta_is_written_while_a_replay_plays_or_without_a_slot() -> void:
	_bus.currency_changed.emit(&"runedust", 10)
	_bus.deed_done.emit(&"old_broom_downed")
	check(not _slots.is_used(0), "no slot in play: nothing made")
	_slots.create(0)
	var playing := own(PlayingFrames.new()) as FramesScript
	_keeper.frames = playing
	_bus.save_slot_chosen.emit(0)
	_bus.currency_changed.emit(&"runedust", 10)
	_bus.deed_done.emit(&"old_broom_downed")
	check(_slots.open(0).meta().is_empty(), "a machine playing a replay writes nothing: a guest's save gains nothing")
	_keeper.frames = null


func test_the_runedust_balance_is_told_as_it_changes_and_a_slot_is_chosen() -> void:
	var told: Array[int] = []
	_keeper.runedust_told.connect(func(balance: int) -> void: told.append(balance))
	check_equal([_keeper.runedust(), _keeper.has_slot()], [0, false], "no slot in play: none")
	_slots.create(1)
	_slots.open(1).add_runedust(30)
	_bus.save_slot_chosen.emit(1)
	check_equal([_keeper.runedust(), _keeper.has_slot(), told], [30, true, [30]], "a slot chosen: its balance read and told")
	ViewLater.holding = true
	_bus.currency_changed.emit(&"runedust", 15)
	check_equal(told, [30] as Array[int], "told inside the steps: nothing yet")
	ViewLater.run()
	check_equal(told, [30, 45] as Array[int], "after the steps: the new balance, read from the save")
	_bus.currency_changed.emit(&"coins", 5)
	check_equal(told.size(), 2, "another currency tells nothing")


func test_a_boon_built_raises_the_slot_s_rank_after_the_steps() -> void:
	_slots.create(0)
	_bus.save_slot_chosen.emit(0)
	ViewLater.holding = true
	_bus.meta_built.emit(&"full_purse", 2)
	check_equal(_slots.open(0).meta().rank_of(&"full_purse"), 0, "told inside the steps, nothing is written yet")
	ViewLater.run()
	check_equal(_slots.open(0).meta().rank_of(&"full_purse"), 2, "after the steps the rank is the save's (meta progression MP6)")
	_bus.meta_built.emit(&"full_purse", 1)
	check_equal(_slots.open(0).meta().rank_of(&"full_purse"), 2, "a rank is never lowered")


## A folk rescued in a run (meta progression MP8, `folk_rescued`, Progression's) is the slot's after the
## steps, once, so the next landing has its islet ready; an islet raised (MP7) the same.
func test_a_folk_rescued_and_an_islet_raised_are_written_after_the_steps() -> void:
	_slots.create(0)
	_bus.save_slot_chosen.emit(0)
	ViewLater.holding = true
	_bus.folk_rescued.emit(1, &"wright")
	check(not _slots.open(0).meta().has(SaveMeta.FOLK, &"wright"), "told inside the steps, nothing is written yet")
	ViewLater.run()
	check(_slots.open(0).meta().has(SaveMeta.FOLK, &"wright"), "after the steps the folk is the save's")
	_bus.folk_rescued.emit(0, &"wright")
	_bus.islet_raised.emit(&"wright_islet")
	var meta: SaveMeta = _slots.open(0).meta()
	check_equal(meta.ids(SaveMeta.FOLK), [&"wright"] as Array[StringName], "told again, kept once")
	check(meta.has(SaveMeta.ISLETS, &"wright_islet"), "its islet raised is kept too")


## A blueprint kept in a run (meta progression MP9, `blueprint_kept`, Progression's) is the slot's after
## the steps, once, so the blueprint table lists it from the next landing.
func test_a_blueprint_kept_is_written_after_the_steps() -> void:
	_slots.create(0)
	_bus.save_slot_chosen.emit(0)
	ViewLater.holding = true
	_bus.blueprint_kept.emit(1, &"frost")
	check(not _slots.open(0).meta().has(SaveMeta.BLUEPRINTS, &"frost"), "told inside the steps, nothing is written yet")
	ViewLater.run()
	check(_slots.open(0).meta().has(SaveMeta.BLUEPRINTS, &"frost"), "after the steps the blueprint is the save's")
	_bus.blueprint_kept.emit(0, &"frost")
	check_equal(_slots.open(0).meta().ids(SaveMeta.BLUEPRINTS), [&"frost"] as Array[StringName], "told again, kept once")
	check_equal(_slots.open(0).meta().rank_of(&"frost"), 0, "found, not built: built only at the table")


## A staff sent home (kept staffs KS3, `staff_sent_home`) hangs on the slot's rack once its run is over (or its file
## knows, test_run_keeper.gd), once, and on a full rack in the place of the one that comes down.
func test_a_staff_sent_home_hangs_on_the_rack_as_the_run_ends() -> void:
	_slots.create(0)
	_bus.save_slot_chosen.emit(0)
	var first: KeptStaff = KeptStaff.of(ItemStack.of_staff(load("res://content/wizard/staffs/curl/curl.tres") as StaffBase), 7)
	var second: KeptStaff = KeptStaff.of(ItemStack.of_staff(load("res://content/wizard/staffs/star/star.tres") as StaffBase), 7)
	_bus.staff_sent_home.emit(1, first, null, Vector2.ZERO)
	check_equal(_slots.open(0).meta().rack.size(), 0, "nothing is kept of no run")
	_bus.run_begun.emit(&"run", 2)
	var over: Array[Dictionary] = [{"run": &"run", "seed": 7, "stats": {}}]
	_bus.staff_sent_home.emit(1, first, null, Vector2.ZERO)
	_bus.staff_sent_home.emit(1, first, null, Vector2.ZERO)
	check_equal(_slots.open(0).meta().rack.size(), 0, "not while the run can go back to before it")
	_bus.run_summary_told.emit(over)
	var hung: Array[KeptStaff] = _slots.open(0).meta().rack
	check(hung.size() == 1 and hung[0].equals(first), "whoever's it was, it hangs there, once")
	_bus.staff_sent_home.emit(0, second, first, Vector2.ZERO)
	_bus.run_summary_told.emit(over)
	hung = _slots.open(0).meta().rack
	check(hung.size() == 1 and hung[0].equals(second), "the other in the first's place")


## A staff grown at the hub's rack (kept staffs KS6, `staff_grown`) is the slot's after the steps, paid for, and the balances
## are told again.
func test_a_staff_grown_is_written_with_its_price() -> void:
	_slots.create(0)
	_bus.save_slot_chosen.emit(0)
	var staff: KeptStaff = KeptStaff.of(ItemStack.of_staff(load("res://content/wizard/staffs/curl/curl.tres") as StaffBase), 7)
	_slots.open(0).hang_staff(staff)
	_slots.open(0).beat_boss(5, &"old_broom", 30, 1)
	var told: Array[int] = []
	_keeper.runedust_told.connect(func(balance: int) -> void: told.append(balance))
	var grown: KeptStaff = staff.grown(&"max_mana", 870.0, 20)
	_bus.staff_grown.emit(0, grown)
	check_equal(_slots.open(0).meta().heartwood, 10, "paid")
	check(_slots.open(0).meta().rack[0].equals(grown), "and grown")
	check_equal(told.size(), 1, "the counters are told")


## A staff behind a deed that lay in a chest (`find_kept`, Progression's) is the slot's finds after the steps, and what
## a run is started by has it: its first was sure, the next is not.
func test_a_find_kept_is_written_after_the_steps() -> void:
	_slots.create(0)
	_bus.save_slot_chosen.emit(0)
	ViewLater.holding = true
	_bus.find_kept.emit(&"favourite_staff")
	check(not _slots.open(0).meta().has(SaveMeta.FINDS, &"favourite_staff"), "told inside the steps, nothing is written yet")
	ViewLater.run()
	_bus.find_kept.emit(&"favourite_staff")
	check_equal(_slots.open(0).meta().ids(SaveMeta.FINDS), [&"favourite_staff"] as Array[StringName], "after the steps it is the save's, once")
	check(RunMeta.SETS.has(SaveMeta.FINDS), "and a run carries it")


## A pact turned on or off (meta progression MP13b, `pact_turned`, Progression's; the owner's "Stay
## on") is kept in the slot's `[meta]` pacts on after the steps, a change each: on added once, off taken
## out, the rest left; a save read again has them, and a landing's meta (as `Run.meta_now` copies the
## save's sets a run carries) has them on.
func test_the_pacts_on_are_kept_in_the_save_and_a_reload_has_them() -> void:
	_slots.create(0)
	_bus.save_slot_chosen.emit(0)
	ViewLater.holding = true
	_bus.pact_turned.emit(&"thin_veil", true)
	check(not _slots.open(0).meta().has(SaveMeta.PACTS_ON, &"thin_veil"), "told inside the steps, nothing is written yet")
	ViewLater.run()
	_bus.pact_turned.emit(&"brittle_staff", true)
	_bus.pact_turned.emit(&"thin_veil", true)
	var reloaded: SaveMeta = SaveSlots.new(PREFIX).open(0).meta()
	check_equal(reloaded.ids(SaveMeta.PACTS_ON), [&"thin_veil", &"brittle_staff"] as Array[StringName], "both on, kept once, read again from the file")
	_bus.pact_turned.emit(&"thin_veil", false)
	_bus.pact_turned.emit(&"lean_purse", false)
	reloaded = SaveSlots.new(PREFIX).open(0).meta()
	check_equal(reloaded.ids(SaveMeta.PACTS_ON), [&"brittle_staff"] as Array[StringName], "one turned off taken out; one never on changes nothing")
	var landing := RunMeta.new()
	for kind: StringName in SaveMeta.SETS:
		if RunMeta.SETS.has(kind):
			for id: StringName in reloaded.ids(kind):
				landing.add(kind, id)
	check_equal(landing.ids(RunMeta.PACTS_ON), [&"brittle_staff"] as Array[StringName], "a landing's meta has it on")


## A perk set or taken off (meta progression MP14b, `perk_turned`, Progression's; the orchestrator's
## answer of 2026-12-17: perks stay set as pacts stay on) is kept in the slot's `[meta]` perks set after
## the steps, a change each; a landing's meta has them set.
func test_the_perks_set_are_kept_in_the_save_and_a_reload_has_them() -> void:
	_slots.create(0)
	_bus.save_slot_chosen.emit(0)
	ViewLater.holding = true
	_bus.perk_turned.emit(&"dowsing_rod", true)
	check(not _slots.open(0).meta().has(SaveMeta.PERKS_ON, &"dowsing_rod"), "told inside the steps, nothing is written yet")
	ViewLater.run()
	_bus.perk_turned.emit(&"spare_rune", true)
	var reloaded: SaveMeta = SaveSlots.new(PREFIX).open(0).meta()
	check_equal(reloaded.ids(SaveMeta.PERKS_ON), [&"dowsing_rod", &"spare_rune"] as Array[StringName], "both set, read again from the file")
	_bus.perk_turned.emit(&"dowsing_rod", false)
	_bus.perk_turned.emit(&"pocket_key", true)
	reloaded = SaveSlots.new(PREFIX).open(0).meta()
	check_equal(reloaded.ids(SaveMeta.PERKS_ON), [&"spare_rune", &"pocket_key"] as Array[StringName], "one taken off for its rival")
	var landing := RunMeta.new()
	for kind: StringName in SaveMeta.SETS:
		if RunMeta.SETS.has(kind):
			for id: StringName in reloaded.ids(kind):
				landing.add(kind, id)
	check_equal(landing.ids(RunMeta.PERKS_ON), [&"pocket_key", &"spare_rune"] as Array[StringName], "a landing's meta has them set")


## A frames service of a machine that plays seats 1 and 2.
class SeatedFrames extends FramesScript:
	func screen_seats() -> int:
		return 0b0110


func test_a_guests_save_that_woke_the_last_foe_is_told_for_its_seats() -> void:
	var told: Array[int] = []
	_bus.waking_told_requested.connect(func(seat: int) -> void: told.append(seat))
	_keeper.frames = own(SeatedFrames.new()) as FramesScript
	_slots.create(0)
	# As the main menu's Join says it.
	_bus.save_slot_chosen.emit(SaveSlots.NONE)
	_bus.hub_meta_told.emit(RunMeta.new())
	check_equal(told, [] as Array[int], "its save has not")
	_slots.open(0).add_meta_id(SaveMeta.DEEDS, &"favourite_downed")
	_bus.seat_joined.emit(1)
	check_equal(told, [1, 2] as Array[int], "it has: each seat it plays, also one that came after the hub's meta")
	check_equal(_keeper.slot, SaveSlots.NONE, "and it still plays by no save of its own")
	told.clear()
	var woken := RunMeta.new()
	woken.waking = 0b0001
	_bus.hub_meta_told.emit(woken)
	var host := RunMeta.new()
	host.add(RunMeta.DEEDS, &"favourite_downed")
	_bus.hub_meta_told.emit(host)
	check_equal(told, [] as Array[int], "awake already: nothing to say")


## A boss's sign found out (docs/milestones/resistances.md) is kept in the slot, once, in a run only; the bar asks for those
## known. A guest (no slot) reads its machine's saves and writes none; a machine playing a replay writes none.
func test_a_bosss_sign_found_is_kept_and_known_next_time() -> void:
	_slots.create(0)
	_bus.save_slot_chosen.emit(0)
	_bus.boss_element_struck.emit(7, &"old_broom", &"fire")
	check_equal(_keeper.boss_signs_known(&"old_broom"), 0, "in no run nothing is kept")
	_bus.run_begun.emit(&"crypt", 1)
	_bus.boss_element_struck.emit(7, &"old_broom", &"frost")
	_bus.boss_element_struck.emit(7, &"old_broom", &"frost")
	check_equal(SaveSlots.new(PREFIX).open(0).meta().ids(SaveMeta.BOSS_SIGNS), [&"old_broom/frost"] as Array[StringName], "kept once, read again from the file")
	check_equal([_keeper.boss_signs_known(&"old_broom"), _keeper.boss_signs_known(&"rake")], [0b010, 0], "known for that boss only")
	_keeper.frames = own(PlayingFrames.new()) as FramesScript
	_bus.boss_element_struck.emit(7, &"rake", &"frost")
	check_equal(_keeper.boss_signs_known(&"rake"), 0, "a machine playing a replay keeps nothing")
	_keeper.frames = null
	_bus.dev_run_marked.emit()
	_bus.boss_element_struck.emit(7, &"rake", &"frost")
	check_equal(_keeper.boss_signs_known(&"rake"), 0, "a dev run finds nothing out")
	_bus.save_slot_chosen.emit(SaveSlots.NONE)
	_bus.boss_element_struck.emit(7, &"rake", &"frost")
	check_equal([_keeper.boss_signs_known(&"old_broom"), _keeper.boss_signs_known(&"rake")], [0b010, 0], "a guest knows what its own save does, and writes nothing")


## The Favourite's and the Wizard's staffs (`StaffBase.home_from`, `BossGifts`) hang on the rack as their boss falls, once,
## and come back with the next fall when they are not there.
func test_a_boss_s_staff_hangs_straight_on_the_rack() -> void:
	_slots.create(0)
	_bus.save_slot_chosen.emit(0)
	var given: Array[StringName] = []
	_bus.staff_given.connect(func(staff: KeptStaff) -> void: given.append(staff.id))
	_bus.boss_beaten.emit(5, &"old_broom", 0, 0, Vector2.ZERO)
	check(given.is_empty(), "no other boss gives one")
	_bus.boss_beaten.emit(5, &"favourite", 0, 0, Vector2.ZERO)
	_bus.boss_beaten.emit(5, &"wizard", 0, 0, Vector2.ZERO)
	_bus.boss_beaten.emit(6, &"favourite", 1, 0, Vector2.ZERO)
	check_equal(given, [&"crown", &"old_hat"] as Array[StringName], "each once")
	var rack: Array[KeptStaff] = _slots.open(0).meta().rack
	check_equal(rack.map(func(staff: KeptStaff) -> StringName: return staff.id), [&"crown", &"old_hat"], "both hang there")
	check(rack.all(func(staff: KeptStaff) -> bool: return staff.is_given()), "on hooks of their own")
	_slots.open(0).hang_staff(KeptStaff.of(ItemStack.of_staff(load("res://content/wizard/staffs/curl/curl.tres") as StaffBase), 7), rack[0])
	_bus.boss_beaten.emit(7, &"favourite", 2, 0, Vector2.ZERO)
	check_equal(given[-1], &"crown", "gone from the rack, it is back with the next fall")


## A save that beat them before they gave any has them as it is chosen, by its deeds too.
func test_an_older_save_gets_them_as_it_is_chosen() -> void:
	_slots.create(0)
	_slots.open(0).add_meta_id(SaveMeta.DEEDS, &"wizard_downed")
	_bus.save_slot_chosen.emit(0)
	check_equal(_slots.open(0).meta().rack.map(func(staff: KeptStaff) -> StringName: return staff.id), [&"old_hat"], "the Wizard's")
	_bus.save_slot_chosen.emit(0)
	check_equal(_slots.open(0).meta().rack.size(), 1, "once")


## Every staff that comes so names a boss there is, is in no boss's pick, and the rack has a hook for each.
func test_what_was_built_and_is_everyone_s_now_is_paid_back_once() -> void:
	var registry: Node = root.get_node("Registry")
	_slots.create(0)
	var save: SaveFile = _slots.open(0)
	save.add_runedust(5)
	# Built by an older game: a card of the core set (it has no blueprint), one still to build, an entry of the hub.
	save.raise_meta_rank(&"bolt", 1)
	save.raise_meta_rank(&"plow", 1)
	save.raise_meta_rank(&"vitality", 2)
	var price: int = BlueprintTable.rules_of(registry).blueprint_price(ContentPool.tier_of(registry.call("get_resource", &"spells", &"bolt")), 0)
	check(price > 0, "a blueprint costs something")
	var told: Array[int] = []
	_keeper.paid_back.connect(func(amount: int) -> void: told.append(amount))
	_bus.save_slot_chosen.emit(0)
	var kept: SaveMeta = _slots.open(0).meta()
	check_equal(kept.runedust, 5 + price, "the card's price is back")
	check_equal(kept.ranks(), {&"plow": 1, &"vitality": 2} as Dictionary[StringName, int], "and nothing else is touched")
	_bus.save_slot_chosen.emit(0)
	check_equal(_slots.open(0).meta().runedust, 5 + price, "once")
	check_equal(told, [price] as Array[int], "and it is said once")


func test_the_staffs_given_are_sound() -> void:
	var registry := root.get_node("Registry") as RegistryScript
	var many: int = 0
	for resource: Resource in registry.get_all(&"wizard"):
		var staff := resource as StaffBase
		if staff == null or staff.home_from == &"":
			continue
		many += 1
		check(staff.unique and registry.get_resource(&"bosses", staff.home_from) != null, "%s: a unique staff of a boss there is" % staff.id)
		for rules: Resource in registry.get_all(StaffRoll.FOLDER):
			check(not (rules as StaffRollRules).heads.has(staff), "%s: in no pick" % staff.id)
	check_equal(many, RunMeta.MOST_RACK - RunMeta.MOST_SENT, "a hook each")
