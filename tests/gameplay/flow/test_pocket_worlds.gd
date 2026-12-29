extends "res://tests/support/suite.gd"
## Pocket worlds as play goes (open-world OW13, docs/milestones/open-world.md, "D. Pocket worlds";
## gameplay/flow/pocket_worlds.gd and Flow's `_step_pockets`), on the real autoloads, in a crypt world
## (no fights: a room is cleared as it is entered):
## - a rift shard's use (`pocket_open_requested`) opens the next shard pocket where it was used, its
##   user standing in it until it steps out; past the last, or inside a pocket, it is refused and the
##   shard laid back down;
## - a secret room's portal opens as the room is first entered (its secret kept till then);
## - walking into the entrance brings a wizard into the pocket's first room, its far end laid first;
##   a way out in a pocket room brings it back beside the entrance;
## - the pocket closes for good once its last room is cleared and no wizard's body is in it (a downed
##   one keeps it open): its portals go, its pieces are held unlaid, the party's map forgets it and its
##   ground is dropped;
## - its scale is lifted its steps above its host's; opening it shifts none of the world's other rolls.
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const WorldWalk := preload("res://tests/support/world_walk.gd")
const DT: float = 1.0 / 60.0
const SEED: int = 2
const SHARD_KIND: StringName = &"curio"
const SHARD: StringName = &"rift_shard"

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var _opened: Array = []
var _closed: Array = []
var _dropped: Array = []
var _refused: Array = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	_opened.clear()
	_closed.clear()
	_dropped.clear()
	_refused.clear()
	events.pocket_opened.connect(_on_opened)
	events.pocket_closed.connect(_on_closed)
	events.loot_drop_requested.connect(_on_dropped)
	events.inventory_refused.connect(_on_refused)
	input.add_virtual_device(0)


func after_each() -> void:
	events.pocket_opened.disconnect(_on_opened)
	events.pocket_closed.disconnect(_on_closed)
	events.loot_drop_requested.disconnect(_on_dropped)
	events.inventory_refused.disconnect(_on_refused)
	flow.stop_run()
	flow.world_parent = null
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


func _on_opened(source: int, place: Vector2) -> void:
	_opened.append([source, place])


func _on_closed(source: int, area: Rect2) -> void:
	_closed.append([source, area])


func _on_dropped(stack: ItemStack, place: Vector2, _room: int) -> void:
	_dropped.append([stack.kind, stack.id, place])


func _on_refused(seat: int, why: String) -> void:
	_refused.append([seat, why])


func _wizard(seat: int = 0) -> Actor:
	return flow.get_wizard(seat) as Actor


func _put(at: Vector2, seat: int = 0) -> void:
	_wizard(seat).set_local_place(at)
	_wizard(seat).velocity = Vector2.ZERO


func _ticks(count: int) -> void:
	for _tick in count:
		tick.run(DT)


## Ticks until `done` holds (at most `most`): true when it did.
func _until(done: Callable, most: int = 60) -> bool:
	for _tick in most:
		if done.call():
			return true
		tick.run(DT)
	return done.call()


## A crypt world of one biome started for seat 0 (no fights); null when it did not start.
func _begin(seed_value: int = SEED) -> WorldWalk:
	var walk := WorldWalk.new(root)
	if not walk.begin(seed_value, 1):
		return null
	return walk


## Seat 0's wizard uses a rift shard where it stands (as the player controller says it), and a tick.
func _use_shard() -> void:
	events.pocket_open_requested.emit(_wizard().id, _wizard().place(), SHARD_KIND, SHARD)
	_ticks(1)


## The first shard pocket (source -1).
func _shard_pocket(walk: WorldWalk, index: int = 0) -> int:
	return walk.map.pocket_sources.find(PocketMaker.shard_source(index))


## Seat 0 walked into pocket `pocket`'s entrance (stepped out first): true once it stands in its first room.
func _walk_in(walk: WorldWalk, pocket: int) -> bool:
	var entry: Vector2 = flow.pockets.entries[pocket]
	_put(entry + Vector2(40.0, 0.0))
	_ticks(2)
	_put(entry)
	var first: int = PocketWorlds.rooms_of(walk.map, pocket).x
	return _until(func() -> bool: return _wizard().room == first)


## The pocket's rooms in order from its first, each walked onto (no fights: cleared as entered).
func _clear_rooms(walk: WorldWalk, pocket: int) -> void:
	var span: Vector2i = PocketWorlds.rooms_of(walk.map, pocket)
	var order := PackedInt32Array([span.x])
	var at: int = 0
	while at < order.size():
		for next: int in walk.map.neighbours(order[at]):
			if next >= span.x and next < span.y and not order.has(next):
				order.append(next)
		at += 1
	for room: int in order:
		_put(flow.biome.room_rect(room).get_center())
		_until(func() -> bool: return flow.life.has(room, RoomLife.CLEARED), 60)


func test_a_shard_opens_the_next_shard_pocket_where_it_was_used() -> void:
	var walk: WorldWalk = _begin()
	check(walk != null, "the world starts")
	if walk == null:
		return
	var pocket: int = _shard_pocket(walk)
	check(pocket >= 0, "the world keeps a pocket for a shard")
	var first: int = PocketWorlds.rooms_of(walk.map, pocket).x
	check(flow.laying.is_held(first), "a shut pocket is held unlaid")
	var at: Vector2 = _wizard().local_place()
	_use_shard()
	check(flow.pockets.is_open(pocket), "the first shard opens the first shard pocket")
	check_equal(_opened.size(), 1, "told once")
	check_equal(_opened[0][0], PocketMaker.shard_source(0), "its source: the first shard's")
	check(flow.pockets.entries[pocket].distance_to(at) <= FlowScript.PORTAL_GROUND, "its portal stands where the shard was used, on clear ground")
	check(not flow.laying.is_held(first), "its pieces are no longer held")
	check_equal(flow.pockets.standing_in[0], pocket, "its user stands in it as it opens")
	_ticks(30)
	check(walk.map.pocket_of(_wizard().room) < 0, "nobody is pulled in: its user steps out and in to go")
	_use_shard()
	check(flow.pockets.is_open(_shard_pocket(walk, 1)), "a second shard opens the next")
	check(_refused.is_empty(), "nothing refused")
	_use_shard()
	check_equal(_refused.size(), 1, "past the shards' pockets a shard is refused")
	check_equal(_dropped.size(), 1, "and laid back down")
	if _dropped.size() == 1:
		check_equal([_dropped[0][0], _dropped[0][1]], [SHARD_KIND, SHARD], "the shard itself")


func test_walking_in_and_out_and_no_shard_inside_a_pocket() -> void:
	var walk: WorldWalk = _begin()
	check(walk != null, "the world starts")
	if walk == null:
		return
	var pocket: int = _shard_pocket(walk)
	_use_shard()
	var entry: Vector2 = flow.pockets.entries[pocket]
	check(_walk_in(walk, pocket), "the entrance brings the wizard into the pocket's first room")
	check(flow.laying.ready_at(_wizard().local_place(), flow.biome.laid_set()), "its far end laid first")
	_use_shard()
	check_equal(_refused.size(), 1, "no rift opens inside a pocket")
	check_equal(_dropped.size(), 1, "the shard laid back down")
	if _dropped.size() == 1:
		# Beside the pocket's entrance, out of the pocket, so its close never takes it.
		var laid: Vector2 = flow._world_local(_dropped[0][2])
		check(laid.distance_to(entry + PocketWorlds.STEP_OUT) < 1.0, "beside its entrance, out of the pocket: %s" % laid)
	check(not flow.pockets.is_open(_shard_pocket(walk, 1)), "so the next pocket stays shut")
	var first: int = PocketWorlds.rooms_of(walk.map, pocket).x
	var way_out: Vector2 = flow.pockets.exits[first - flow.pockets.first_room]
	_put(way_out + Vector2(40.0, 0.0))
	_ticks(2)
	_put(way_out)
	check(_until(func() -> bool: return walk.map.pocket_of(_wizard().room) < 0), "the way out brings it back")
	check(_wizard().local_place().distance_to(entry + PocketWorlds.STEP_OUT) < 24.0, "beside the entrance, out of its reach")
	_ticks(30)
	check(walk.map.pocket_of(_wizard().room) < 0, "and it stays out")


## A pocket's cleared rooms are no targets of the map (`MapTeleport.rooms_for`), so they are not told, and
## a tick with nothing new still tells nothing: compared with them in it, every seat's hint was made and
## told anew each tick from the first pocket room cleared to the run's end (2026-12-29).
func test_a_cleared_pocket_tells_the_map_nothing_and_not_every_tick() -> void:
	var walk: WorldWalk = _begin()
	check(walk != null, "the world starts")
	if walk == null:
		return
	var pocket: int = _shard_pocket(walk)
	_use_shard()
	check(_walk_in(walk, pocket), "in the pocket")
	var first: int = PocketWorlds.rooms_of(walk.map, pocket).x
	check(_until(func() -> bool: return flow.life.has(first, RoomLife.CLEARED)), "its first room is cleared as it is entered")
	# Out again: the room it stands in is never told, so only from outside does the pocket's count.
	var way_out: Vector2 = flow.pockets.exits[first - flow.pockets.first_room]
	_put(way_out + Vector2(40.0, 0.0))
	_ticks(2)
	_put(way_out)
	check(_until(func() -> bool: return walk.map.pocket_of(_wizard().room) < 0), "and it is out of the pocket")
	_ticks(60)
	var told: Array[PackedInt32Array] = []
	var hear := func(_seat: int, rooms: PackedInt32Array, _at: PackedVector2Array) -> void: told.append(rooms)
	events.teleport_rooms_shown.connect(hear)
	_ticks(20)
	check_equal(told.size(), 0, "nothing new, nothing told")
	flow.teleports.forget()
	told.clear()
	_ticks(1)
	events.teleport_rooms_shown.disconnect(hear)
	check(not told.is_empty(), "told anew once forgotten")
	for rooms: PackedInt32Array in told:
		for room: int in rooms:
			check(walk.map.pocket_of(room) < 0, "never to a pocket's: %d" % room)


## The way out of every room a pocket may take stands on its floor, however the room is mirrored (a
## room mirrored top to bottom had it in its wall, and nobody could leave by it).
func test_a_way_out_stands_on_the_floor_of_every_room_in_every_mirroring() -> void:
	var looked: int = 0
	for item: Resource in root.get_node("Registry").call(&"get_all", &"rooms"):
		var room := item as RoomBase
		if room == null or room.walkway or not (room.hosts(&"fight") or room.hosts(&"pocket_chest")) or room.places().player_spawns.is_empty():
			continue
		var shape: PieceShape = PieceShape.of_room(room)
		var layout: Node = own(room.scene.instantiate())
		var solid: Array[Rect2] = RoomPlaces.wall_rects(layout) + RoomPlaces.hole_rects(layout)
		for mirror: int in PieceShape.MIRRORINGS:
			var places: RoomPlaces = room.places().placed_in(Vector2.ZERO, mirror, shape.size)
			var zone: Rect2 = places.zone(&"portal")
			var spot: Vector2 = zone.get_center() if zone.has_area() else PocketWorlds.portal_spot(places, Rect2(Vector2.ZERO, shape.size))
			check(Rect2(Vector2.ZERO, shape.size).grow(-32.0).has_point(spot), "%s mirrored %d: its way out at %s is inside its walls" % [room.id, mirror, spot])
			# The same spot in the room as drawn, among its own walls and holes.
			var drawn := Vector2(shape.size.x - spot.x if mirror & PieceShape.MIRROR_X else spot.x, shape.size.y - spot.y if mirror & PieceShape.MIRROR_Y else spot.y)
			for rect: Rect2 in solid:
				check(not rect.grow(6.0).has_point(drawn), "%s mirrored %d: its way out at %s is on clear floor" % [room.id, mirror, spot])
			looked += 1
	check(looked > 40, "the rooms were found: %d" % looked)


func test_it_closes_once_cleared_and_empty_dropping_what_is_left() -> void:
	var walk: WorldWalk = _begin()
	check(walk != null, "the world starts")
	if walk == null:
		return
	var pocket: int = _shard_pocket(walk)
	_use_shard()
	check(_walk_in(walk, pocket), "walked in")
	var span: Vector2i = PocketWorlds.rooms_of(walk.map, pocket)
	_clear_rooms(walk, pocket)
	var last: int = PocketWorlds.last_room(walk.map, pocket)
	check(flow.life.has(last, RoomLife.CLEARED), "its last room cleared")
	check(flow.pockets.is_open(pocket), "still open while a wizard is in it")
	check_equal(flow.party_map.level_of(last), PartyMap.ENTERED, "its rooms on the party's map")
	# Its chest (each player's from `pocket`, rolled as its chest room was cleared), left unopened.
	var rewards: Node = root.get_node("Rewards")
	_ticks(10)
	check_equal((rewards.call(&"waiting_of", 0) as Array).size(), 1, "its chest room's chest lies there")
	# Something left lying in it.
	var items: Node = root.get_node("Items")
	events.loot_drop_requested.emit(ItemStack.of(ItemKinds.COIN, &"coin", 1), flow._world_global(flow.biome.room_rect(last).get_center()), last)
	var lying: int = (items.call(&"lying") as Array).size()
	var way_out: Vector2 = flow.pockets.exits[last - flow.pockets.first_room]
	_put(way_out + Vector2(40.0, 0.0))
	_ticks(2)
	_put(way_out)
	check(_until(func() -> bool: return not flow.pockets.is_open(pocket)), "it closes once its last body is out")
	check_equal(flow.pockets.states[pocket], PocketWorlds.GONE, "for good")
	check_equal(_closed.size(), 1, "told once")
	check(not flow.pockets.is_open(pocket) and flow.pockets.portal_at(walk.map, flow.pockets.entries[pocket]) == PocketWorlds.NONE, "its portals are gone")
	check(flow.laying.is_held(span.x), "its pieces are held unlaid again")
	check_equal(flow.party_map.level_of(last), PartyMap.UNSEEN, "the party's map forgets it")
	check_equal((items.call(&"lying") as Array).size(), lying - 1, "what was left in it is dropped")
	check_equal((rewards.call(&"waiting_of", 0) as Array).size(), 0, "and its chest left unopened is gone with it")
	_ticks(30)
	check(not flow.biome.is_laid(span.x), "and freed at a boundary")


func test_a_downed_wizard_keeps_it_open() -> void:
	var walk: WorldWalk = _begin()
	check(walk != null, "the world starts")
	if walk == null:
		return
	var pocket: int = _shard_pocket(walk)
	_use_shard()
	var span: Vector2i = PocketWorlds.rooms_of(walk.map, pocket)
	for room in range(span.x, span.y):
		flow.life.set_flag(room, RoomLife.CLEARED, true)
	check(flow.pockets.may_close(walk.map, pocket, flow.life, PackedInt32Array([0])), "cleared and nobody in it: it may close")
	check(not flow.pockets.may_close(walk.map, pocket, flow.life, PackedInt32Array([0, span.x])), "a body in it, standing or down, keeps it open")
	flow.life.set_flag(PocketWorlds.last_room(walk.map, pocket), RoomLife.CLEARED, false)
	check(not flow.pockets.may_close(walk.map, pocket, flow.life, PackedInt32Array()), "its last room not cleared: it stays open")


func test_a_secret_room_s_portal_opens_as_it_is_first_entered() -> void:
	var found: int = -1
	var room: int = -1
	for seed_value in 40:
		var world: WorldMap = WorldWalk.world_of(root.get_node("Registry"), seed_value, 1)
		for pocket in world.pockets():
			if not PocketMaker.is_shard(world.pocket_sources[pocket]):
				found = seed_value
				room = world.pocket_sources[pocket]
				break
		if found >= 0:
			break
	check(found >= 0, "a world with a secret room's portal")
	if found < 0:
		return
	var walk: WorldWalk = _begin(found)
	check(walk != null, "the world starts")
	if walk == null:
		return
	var pocket: int = PocketWorlds.pocket_of_secret(walk.map, room)
	check(not flow.pockets.is_open(pocket), "shut while its secret room is unfound")
	flow.call(&"_enter_biome_room", room)
	check(flow.pockets.is_open(pocket), "its portal opens as the room is first entered")
	check(flow.biome.room_rect(room).has_point(flow.pockets.entries[pocket]), "in the secret room")
	check_equal(flow.pockets.host_rooms[pocket], room, "its host room")
	check_equal(_opened.size(), 1, "told once")
	check_equal(_opened[0][0], room, "its source: the secret room")


func test_its_scale_is_lifted_and_no_other_roll_shifts() -> void:
	var walk: WorldWalk = _begin()
	check(walk != null, "the world starts")
	if walk == null:
		return
	var pocket: int = _shard_pocket(walk)
	var keys: PackedInt32Array = flow.locks.key_drops.duplicate()
	var rows: BiomeMap = flow.biome.map.copy()
	var host_scale: float = flow.world_scaling.scale_of(0)
	_use_shard()
	var lifted: float = flow.world_scaling.scale_of(walk.map.pocket_biome(pocket))
	check_equal(lifted, host_scale + walk.map.pocket_lift(pocket), "its scale: its host's and its steps")
	check_equal(walk.map.pocket_lift(pocket), 2.0 * 0.125, "two of the world's steps")
	check_equal(flow.locks.key_drops, keys, "the keys' rooms the same")
	check(flow.biome.map.same_as(rows), "the map the same: opening rolls nothing")
	check_equal(flow.world_scaling.scale_of(0), host_scale, "its host's scale the same")
	var rooms_for: PackedInt32Array = MapTeleport.rooms_for(_wizard(), flow._driven_bodies()[0], flow.life, flow.biome.map)
	for at: int in rooms_for:
		check(walk.map.pocket_of(at) < 0, "the map's teleport never targets a pocket's room")


func test_nobody_beside_a_portal_as_it_opens_is_pulled_in() -> void:
	input.add_virtual_device(1)
	var walk: WorldWalk = _begin()
	check(walk != null, "the world starts")
	if walk == null:
		return
	_put(_wizard(0).local_place() + Vector2(4.0, 0.0), 1)
	_ticks(1)
	var pocket: int = _shard_pocket(walk)
	_use_shard()
	check(flow.pockets.is_open(pocket), "the shard opened its pocket")
	check_equal(flow.pockets.standing_in[1], pocket, "the wizard beside it stands in it too as it opens")
	_ticks(30)
	check(walk.map.pocket_of(_wizard(1).room) < 0, "and is not pulled in")
	check(walk.map.pocket_of(_wizard(0).room) < 0, "nor is its user")
