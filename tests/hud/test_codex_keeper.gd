extends "res://tests/support/suite.gd"
## The codex keeper (hud/panels/codex_keeper.gd; meta progression MP12, docs/milestones/
## meta-progression.md, "The codex"): a reaction a seat's spell fires, a foe a seat downs and a combo a
## seat's staffs make (MP12b, `combo_cast`) are
## recorded the first time on the save, in runs only (never in the hub, a dev run or while a replay
## plays), each with its toast; a page's milestones pay their Runedust once, handed to the save keeper,
## which writes the seen ids, the milestones and the Runedust as changes; a codex page read at its place
## opens the seat's reader, unknown entries hidden, and B closes it.

const EventsScript := preload("res://core/events/events.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const SaveKeeperScript := preload("res://hud/panels/save_keeper.gd")
const CodexKeeperScript := preload("res://hud/panels/codex_keeper.gd")
const PREFIX: String = "user://test_codex_keeper_slot_"


## A keeper whose seats are the actor ids 0 to 3 (no actor table needed).
class SeatKeeper extends CodexKeeperScript:
	func _seat_of(caster: int) -> int:
		return caster if caster >= 0 and caster < 4 else ActorsScript.NONE


## A frames service that plays a replay (a guest's machine).
class PlayingFrames extends FramesScript:
	func is_playing() -> bool:
		return true


## A downed foe's body: its enemy data.
class FakeFoe extends Node:
	var data: EnemyBase = null


var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _keeper: SeatKeeper
var _seen: Array[StringName] = []
var _paid: Array = []


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_input = own(InputManagerScript.new()) as InputManagerScript
	_input.events = _bus
	_focus = own(UIFocusScript.new()) as UIFocusScript
	_focus.input = _input
	_focus.events = _bus
	_focus._ready()
	_input.add_virtual_device(0)
	_keeper = SeatKeeper.new()
	root.add_child(own(_keeper))
	_keeper.set_process(false)
	_keeper.bind(_bus, null, root.get_node("Registry"), null, _focus, _input)
	_keeper.take([] as Array[StringName], [] as Array[StringName])
	_seen = []
	_paid = []
	_keeper.entry_seen.connect(func(id: StringName) -> void: _seen.append(id))
	_keeper.milestone_reached.connect(func(id: StringName, runedust: int) -> void: _paid.append([id, runedust]))


func _reactions() -> Array[StringName]:
	var page := root.get_node("Registry").call(&"get_resource", CodexPage.FOLDER, &"reactions") as CodexPage
	var ids: Array[StringName] = []
	for entry: CodexEntry in _keeper.entries_of(page):
		ids.append(entry.id)
	return ids


func test_only_a_run_records() -> void:
	_bus.reaction_triggered.emit(0, &"shatter", Vector2.ZERO, -1)
	check(_seen.is_empty(), "nothing in the hub (training dummies, the cheat code)")
	_bus.run_begun.emit(&"crypt", 1)
	_bus.reaction_triggered.emit(ActorsScript.NONE, &"shatter", Vector2.ZERO, -1)
	check(_seen.is_empty(), "nobody's reaction: nothing")
	_bus.reaction_triggered.emit(0, &"shatter", Vector2.ZERO, -1)
	check_equal(_seen, [&"reaction:shatter"] as Array[StringName], "a seat's reaction in a run, once")
	check_equal(_keeper.toast().showing(), "New in the codex: Shatter", "its toast")
	_bus.reaction_triggered.emit(1, &"shatter", Vector2.ZERO, -1)
	check_equal(_seen.size(), 1, "seen already: nothing more")
	_bus.reaction_triggered.emit(0, &"no_such_reaction", Vector2.ZERO, -1)
	check_equal(_seen.size(), 1, "what no page lists is not kept")
	var foe := FakeFoe.new()
	foe.data = root.get_node("Registry").call(&"get_resource", &"bosses", &"old_broom") as EnemyBase
	_bus.enemy_died.emit(2, foe, Vector2.ZERO, -1)
	foe.free()
	check(_seen.has(&"foe:old_broom"), "a boss a seat downed")
	check_equal(_keeper.toast().waiting(), 1, "its toast waits its turn")
	_bus.run_ended.emit(true)
	_bus.reaction_triggered.emit(0, &"thaw", Vector2.ZERO, -1)
	check(not _keeper.is_seen(CodexSource.REACTION, &"thaw"), "nothing after the run's end")


func test_a_combo_is_recorded_once() -> void:
	_bus.combo_cast.emit(0, &"burning_bolt")
	check(_seen.is_empty(), "nothing in the hub")
	_bus.run_begun.emit(&"crypt", 1)
	_bus.combo_cast.emit(ActorsScript.NONE, &"burning_bolt")
	check(_seen.is_empty(), "nobody's staff: nothing")
	_bus.combo_cast.emit(0, &"burning_bolt")
	check_equal(_seen, [&"combo:burning_bolt"] as Array[StringName], "a seat's combo in a run")
	check_equal(_keeper.toast().showing(), "New in the codex: Burning bolt", "its toast")
	_bus.combo_cast.emit(0, &"burning_bolt")
	_bus.combo_cast.emit(1, &"burning_bolt")
	check_equal(_seen.size(), 1, "told again (each staff built): recorded once")
	_bus.combo_cast.emit(0, &"no_such_combo")
	check_equal(_seen.size(), 1, "what no page lists is not kept")
	var page := root.get_node("Registry").call(&"get_resource", CodexPage.FOLDER, &"combos") as CodexPage
	check_equal(_keeper.seen_on(page), 1, "the combos page has one found")


func test_a_dev_run_or_a_replay_records_nothing() -> void:
	_bus.run_begun.emit(&"crypt", 1)
	_bus.dev_run_marked.emit()
	_bus.reaction_triggered.emit(0, &"shatter", Vector2.ZERO, -1)
	check(_seen.is_empty(), "a dev run: nothing")
	_bus.hub_changed.emit(true)
	_bus.run_begun.emit(&"crypt", 1)
	_bus.reaction_triggered.emit(0, &"shatter", Vector2.ZERO, -1)
	check_equal(_seen.size(), 1, "the next landing's run records again")
	_keeper.frames = own(PlayingFrames.new()) as FramesScript
	_bus.reaction_triggered.emit(0, &"thaw", Vector2.ZERO, -1)
	check_equal(_seen.size(), 1, "a replay playing: nothing")


func test_the_save_s_codex_is_known() -> void:
	_keeper.take([&"reaction:shatter"] as Array[StringName], [] as Array[StringName])
	_bus.run_begun.emit(&"crypt", 1)
	_bus.reaction_triggered.emit(0, &"shatter", Vector2.ZERO, -1)
	check(_seen.is_empty(), "seen on this save before")
	_keeper.take([] as Array[StringName], [] as Array[StringName], false)
	_bus.run_begun.emit(&"crypt", 1)
	_bus.reaction_triggered.emit(0, &"thaw", Vector2.ZERO, -1)
	check(_seen.is_empty(), "no slot in play: nothing")


func test_milestones_pay_once() -> void:
	var ids: Array[StringName] = _reactions()
	check(ids.size() >= 5, "five reactions to find")
	_keeper.take([] as Array[StringName], [&"codex_reactions_5"] as Array[StringName])
	_bus.run_begun.emit(&"crypt", 1)
	for at in 5:
		_keeper.find(CodexSource.REACTION, ids[at])
	check(_paid.is_empty(), "a milestone reached on this save before pays nothing")
	_keeper.take([] as Array[StringName], [] as Array[StringName])
	_bus.run_begun.emit(&"crypt", 1)
	for at in 4:
		_keeper.find(CodexSource.REACTION, ids[at])
	check(_paid.is_empty(), "four: nothing yet")
	_keeper.find(CodexSource.REACTION, ids[4])
	check_equal(_paid, [[&"codex_reactions_5", 10]], "five: 10 Runedust")
	_keeper.find(CodexSource.REACTION, ids[4])
	check_equal(_paid.size(), 1, "once")
	for id: StringName in ids:
		_keeper.find(CodexSource.REACTION, id)
	check(_paid.back() == [&"codex_reactions_full", 30], "the whole page: 30 (%s)" % [_paid])


func test_the_save_keeper_writes_the_codex() -> void:
	var slots := SaveSlots.new(PREFIX)
	slots.delete(0)
	slots.create(0)
	var saver := SaveKeeperScript.new()
	root.add_child(own(saver))
	saver.bind(_bus, null, root.get_node("Registry") as SaveKeeperScript.RegistryScript, slots)
	saver.set_process(false)
	var told: Array[int] = []
	saver.runedust_told.connect(func(balance: int) -> void: told.append(balance))
	slots.open(0).add_meta_id(SaveMeta.CODEX_SEEN, &"reaction:shatter")
	_bus.save_slot_chosen.emit(0)
	check(saver.codex != null and saver.codex.is_seen(CodexSource.REACTION, &"shatter"), "the slot's codex handed over as it is chosen")
	_bus.run_begun.emit(&"crypt", 1)
	var ids: Array[StringName] = _reactions()
	for at in 5:
		saver.codex.find(CodexSource.REACTION, ids[at])
	var meta: SaveMeta = slots.open(0).meta()
	check_equal(meta.ids(SaveMeta.CODEX_SEEN).size(), 5, "each entry seen, once")
	check(meta.has(SaveMeta.MILESTONES, &"codex_reactions_5"), "the milestone kept")
	check_equal(meta.runedust, 10, "its Runedust added")
	check_equal(told.back(), 10, "and told")
	_bus.main_menu_requested.emit(0)
	check(not saver.codex.records(), "back at the main menu nothing records")
	saver.frames = own(PlayingFrames.new()) as FramesScript
	saver._on_milestone_reached(&"codex_foes_5", 10)
	check_equal(slots.open(0).meta().runedust, 10, "nothing written while a replay plays")
	slots.delete(0)


func test_a_page_read_opens_the_seat_s_reader() -> void:
	_keeper.take([&"reaction:thaw"] as Array[StringName], [] as Array[StringName])
	_bus.place_act_done.emit(0, CodexPage.PLACE, &"reactions", "Only in the hub")
	check(not _keeper.menu(0).is_open(), "an act refused opens nothing")
	_bus.place_act_done.emit(0, &"runekeeper", &"full_purse", "")
	check(not _keeper.menu(0).is_open(), "another place's act opens nothing")
	_bus.place_act_done.emit(0, CodexPage.PLACE, &"reactions", "")
	var reader := _keeper.menu(0)
	check(reader.is_open() and reader.page().id == &"reactions", "its page, for its seat")
	check_equal(reader.found(), 1, "one found")
	var thaw: int = _reactions().find(&"thaw")
	check(reader.shows_seen(thaw) and reader.words_of(thaw) == "Thaw", "a seen entry: its name")
	check_equal(reader.words_of(0 if thaw != 0 else 1), "???", "an unknown one: hidden")
	for frame in 30:
		reader.step(1.0 / 60.0)
	check(not reader.is_moving(), "it settles")
	reader.move(1)
	check_equal(reader.picked(), 1, "down picks the next")
	reader.move(-1)
	reader.move(-1)
	check_equal(reader.picked(), reader.entry_count() - 1, "a fresh press past the top goes round")
	_focus.cancel(0)
	check(not reader.is_open(), "B closes it")


## A boss beaten (kept staffs KS5) has a line: what it left, or that it will from now on; none of a mini boss, nor where
## this machine's save takes nothing (the hub, a replay).
func test_a_boss_beaten_has_its_line() -> void:
	_bus.boss_beaten.emit(1, &"castaway", 2, 20, Vector2.ZERO)
	check_equal(_keeper.toast().showing(), "", "not out of a run")
	_bus.run_begun.emit(&"chambers", 1)
	_bus.boss_beaten.emit(1, &"rake", 0, 0, Vector2.ZERO)
	check_equal(_keeper.toast().showing(), "", "a mini boss leaves none")
	_bus.boss_beaten.emit(1, &"castaway", 2, 20, Vector2.ZERO)
	check_equal(_keeper.toast().showing(), "Heartwood from The Castaway", "what it left")
	_bus.boss_beaten.emit(1, &"shears", 0, 0, Vector2.ZERO)
	check_equal(_keeper.toast().waiting(), 1, "the first time of another waits its turn")
	_keeper.toast().drop()
	_bus.boss_beaten.emit(1, &"shears", 0, 0, Vector2.ZERO)
	check_equal(_keeper.toast().showing(), "Beaten for the first time: The Shears. Heartwood from now on", "and its words")
	_keeper.toast().drop()
	_keeper.frames = own(PlayingFrames.new()) as FramesScript
	_bus.boss_beaten.emit(1, &"castaway", 2, 20, Vector2.ZERO)
	check_equal(_keeper.toast().showing(), "", "nor in a replay")
