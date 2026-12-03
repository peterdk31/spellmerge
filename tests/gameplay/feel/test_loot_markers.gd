extends "res://tests/support/suite.gd"
## Loot's edge markers, labels and flashes, and the Y map's loot rule (docs/milestones/run-loop.md, RL1;
## gameplay/feel/loot_markers.gd, party_map_view.gd's `reveals_loot`): a chest or rare loot lying out
## of a view gets a marker only in a room the party has seen (entered, or shown by the map), and in a
## secret room only once it is found or sensed; never in an unseen room or an unfound secret room, and
## the map's icons follow the same rule. A chest is marked only on its own player's view. A flash
## steps up and back and the flash setting turns it off. On the real autoloads with the split test map
## (tests/support/biome_maps.gd: the nave the start room, west a fight, east a secret room).
# unit-test-heavy
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const PartyMapViewScript := preload("res://gameplay/feel/party_map_view.gd")
const LootMarkersScript := preload("res://gameplay/feel/loot_markers.gd")
const GroundItemsScript := preload("res://gameplay/feel/ground_items.gd")
const RewardItemsScript := preload("res://gameplay/feel/reward_items.gd")
const ScreenViewsScript := preload("res://core/display/screen_views.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const EventsScript := preload("res://core/events/events.gd")
const UnseenDarkScript := preload("res://gameplay/feel/unseen_dark.gd")
const DT: float = 1.0 / 60.0
const WEST: int = 1
const EAST: int = 2
const SCREEN := Vector2(640, 360)

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var registry: Node
var projectiles: Node
var actors: ActorsScript
var feel: Node
## The looks under test, on a bus of their own (the party's map is Feel's, on the game's).
var loot_bus: EventsScript
var ground: GroundItemsScript
var chests: RewardItemsScript
var markers: LootMarkersScript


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
	loot_bus = own(EventsScript.new()) as EventsScript
	ground = own(GroundItemsScript.new()) as GroundItemsScript
	chests = own(RewardItemsScript.new()) as RewardItemsScript
	markers = own(LootMarkersScript.new()) as LootMarkersScript
	root.add_child(ground)
	root.add_child(chests)
	root.add_child(markers)
	ground.bind(loot_bus)
	markers.bind(loot_bus)
	chests.bind(loot_bus)


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


func _grid() -> RoomGrid:
	return projectiles.call(&"grid") as RoomGrid


func _map_view() -> PartyMapViewScript:
	return feel.call(&"party_map") as PartyMapViewScript


## One view for seats `held`, looking at the nave's middle.
func _view(held: int) -> ScreenViewsScript:
	var views := ScreenViewsScript.new()
	views.screen = SCREEN
	views.count = 1
	var middle: Vector2 = _grid().place_rect(0).get_center()
	views.set_view(0, held, Transform2D(0.0, SCREEN * 0.5 - middle), SCREEN * 0.5)
	var corners := PackedVector2Array([Vector2.ZERO, Vector2(SCREEN.x, 0), SCREEN, Vector2(0, SCREEN.y)])
	for at in 4:
		views.set_corner(0, at, corners[at])
	views.set_corners(0, 4)
	return views


func _start() -> void:
	var map: BiomeMap = BiomeMaps.split(registry, [0, 0, 0] as Array[int], [BiomeMaps.FIRST, BiomeMaps.MIDDLE, BiomeMaps.LAST] as Array[StringName], [&"fight", &"start", &"secret"] as Array[StringName])
	for seat in 2:
		input.add_virtual_device(seat)
	check(flow.start_biome(0, map, [RoomFight.new(), RoomFight.new(), RoomFight.new()] as Array[RoomFight]), "the biome starts")
	tick.run(DT)


func _seen(room: int, level: int) -> void:
	var seen: PackedByteArray = flow.party_map.seen.duplicate()
	seen[room] = level
	events.rooms_seen.emit(seen, false)
	_map_view().step(0.0, actors, 3, _grid(), _view(3))


## The markers stepped a few frames, seat 0 and 1 played here.
func _step(held: int = 1) -> void:
	for frame in 6:
		markers.step(0.05, actors, 3, _view(held), ground, chests)


func test_no_marker_or_map_icon_in_an_unseen_room_or_an_unfound_secret_room() -> void:
	_start()
	markers.sight = _map_view()
	var west: Vector2 = _grid().place_rect(WEST).get_center()
	var east: Vector2 = _grid().place_rect(EAST).get_center()
	_seen(WEST, 0)
	_seen(EAST, 0)
	loot_bus.reward_item_changed.emit(0, 5, west, true, LootTier.COMMON)
	loot_bus.ground_item_changed.emit(7, west + Vector2(20, 0), {"kind": ItemKinds.CARD, "id": &"penta", "name": "Penta", "icon": null, "tier": LootTier.FABLED})
	loot_bus.reward_item_changed.emit(0, 6, east, true, LootTier.RARE)
	_step()
	check(not _map_view().reveals_loot(west, 1), "an unseen room gives nothing away")
	check(not markers.marks(5, true) and not markers.marks(7, false), "no marker for a chest or fabled loot in an unseen room")
	_seen(WEST, PartyMapViewScript.SHOWN)
	_step()
	check(_map_view().reveals_loot(west, 1), "a room the map shows does")
	check(markers.marks(5, true), "its chest is marked")
	check(markers.marks(7, false), "and its fabled loot")
	_seen(EAST, PartyMapViewScript.SHOWN)
	_step()
	check(not _map_view().reveals_loot(east, 1), "a secret room shown by the map but not found gives nothing away")
	check(not markers.marks(6, true), "no marker for its chest")
	events.run_stats_told.emit(0, {&"secret_sense": 99999.0})
	_step()
	check(_map_view().reveals_loot(east, 1), "sensed by seat 0: its loot shows to seat 0")
	check(not _map_view().reveals_loot(east, 2), "never to another seat")
	events.run_stats_told.emit(0, {&"secret_sense": 0.0})
	flow.locks.open(EAST, _grid())
	_map_view().step(0.0, actors, 3, _grid(), _view(3))
	_step()
	check(_map_view().reveals_loot(east, 2), "found: its loot shows to every seat")
	check(markers.marks(6, true), "its chest is marked")


## Run loop RL10 (decision 12): an unvisited room is drawn dimmed now, not the void, but being drawn
## gives nothing away: its loot gets no edge marker and no Y map icon until the party enters it or the
## map shows it, and its loot is still hidden by the dark's mask; the dim alone reveals nothing.
func test_a_dimmed_unvisited_room_gives_no_loot_away() -> void:
	_start()
	markers.sight = _map_view()
	var dark := feel.call(&"unseen_dark") as UnseenDarkScript
	dark.step(0.0, _grid())
	var west: Vector2 = _grid().place_rect(WEST).get_center()
	_seen(WEST, 0)
	dark.step(0.0, _grid())
	check(dark.is_dim(WEST) and not dark.covers_whole(WEST), "the west room is drawn dimmed, not the void")
	check(dark.mask.hides(west) and not dark.mask.hides_void(west), "what lies there is hidden, though the room is drawn")
	loot_bus.reward_item_changed.emit(0, 5, west, true, LootTier.COMMON)
	loot_bus.ground_item_changed.emit(7, west + Vector2(20, 0), {"kind": ItemKinds.CARD, "id": &"penta", "name": "Penta", "icon": null, "tier": LootTier.FABLED})
	_step()
	check(not _map_view().reveals_loot(west, 1), "a dimmed room the map does not show gives nothing away on the map")
	check(not markers.marks(5, true) and not markers.marks(7, false), "no marker for a chest or fabled loot in a dimmed room")
	# Shown by the map (still not entered, still dimmed): the map's rule, not the dim, reveals it.
	_seen(WEST, PartyMapViewScript.SHOWN)
	dark.step(0.0, _grid())
	_step()
	check(dark.is_dim(WEST), "still dimmed")
	check(_map_view().reveals_loot(west, 1) and markers.marks(5, true), "the map showing it reveals its loot")


func test_a_chest_is_marked_on_its_players_view_only_and_loot_by_tier() -> void:
	_start()
	markers.sight = _map_view()
	_seen(WEST, PartyMapViewScript.SHOWN)
	var west: Vector2 = _grid().place_rect(WEST).get_center()
	loot_bus.reward_item_changed.emit(1, 5, west, true, LootTier.COMMON)
	loot_bus.ground_item_changed.emit(1, west + Vector2(0, 20), {"kind": ItemKinds.CARD, "id": &"bolt", "name": "Bolt", "icon": null, "tier": LootTier.UNCOMMON})
	_step(1)
	check(not markers.marks(5, true), "seat 1's chest: no marker on seat 0's view")
	check(not markers.marks(1, false), "an uncommon card gets no marker")
	_step(2)
	check(markers.marks(5, true), "on seat 1's own view it is marked")
	check(markers.marker_count() <= LootMarkersScript.MOST_A_VIEW, "at most a view's most")


func test_only_the_item_in_reach_has_a_label() -> void:
	_start()
	markers.sight = _map_view()
	var nave: Vector2 = _grid().place_rect(0).get_center()
	var card: Dictionary = {"kind": ItemKinds.CARD, "id": &"bolt", "name": "Bolt", "icon": null, "tier": LootTier.RARE}
	loot_bus.ground_item_changed.emit(2, nave, card)
	loot_bus.ground_item_changed.emit(4, nave + Vector2(30, 0), card)
	loot_bus.ground_item_changed.emit(3, nave + Vector2(60, 0), {"kind": ItemKinds.COIN, "id": &"coin", "name": "Coin", "icon": null, "tier": LootTier.COMMON})
	for frame in 90:
		ground._process(1.0 / 60.0)
	_step()
	check_equal(markers.label_count(), 0, "nothing in reach: no label on any lying item")
	loot_bus.item_near_changed.emit(0, 2, nave, card)
	markers.step(0.05, actors, 3, _view(1), ground, chests)
	check_equal(markers.label_count(), 1, "the item in reach is labelled; the other is not")
	check(markers.label_look(2) < LootMarkersScript.STAGES, "it grows in by looks, not at once")
	for frame in 20:
		_step()
	check_equal(markers.label_look(2), LootMarkersScript.STAGES, "it grows in by whole looks")
	loot_bus.item_near_changed.emit(0, 4, nave, card)
	for frame in 20:
		_step()
	check_equal(markers.label_look(2), 0, "the one left behind has shrunk out")
	check_equal(markers.label_look(4), LootMarkersScript.STAGES, "the new one in reach is labelled")
	check_equal(markers.label_count(), 1, "one label for one player")
	check(not markers.marks(2, false), "and in view it needs no marker")


func test_a_flash_steps_up_and_back_and_the_setting_turns_it_off() -> void:
	_start()
	var nave: Vector2 = _grid().place_rect(0).get_center()
	_step()
	check(not markers.flash(nave, LootTier.RARE, true), "a rare thing does not flash")
	check(not markers.flash(nave, LootTier.FABLED, false), "the flash setting off: no flash")
	check(markers.flash(nave, LootTier.VERY_RARE, true), "a very rare thing in view flashes")
	var id: int = _view(1).ids[0]
	check(markers.flashing(id), "its view flashes")
	var frames: int = 0
	while markers.flashing(id) and frames < 100:
		markers.step(1.0 / 60.0, actors, 3, _view(1), ground, chests)
		frames += 1
	check(frames >= 3 * LootMarkersScript.FLASH_LEVELS.size() - 1, "each level held at least 3 frames (%d frames)" % frames)
	check(frames < 100, "and it ends")
	check(not markers.flash(nave + Vector2(5000, 5000), LootTier.FABLED, true), "out of every view: no flash")
