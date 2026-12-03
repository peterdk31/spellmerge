extends "res://tests/support/suite.gd"
## The reward items' look (gameplay/feel/reward_items.gd; the owner's ask of 2026-11-19): an item
## said lying comes in by its stages, never popping; said gone, it goes back down them; a restore's
## forgetting (-1) drops those not said again, quietly; each seat has its own ramp of three colours.
## By its tier (docs/milestones/run-loop.md, RL1): a chest about a cell across, told its tier, bursting
## open in frames (its lid's looks, each held its frames) and saying so once.
const EventsScript := preload("res://core/events/events.gd")
const LooksScript := preload("res://gameplay/feel/reward_items.gd")

var _bus: EventsScript
var _looks: LooksScript


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_looks = LooksScript.new()
	root.add_child(_looks)
	own(_looks)
	_looks.bind(_bus)


func test_it_comes_in_and_goes_by_stages() -> void:
	_bus.reward_item_changed.emit(1, 5, Vector2(10, 10), true, 0)
	check_equal(_looks.count(), 1, "drawn")
	var seen: Array[float] = []
	for frame in 12:
		_looks._process(1.0 / 60.0)
		seen.append(_looks.frames_of(5))
	check(seen[0] < LooksScript.STAGE_FRAMES and seen.back() >= LooksScript.STAGE_FRAMES * 3.0 - 0.01, "from a sliver to whole over its stages (%s)" % [seen])
	_bus.reward_item_changed.emit(1, 5, Vector2.ZERO, false, 0)
	_looks._process(1.0 / 60.0)
	check_equal(_looks.count(), 1, "going: still drawn, bursting open, then back down its stages")
	for frame in 60:
		_looks._process(1.0 / 60.0)
	check_equal(_looks.count(), 0, "then gone")


func test_a_restore_keeps_only_those_said_again() -> void:
	_bus.reward_item_changed.emit(0, 1, Vector2.ZERO, true, 0)
	_bus.reward_item_changed.emit(2, 2, Vector2(20, 0), true, 0)
	_bus.reward_item_changed.emit(-1, -1, Vector2.ZERO, false, 0)
	_bus.reward_item_changed.emit(0, 1, Vector2.ZERO, true, 0)
	_looks._process(1.0 / 60.0)
	check_equal(_looks.lying(), 1, "the one said again lies on; the other goes")


func test_each_seat_has_its_own_ramp() -> void:
	check_equal(LooksScript.PLAYER_RAMPS.size(), 12, "three colours a seat")
	check(LooksScript.PLAYER_RAMPS[1] != LooksScript.PLAYER_RAMPS[4], "seats apart")


func test_a_chest_is_about_a_cell_across() -> void:
	check(LooksScript.CHEST.x >= 24.0 and LooksScript.CHEST.x <= 32.0, "about a cell (32 px) across: %s" % LooksScript.CHEST)


func test_it_bursts_open_in_frames_and_says_so_once() -> void:
	var bursts: Array = []
	_looks.burst.connect(func(tier: int, at: Vector2) -> void: bursts.append([tier, at]))
	_bus.reward_item_changed.emit(2, 7, Vector2(30, 40), true, LootTier.FABLED)
	for frame in 12:
		_looks._process(1.0 / 60.0)
	check_equal(_looks.tier_of(7), LootTier.FABLED, "told its tier")
	check_equal(_looks.open_frames_of(7), -1.0, "lying shut")
	_bus.reward_item_changed.emit(2, 7, Vector2(30, 40), false, LootTier.FABLED)
	var looks: Array[int] = []
	for frame in 9:
		_looks._process(1.0 / 60.0)
		looks.append(floori(_looks.open_frames_of(7) / LooksScript.STAGE_FRAMES))
	check(looks.has(0) and looks.has(1) and looks.has(2), "its lid lifts through its three looks (%s)" % [looks])
	for frame in 3:
		check(looks.count(frame) >= int(LooksScript.STAGE_FRAMES) - 1, "each look held its frames (%s)" % [looks])
	for frame in 40:
		_looks._process(1.0 / 60.0)
	check_equal(bursts.size(), 1, "it said it burst once")
	check_equal(int(bursts[0][0]), LootTier.FABLED, "by its tier")
	check_equal(bursts[0][1], Vector2(30, 40), "where it lay")


func test_a_forgotten_one_goes_quietly() -> void:
	var bursts: Array = []
	_looks.burst.connect(func(tier: int, at: Vector2) -> void: bursts.append(tier))
	_bus.reward_item_changed.emit(0, 3, Vector2.ZERO, true, LootTier.RARE)
	for frame in 12:
		_looks._process(1.0 / 60.0)
	_bus.reward_item_changed.emit(-1, -1, Vector2.ZERO, false, 0)
	for frame in 60:
		_looks._process(1.0 / 60.0)
	check_equal(_looks.count(), 0, "gone")
	check(bursts.is_empty(), "with no burst")


func test_one_lost_with_its_world_goes_quietly() -> void:
	var bursts: Array = []
	_looks.burst.connect(func(tier: int, at: Vector2) -> void: bursts.append(tier))
	_bus.reward_item_changed.emit(0, 8, Vector2.ZERO, true, LootTier.FABLED)
	for frame in 12:
		_looks._process(1.0 / 60.0)
	_bus.reward_item_changed.emit(0, 8, Vector2.ZERO, false, EventsScript.GONE_QUIETLY)
	check_equal(_looks.open_frames_of(8), -1.0, "not opening")
	for frame in 60:
		_looks._process(1.0 / 60.0)
	check_equal(_looks.count(), 0, "gone")
	check(bursts.is_empty(), "with no burst, sound, flash or shake")


func test_a_reroll_changes_its_tier_and_spots_list_it() -> void:
	_bus.reward_item_changed.emit(1, 4, Vector2(5, 6), true, LootTier.COMMON)
	_bus.reward_item_changed.emit(1, 4, Vector2(5, 6), true, LootTier.VERY_RARE)
	check_equal(_looks.tier_of(4), LootTier.VERY_RARE, "said again with a new tier")
	var offers := PackedInt32Array()
	var places := PackedVector2Array()
	var tiers := PackedInt32Array()
	var players := PackedInt32Array()
	check_equal(_looks.spots(offers, places, tiers, players), 1, "one chest lying")
	check_equal([offers[0], places[0], tiers[0], players[0]], [4, Vector2(5, 6), LootTier.VERY_RARE, 1], "its offer, place, tier and player")


func test_a_chest_in_reach_is_outlined_by_looks() -> void:
	_bus.reward_item_changed.emit(0, 6, Vector2(10, 10), true, LootTier.RARE)
	for frame in 30:
		_looks._process(1.0 / 60.0)
	check_equal(_looks.outline_of(6), 0, "no outline out of reach")
	_bus.reward_near_changed.emit(0, 6, Vector2(10, 10))
	_looks._process(1.0 / 60.0)
	check(_looks.outline_of(6) > 0 and _looks.outline_of(6) < 3, "it steps in")
	for frame in 20:
		_looks._process(1.0 / 60.0)
	check_equal(_looks.outline_of(6), 3, "and is whole")
	_bus.reward_near_changed.emit(0, -1, Vector2.ZERO)
	for frame in 20:
		_looks._process(1.0 / 60.0)
	check_equal(_looks.outline_of(6), 0, "and goes when left")
