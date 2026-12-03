extends "res://tests/support/suite.gd"
## The items on the ground's look (items I6; gameplay/feel/ground_items.gd): it draws each item
## Items says lies somewhere, by the view it was given, and draws it no more once it is gone; Feel
## has one, bound to its bus.

const LootLooksScript := preload("res://gameplay/feel/loot_looks.gd")
const GroundItemsScript := preload("res://gameplay/feel/ground_items.gd")
const EventsScript := preload("res://core/events/events.gd")
const WILD_STAR: StaffItem = preload("res://content/items/staffs/wild_star/wild_star.tres")

var _bus: EventsScript = null
var _look: GroundItemsScript = null


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_look = GroundItemsScript.new()
	root.add_child(own(_look))
	_look.bind(_bus)


func test_it_draws_what_lies_there_until_it_goes() -> void:
	check_equal(_look.count(), 0, "nothing said, nothing drawn")
	var staff: Dictionary = {"kind": ItemKinds.STAFF, "id": &"star", "name": "Wild star", "icon": null, "head": WILD_STAR.staff.head}
	_bus.ground_item_changed.emit(0, Vector2(40, 40), staff)
	_bus.ground_item_changed.emit(1, Vector2(80, 40), {"kind": ItemKinds.CARD, "id": &"bolt", "name": "Bolt", "icon": null})
	check_equal(_look.count(), 2, "both drawn")
	check(_look.view_of(0)["head"] == WILD_STAR.staff.head, "the staff by its head")
	_look._process(0.5)
	_bus.ground_item_changed.emit(0, Vector2(40, 40), {})
	check_equal(_look.count(), 1, "the one gone is drawn no more")
	check(_look.view_of(0).is_empty(), "nothing of it")


## Regression (ART1's review): a staff on the ground draws its head sheet's first frame whole, in
## the sheet's own pixels (96x96 at 2x detail), not a quarter of it.
func test_a_head_at_2x_is_drawn_whole() -> void:
	var star: Texture2D = preload("res://content/wizard/staffs/star/head@2x.png")
	check_equal(GroundItemsScript.head_region(star), Rect2(0.0, 0.0, 96.0, 96.0), "a 2x frame, 96x96")
	var made := ImageTexture.create_from_image(Image.create(768, 192, false, Image.FORMAT_RGBA8))
	check_equal(GroundItemsScript.head_region(made), Rect2(0.0, 0.0, 48.0, 48.0), "a 1x frame, 48x48")


func test_feel_has_one() -> void:
	var feel: Node = root.get_node("Feel")
	check(feel.call("ground_items") is GroundItemsScript, "Feel draws the items on the ground")


func _card(tier: int) -> Dictionary:
	return {"kind": ItemKinds.CARD, "id": &"bolt", "name": "Bolt", "icon": null, "tier": tier}


## RL1 (docs/milestones/run-loop.md): an item is drawn by the tier Items told, drops by it (a fabled
## one higher and longer than a common one), lands once (said for its sound), and one said again in
## the frame it went (a restore) lies still with no drop.
func test_it_drops_by_its_tier_and_lands_once() -> void:
	var landed: Array = []
	_look.landed.connect(func(tier: int, at: Vector2) -> void: landed.append(tier))
	_bus.ground_item_changed.emit(0, Vector2(10, 10), _card(LootTier.COMMON))
	_bus.ground_item_changed.emit(1, Vector2(90, 10), _card(LootTier.FABLED))
	check_equal(_look.tier_of(1), LootTier.FABLED, "drawn by its told tier")
	var highest: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
	for frame in 120:
		_look._process(1.0 / 60.0)
		highest[0] = maxf(highest[0], _look.lift_of(0))
		highest[1] = maxf(highest[1], _look.lift_of(1))
		check(_look.lift_of(1) == roundf(_look.lift_of(1)), "whole pixels")
	check(highest[1] > highest[0] * 4.0, "the fabled rises far higher (%s)" % highest)
	check(_look.has_landed(0) and _look.has_landed(1), "both landed")
	check_equal(landed, [LootTier.COMMON, LootTier.FABLED], "each said once, the common first")
	check_equal(_look.lift_of(1), 0.0, "resting once landed")


func test_one_said_again_as_it_went_lies_still() -> void:
	_bus.ground_item_changed.emit(4, Vector2(10, 10), _card(LootTier.RARE))
	for frame in 90:
		_look._process(1.0 / 60.0)
	var landed: Array = []
	_look.landed.connect(func(tier: int, at: Vector2) -> void: landed.append(tier))
	_bus.ground_item_changed.emit(4, Vector2.ZERO, {})
	_bus.ground_item_changed.emit(4, Vector2(10, 10), _card(LootTier.RARE))
	check(_look.has_landed(4), "lies still at once")
	_look._process(1.0 / 60.0)
	check(landed.is_empty(), "no landing said again")


func test_only_the_item_in_reach_is_outlined_by_looks() -> void:
	_bus.ground_item_changed.emit(7, Vector2.ZERO, _card(LootTier.RARE))
	_bus.ground_item_changed.emit(8, Vector2(40, 0), _card(LootTier.RARE))
	for frame in 90:
		_look._process(1.0 / 60.0)
	check_equal(_look.outline_of(7), 0, "no outline while nothing is in reach")
	_bus.item_near_changed.emit(0, 7, Vector2.ZERO, {})
	_look._process(1.0 / 60.0)
	check(_look.outline_of(7) > 0 and _look.outline_of(7) < LootLooksScript.OUTLINE_STEPS, "it steps in, not at once")
	for frame in 20:
		_look._process(1.0 / 60.0)
	check_equal(_look.outline_of(7), LootLooksScript.OUTLINE_STEPS, "the item in reach is fully outlined")
	check_equal(_look.outline_of(8), 0, "the other has none")
	_bus.item_near_changed.emit(0, 8, Vector2.ZERO, {})
	for frame in 20:
		_look._process(1.0 / 60.0)
	check_equal(_look.outline_of(7), 0, "it steps out when the item is left")
	check_equal(_look.outline_of(8), LootLooksScript.OUTLINE_STEPS, "and the new one in reach has it")
