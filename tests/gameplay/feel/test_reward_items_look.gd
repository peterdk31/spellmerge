extends "res://tests/support/suite.gd"
## The reward chests' look (gameplay/feel/reward_items.gd, chest_motion.gd, chest_art.gd; the owner,
## 2026-12-23): one said lying falls in and lands; it opens for its menu and shuts again; picked, it
## bursts once, nine frames on, and goes only after standing spent; one gone unpicked goes quietly; a
## restore's forgetting (-1) drops those not said again. **Nothing jumps** (docs/STYLE.md, "Smooth"),
## whatever is told in whatever order. Every chest table has a kind, and the sheet has every cell.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const LooksScript := preload("res://gameplay/feel/reward_items.gd")
const ChestArt := preload("res://gameplay/feel/chest_art.gd")
const Chest := preload("res://gameplay/feel/chest_motion.gd")
const FRAME: float = 1.0 / 60.0

var _bus: EventsScript
var _looks: LooksScript
var _bursts: Array = []


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_looks = LooksScript.new()
	root.add_child(_looks)
	own(_looks)
	_looks.bind(_bus)
	_bursts = []
	_looks.burst.connect(func(tier: int, at: Vector2) -> void: _bursts.append([tier, at]))


func _say(offer: int, lying: bool, tier: int = LootTier.COMMON, player: int = 0, at: Vector2 = Vector2(30, 40), table: StringName = &"treasure") -> void:
	_bus.reward_item_changed.emit(player, offer, at, lying, tier, table)


func _run(frames: int) -> void:
	for frame in frames:
		_looks._process(FRAME)


func test_it_falls_in_and_lands() -> void:
	_say(5, true)
	var chest: Chest = _looks.chest_of(5)
	check_equal(chest.alpha(), 0.0, "not there in one frame")
	var last: float = chest.lift()
	check(last >= Chest.DROP - 0.01, "from up high")
	var most: float = 0.0
	var hop: float = 0.0
	for frame in 60:
		_run(1)
		if not chest.landed():
			check(chest.lift() <= last, "only ever down as it falls")
		else:
			hop = maxf(hop, chest.lift())
		check(absf(chest.lift() - last) < Chest.DROP * 0.2, "never in one jump")
		most = maxf(most, chest.squash)
		last = chest.lift()
	check_equal(chest.lift(), 0.0, "on the floor")
	check_equal(chest.alpha(), 1.0, "and whole")
	check(most > 0.12, "squashed by its weight as it lands (%.3f)" % most)
	check(hop > 2.0 and hop <= Chest.HOP, "and hops once, a little (%.1f)" % hop)


func test_it_opens_for_its_menu_and_shuts_again() -> void:
	_say(5, true)
	_run(60)
	var chest: Chest = _looks.chest_of(5)
	check_equal(ChestArt.column_of(chest.lid), 0, "shut")
	_bus.reward_menu_shown.emit(0, 5, true)
	_run(12)
	check(chest.lid > 0.85, "open within a fifth of a second (%.2f)" % chest.lid)
	_run(40)
	check_equal(ChestArt.column_of(chest.lid), ChestArt.OPEN, "and rests open")
	_bus.reward_menu_shown.emit(0, 5, false)
	_run(60)
	check_equal(ChestArt.column_of(chest.lid), 0, "shut again, nothing picked")
	check(chest.lying and _bursts.is_empty(), "still lying, no burst")


func test_picked_it_bursts_once_and_stands_spent_before_it_goes() -> void:
	_say(7, true, LootTier.FABLED, 2)
	_run(60)
	_say(7, false, LootTier.FABLED, 2)
	_run(8)
	check(_bursts.is_empty(), "not before its ninth frame, as it always was")
	_run(2)
	check_equal(_bursts, [[LootTier.FABLED, Vector2(30, 40)]], "it burst, by its tier, where it lay")
	var chest: Chest = _looks.chest_of(7)
	_run(70)
	check_equal(chest.light, 0.0, "its light is out")
	check_equal(ChestArt.column_of(chest.lid), ChestArt.OPEN, "it stands open")
	check_equal(chest.here, 1.0, "still whole")
	_run(60)
	check_equal(_looks.count(), 0, "then it is gone")
	check_equal(_bursts.size(), 1, "and burst once")


func test_what_was_picked_leaves_it_and_the_rest_sink_back() -> void:
	var icons: Array[Texture2D] = [PlaceholderTexture2D.new(), PlaceholderTexture2D.new(), PlaceholderTexture2D.new()]
	var choices: Array = []
	for icon: Texture2D in icons:
		choices.append({"icon": icon})
	_say(5, true)
	_bus.rewards_waiting_changed.emit(0, [{"offer": 5, "choices": choices}] as Array[Dictionary])
	_run(60)
	var chest: Chest = _looks.chest_of(5)
	check_equal(chest.offered, 0.0, "nothing shown while shut")
	_bus.reward_menu_shown.emit(0, 5, true)
	_run(60)
	check_equal(chest.icons, icons, "its offers over it")
	check_equal(chest.offered, 1.0, "risen")
	_say(5, false)
	_bus.reward_taken.emit(0, 5, 1, choices[1])
	for frame in 20:
		check(chest.prize() >= 0.999, "the one picked stays out, never back in the chest (frame %d: %.2f)" % [frame, chest.prize()])
		_run(1)
	check_equal(chest.choice, 1, "the one picked is told apart")
	check_equal(chest.offered, 0.0, "the others are back in")


func test_a_reroll_turns_its_offers_over_out_of_sight() -> void:
	var old := PlaceholderTexture2D.new()
	var new := PlaceholderTexture2D.new()
	_say(5, true)
	_bus.rewards_waiting_changed.emit(0, [{"offer": 5, "choices": [{"icon": old}]}] as Array[Dictionary])
	_bus.reward_menu_shown.emit(0, 5, true)
	_run(60)
	_bus.rewards_waiting_changed.emit(0, [{"offer": 5, "choices": [{"icon": new}]}] as Array[Dictionary])
	var chest: Chest = _looks.chest_of(5)
	for frame in 40:
		var shown: Texture2D = chest.icons[0]
		var share: float = chest.offered
		_run(1)
		check(chest.icons[0] == shown or share <= Chest.OFFERS_RATE * FRAME + 0.01, "only changed while in the chest")
	check_equal(chest.icons, [new] as Array[Texture2D], "the new one")
	check_equal(chest.offered, 1.0, "risen again")


func test_a_restore_keeps_only_those_said_again() -> void:
	_say(1, true)
	_say(2, true, LootTier.COMMON, 2)
	_run(60)
	_bus.reward_item_changed.emit(-1, -1, Vector2.ZERO, false, EventsScript.GONE_QUIETLY, &"")
	_say(1, true)
	_run(1)
	check_equal(_looks.lying(), 1, "the one said again lies on")
	check_equal(_looks.chest_of(1).alpha(), 1.0, "as it was, not fallen in again")
	_run(60)
	check(_looks.chest_of(2) == null, "the other went")
	check(_bursts.is_empty(), "with no burst")


func test_one_lost_with_its_world_goes_quietly() -> void:
	_say(8, true, LootTier.FABLED)
	_say(9, true, LootTier.RARE)
	_run(60)
	_say(8, false, EventsScript.GONE_QUIETLY)
	# As the Rewards area says one lost by a restore: no player, its number.
	_bus.reward_item_changed.emit(-1, 9, Vector2.ZERO, false, EventsScript.GONE_QUIETLY, &"")
	_run(2)
	check_equal(_looks.count(), 2, "never in one frame")
	check_equal(_looks.lying(), 0, "but no longer lying")
	_run(60)
	check_equal(_looks.count(), 0, "gone")
	check(_bursts.is_empty(), "with no burst, sound, flash or shake")


## Told everything at every moment: the lid never skips a drawn look, and nothing eased jumps.
func test_nothing_jumps_whatever_is_told() -> void:
	for turn in 40:
		var chest := Chest.new(turn)
		chest.lie()
		var column: int = 0
		for frame in 240:
			match (frame * 7 + turn * 13) % 61:
				0:
					chest.menu = true
				9:
					chest.menu = false
				17:
					chest.near = not chest.near
				23:
					chest.in_reach = not chest.in_reach
				41 when turn % 3 == 0:
					chest.pick()
				53 when turn % 3 == 0:
					chest.lie()
				31:
					chest.tier = (chest.tier + 2) % ChestArt.TIERS
			var before := PackedFloat32Array([chest.squash, chest.light, chest.shaft, chest.here, chest.offered, chest.sunk])
			var shown: int = chest.tier_drawn
			var turned: float = chest.tier_turn
			var prized: float = chest.prize_seen()
			chest.step(FRAME)
			var after := PackedFloat32Array([chest.squash, chest.light, chest.shaft, chest.here, chest.offered, chest.sunk])
			check(shown < 0 or chest.tier_drawn == shown or turned + FRAME / Chest.TIER_SECONDS >= 0.999 and chest.tier_turn == 0.0 and chest.tier_from == shown, "turn %d, frame %d: its tier comes over the one before" % [turn, frame])
			check(absf(chest.prize_seen() - prized) < 0.14 or chest.picked_for >= 0.0, "turn %d, frame %d: a pick taken back fades" % [turn, frame])
			for at in before.size():
				check(absf(after[at] - before[at]) < 0.14, "turn %d, frame %d: value %d jumped %.2f to %.2f" % [turn, frame, at, before[at], after[at]])
			var now: int = ChestArt.column_of(chest.lid)
			check(absi(now - column) <= 1, "turn %d, frame %d: the lid went from look %d to %d" % [turn, frame, column, now])
			column = now


func test_a_slow_frame_moves_it_as_far_as_quick_ones() -> void:
	var quick := Chest.new(1)
	var slow := Chest.new(1)
	for chest: Chest in [quick, slow] as Array[Chest]:
		chest.menu = true
	for frame in 24:
		quick.step(FRAME)
	for frame in 6:
		slow.step(FRAME * 4.0)
	check(absf(quick.lid - slow.lid) < 0.05, "the lid (%.3f, %.3f)" % [quick.lid, slow.lid])
	check(absf(quick.squash - slow.squash) < 0.05, "its squash (%.3f, %.3f)" % [quick.squash, slow.squash])


func test_a_reroll_changes_its_tier_and_spots_list_it() -> void:
	_say(4, true, LootTier.COMMON, 1, Vector2(5, 6))
	_say(4, true, LootTier.VERY_RARE, 1, Vector2(5, 6))
	var offers := PackedInt32Array()
	var places := PackedVector2Array()
	var tiers := PackedInt32Array()
	var players := PackedInt32Array()
	check_equal(_looks.spots(offers, places, tiers, players), 1, "one chest lying")
	check_equal([offers[0], places[0], tiers[0], players[0]], [4, Vector2(5, 6), LootTier.VERY_RARE, 1], "its offer, place, tier and player")


func test_a_chest_in_reach_is_outlined_and_lifts_its_lid_a_crack() -> void:
	_say(6, true, LootTier.RARE)
	_run(60)
	var chest: Chest = _looks.chest_of(6)
	check_equal(chest.outline, 0.0, "no outline out of reach")
	_bus.reward_near_changed.emit(0, 6, Vector2(30, 40))
	_run(1)
	check(chest.outline > 0.0 and chest.outline < 3.0, "it steps in")
	_run(40)
	check_equal(chest.outline, 3.0, "and is whole")
	check(ChestArt.column_of(chest.lid) in [1, 2], "its lid ajar")
	_bus.reward_near_changed.emit(0, -1, Vector2.ZERO)
	_run(40)
	check_equal(chest.outline, 0.0, "and goes when left")


func test_its_lamp_comes_and_goes_with_it() -> void:
	var before: int = BodyLamp.lit.size()
	_say(3, true)
	check_equal(BodyLamp.lit.size(), before + 1, "a lamp a chest")
	check_equal(BodyLamp.lit.back().level, 0.0, "dark as it comes")
	_run(60)
	check(BodyLamp.lit.back().level > 0.5, "lit as it lies")
	_say(3, false, EventsScript.GONE_QUIETLY)
	_run(60)
	await process_frame
	check_equal(BodyLamp.lit.size(), before, "gone with it")


# --- The sheet ----------------------------------------------------------------------------------------


func test_every_chest_table_has_a_kind() -> void:
	for file: String in ResourceLoader.list_directory("res://content/room_kinds"):
		if not file.ends_with(".tres"):
			continue
		var kind := load("res://content/room_kinds/" + file) as RoomKind
		if kind.rewards != &"" and kind.dust <= 0:
			check(ChestArt.KIND_OF.has(kind.rewards), "%s's table '%s' has its chest (gameplay/feel/chest_art.gd, KIND_OF)" % [kind.id, kind.rewards])
	check_equal(ChestArt.kind_of(&"no_such_table"), ChestArt.Kind.WOOD, "any other a plain one")
	check_equal(ChestArt.LIGHTS.size(), ChestArt.KINDS, "a light a kind")


## Every cell read has something drawn in it, whole inside the cell (nothing cut at its sides or top).
func test_the_sheet_has_every_look() -> void:
	var image: Image = ChestArt.SHEET.get_image()
	for kind in ChestArt.KINDS:
		for column in ChestArt.ANGLES.size():
			_check_cell(image, ChestArt.silhouette(kind, column), "kind %d's outline, look %d" % [kind, column])
			for ramp in ChestArt.RAMPS:
				_check_cell(image, ChestArt.chest(kind, ramp, column), "kind %d, player %d, look %d" % [kind, ramp + 1, column])
	for tier in range(1, ChestArt.TIERS):
		_check_cell(image, ChestArt.fittings(tier), "tier %d's fittings" % tier)
	for seat in ActorsScript.SEATS:
		_check_cell(image, ChestArt.pips(seat), "seat %d's pips" % seat)


func _check_cell(image: Image, cell: Rect2, what: String) -> void:
	var region: Image = image.get_region(Rect2i(cell))
	var used: Rect2i = region.get_used_rect()
	check(used.has_area(), what + " is drawn")
	check(used.position.y > 0, what + " is not cut at its top (%s)" % used)


func test_two_chests_side_by_side_never_overlap() -> void:
	for seat in SpecialPlaces.REWARD_SPOTS.size():
		for other in seat:
			var apart: Vector2 = (SpecialPlaces.REWARD_SPOTS[seat] - SpecialPlaces.REWARD_SPOTS[other]).abs()
			check(apart.x >= ChestArt.BOX.x or apart.y >= ChestArt.SIZE.y, "seats %d and %d: %s apart" % [other + 1, seat + 1, apart])
