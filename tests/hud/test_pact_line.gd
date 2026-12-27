extends "res://tests/support/suite.gd"
## The circle's line (hud/panels/pact_line.gd; meta progression MP13, "Pacts"): while any pact is on
## and the hub's stone stands it says which, by their names in the stone's order ("Pacts: Thin Veil,
## Lean Purse"), under the stone's top middle; it fades in and out (Smooth), keeps its words while
## fading out, and shows none with no pact on, no stone, or the party rising or departing.

const EventsScript := preload("res://core/events/events.gd")
const PactLineScript := preload("res://hud/panels/pact_line.gd")

const DT: float = 1.0 / 60.0
const STONE_AT: Vector2 = Vector2(200, 150)

var _bus: EventsScript
var _line: PactLineScript


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_line = PactLineScript.new()
	root.add_child(_line)
	own(_line)
	_line.bind(_bus, root.get_node("Registry"))


func _frames(count: int) -> void:
	for i in count:
		_line.step(DT, Transform2D.IDENTITY)


func _pacts(ids: Array[StringName]) -> void:
	_bus.pacts_changed.emit(ids)


func test_it_names_the_pacts_on_at_the_stone() -> void:
	_bus.start_stone_placed.emit(true, STONE_AT)
	_pacts([&"lean_purse", &"thin_veil"] as Array[StringName])
	check_equal(_line.words(), "Pacts: Thin Veil, Lean Purse", "the names, in the stone's order")
	_frames(1)
	check(_line.visible and _line.shown() > 0.0 and _line.shown() < 1.0, "fading in, never popping")
	_frames(30)
	check(is_equal_approx(_line.shown(), 1.0), "then whole")
	check(absf(_line.position.x + _line.size.x * 0.5 - STONE_AT.x) <= 1.0 and _line.position.y > STONE_AT.y, "centred under the stone's top middle")


func test_it_fades_out_keeping_its_words_when_no_pact_is_on() -> void:
	_bus.start_stone_placed.emit(true, STONE_AT)
	_pacts([&"brittle_staff"] as Array[StringName])
	_frames(30)
	var width: float = _line.size.x
	_pacts([] as Array[StringName])
	check_equal(_line.words(), "", "nothing to say")
	_frames(2)
	check(_line.visible and _line.shown() < 1.0, "fading out")
	check(is_equal_approx(_line.size.x, width), "its last words kept while it fades")
	_frames(30)
	check(not _line.visible, "gone")


func test_none_without_the_stone_or_while_the_party_departs() -> void:
	_pacts([&"thin_veil"] as Array[StringName])
	_frames(30)
	check(not _line.visible, "no stone standing: none")
	_bus.start_stone_placed.emit(true, STONE_AT)
	_frames(30)
	check(_line.visible, "the stone stands: shown")
	_bus.run_departure_changed.emit(true)
	_frames(30)
	check(not _line.visible, "none as the party departs")
	_bus.run_departure_changed.emit(false)
	_bus.party_rising.emit(true)
	_frames(30)
	check(not _line.visible, "none as it rises")


func test_an_unknown_id_is_said_in_words() -> void:
	check_equal(PactLineScript.names_of([&"old_oath"] as Array[StringName], null), "Old Oath", "no registry: its id in words")


func test_new_words_cross_over_through_a_fade_never_a_jump() -> void:
	_bus.start_stone_placed.emit(true, STONE_AT)
	_pacts([&"thin_veil"] as Array[StringName])
	_frames(30)
	var width: float = _line.size.x
	_pacts([&"lean_purse", &"thin_veil"] as Array[StringName])
	_frames(2)
	check(is_equal_approx(_line.size.x, width) and _line.shown() < 1.0, "the old words fade out first, as they were")
	_frames(30)
	check(_line.size.x > width and is_equal_approx(_line.shown(), 1.0), "then the new fade in, wider")


func test_the_perks_set_are_a_line_under_the_pacts() -> void:
	_bus.start_stone_placed.emit(true, STONE_AT)
	_bus.perks_changed.emit([&"dowsing_rod"] as Array[StringName])
	check_equal(_line.words(), "Perks: Dowsing Rod", "perks alone: their line alone")
	_frames(30)
	check(_line.visible and is_equal_approx(_line.shown(), 1.0), "shown with no pact on")
	var one_line: float = _line.size.y
	_pacts([&"thin_veil"] as Array[StringName])
	check_equal(_line.words(), "Pacts: Thin Veil\nPerks: Dowsing Rod", "the pacts first, the perks under them")
	_frames(60)
	var line_height: float = one_line - PactLineScript.PAD.y * 2.0
	check(is_equal_approx(_line.size.y, one_line + line_height), "a line taller: two lines (%s, one %s)" % [_line.size.y, one_line])
	_bus.perks_changed.emit([] as Array[StringName])
	_pacts([] as Array[StringName])
	_frames(30)
	check(not _line.visible, "nothing on: gone")


func test_perks_are_named_by_group() -> void:
	check_equal(PactLineScript.perk_names_of([&"pocket_key", &"dowsing_rod"] as Array[StringName], root.get_node("Registry")), "Pocket Key, Dowsing Rod", "the satchel's order within a group")
	check_equal(PactLineScript.perk_names_of([&"stray_perk"] as Array[StringName], null), "Stray Perk", "no registry: its id in words")


## A registry with a run whose last foe waits, and the deed that wakes it.
class Awake extends RefCounted:
	var run := RunDefinition.new()
	var deed := DeedRule.new()

	func _init() -> void:
		run.last_foe = &"wizard"
		run.last_foe_waits = true
		deed.id = &"beat_it"
		deed.wakes = true

	func get_resource(_folder: StringName, id: StringName) -> Resource:
		return run if id == &"crypt" else null

	func get_all(_folder: StringName) -> Array[Resource]:
		return [deed] as Array[Resource]


func test_it_says_what_the_run_is_won_by_where_the_last_foe_is_awake() -> void:
	var line: PactLineScript = own(PactLineScript.new()) as PactLineScript
	root.add_child(line)
	line.bind(_bus, Awake.new())
	_bus.start_stone_placed.emit(true, STONE_AT)
	_bus.run_switch_changed.emit(true, Vector2.ZERO, &"crypt", &"chambers")
	var meta := RunMeta.new()
	_bus.hub_meta_told.emit(meta)
	check(line.words() == "" and not line.wants(), "asleep: nothing said")
	meta.add(RunMeta.DEEDS, &"beat_it")
	_bus.hub_meta_told.emit(meta)
	check_equal(line.words(), "The wizard is awake. This run is won when he falls.", "awake")
	check(line.wants(), "shown with no pact on")
	_bus.run_switch_changed.emit(true, Vector2.ZERO, &"chambers", &"crypt")
	check_equal(line.words(), "", "another run has none")
