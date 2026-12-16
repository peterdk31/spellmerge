extends "res://tests/support/suite.gd"
## The armory hint (docs/milestones/run-loop.md, RL8; hud/panels/item_hints.gd): at an Armory stand the
## seat's hint says "Take" and the build's name with its play word, and A takes that build
## (`armory_of`); once it is the seat's pick a note says so and A takes nothing; walking off hides it;
## an item in reach comes first; at the stand of the seat's own pick A visits the Armory's place (MP11).

const EventsScript := preload("res://core/events/events.gd")
const ItemHintsScript := preload("res://hud/panels/item_hints.gd")
const ItemHintScript := preload("res://hud/widgets/item_hint.gd")

var _bus: EventsScript
var _hints: ItemHintsScript


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_hints = ItemHintsScript.new()
	_hints.registry = root.get_node("Registry")
	root.add_child(_hints)
	own(_hints)
	_hints.bind(_bus, null, null)


func _frame() -> void:
	_hints.step(1.0 / 60.0, [false, false, false, false], Transform2D.IDENTITY)


func test_at_a_stand_a_takes_its_build_until_it_is_the_pick() -> void:
	_bus.armory_near_changed.emit(1, &"warden", Vector2(100, 100))
	_frame()
	var hint: ItemHintScript = _hints.hint_of(1)
	check(hint.visible, "the hint shows")
	check_equal(hint.title(), "Take Warden", "it names the build")
	check_equal(_hints.armory_of(1), &"warden", "A takes it")
	check_equal(_hints.armory_of(0), &"", "for that seat only")
	_bus.starter_picked.emit(1, &"warden")
	_frame()
	check(hint.is_note() and hint.title() == "Warden picked", "once picked, a note says so (%s)" % hint.title())
	check_equal(_hints.armory_of(1), &"", "and A takes nothing")
	_bus.armory_near_changed.emit(1, &"brawler", Vector2(180, 100))
	_frame()
	check_equal(_hints.armory_of(1), &"brawler", "another stand: A takes its build")
	_bus.armory_near_changed.emit(1, &"", Vector2.ZERO)
	_frame()
	check(not hint.visible, "walked off: hidden")


func test_an_item_in_reach_comes_first() -> void:
	_bus.armory_near_changed.emit(0, &"marksman", Vector2(100, 100))
	_bus.item_near_changed.emit(0, 7, Vector2(90, 100), {"name": "Bolt"})
	_frame()
	check_equal(_hints.armory_of(0), &"", "the item's hint, not the stand's")
	_bus.item_near_changed.emit(0, -1, Vector2.ZERO, {})
	_frame()
	check_equal(_hints.armory_of(0), &"marksman", "the item gone, the stand's again")


## Meta progression MP11: the stands keep the Armory's place. At a stand that is not the pick A takes
## its build; at the stand of the seat's own pick A visits the Armory (its ranks' menu), the hint saying
## so; walked off, nothing.
func test_at_its_own_picks_stand_a_visits_the_armory() -> void:
	_bus.armory_near_changed.emit(2, &"marksman", Vector2(100, 100))
	_bus.place_near_changed.emit(2, &"armory", Vector2(100, 90))
	_frame()
	var hint: ItemHintScript = _hints.hint_of(2)
	check_equal(_hints.armory_of(2), &"marksman", "not the pick: A takes the build")
	check_equal(_hints.place_of(2), &"", "and visits nothing")
	_bus.starter_picked.emit(2, &"marksman")
	_frame()
	check_equal(_hints.armory_of(2), &"", "the pick's stand: A takes nothing")
	check_equal(_hints.place_of(2), &"armory", "A visits the Armory")
	check(not hint.is_note() and hint.title().contains("Armory"), "the hint names it (%s)" % hint.title())
	_bus.armory_near_changed.emit(2, &"", Vector2.ZERO)
	_bus.place_near_changed.emit(2, &"", Vector2.ZERO)
	_frame()
	check(not hint.visible, "walked off: hidden")
