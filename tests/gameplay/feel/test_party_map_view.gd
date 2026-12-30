extends "res://tests/support/suite.gd"
## The map as this machine draws it (connected biomes CB9): each bridge mouth's kind, an icon, big and
## lit, rising in by rows as a wizard comes near (the owner, 2026-11-19); the held Y map, opening over frames inside its own player's view's
## cell only; and the party's map and the dark over the unvisited rooms right on a machine that joins
## mid-run (it hears only the restore). On the real autoloads with the split test map
## (tests/support/biome_maps.gd: the nave the start room, the antechamber west, the ossuary court
## east), Feel's parts stepped by hand.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const MouthLooksScript := preload("res://gameplay/feel/mouth_looks.gd")
const MouthSymbolsScript := preload("res://gameplay/feel/mouth_symbols.gd")
const GateMarksScript := preload("res://gameplay/feel/gate_marks.gd")
const KindIconScript := preload("res://gameplay/feel/kind_icon.gd")
const UnseenDarkScript := preload("res://gameplay/feel/unseen_dark.gd")
const PartyMapViewScript := preload("res://gameplay/feel/party_map_view.gd")
const RoomHearingScript := preload("res://gameplay/feel/room_hearing.gd")
const ScreenViewsScript := preload("res://core/display/screen_views.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const MapFullScript := preload("res://hud/panels/map_full.gd")
const DT: float = 1.0 / 60.0
const SECOND_FRAMES: int = 60
const WEST: int = 1
const EAST: int = 2
## The screen the tests split (the game's pixels).
const SCREEN := Vector2(640, 360)

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var registry: Node
var projectiles: Node
var actors: ActorsScript
var feel: Node


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	registry = root.get_node("Registry")
	projectiles = root.get_node("Projectiles")
	actors = root.get_node("Actors") as ActorsScript
	feel = root.get_node("Feel")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	# The tests step by no time: the peek opens on the hold at once (its wait has a test of its own).
	(feel.call(&"party_map") as PartyMapViewScript).peek_after = 0.0


func after_each() -> void:
	(feel.call(&"party_map") as PartyMapViewScript).peek_after = PartyMapViewScript.PEEK_AFTER
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


func _start(players: int) -> BiomeMap:
	var map: BiomeMap = BiomeMaps.split(registry)
	for seat in players:
		input.add_virtual_device(seat)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	check(flow.start_biome(0, map, fights), "the biome starts")
	tick.run(DT)
	return map


func _grid() -> RoomGrid:
	return projectiles.call(&"grid") as RoomGrid


func _hearing() -> RoomHearingScript:
	return feel.call(&"room_hearing") as RoomHearingScript


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


func _into(map: BiomeMap, room: int, facing: int) -> void:
	Actor.set_place_of(_wizard(0), BiomeMaps.socket_point(registry, map, room, facing) - RoomSocket.way(facing) * 24.0)
	tick.run(DT)


## The screen split down its middle: seat 0's view on the left, seat 1's on the right.
static func _two_views() -> ScreenViewsScript:
	var views := ScreenViewsScript.new()
	views.screen = SCREEN
	views.count = 2
	var half: float = SCREEN.x * 0.5
	views.set_view(0, 1, Transform2D.IDENTITY, Vector2(half * 0.5, SCREEN.y * 0.5))
	views.set_view(1, 2, Transform2D.IDENTITY, Vector2(half * 1.5, SCREEN.y * 0.5))
	var corners: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2.ZERO, Vector2(half, 0), Vector2(half, SCREEN.y), Vector2(0, SCREEN.y)]),
		PackedVector2Array([Vector2(half, 0), Vector2(SCREEN.x, 0), SCREEN, Vector2(half, SCREEN.y)]),
	]
	for view in 2:
		for at in 4:
			views.set_corner(view, at, corners[view][at])
		views.set_corners(view, 4)
	return views


## Every floor lies whole on the one sheet the map draws them from, none over another.
func test_the_floors_lie_on_one_sheet() -> void:
	_start(1)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	view.step(0.0, actors, 1, _grid(), _two_views())
	while view._read_floors(_grid(), view._laid_world):
		pass
	check(view._floor_sheet != null, "the sheet is laid once every floor is read")
	if view._floor_sheet == null:
		return
	var sheet: Image = view._floor_sheet.get_image()
	var taken: Array[Rect2i] = []
	for place in view._floors.size():
		if view._floors[place] == null:
			continue
		var floor_here: Image = view._floors[place].get_image()
		var on := Rect2i(Vector2i(view._sheet_at[place]), floor_here.get_size())
		check(sheet.get_region(on).get_data() == floor_here.get_data(), "place %d's floor, as read" % place)
		for other: Rect2i in taken:
			check(not on.intersects(other), "place %d's lies clear of the others'" % place)
		taken.append(on)
	check(taken.size() >= 3, "the floors: %d" % taken.size())


## A room's icon on the map is a size drawn for it, inside the smallest room, never larger than a sign's,
## and a gate's mark stands clear over it.
func test_a_rooms_icon_on_the_map_is_drawn_for_its_scale() -> void:
	for scale in range(1, PartyMapViewScript.FULL_SCALE + 1):
		var side: float = PartyMapViewScript.icon_side(scale)
		check(side * ArtDetail.DETAIL in KindIconScript.SIDES, "at %d, a size of the sheet: %s" % [scale, side])
		check(side <= PartyMapViewScript.ICON_SIDE * scale and side <= KindIconScript.SIDE, "at %d, no larger than its room or a sign's" % scale)
	_start(1)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	view.step(0.0, actors, 1, _grid(), _two_views())
	for scale in [1, 2, 3]:
		var mark := Rect2(view.mark_corner(Vector2.ZERO, scale, WEST), Vector2.ONE * float(GateMarksScript.MARK_SIDE * scale))
		var side: float = PartyMapViewScript.icon_side(scale)
		var middle: Vector2 = view._middle_of(Vector2.ZERO, scale, WEST)
		check(not mark.grow(1.0).intersects(Rect2(middle - Vector2(side, side) * 0.5, Vector2(side, side))), "at %d, the mark stands over the icon" % scale)


## Every mouth's sign is big (SIDE px), on its bridge outside the mouth and clear of
## its room; it rises in by rows, lit, as a wizard comes near and sinks back once none is (the owner,
## 2026-11-19).
func test_a_mouth_tells_the_kind_behind_it_big_and_lit_rising_as_a_wizard_comes_near() -> void:
	var map: BiomeMap = _start(1)
	var mouths: MouthLooksScript = feel.call(&"mouth_looks") as MouthLooksScript
	var symbols: MouthSymbolsScript = feel.call(&"mouth_symbols") as MouthSymbolsScript
	mouths.step(0.0, _grid())
	symbols.step(0.0, actors, 1, _grid())
	check_equal(symbols.count(), mouths.mouths(), "a icon a mouth")
	check(MouthSymbolsScript.SIDE >= 21, "big: %d px" % MouthSymbolsScript.SIDE)
	var side: float = MouthSymbolsScript.SIDE
	var into_west: int = -1
	for mouth in mouths.mouths():
		check(symbols.tells(mouth), "mouth %d tells its room's kind" % mouth)
		var area := Rect2(mouths.area_of(mouth))
		var box := Rect2(symbols.corner_of(mouth), Vector2.ONE * side)
		var on: int = _grid().place_at(box.get_center())
		check(not box.intersects(area) and _hearing().is_walkway(on), "mouth %d's icon is on its bridge, outside the mouth" % mouth)
		check(not box.intersects(_grid().place_rect(mouths.room_of(mouth))), "clear of its room, which its dark covers until entered")
		check(box.get_center().distance_to(_grid().place_rect(mouths.room_of(mouth)).get_center()) > area.get_center().distance_to(_grid().place_rect(mouths.room_of(mouth)).get_center()), "on the side away from its room")
		check_equal(box.position, box.position.floor(), "in whole pixels")
		if mouths.room_of(mouth) == WEST:
			into_west = mouth
	check(into_west >= 0, "a mouth leads into the antechamber")
	# Far from it: nothing told yet, no light.
	Actor.set_place_of(_wizard(0), _grid().place_rect(EAST).get_center())
	symbols.step(0.0, actors, 1, _grid())
	while symbols.is_moving():
		symbols.advance()
	check_equal(symbols.rows_of(into_west), 0, "far from it, the antechamber's mouth tells nothing")
	check(symbols.light_of(into_west) == null, "and casts no light")
	# Near it: it rises a row a frame, its light brightening with it.
	Actor.set_place_of(_wizard(0), Rect2(mouths.area_of(into_west)).get_center() + Vector2(40.0, 0.0))
	symbols.step(0.0, actors, 1, _grid())
	var rows: Array[int] = []
	var strengths: Array[float] = []
	while symbols.is_moving():
		symbols.advance()
		rows.append(symbols.rows_of(into_west))
		var light: Marker2D = symbols.light_of(into_west)
		strengths.append(LightSpot.strength_of(light) if light != null else 0.0)
	check_equal(rows, [1, 2, 3, 4, 5, 6, 7] as Array[int], "near it, the icon rises in a row a frame")
	for i in strengths.size():
		check(is_equal_approx(strengths[i], MouthSymbolsScript.LIGHT_STRENGTH * rows[i] / KindIconScript.ROWS), "its light brightens with its rows (%s)" % [strengths])
	var shown: Marker2D = symbols.light_of(into_west)
	check(shown != null and Rect2(symbols.corner_of(into_west), Vector2.ONE * side).has_point(shown.global_position), "lit, its light on it")
	if shown != null:
		check_equal(shown.get_meta(LightSpot.TINT), KindIconScript.shades_of(_hearing().kind_of(WEST))[1], "in its kind's light")
	symbols.step(0.0, actors, 0, _grid())
	check(not symbols.is_moving(), "with no seat played here (a recording), anyone's wizard near tells, as the camera holds everyone")
	symbols.step(0.0, actors, 0b0010, _grid())
	check(not symbols.is_moving(), "and with a seat here that has no wizard yet")
	# From inside the room it leads to: it tells nothing new and sinks a row a frame.
	Actor.set_place_of(_wizard(0), _grid().place_rect(WEST).get_center())
	symbols.step(0.0, actors, 1, _grid())
	rows.clear()
	while symbols.is_moving():
		symbols.advance()
		rows.append(symbols.rows_of(into_west))
	check_equal(rows, [6, 5, 4, 3, 2, 1, 0] as Array[int], "no wizard near: it sinks back the same way")
	check(symbols.light_of(into_west) == null, "its light out")
	check(map != null, "the map")


## The done look (the owner, 2026-11-20, #883): the icon a step darker a stage and the tick further along
## its stroke, nothing in one jump, and only for a kind that can be done.
func test_the_done_look_dims_the_icon_and_draws_a_tick_in_stages() -> void:
	check(KindIconScript.DONE_STAGES >= 3, "at least 3 frames between the two looks")
	check_equal(KindIconScript.light_at(0), Color.WHITE, "not done: the icon as drawn")
	check_equal(KindIconScript.tick_at(0), 0.0, "and no tick")
	for stage in range(1, KindIconScript.DONE_STAGES + 1):
		var dimmer: float = KindIconScript.light_at(stage - 1).v - KindIconScript.light_at(stage).v
		check(dimmer > 0.0 and dimmer < 0.1, "stage %d dims it a step" % stage)
		check(KindIconScript.tick_at(stage) > KindIconScript.tick_at(stage - 1), "stage %d draws more of the tick" % stage)
	check(KindIconScript.light_at(KindIconScript.DONE_STAGES).is_equal_approx(KindIconScript.DIMMED), "done: dimmed")
	check_equal(KindIconScript.tick_at(KindIconScript.DONE_STAGES), 1.0, "and the whole tick")
	# What makes each kind done (the owner, 2026-11-20, #883 and after #884; never a shop).
	var rules: Dictionary = {
		&"fight": KindIconScript.DONE_CLEARED, &"challenge": KindIconScript.DONE_CLEARED, &"boss": KindIconScript.DONE_CLEARED,
		&"treasure": KindIconScript.DONE_TAKEN, &"fountain": KindIconScript.DONE_DRY, &"spellmerger": KindIconScript.DONE_NEVER,
		&"secret": KindIconScript.DONE_TAKEN, &"start": KindIconScript.DONE_NEVER, &"shop": KindIconScript.DONE_NEVER,
	}
	for id: StringName in rules:
		var kind: RoomKind = registry.call(&"get_resource", &"room_kinds", id) as RoomKind
		check_equal(KindIconScript.done_by(kind), int(rules[id]), "a %s room's done rule" % id)
		check_equal(KindIconScript.shows_done(kind), int(rules[id]) != KindIconScript.DONE_NEVER, "a %s room shows it done or not" % id)
	check_equal(KindIconScript.done_by(null), KindIconScript.DONE_NEVER, "no kind: never")


## A fight room cleared: every doorway sign into it steps to the done look a stage a frame, its
## light dimming with it, and the map's icon shows it; the rooms not cleared keep their look.
func test_a_cleared_rooms_doorway_signs_and_map_icon_show_it_cleared() -> void:
	var map: BiomeMap = _start(1)
	var mouths: MouthLooksScript = feel.call(&"mouth_looks") as MouthLooksScript
	var symbols: MouthSymbolsScript = feel.call(&"mouth_symbols") as MouthSymbolsScript
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	mouths.step(0.0, _grid())
	symbols.step(0.0, actors, 1, _grid())
	for mouth in symbols.count():
		check_equal(symbols.done_of(mouth), 0, "mouth %d: nothing cleared yet" % mouth)
	check(not _hearing().is_cleared(WEST), "the antechamber not cleared")
	check(not _hearing().is_done(WEST), "nor done")
	_into(map, WEST, RoomSocket.Facing.EAST)
	check(_hearing().is_cleared(WEST), "its empty fight cleared as entered, told to the view")
	check(not _hearing().is_cleared(EAST), "the court not")
	# Back on its bridge, so its sign shows while it changes.
	var into_west: int = -1
	for mouth in mouths.mouths():
		if mouths.room_of(mouth) == WEST:
			into_west = mouth
	Actor.set_place_of(_wizard(0), Rect2(mouths.area_of(into_west)).get_center() + Vector2(40.0, 0.0))
	symbols.step(0.0, actors, 1, _grid())
	var stages: Array[int] = []
	var strengths: Array[float] = []
	while symbols.is_moving():
		symbols.advance()
		if stages.is_empty() or stages[stages.size() - 1] != symbols.done_of(into_west):
			stages.append(symbols.done_of(into_west))
		var light: Marker2D = symbols.light_of(into_west)
		strengths.append(LightSpot.strength_of(light) if light != null else 0.0)
	check_equal(stages, [1, 2, 3, 4, 5, 6, 7] as Array[int], "it steps to the done look a stage at a time, while its sign rises")
	check(is_equal_approx(strengths[strengths.size() - 1], MouthSymbolsScript.LIGHT_STRENGTH * MouthSymbolsScript.DONE_LIGHT), "its light dimmed (%s)" % [strengths])
	for i in range(1, strengths.size()):
		check(absf(strengths[i] - strengths[i - 1]) <= MouthSymbolsScript.LIGHT_STRENGTH / KindIconScript.ROWS + 0.0001, "and never jumps, up or down")
	for mouth in symbols.count():
		var room: int = mouths.room_of(mouth)
		check_equal(symbols.done_of(mouth), KindIconScript.DONE_STAGES if room == WEST else 0, "mouth %d into room %d" % [mouth, room])
	view.step(0.0, actors, 1, _grid(), _two_views())
	check_equal(view.done_of(WEST), KindIconScript.DONE_STAGES, "the shut map has the antechamber cleared as it stands")
	check_equal(view.done_of(EAST), 0, "the court not")
	check_equal(view.done_of(0), 0, "the start room tells nothing by it")
	# On an open map, the court cleared steps in a stage a frame.
	view.input = input as InputManagerScript
	input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 1.0)
	view.step(0.0, actors, 1, _grid(), _two_views())
	while view.is_moving():
		view.advance()
		view.step(0.0, actors, 1, _grid(), _two_views())
	_into(map, EAST, RoomSocket.Facing.WEST)
	view.step(0.0, actors, 1, _grid(), _two_views())
	var court: Array[int] = []
	while view.is_moving():
		view.advance()
		court.append(view.done_of(EAST))
	check_equal(court, [1, 2, 3, 4, 5, 6, 7] as Array[int], "open, the court's icon steps to it a stage a frame")


## After a restore the done look is drawn as it stands, either way, nothing played in.
func test_a_restore_draws_the_done_look_as_it_stands() -> void:
	var map: BiomeMap = _start(1)
	var symbols: MouthSymbolsScript = feel.call(&"mouth_symbols") as MouthSymbolsScript
	var mouths: MouthLooksScript = feel.call(&"mouth_looks") as MouthLooksScript
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	var before := Snapshot.take(tick.state_areas(), root)
	_into(map, WEST, RoomSocket.Facing.EAST)
	var after := Snapshot.take(tick.state_areas(), root)
	check(before.restore(tick.state_areas(), root).is_empty(), "back to before the clear")
	mouths.step(0.0, _grid())
	symbols.step(0.0, actors, 1, _grid())
	view.step(0.0, actors, 1, _grid(), _two_views())
	check(not _hearing().is_cleared(WEST), "told: not cleared")
	for mouth in symbols.count():
		check_equal(symbols.done_of(mouth), 0, "mouth %d as it stands" % mouth)
	check(after.restore(tick.state_areas(), root).is_empty(), "into the cleared one")
	mouths.step(0.0, _grid())
	symbols.step(0.0, actors, 1, _grid())
	view.step(0.0, actors, 1, _grid(), _two_views())
	for mouth in symbols.count():
		check_equal(symbols.done_of(mouth), KindIconScript.DONE_STAGES if mouths.room_of(mouth) == WEST else 0, "mouth %d as it stands" % mouth)
	check_equal(view.done_of(WEST), KindIconScript.DONE_STAGES, "the map too")
	# A restore with the map held open: drawn as it stands, nothing stepped.
	check(before.restore(tick.state_areas(), root).is_empty(), "back again")
	view.input = input as InputManagerScript
	input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 1.0)
	view.step(0.0, actors, 1, _grid(), _two_views())
	while view.is_moving():
		view.advance()
		view.step(0.0, actors, 1, _grid(), _two_views())
	check(view.stage_of(0) > 0 and view.done_of(WEST) == 0, "open, the antechamber not cleared")
	check(after.restore(tick.state_areas(), root).is_empty(), "into the cleared one, the map open")
	view.step(0.0, actors, 1, _grid(), _two_views())
	check_equal(view.done_of(WEST), KindIconScript.DONE_STAGES, "cleared as it stands at once, on an open map too")
	flow.stop_run()
	check(not _hearing().is_cleared(WEST), "the biome gone, nothing cleared")


## The room hearing tells each kind done by its own rule (the owner's answers on #888), from what
## each sender told: a fight cleared (Flow's `rooms_cleared`), a fountain drawn dry (Rewards'
## `fountain_changed`), a reward, treasure or secret room entered with no reward left in it (Rewards'
## `rooms_rewards_left`); a shop never. A secret room is opened (found) by Flow's `rooms_opened`.
## Each told `again`, or every fountain forgotten, changes `done_again`, so the looks draw it as it
## stands.
func test_the_room_hearing_tells_each_kind_done_by_its_own_rule() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var hearing := RoomHearingScript.new()
	hearing.registry = registry
	hearing.bind(bus)
	var kinds: Array[StringName] = [&"start", &"fight", &"treasure", &"fountain", &"spellmerger", &"shop", &"secret"]
	for number in kinds.size():
		var layout := own(Node.new()) as Node
		layout.set_meta(RoomKind.LAYOUT_META, String(kinds[number]))
		bus.room_built.emit(&"", number, layout)
	for room in kinds.size():
		check(not hearing.is_done(room), "%s: nothing done yet" % kinds[room])
	# Every room cleared (one with no fight is cleared as it is entered).
	bus.rooms_cleared.emit(PackedByteArray([1, 1, 1, 1, 1, 1, 1]), false)
	bus.rooms_rewards_left.emit(PackedByteArray([0, 1, 1, 0, 1, 0, 1]), false)
	check(hearing.is_done(1), "the fight: cleared")
	check(not hearing.is_done(2), "the treasure room: its chests still lying there")
	check(not hearing.is_done(3), "the fountain: not dry")
	check(not hearing.is_done(6), "the secret room: its reward still lying there")
	check(not hearing.is_done(0) and not hearing.is_done(4) and not hearing.is_done(5), "the start room, the Spellmerger and the shop never")
	bus.rooms_opened.emit(PackedByteArray([0, 0, 1, 0, 0, 0, 1]), false)
	check(hearing.is_opened(6) and not hearing.is_done(2), "opened: found, but the treasure room is not done by it")
	bus.fountain_changed.emit(3, Rect2(), 120.0, 120.0)
	check(not hearing.is_done(3), "the fountain filled")
	bus.fountain_changed.emit(3, Rect2(), 40.0, 120.0)
	check(not hearing.is_done(3), "drawn on, healing left: not done")
	bus.fountain_changed.emit(3, Rect2(), 0.0, 120.0)
	check(hearing.is_done(3), "drawn dry: done")
	var again: int = hearing.done_again()
	bus.fountain_changed.emit(-1, Rect2(), 0.0, 0.0)
	check(not hearing.is_done(3), "every fountain forgotten: not, until told again")
	check_equal(hearing.done_again(), again + 1, "and drawn as it stands when told again")
	bus.fountain_changed.emit(3, Rect2(), 0.0, 120.0)
	check(hearing.is_done(3), "told again, dry")
	bus.rooms_rewards_left.emit(PackedByteArray([0, 1]), false)
	check(hearing.is_done(2) and hearing.is_done(6) and not hearing.is_done(4), "every reward taken: the treasure and secret rooms done (a shorter list holds none past its end), the Spellmerger never")
	bus.rooms_cleared.emit(PackedByteArray(), false)
	check(not hearing.is_done(2), "not entered (nothing cleared): not done")
	again = hearing.done_again()
	bus.rooms_opened.emit(PackedByteArray([0, 0, 1]), true)
	check_equal(hearing.done_again(), again + 1, "told the rooms opened again: drawn as they stand")
	bus.rooms_rewards_left.emit(PackedByteArray(), true)
	check_equal(hearing.done_again(), again + 2, "and the rewards left")
	bus.room_built.emit(&"", EventsScript.FIRST_ROOM, null)
	check(not hearing.is_opened(6), "a new world: nothing opened")


## A treasure room once its chests are taken (the owner's answer on #888): opened and entered is not
## enough while its chest lies there; taken, every doorway sign into it steps to the done look.
func test_a_treasure_rooms_signs_show_it_done_once_its_chests_are_taken() -> void:
	var map: BiomeMap = _start_kinds(1, &"treasure", &"boss")
	var symbols: MouthSymbolsScript = _laid_symbols()
	_open_with_the_key(map)
	check(not _hearing().is_done(WEST), "opened: not done")
	_into(map, WEST, RoomSocket.Facing.EAST)
	tick.run(DT)
	check(not _hearing().is_done(WEST), "entered, its chest lying there: not done")
	check_equal(_done_stages(symbols, WEST), [] as Array[int], "its sign unchanged")
	_take_reward(0)
	check(_hearing().is_done(WEST), "its chest taken: done")
	check_equal(_done_stages(symbols, WEST), [1, 2, 3, 4, 5, 6, 7] as Array[int], "its sign steps to the done look a stage a frame")
	_check_only_done(symbols, WEST)


## A fountain once drawn dry (the owner's answer on #888): drawn on with healing left is not done.
func test_a_fountains_signs_show_it_done_once_drawn_dry() -> void:
	var map: BiomeMap = _start_kinds(1, &"fountain", &"fight")
	var symbols: MouthSymbolsScript = _laid_symbols()
	_into(map, WEST, RoomSocket.Facing.EAST)
	var wizard: Actor = _wizard(0)
	wizard.health.health = wizard.health.max_health - 10.0
	Actor.set_place_of(wizard, flow.biome.room_rect(WEST).get_center())
	for i in 30:
		tick.run(DT)
	var left: float = float(root.get_node("Rewards").call(&"pool_left", WEST))
	check(left > 0.0 and left < RewardsScript.POOL_HEALTH, "drawn on, healing left (%s)" % left)
	check(not _hearing().is_done(WEST), "not dry: not done")
	check_equal(_done_stages(symbols, WEST), [] as Array[int], "its sign unchanged")
	_draw_dry(WEST)
	check(_hearing().is_done(WEST), "dry: done")
	check_equal(_done_stages(symbols, WEST), [1, 2, 3, 4, 5, 6, 7] as Array[int], "its sign steps to the done look a stage a frame")
	_check_only_done(symbols, WEST)


## A secret room (the owner's answers on #888): unmarked until discovered (its rock broken), then its
## sign rises a row a frame like any other and its map icon shows; done once its reward is taken.
func test_a_secret_rooms_sign_shows_once_found_and_done_once_taken() -> void:
	var map: BiomeMap = _start_kinds(1, &"secret", &"fight")
	var symbols: MouthSymbolsScript = _laid_symbols()
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	var into: int = _mouth_into(WEST)
	Actor.set_place_of(_wizard(0), BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.WEST) + RoomSocket.way(RoomSocket.Facing.WEST) * 40.0)
	tick.run(DT)
	for i in 20:
		symbols.step(1.0 / 12.0, actors, 1, _grid())
	check_equal(symbols.rows_of(into), 0, "beside its rock: no sign, nothing tells it is there")
	view.step(0.0, actors, 1, _grid(), _two_views())
	check(not view.draws_icon(WEST), "nor on the map")
	flow.locks.open(WEST, _grid())
	check(_hearing().is_opened(WEST), "its rock broken: found")
	var rows: Array[int] = []
	symbols.step(0.0, actors, 1, _grid())
	while symbols.is_moving():
		symbols.advance()
		rows.append(symbols.rows_of(into))
	check_equal(rows, [1, 2, 3, 4, 5, 6, 7] as Array[int], "its sign rises a row a frame")
	_into(map, WEST, RoomSocket.Facing.EAST)
	tick.run(DT)
	check(not _hearing().is_done(WEST), "entered, its reward lying there: not done")
	view.step(0.0, actors, 1, _grid(), _two_views())
	check(view.draws_icon(WEST), "found and entered: its icon on the map")
	_take_reward(0)
	check_equal(_done_stages(symbols, WEST), [1, 2, 3, 4, 5, 6, 7] as Array[int], "taken: its sign steps to the done look")
	view.step(0.0, actors, 1, _grid(), _two_views())
	check_equal(view.done_of(WEST), KindIconScript.DONE_STAGES, "and the map's icon")


## After a restore each new kind's done look (and a secret room's sign) is drawn as it stands,
## either way, on the signs and the map, nothing played in.
func test_a_restore_draws_each_new_kinds_done_look_as_it_stands() -> void:
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	for kind: StringName in [&"treasure", &"fountain", &"secret"]:
		flow.stop_run()
		var map: BiomeMap = _start_kinds(1, kind, &"boss" if kind == &"treasure" else &"fight")
		var symbols: MouthSymbolsScript = _laid_symbols()
		var before := Snapshot.take(tick.state_areas(), root)
		if kind == &"treasure":
			_open_with_the_key(map)
		elif kind == &"secret":
			flow.locks.open(WEST, _grid())
		if kind == &"fountain":
			_into(map, WEST, RoomSocket.Facing.EAST)
			_draw_dry(WEST)
		else:
			_into(map, WEST, RoomSocket.Facing.EAST)
			tick.run(DT)
			_take_reward(0)
		check(_hearing().is_done(WEST), "%s: done" % kind)
		# Back on the nave's west bridge, so the sign into it is up.
		Actor.set_place_of(_wizard(0), BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.WEST) + RoomSocket.way(RoomSocket.Facing.WEST) * 40.0)
		var after := Snapshot.take(tick.state_areas(), root)
		for way in 2:
			var into_done: bool = way == 0
			check((after if into_done else before).restore(tick.state_areas(), root).is_empty(), "%s: restored" % kind)
			symbols.step(0.0, actors, 1, _grid())
			view.step(0.0, actors, 1, _grid(), _two_views())
			var stage: int = KindIconScript.DONE_STAGES if into_done else 0
			check_equal(symbols.done_of(_mouth_into(WEST)), stage, "%s, restored %s: the sign as it stands" % [kind, "done" if into_done else "not done"])
			check_equal(view.done_of(WEST), stage, "%s, restored: the map as it stands" % kind)
			if kind == &"secret" and not into_done:
				check_equal(symbols.rows_of(_mouth_into(WEST)), 0, "a secret room restored to before it was found: no sign, at once")
		if kind == &"secret":
			# With the map held open: the secret room's icon found or lost at once by a restore.
			check(after.restore(tick.state_areas(), root).is_empty(), "secret: restored, found")
			view.input = input as InputManagerScript
			input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 1.0)
			view.step(0.0, actors, 1, _grid(), _two_views())
			while view.is_moving():
				view.advance()
				view.step(0.0, actors, 1, _grid(), _two_views())
			check_equal(view.icon_rows_of(WEST), KindIconScript.ROWS, "open, its icon shown")
			check(before.restore(tick.state_areas(), root).is_empty(), "secret: restored to before it was found")
			view.step(0.0, actors, 1, _grid(), _two_views())
			check_equal(view.icon_rows_of(WEST), 0, "open, its icon gone at once, nothing played out")
			input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 0.0)
			view.input = null


## The treasure room west: its key taken (where it dropped) and its door walked into.
func _open_with_the_key(map: BiomeMap) -> void:
	Actor.set_place_of(_wizard(0), flow.locks.key_at[0])
	tick.run(DT)
	Actor.set_place_of(_wizard(0), BiomeMaps.socket_point(registry, map, WEST, RoomSocket.Facing.EAST) + RoomSocket.way(RoomSocket.Facing.EAST) * 40.0)
	tick.run(DT)
	tick.run(DT)
	check(flow.locks.is_open(WEST), "the key opened it")


## Seat `seat` takes the first choice of its oldest reward (a command).
func _take_reward(seat: int) -> void:
	var mine: Array = root.get_node("Rewards").call(&"waiting_of", seat)
	check(not mine.is_empty() and bool((mine[0] as Dictionary)["lying"]), "seat %d's reward lies in the room" % seat)
	if not mine.is_empty():
		events.call(&"apply_command", &"reward_pick_requested", [seat, int((mine[0] as Dictionary)["offer"]), 0])


## The fountain in `room` drawn dry by seat 0's wizard, hurt again as often as it takes.
func _draw_dry(room: int) -> void:
	var wizard: Actor = _wizard(0)
	Actor.set_place_of(wizard, flow.biome.room_rect(room).get_center())
	for i in 600:
		if float(root.get_node("Rewards").call(&"pool_left", room)) <= 0.0:
			break
		wizard.health.health = 1.0
		tick.run(DT)
	check_equal(float(root.get_node("Rewards").call(&"pool_left", room)), 0.0, "the fountain drawn dry")


func _mouth_into(room: int) -> int:
	var mouths: MouthLooksScript = feel.call(&"mouth_looks") as MouthLooksScript
	for mouth in mouths.mouths():
		if mouths.room_of(mouth) == room:
			return mouth
	return -1


## The split map with the antechamber of kind `west` and the court of `east`, `players` seats.
func _start_kinds(players: int, west: StringName, east: StringName) -> BiomeMap:
	var map: BiomeMap = BiomeMaps.split(registry)
	map.room_kinds[WEST] = west
	map.room_kinds[EAST] = east
	for seat in players:
		input.add_virtual_device(seat)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	check(flow.start_biome(0, map, fights), "the biome starts")
	tick.run(DT)
	return map


## The doorway signs laid for the world as it stands.
func _laid_symbols() -> MouthSymbolsScript:
	var mouths: MouthLooksScript = feel.call(&"mouth_looks") as MouthLooksScript
	var symbols: MouthSymbolsScript = feel.call(&"mouth_symbols") as MouthSymbolsScript
	mouths.step(0.0, _grid())
	symbols.step(0.0, actors, 1, _grid())
	return symbols


## The done look's stages a sign into `room` steps through, a frame at a time, until still.
func _done_stages(symbols: MouthSymbolsScript, room: int) -> Array[int]:
	var mouths: MouthLooksScript = feel.call(&"mouth_looks") as MouthLooksScript
	var into: int = -1
	for mouth in mouths.mouths():
		if mouths.room_of(mouth) == room:
			into = mouth
	symbols.step(0.0, actors, 1, _grid())
	var stages: Array[int] = []
	var frames: int = 0
	while symbols.is_moving() and frames < 60:
		symbols.advance()
		frames += 1
		var stage: int = symbols.done_of(into)
		if stage != (stages.back() if not stages.is_empty() else 0):
			stages.append(stage)
	return stages


## Every sign into `room` shows the whole done look and every other none.
func _check_only_done(symbols: MouthSymbolsScript, room: int) -> void:
	var mouths: MouthLooksScript = feel.call(&"mouth_looks") as MouthLooksScript
	for mouth in symbols.count():
		check_equal(symbols.done_of(mouth), KindIconScript.DONE_STAGES if mouths.room_of(mouth) == room else 0, "mouth %d into room %d" % [mouth, mouths.room_of(mouth)])


## A sign's wants are worked out again only when a wizard comes near it or goes, or the rooms were told
## (`MouthSymbols._see_mouth`): each frame of a walk past the doorways, rooms cleared and forgotten on the way, the signs
## stand as a twin's that works out every one every frame (`asks_every_frame`).
func test_the_signs_worked_out_on_change_stand_as_those_of_every_frame() -> void:
	var map: BiomeMap = _start(1)
	var symbols: MouthSymbolsScript = _laid_symbols()
	var twin := own(MouthSymbolsScript.new()) as MouthSymbolsScript
	twin.pieces = symbols.pieces
	twin.mouths = symbols.mouths
	twin.near_places = symbols.near_places
	twin.asks_every_frame = true
	root.add_child(twin)
	twin.step(0.0, actors, 1, _grid())
	var from: Vector2 = BiomeMaps.socket_point(registry, map, WEST, RoomSocket.Facing.EAST) - Vector2(400.0, 0.0)
	var most: int = 0
	var done: int = 0
	for frame in 120:
		# There and back past the west room's doorway, a stand now and then.
		Actor.set_place_of(_wizard(0), from + Vector2(minf(absf(60.0 - float(frame / 4 * 4)), 55.0) * 14.0, 0.0))
		tick.run(DT)
		if frame == 30 or frame == 90:
			EventBus.of(root).rooms_cleared.emit(PackedByteArray([1, 1, 1]), false)
		elif frame == 60:
			EventBus.of(root).rooms_cleared.emit(PackedByteArray([0, 0, 0]), true)
		for each: MouthSymbolsScript in [symbols, twin]:
			each.step(1.0 / 60.0, actors, 1, _grid())
		for mouth in twin.count():
			most = maxi(most, twin.rows_of(mouth))
			done = maxi(done, twin.done_of(mouth))
			if symbols.rows_of(mouth) != twin.rows_of(mouth) or symbols.done_of(mouth) != twin.done_of(mouth) or symbols._want_rows[mouth] != twin._want_rows[mouth]:
				check(false, "frame %d, sign %d: %d rows, done %d; every frame %d, %d" % [frame, mouth, symbols.rows_of(mouth), symbols.done_of(mouth), twin.rows_of(mouth), twin.done_of(mouth)])
				return
	check(most > 0 and done > 0, "a sign rose (%d rows) and was shown done (%d)" % [most, done])


## A new world never shows an old biome's rooms cleared by number, even when nothing told the view
## the old map was gone (a restore into the hub, then a new biome).
func test_a_new_world_starts_with_nothing_cleared() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var hearing := RoomHearingScript.new()
	hearing.bind(bus)
	bus.room_built.emit(&"", EventsScript.FIRST_ROOM, null)
	bus.rooms_cleared.emit(PackedByteArray([1, 1, 0]), false)
	check(hearing.is_cleared(WEST), "the antechamber cleared")
	# The view hears a new world built, with no empty map told before it.
	bus.room_built.emit(&"", EventsScript.FIRST_ROOM, null)
	check(not hearing.is_cleared(WEST), "a new world: nothing cleared")


func test_the_y_map_opens_over_frames_inside_its_own_players_view_only() -> void:
	var map: BiomeMap = _start(2)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	var views: ScreenViewsScript = _two_views()
	view.input = input as InputManagerScript
	input.call(&"send_virtual", 1, PartyMapViewScript.ACTION, 1.0)
	view.step(0.0, actors, 3, _grid(), views)
	check_equal(view.stage_of(1), 0, "a world drawn as it was: the map is still shut")
	var stages: Array[int] = []
	var tall: Array[int] = []
	while view.is_moving():
		view.advance()
		view.step(0.0, actors, 3, _grid(), views)
		stages.append(view.stage_of(1))
		tall.append(view.shown_rect(1).size.y)
	check_equal(stages, [1, 2, 3, 4] as Array[int], "held, it opens a stage a frame")
	check(tall[0] < tall[1] and tall[1] < tall[2] and tall[2] < tall[3], "from its middle row out: %s" % [tall])
	check_equal(view.stage_of(0), 0, "the other player's map stays shut: nobody else stops")
	check(view.shown_rect(0).size == Vector2i.ZERO, "and draws nothing")
	var frame: Rect2i = view.frame_of(1)
	var cell := Rect2(Vector2(SCREEN.x * 0.5, 0.0), Vector2(SCREEN.x * 0.5, SCREEN.y))
	check(cell.grow(-PartyMapViewScript.EDGE + 0.01).encloses(Rect2(frame)), "inside its own view's cell: %s" % frame)
	check(view.scale_of(1) >= 1, "a whole scale")
	# Seat 0 is played on another machine: its hold is not this machine's to draw.
	input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 1.0)
	view.step(0.0, actors, 2, _grid(), views)
	while view.is_moving():
		view.advance()
	check_equal(view.stage_of(0), 0, "a seat of another machine never opens a map here")
	# Let go: it closes the same way back.
	input.call(&"send_virtual", 1, PartyMapViewScript.ACTION, 0.0)
	view.step(0.0, actors, 3, _grid(), views)
	var closing: Array[int] = []
	while view.is_moving():
		view.advance()
		closing.append(view.stage_of(1))
	check_equal(closing, [3, 2, 1, 0] as Array[int], "let go, it closes a stage a frame")
	check(map != null, "the map")


func test_the_map_shows_the_rooms_seen_the_bridges_from_them_and_the_kinds_they_lead_to() -> void:
	var map: BiomeMap = _start(1)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	view.step(0.0, actors, 1, _grid(), _two_views())
	check_equal(view.places(), 5, "every piece")
	check(view.draws(0), "the start room, entered")
	check(view.draws(3) and view.draws(4), "the bridges from the start room are drawn")
	# The owner, 2026-11-20: "There should be no dead ends!": a bridge drawn never ends in the dark,
	# so the rooms it leads to are drawn too, in the shadow of a room only shown.
	check(view.draws(WEST) and view.draws(EAST), "and the rooms they lead to, so no bridge ends in the dark")
	check(view.shade_of(WEST) == 1 and view.shade_of(EAST) == 1, "in the stone's shadow, as a room only shown")
	check(view.draws_icon(WEST) and view.draws_icon(EAST), "and the kinds they lead to, as their mouths tell")
	var floor: ImageTexture = ImageTexture.create_from_image(PartyMapViewScript.floor_image_of(_grid(), 0))
	check(floor != null and floor.get_width() == ceili(_grid().place_rect(0).size.x / PartyMapViewScript.MAP_CELL), "a room's floor at a map pixel a MAP_CELL")
	_into(map, WEST, RoomSocket.Facing.EAST)
	view.step(0.0, actors, 1, _grid(), _two_views())
	check(view.draws(WEST), "entered, the antechamber is drawn")
	check_equal(view.shade_of(WEST), 3, "with every map shut, as it stands: the stone's light")


## The run's start made faster (2026-12-11): a place's floor is read by `RoomGrid.floor_mask`, the
## same three asks at each map pixel's middle the map made before (`place_at`, `cell_at`'s room wall,
## `is_hole`), for every place of a laid biome; and its floor thinned only once drawn so is the floor
## thinned as it was.
func test_a_floor_is_read_as_it_was_and_thinned_when_drawn() -> void:
	_start(1)
	var grid: RoomGrid = _grid()
	var cell: float = PartyMapViewScript.MAP_CELL
	for place in grid.places():
		var rect: Rect2 = grid.place_rect(place)
		var w: int = ceili(rect.size.x / cell)
		var h: int = ceili(rect.size.y / cell)
		var mask: PackedByteArray = grid.floor_mask(place, rect, w, h, cell)
		var differs: int = 0
		for y in h:
			for x in w:
				var at: Vector2 = rect.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * cell
				var was: bool = grid.place_at(at) == place and (grid.cell_at(at) & RoomGrid.ROOM_CELL) == 0 and not grid.is_hole(at)
				if was != (mask[y * w + x] != 0):
					differs += 1
		check_equal(differs, 0, "place %d: every map pixel's floor as the grid answers it" % place)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	view.step(0.0, actors, 1, grid, _two_views())
	var floor: ImageTexture = ImageTexture.create_from_image(PartyMapViewScript.floor_image_of(grid, 0))
	var lazy: ImageTexture = view._thinned_floor(0, 0)
	check(lazy != null and lazy.get_image().get_data() == PartyMapViewScript.thinned(floor, 1).get_image().get_data(), "the start room's floor thinned when drawn is thinned as before")


## The performance pass (2026-11-21): with every map shut, a frame settles nothing (the looks are
## drawn only once a map opens); read, or a map opening, they are settled as the frame left them.
func test_a_shut_map_settles_its_looks_only_when_read_or_opened() -> void:
	var map: BiomeMap = _start(1)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	view.step(0.0, actors, 1, _grid(), _two_views())
	_into(map, WEST, RoomSocket.Facing.EAST)
	view.step(0.0, actors, 1, _grid(), _two_views())
	check(view.waits_to_settle(), "a shut map's frame settles nothing")
	view.advance()
	check(not view.waits_to_settle(), "a map's step settles it first")
	check_equal(view.shade_of(WEST), 3, "to the looks as they stand: the stone's light")
	view.step(0.0, actors, 1, _grid(), _two_views())
	check_equal(view.shade_of(WEST), 3, "and read, the same")
	check(not view.waits_to_settle(), "read, it is settled")


## The frame-dips task of 2026-12-13: the party's map told (a room entered) or a seat's stats told,
## every map shut, settles nothing then (it walked every place of the world, 5 to 10 ms in a biome
## laid whole); the looks are settled when next read, to the map as told.
func test_a_shut_map_told_the_party_map_settles_when_read() -> void:
	var map: BiomeMap = _start(1)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	view.step(0.0, actors, 1, _grid(), _two_views())
	check_equal(view.shade_of(WEST), 1, "a room not entered: the stone's shadow")
	check(not view.waits_to_settle(), "read, it is settled")
	var seen: PackedByteArray = view._seen.duplicate()
	seen[WEST] = PartyMapViewScript.ENTERED
	view._on_rooms_seen(seen, false)
	check(view.waits_to_settle(), "told the party's map, it waits to settle")
	view._on_run_stats_told(0, {&"secret_sense": 0.0})
	check(view.waits_to_settle(), "told a seat's stats too")
	check_equal(view.shade_of(WEST), 3, "read, it is settled to the map as told: the stone's light")
	check(not view.waits_to_settle(), "and settled")
	check(map != null, "the world")


## The owner, 2026-11-20: "There should be no dead ends!" On the map no bridge ends in the dark: each
## drawn bridge's far room is drawn too; a secret room not yet found is not, and so neither is its
## bridge, until its rock is broken.
func test_no_bridge_on_the_map_ends_in_the_dark() -> void:
	var map: BiomeMap = _start_kinds(1, &"secret", &"fight")
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	view.step(0.0, actors, 1, _grid(), _two_views())
	var to_secret: int = -1
	for bridge in map.bridges():
		var place: int = map.rooms() + bridge
		if map.end_room(bridge, 0) == WEST or map.end_room(bridge, 1) == WEST:
			to_secret = place
		if view.draws(place):
			for end in 2:
				check(view.draws(map.end_room(bridge, end)), "bridge %d is drawn: so is its room %d" % [bridge, map.end_room(bridge, end)])
	check(to_secret >= 0, "a bridge leads to the secret room")
	check(not view.draws(WEST) and not view.draws(to_secret), "the secret room not found: neither it nor its bridge on the map")
	check(view.draws(EAST), "the court a bridge leads to is drawn")
	flow.locks.open(WEST, _grid())
	view.step(0.0, actors, 1, _grid(), _two_views())
	check(view.draws(WEST) and view.draws(to_secret), "found: its bridge and the room on the map")
	check_equal(view.shade_of(WEST), 1, "in the stone's shadow, as a room only shown")


## The owner's secret ways (2026-11-20): the Y map shows a secret room only once found, whichever
## way: one reached by a rune (no bridge to draw it for) is drawn once its rune is found, in the
## stone's shadow as a room only shown, and lit once entered; one shown on the party's map (its
## `map_reveal`) but not found is never drawn.
func test_a_secret_room_reached_by_a_rune_is_on_the_map_only_once_found() -> void:
	var map: BiomeMap = BiomeMaps.rune_secret(registry)
	input.add_virtual_device(0)
	check(flow.start_biome(0, map, [RoomFight.new(), RoomFight.new()] as Array[RoomFight]), "the biome starts")
	tick.run(DT)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	view.step(0.0, actors, 1, _grid(), _two_views())
	check(view.draws(0), "the nave is on the map")
	check(not view.draws(1), "the rune's secret room not found: not on the map")
	var seen: PackedByteArray = flow.party_map.seen.duplicate()
	seen[1] = 1
	events.rooms_seen.emit(seen, false)
	view.step(0.0, actors, 1, _grid(), _two_views())
	check(not view.draws(1) and not view.draws_icon(1), "shown on the party's map but not found: still not drawn, nor its icon")
	flow.locks.open(1, _grid())
	view.step(0.0, actors, 1, _grid(), _two_views())
	check(view.draws(1), "found: on the map, with no bridge to draw it for")
	check(view.draws_icon(1), "and its icon")
	check_equal(view.shade_of(1), 1, "in the stone's shadow, as a room only shown")


## The run stat `secret_sense` (the owner's answer of 2026-11-19): a secret room within that many
## pixels of a room the party entered shows on that player's own map only, worked out from the party's
## map and the seat's stat as told (`run_stats_told`).
func test_a_players_secret_sense_shows_a_secret_room_near_on_their_own_map_only() -> void:
	var map: BiomeMap = BiomeMaps.split(registry, [0, 0, 0] as Array[int], [BiomeMaps.FIRST, BiomeMaps.MIDDLE, BiomeMaps.LAST] as Array[StringName], [&"fight", &"start", &"secret"] as Array[StringName])
	for seat in 2:
		input.add_virtual_device(seat)
	check(flow.start_biome(0, map, [RoomFight.new(), RoomFight.new(), RoomFight.new()] as Array[RoomFight]), "the biome starts")
	tick.run(DT)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	view.step(0.0, actors, 3, _grid(), _two_views())
	check(not view.draws(EAST), "the secret room is not on the party's map")
	check(not view.senses(0, EAST) and view.sense_shade_of(0, EAST) == 0, "no sense (the base, 0): nobody's map shows it")
	var gap: float = PartyMapViewScript.sense_gap(_grid().place_rect(EAST), _grid().place_rect(0))
	check(gap > 0.0, "the secret room lies a bridge away from the start room, slab to slab (their places touch)")
	events.run_stats_told.emit(0, {&"secret_sense": gap - 1.0})
	check(not view.senses(0, EAST), "a sense short of it shows nothing")
	events.run_stats_told.emit(0, {&"secret_sense": gap + 1.0})
	check(view.senses(0, EAST), "within the seat's sense of a room entered: sensed")
	check_equal(view.sense_shade_of(0, EAST), PartyMapViewScript.SENSED_STAGES, "drawn on that player's map in its own look, the void's faint light (every map shut: as it stands)")
	check(not view.senses(1, EAST) and view.sense_shade_of(1, EAST) == 0, "never on another player's map")
	check(not view.senses(0, WEST), "a room that is no secret one is never sensed")
	check(not view.draws(EAST), "the party's map is as it was")
	# Found (its rock broken) with nobody in it yet: drawn for its bridge, so sensed no more (the
	# review's: the sense was worked out again only as the party's map changed).
	flow.locks.open(EAST, _grid())
	view.step(0.0, actors, 3, _grid(), _two_views())
	check(view.draws(EAST) and not view.senses(0, EAST), "found: on the party's map, no longer sensed")
	check_equal(view.sense_shade_of(0, EAST), 0, "its sensed look gone (every map shut: as it stands)")


## The owner, 2026-11-19: a sensed secret room reads as secret, in a faint void light of its own,
## not the stone's shadow of a room only shown; on an open map it comes in through its stages.
func test_a_sensed_secret_room_comes_in_through_its_own_void_light() -> void:
	var map: BiomeMap = BiomeMaps.split(registry, [0, 0, 0] as Array[int], [BiomeMaps.FIRST, BiomeMaps.MIDDLE, BiomeMaps.LAST] as Array[StringName], [&"fight", &"start", &"secret"] as Array[StringName])
	input.add_virtual_device(0)
	check(flow.start_biome(0, map, [RoomFight.new(), RoomFight.new(), RoomFight.new()] as Array[RoomFight]), "the biome starts")
	tick.run(DT)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	var views: ScreenViewsScript = _two_views()
	view.input = input as InputManagerScript
	input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 1.0)
	view.step(0.0, actors, 1, _grid(), views)
	while view.is_moving():
		view.advance()
		view.step(0.0, actors, 1, _grid(), views)
	check_equal(view.stage_of(0), PartyMapViewScript.OPEN_STAGES, "open")
	var gap: float = PartyMapViewScript.sense_gap(_grid().place_rect(EAST), _grid().place_rect(0))
	events.run_stats_told.emit(0, {&"secret_sense": gap + 1.0})
	var stages: Array[int] = [view.sense_shade_of(0, EAST)]
	while view.is_moving():
		view.advance()
		view.step(0.0, actors, 1, _grid(), views)
		stages.append(view.sense_shade_of(0, EAST))
	check_equal(stages, [0, 1, 2, 3] as Array[int], "on an open map it comes in a stage a frame")
	check_equal(view.drawn_colour(0, EAST), Palette.shades_of(&"void")[1], "it rests in the void's faint light: it reads as secret")
	check_equal(view.drawn_colour(1, EAST), Color.TRANSPARENT, "not on another player's map")
	# Shown on the party's map (as a seen room's neighbour is) but not found: a secret room is drawn
	# only once found (the owner, 2026-11-20), so it stays this player's sense alone.
	var seen: PackedByteArray = flow.party_map.seen.duplicate()
	seen[EAST] = 1
	events.rooms_seen.emit(seen, false)
	view.step(0.0, actors, 1, _grid(), views)
	check(not view.draws(EAST), "shown but not found: the party's map does not draw a secret room")
	for bridge in map.bridges():
		if map.end_room(bridge, 0) == EAST or map.end_room(bridge, 1) == EAST:
			check(not view.draws(map.rooms() + bridge), "nor its bridge (no bridge into the dark, the secret kept: the review's)")
	check_equal(view.drawn_colour(0, EAST), Palette.shades_of(&"void")[1], "still sensed, in the void's faint light")
	# Found (its rock broken), the party's map takes it over: it steps down through the void's shadow
	# to the stone's, never in one jump (the review's).
	flow.locks.open(EAST, _grid())
	var looks: Array[Color] = [view.drawn_colour(0, EAST)]
	while view.is_moving():
		view.advance()
		view.step(0.0, actors, 1, _grid(), views)
		if view.drawn_colour(0, EAST) != looks.back():
			looks.append(view.drawn_colour(0, EAST))
	var stone: PackedColorArray = Palette.shades_of(&"stone")
	var voids: PackedColorArray = Palette.shades_of(&"void")
	check_equal(looks, [voids[1], voids[0], stone[0]] as Array[Color], "void light, void shadow, then the stone's shadow of a room shown, a look a frame")


## The owner, 2026-11-20 (on #895): a room only known through a bridge, drawn in the stone's shadow,
## comes in through stages on an open map (a quarter of its pixels, half, all: whole pixels, never a
## fade), not in one step; its bridge with it. Found here while the map is open: a secret room.
func test_a_room_known_through_a_bridge_comes_in_by_stages() -> void:
	var map: BiomeMap = _start_kinds(1, &"secret", &"fight")
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	var views: ScreenViewsScript = _two_views()
	view.input = input as InputManagerScript
	input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 1.0)
	view.step(0.0, actors, 1, _grid(), views)
	while view.is_moving():
		view.advance()
		view.step(0.0, actors, 1, _grid(), views)
	check_equal(view.in_stage_of(EAST), PartyMapViewScript.IN_STAGES, "the court, drawn as the map opened, whole")
	check_equal(view.in_stage_of(WEST), 0, "the secret room not drawn")
	var to_secret: int = -1
	for bridge in map.bridges():
		if map.end_room(bridge, 0) == WEST or map.end_room(bridge, 1) == WEST:
			to_secret = map.rooms() + bridge
	flow.locks.open(WEST, _grid())
	view.step(0.0, actors, 1, _grid(), views)
	var stages: Array[int] = []
	var shades: Array[int] = []
	var bridge_stages: Array[int] = []
	while view.is_moving():
		view.advance()
		view.step(0.0, actors, 1, _grid(), views)
		stages.append(view.in_stage_of(WEST))
		shades.append(view.shade_of(WEST))
		bridge_stages.append(view.in_stage_of(to_secret))
	check_equal(stages.slice(0, 3), [1, 2, 3] as Array[int], "known through its bridge: a quarter, half, then all of it, a stage a frame")
	check_equal(shades.slice(0, 3), [1, 1, 1] as Array[int], "in the stone's shadow all through")
	check_equal(bridge_stages.slice(0, 3), [1, 2, 3] as Array[int], "its bridge with it")
	check(PartyMapViewScript.IN_STAGES >= 3, "at least 3 stages (Smooth)")
	# The thinned floors keep what the stage before drew.
	var floor := Image.create(6, 4, false, Image.FORMAT_RGBA8)
	floor.fill(Color.WHITE)
	var quarter: Image = PartyMapViewScript.thinned(ImageTexture.create_from_image(floor), 1).get_image()
	var half: Image = PartyMapViewScript.thinned(ImageTexture.create_from_image(floor), 2).get_image()
	var kept: int = 0
	var lost: int = 0
	for y in 4:
		for x in 6:
			kept += 1 if half.get_pixel(x, y).a > 0.0 else 0
			if quarter.get_pixel(x, y).a > 0.0 and half.get_pixel(x, y).a == 0.0:
				lost += 1
	check_equal(kept, 12, "half its pixels at the second stage")
	check_equal(lost, 0, "the first stage's pixels kept at the second")


func test_on_an_open_map_a_room_comes_in_through_the_shades_and_a_new_size_reopens() -> void:
	var map: BiomeMap = _start(1)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	var views: ScreenViewsScript = _two_views()
	view.input = input as InputManagerScript
	input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 1.0)
	view.step(0.0, actors, 1, _grid(), views)
	while view.is_moving():
		view.advance()
		view.step(0.0, actors, 1, _grid(), views)
	check_equal(view.stage_of(0), PartyMapViewScript.OPEN_STAGES, "open")
	check_equal(view.shade_of(WEST), 1, "the antechamber in the stone's shadow, as its bridge leads there (no dead end)")
	check_equal(view.icon_rows_of(WEST), KindIconScript.ROWS, "and its icon")
	_into(map, WEST, RoomSocket.Facing.EAST)
	view.step(0.0, actors, 1, _grid(), views)
	var shades: Array[int] = []
	while view.is_moving():
		view.advance()
		shades.append(view.shade_of(WEST))
	# Its empty fight is cleared as it is entered: its icon's done look steps with the shades and
	# goes on after them.
	check_equal(shades.slice(0, 2), [2, 3] as Array[int], "entered while the map is open: it climbs from its shadow a shade a frame")
	check_equal(view.done_of(WEST), KindIconScript.DONE_STAGES, "and, cleared, its icon stepped to the done look")
	# The screen merges under it: one view of the whole screen, a bigger frame. It closes, then opens again.
	var frame: Rect2i = view.frame_of(0)
	var one := ScreenViewsScript.new()
	one.set_single(SCREEN, Transform2D.IDENTITY, 1)
	view.step(0.0, actors, 1, _grid(), one)
	check_equal(view.frame_of(0).size, frame.size, "no jump: the frame keeps its size this frame")
	var stages: Array[int] = []
	while view.is_moving():
		view.advance()
		view.step(0.0, actors, 1, _grid(), one)
		stages.append(view.stage_of(0))
	check_equal(stages, [3, 2, 1, 0, 1, 2, 3, 4] as Array[int], "it closes and opens again")
	check(view.frame_of(0).size != frame.size, "at its new size")


func test_the_map_stays_shut_while_a_menu_holds_the_player_or_no_view_holds_it() -> void:
	_start(2)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	view.input = input as InputManagerScript
	input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 1.0)
	input.call(&"set_captured", 0, true)
	view.step(0.0, actors, 1, _grid(), _two_views())
	check(not view.is_moving() and view.stage_of(0) == 0, "its builder open (Y is the builder's): no map")
	input.call(&"set_captured", 0, false)
	# Split, but no view holds seat 2: never over another player's view.
	input.call(&"add_virtual_device", 2)
	input.call(&"send_virtual", 2, PartyMapViewScript.ACTION, 1.0)
	view.step(0.0, actors, 4, _grid(), _two_views())
	view.advance()
	view.step(0.0, actors, 4, _grid(), _two_views())
	check(view.shown_rect(2).size == Vector2i.ZERO, "no map drawn for a seat no view holds")


func test_a_machine_that_joins_mid_run_has_the_map_and_the_dark_right() -> void:
	var map: BiomeMap = _start(1)
	_into(map, WEST, RoomSocket.Facing.EAST)
	var snapshot := Snapshot.take(tick.state_areas(), root)
	# A joining machine's view: it heard nothing of the run but the restore.
	var dark := UnseenDarkScript.new()
	dark.pieces = _hearing()
	own(dark)
	root.add_child(dark)
	dark.bind(events)
	var view := PartyMapViewScript.new()
	view.pieces = _hearing()
	own(view)
	root.add_child(view)
	view.bind(events)
	check(snapshot.restore(tick.state_areas(), root).is_empty(), "restored")
	dark.step(0.0, _grid())
	view.step(0.0, actors, 1, _grid(), _two_views())
	check(not dark.is_dim(0), "the start room lit")
	check(not dark.is_dim(WEST) and dark.lift_of(WEST) == dark.lift_at(WEST), "the antechamber, entered before the join, lit at once")
	check(dark.is_dim(EAST), "the court dim (RL10)")
	check(not dark.is_moving(), "drawn as it stands, nothing played in")
	check(view.draws(0) and view.shade_of(WEST) == 3 and view.shade_of(EAST) == 1, "the joiner's map: the rooms entered before it came lit, the court only led to in shadow")


func test_a_restore_into_the_world_shown_draws_the_dark_as_it_stands() -> void:
	var map: BiomeMap = _start(1)
	var dark: UnseenDarkScript = feel.call(&"unseen_dark") as UnseenDarkScript
	dark.step(0.0, _grid())
	var later_entered := Snapshot.take(tick.state_areas(), root)
	_into(map, WEST, RoomSocket.Facing.EAST)
	_into(map, EAST, RoomSocket.Facing.WEST)
	var both := Snapshot.take(tick.state_areas(), root)
	check(later_entered.restore(tick.state_areas(), root).is_empty(), "back to the start")
	dark.step(0.0, _grid())
	while dark.is_moving():
		dark.advance()
	check(dark.is_dim(EAST), "the court dim (RL10)")
	check(both.restore(tick.state_areas(), root).is_empty(), "a restore into the same world, both rooms entered")
	dark.step(0.0, _grid())
	check(not dark.is_dim(WEST) and dark.lift_of(WEST) == dark.lift_at(WEST), "the antechamber lit at once")
	check(not dark.is_dim(EAST) and dark.lift_of(EAST) == dark.lift_at(EAST), "the court too")
	check(not dark.is_moving(), "nothing played in")


# --- The map held while moving (the owner, 2026-11-19: it opened and closed in a loop) ---------

## One view of a small screen (the map cut by it), its anchor at `anchor`.
static func _small_view(anchor: Vector2) -> ScreenViewsScript:
	var views := ScreenViewsScript.new()
	var screen := Vector2(100, 70)
	views.screen = screen
	views.count = 1
	views.set_view(0, 1, Transform2D.IDENTITY, anchor)
	var corners := PackedVector2Array([Vector2.ZERO, Vector2(screen.x, 0), screen, Vector2(0, screen.y)])
	for at in 4:
		views.set_corner(0, at, corners[at])
	views.set_corners(0, 4)
	return views


func test_a_held_map_stays_open_while_its_player_moves() -> void:
	_start(1)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	view.input = input as InputManagerScript
	input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 1.0)
	var anchor := Vector2(46, 33)
	view.step(0.0, actors, 1, _grid(), _small_view(anchor))
	while view.is_moving():
		view.advance()
		view.step(0.0, actors, 1, _grid(), _small_view(anchor))
	check_equal(view.stage_of(0), PartyMapViewScript.OPEN_STAGES, "held, it is open")
	var size: Vector2i = view.frame_of(0).size
	check(view.scale_of(0) == 1 and size.x < 100, "cut by its small cell (as a split's cell or a big biome's map is): %s" % size)
	# The player walks: its view's anchor and its wizard move a little every frame, as the camera
	# follows and zooms.
	var lowest: int = PartyMapViewScript.OPEN_STAGES
	for frame in 90:
		anchor += Vector2(0.13, -0.07) if frame < 45 else Vector2(-0.11, 0.06)
		Actor.set_place_of(_wizard(0), _wizard(0).global_position + Vector2(1.5, 0.5))
		view.step(1.0 / 60.0, actors, 1, _grid(), _small_view(anchor))
		lowest = mini(lowest, view.stage_of(0))
	check_equal(lowest, PartyMapViewScript.OPEN_STAGES, "it never closes while held and moving")
	check_equal(view.frame_of(0).size, size, "its frame keeps its size")
	# A split that changes under it still closes it to open again at its new size (never a jump).
	view.step(0.0, actors, 1, _grid(), _two_views())
	check(view.is_moving() and view.stage_of(0) == PartyMapViewScript.OPEN_STAGES, "a new split: it closes first, at the size it has")
	view.advance()
	check_equal(view.stage_of(0), PartyMapViewScript.OPEN_STAGES - 1, "closing a stage a frame")


func test_the_picked_room_is_outlined_on_its_players_open_map_in_stages() -> void:
	_start(2)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	var views: ScreenViewsScript = _two_views()
	view.input = input as InputManagerScript
	# The pick is the large map's (the owner, 2026-12-08).
	events.map_full_shown.emit(0, true)
	view.step(0.0, actors, 3, _grid(), views)
	while view.is_moving():
		view.advance()
		view.step(0.0, actors, 3, _grid(), views)
	events.map_pick_changed.emit(0, 0, PackedInt32Array([-1, -1, -1, -1]))
	check_equal(view.pick_of(0), 0, "seat 0 picked the start room")
	var stages: Array[int] = []
	while view.is_moving():
		view.advance()
		stages.append(view.pick_stage_of(0))
	check_equal(stages, [1, 2, 3] as Array[int], "its outline steps in a stage a frame (Smooth)")
	check_equal(view.pick_stage_of(1), 0, "nothing on the other player's map")
	events.map_pick_changed.emit(0, WEST, PackedInt32Array([-1, -1, -1, -1]))
	var turning: Array = []
	while view.is_moving():
		view.advance()
		turning.append([view.outlined_of(0), view.pick_stage_of(0)])
	check_equal(turning, [[0, 2], [0, 1], [0, 0], [WEST, 1], [WEST, 2], [WEST, 3]], "a new pick: the old outline steps out, then the new one in (never a jump)")
	events.map_pick_changed.emit(0, -1, PackedInt32Array([-1, -1, -1, -1]))
	var going: Array[int] = []
	while view.is_moving():
		view.advance()
		going.append(view.pick_stage_of(0))
	check_equal(going, [2, 1, 0] as Array[int], "no pick: the outline steps out")
	events.map_full_shown.emit(0, false)
	_settle(view, views, 3)


func test_the_peek_draws_no_pick() -> void:
	_start(1)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	var views: ScreenViewsScript = _two_views()
	view.input = input as InputManagerScript
	input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 1.0)
	_settle(view, views, 1)
	events.map_pick_changed.emit(0, 0, PackedInt32Array([-1, -1, -1, -1]))
	_settle(view, views, 1)
	check_equal(view.pick_stage_of(0), 0, "held, the peek outlines nothing")
	events.map_pick_changed.emit(0, -1, PackedInt32Array([-1, -1, -1, -1]))
	input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 0.0)
	_settle(view, views, 1)


# --- The large map (the owner, 2026-12-08: "Tap opens a full map") ------------------------------


## Seat 0's map held open on `views` (the peek), every stage stepped.
func _settle(view: PartyMapViewScript, views: ScreenViewsScript, seats: int) -> Array[int]:
	var stages: Array[int] = []
	view.step(0.0, actors, seats, _grid(), views)
	for _frame in 40:
		if not view.is_moving():
			break
		view.advance()
		view.step(0.0, actors, seats, _grid(), views)
		stages.append(view.stage_of(0))
	return stages


func test_a_tapped_map_opens_bigger_in_the_middle_of_its_cell() -> void:
	_start(2)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	var views: ScreenViewsScript = _two_views()
	view.input = input as InputManagerScript
	input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 1.0)
	_settle(view, views, 3)
	check(not view.is_full(0), "held: the peek")
	var peek: Rect2i = view.frame_of(0)
	var peek_scale: int = view.scale_of(0)
	# The tap: the HUD tells the large map open as the button is let go.
	events.map_full_shown.emit(0, true)
	input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 0.0)
	var stages: Array[int] = _settle(view, views, 3)
	check_equal(stages, [3, 2, 1, 0, 1, 2, 3, 4] as Array[int], "the peek closes and the large map opens (Smooth, never a jump)")
	check(view.is_full(0), "the large map")
	var full: Rect2i = view.frame_of(0)
	check(view.scale_of(0) > peek_scale, "drawn bigger: %d, the peek %d" % [view.scale_of(0), peek_scale])
	check(full.size.x > peek.size.x and full.size.y > peek.size.y, "a larger frame: %s, the peek %s" % [full, peek])
	var middle: Vector2 = PartyMapViewScript.cell_middle(views, 0)
	check((Vector2(full.get_center()) - middle).length() <= 1.0, "in the middle of its own cell: %s, the cell's %s" % [full.get_center(), middle])
	check(Rect2(Vector2.ZERO, Vector2(SCREEN.x * 0.5, SCREEN.y)).encloses(Rect2(full)), "inside seat 0's cell")
	check_equal(view.stage_of(1), 0, "nothing on the other player's view")
	events.map_full_shown.emit(0, false)
	_settle(view, views, 3)
	check_equal(view.stage_of(0), 0, "closed, nothing held: shut")
	view.input = null


func test_the_large_maps_pick_shows_an_arrow_for_each_arm_and_is_told_to_the_hud() -> void:
	_start(1)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	var views: ScreenViewsScript = _two_views()
	var boxes: Array[Rect2i] = []
	events.map_pick_shown.connect(func(_seat: int, box: Rect2i) -> void: boxes.append(box))
	events.map_full_shown.emit(0, true)
	_settle(view, views, 1)
	check(view.is_full(0), "the large map open")
	var ways := PackedInt32Array([-1, EAST, -1, WEST])
	events.map_pick_changed.emit(0, 0, ways)
	var picked: Array[int] = []
	while view.is_moving():
		view.advance()
		view.step(0.0, actors, 1, _grid(), views)
		picked.append(view.pick_stage_of(0))
	check_equal(picked, [1, 2, 3] as Array[int], "the outline (and its arrows by rows) steps in")
	check_equal(view.ways_drawn(0), ways, "an arrow for the arms that lead somewhere: right to the court, left to the antechamber")
	check(not boxes.is_empty() and boxes.back().size != Vector2i.ZERO, "the pick's place told to the HUD once whole")
	var by: int = roundi(view.transform.get_scale().x)
	var frame := Rect2i(view.frame_of(0).position * by, view.frame_of(0).size * by)
	check(frame.encloses(boxes.back()), "inside the frame: %s in %s" % [boxes.back(), frame])
	# Only the arms change (a room cleared meanwhile): the outline steps out and in with them.
	var more := PackedInt32Array([-1, EAST, -1, -1])
	events.map_pick_changed.emit(0, 0, more)
	var turning: Array = []
	while view.is_moving():
		view.advance()
		view.step(0.0, actors, 1, _grid(), views)
		turning.append(view.pick_stage_of(0))
	check_equal(turning, [2, 1, 0, 1, 2, 3], "new arms: out and in again (never a jump)")
	check_equal(view.ways_drawn(0), more, "one arrow now")
	check_equal(boxes[boxes.size() - 2], Rect2i(), "the tag told to go while the outline stepped out")
	events.map_pick_changed.emit(0, -1, PackedInt32Array([-1, -1, -1, -1]))
	events.map_full_shown.emit(0, false)
	_settle(view, views, 1)


func test_the_peek_waits_out_a_taps_time_so_a_tap_never_flashes_it() -> void:
	check_equal(PartyMapViewScript.PEEK_AFTER, MapFullScript.TAP_SECONDS, "the peek waits exactly as long as the HUD's tap")
	_start(1)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	var views: ScreenViewsScript = _two_views()
	view.peek_after = PartyMapViewScript.PEEK_AFTER
	view.input = input as InputManagerScript
	input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 1.0)
	for _frame in 12:
		view.step(1.0 / 60.0, actors, 1, _grid(), views)
	check_equal(view.stage_of(0), 0, "held 0.2 s: nothing yet")
	# The tap: let go, the HUD opens the large map; no peek ever opened.
	input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 0.0)
	events.map_full_shown.emit(0, true)
	var stages: Array[int] = []
	for _frame in 40:
		view.step(1.0 / 60.0, actors, 1, _grid(), views)
		stages.append(view.stage_of(0))
	check(view.is_full(0), "straight to the large map")
	var rising: bool = true
	for at in range(1, stages.size()):
		rising = rising and stages[at] >= stages[at - 1]
	check(rising and stages.back() == PartyMapViewScript.OPEN_STAGES, "it opens once, never closing first: %s" % [stages])
	events.map_full_shown.emit(0, false)
	for _frame in 40:
		view.step(1.0 / 60.0, actors, 1, _grid(), views)
	# Held past the tap's time: the peek opens.
	input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 1.0)
	for _frame in 20:
		view.step(1.0 / 60.0, actors, 1, _grid(), views)
	check(view.stage_of(0) > 0 and not view.is_full(0), "held 0.33 s: the peek opens")
	input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 0.0)
	for _frame in 40:
		view.step(1.0 / 60.0, actors, 1, _grid(), views)
	view.input = null


## The mouths' doors and signs read only when what they read changed (the performance pass of
## 2026-12-14: the grid's seals and shut mouths, the rooms told, the wizards' places, the near places)
## miss nothing: after every frame stepped so, a read of every frame as before (`MouthLooks.read`,
## `MouthSymbols._see`) changes nothing they want, while the wizard walks from room to bridge, stands
## still, a room is sealed and opened, a mouth shut and opened, and the joins and the rooms are told.
func test_the_mouths_read_on_change_miss_nothing() -> void:
	_start(1)
	var mouths: MouthLooksScript = feel.call(&"mouth_looks") as MouthLooksScript
	var symbols: MouthSymbolsScript = feel.call(&"mouth_symbols") as MouthSymbolsScript
	var grid: RoomGrid = _grid()
	mouths.step(0.0, grid)
	symbols.step(0.0, actors, 1, grid)
	check(mouths.mouths() >= 2, "mouths found (%d)" % mouths.mouths())
	var area := Rect2(mouths.area_of(0))
	var spots: Array[Vector2] = [grid.place_rect(EAST).get_center(), area.get_center() + Vector2(40.0, 0.0), area.get_center() + Vector2(-40.0, 0.0), grid.place_rect(WEST).get_center()]
	var skipped: int = 0
	for frame in 120:
		if frame % 12 == 0:
			Actor.set_place_of(_wizard(0), spots[(frame / 12) % spots.size()])
		if frame == 30:
			grid.set_sealed(WEST, true)
		if frame == 45:
			grid.shut_mouth(area, true)
		if frame == 60:
			grid.set_sealed(WEST, false)
			grid.shut_mouth(area, false)
		if frame == 75:
			var walkway: int = grid.place_at(area.get_center())
			events.world_joins_shown.emit(PackedInt32Array([walkway]), [] as Array[Rect2], PackedInt32Array([walkway]), false)
			ViewLater.run()
		if frame == 95:
			events.world_joins_shown.emit(PackedInt32Array(), [] as Array[Rect2], PackedInt32Array(), false)
			ViewLater.run()
		mouths.step(DT, grid)
		symbols.step(DT, actors, 1, grid)
		if mouths._reads_left == 0 and symbols._sees_left == 0:
			skipped += 1
		var wanted: Array = [mouths._sealed.duplicate(), mouths._open.duplicate(), symbols._near.duplicate(), symbols._want_rows.duplicate(), symbols._want_done.duplicate()]
		# Each worked out again whatever it was last read for.
		mouths.asks_every_frame = true
		symbols.asks_every_frame = true
		mouths.read(grid)
		symbols._see(actors, 1, grid)
		mouths.asks_every_frame = false
		symbols.asks_every_frame = false
		var again: Array = [mouths._sealed, mouths._open, symbols._near, symbols._want_rows, symbols._want_done]
		if wanted != again:
			check(false, "frame %d: read on change %s, read every frame %s" % [frame, wanted, again])
			return
	check(skipped > 40, "still frames read nothing (%d of 120)" % skipped)


## The last place's door's skulls on the map: lit with the map shut they are lit as it opens; lit with it open
## they flare, and the map moves until they are still.
func test_the_last_door_s_skulls_flare_on_an_open_map_only() -> void:
	_start(1)
	var party: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	var door := Rect2(_grid().place_rect(WEST).get_center(), Vector2(8.0, 8.0))
	var tell := func(down: Array[int], again: bool) -> void:
		events.last_door_shown.emit(WEST, door, Vector2.UP, PackedByteArray(down), again)
		ViewLater.run()
	tell.call([0, 0] as Array[int], true)
	_steps(party, 4)
	tell.call([1, 0] as Array[int], false)
	_steps(party, 4)
	events.map_full_shown.emit(0, true)
	ViewLater.run()
	_steps(party, 6)
	check(not party.marks.skulls.is_moving() and party.marks.skulls.light_of(0) == 1.0, "lit while shut: it stands lit as the map opens")
	_steps(party, 60)
	check(not party.is_moving(), "still")
	tell.call([1, 1] as Array[int], false)
	check(party.is_moving(), "the last one lights on an open map")
	_steps(party, 20)
	check(party.marks.skulls.blaze() > 0.0, "all blaze")
	_steps(party, 120)
	check(not party.is_moving() and party.marks.skulls.light_of(1) == 1.0, "then still, lit")
	events.map_full_shown.emit(0, false)
	ViewLater.run()


func _steps(party: PartyMapViewScript, frames: int) -> void:
	for frame in frames:
		party.step(DT, actors, 1, _grid(), _two_views())


## The shut map's frames that place and tell no seat (the performance pass of 2026-12-14,
## `PartyMapView._shut_and_told`) miss nothing: after every such frame, placing and telling every
## seat as every frame did (`_place_and_tell`) changes nothing of what it keeps or told, while a seat
## peeks and lets go, taps the large map open and shut, the split changes while shut, and frames go by
## idle. And such frames are most of the idle ones.
func test_the_shut_maps_skipped_frames_miss_nothing() -> void:
	_start(2)
	var view: PartyMapViewScript = feel.call(&"party_map") as PartyMapViewScript
	var two: ScreenViewsScript = _two_views()
	var one: ScreenViewsScript = _small_view(Vector2(320.0, 180.0))
	var frames: Array = []
	view.input = input as InputManagerScript
	events.map_frame_shown.connect(func(seat: int, frame: Rect2i, open: bool) -> void: frames.append([seat, frame, open]))
	var skipped_before: int = view.skipped_frames
	var checked: int = 0
	for frame in 160:
		if frame == 10:
			input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 1.0)
		if frame == 40:
			input.call(&"send_virtual", 0, PartyMapViewScript.ACTION, 0.0)
		if frame == 80:
			events.map_full_shown.emit(1, true)
		if frame == 100:
			events.map_full_shown.emit(1, false)
		var views: ScreenViewsScript = one if frame >= 130 and frame < 140 else two
		var skipped: int = view.skipped_frames
		view.step(1.0 / 60.0, actors, 3, _grid(), views)
		if view.skipped_frames == skipped:
			continue
		var kept: Array = [[view._maps[0].visible, view._maps[1].visible], view._stage.duplicate(), view._frame.duplicate(), view._told_frame.duplicate(), view._told_open.duplicate(), view._told_pick.duplicate(), view.stage_of(0), view.stage_of(1)]
		var told: int = frames.size()
		view._place_and_tell(actors, views, 0.0)
		var again: Array = [[view._maps[0].visible, view._maps[1].visible], view._stage.duplicate(), view._frame.duplicate(), view._told_frame.duplicate(), view._told_open.duplicate(), view._told_pick.duplicate(), view.stage_of(0), view.stage_of(1)]
		if kept != again or frames.size() != told:
			check(false, "frame %d: skipped %s, placed and told %s (told %d more)" % [frame, kept, again, frames.size() - told])
			return
		checked += 1
	check(view.skipped_frames - skipped_before > 60 and checked > 60, "most idle frames shut and skipped (%d)" % checked)
	check(frames.size() >= 2, "the maps opened and shut were told (%d)" % frames.size())
	view.input = null


## The portal home is marked over the room it opens in, rising in by rows on an open map; told again after
## a restore it stands at once; the doors forgotten, it goes.
func test_the_portal_home_is_marked_where_it_opens() -> void:
	_start(1)
	var view := feel.call(&"party_map") as PartyMapViewScript
	var views := _two_views()
	var area := Rect2(flow.biome.room_rect(0).get_center() - Vector2(24.0, 24.0), Vector2(48.0, 48.0))
	view.step(DT, actors, 1, _grid(), views)
	check(view.home_place() == -1 and view.home_rows() == 0, "no portal, no mark")
	events.map_full_shown.emit(0, true)
	ViewLater.run()
	for frame in SECOND_FRAMES:
		view.step(DT, actors, 1, _grid(), views)
	events.gather_door_shown.emit(3, RoomKind.DOOR_PORTAL_HOME, area, 0, 1, false, true)
	ViewLater.run()
	var rows: Array[int] = []
	for frame in SECOND_FRAMES:
		view.step(DT, actors, 1, _grid(), views)
		if rows.is_empty() or rows.back() != view.home_rows():
			rows.append(view.home_rows())
	check_equal(view.home_place(), 0, "over the room it stands in")
	check_equal(rows, [0, 1, 2, 3, 4, 5] as Array[int], "a row at a time")
	events.gather_door_shown.emit(-1, &"", Rect2(), 0, 0, false, true)
	events.gather_door_shown.emit(3, RoomKind.DOOR_PORTAL_HOME, area, 0, 1, false, true)
	ViewLater.run()
	view.step(DT, actors, 1, _grid(), views)
	check_equal(view.home_rows(), 5, "told again after a restore: as it stands")
	events.gather_door_shown.emit(-1, &"", Rect2(), 0, 0, false, false)
	ViewLater.run()
	view.step(DT, actors, 1, _grid(), views)
	check(view.home_place() == -1 and view.home_rows() == 0, "forgotten: gone")
	events.map_full_shown.emit(0, false)
	ViewLater.run()
