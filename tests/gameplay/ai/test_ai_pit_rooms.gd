extends "res://tests/support/suite.gd"
## A room with a pit never pins an enemy (crypt rework, docs/milestones/crypt-rework.md, rule 1), and
## no room's low walls pin one at the fight's start (CR5). The AI has no pathfinder: it steers with
## `AISight.detour` and `walk_clear` (gameplay/ai/README.md), so a pit beside a pillar or against a
## room's edge, or a long low wall straight between an enemy and a wizard, is where steering could
## hold an enemy for good. For every room template the registry finds, each of its enemy spawns is
## played against a wizard standing at each of its player spawns and, in a room with holes, at each
## open spot round its pits (`_spots_round_pits`: where a fight is pushed to its lip), in the room's
## own walls, holes and standing props: a crypt mite (the crypt's swarmer, which must walk all the way
## into its short swing's reach) starts at the spawn, and the test fails if it does not come within its
## reach of the wizard (a touch, or winding up its swing at it) in ten seconds (a far target: in the time its way round takes, `WAY_ROUND`
## times its straight walk). It never falls on the way. A new room is covered by its folder.
# Every room's chases take minutes: the rooms are played in ROOM_PARTS tests, so the runner can
# play them side by side (tests/README.md).
# unit-test-shards: 4
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const RoomScan := preload("res://tests/content/rooms/room_scan.gd")
const MiteData: EnemyBase = preload("res://content/enemies/crypt_mite/crypt_mite.tres")

## Ten seconds: the least time a chase has. A chase longer than the mite walks in it at its speed
## has `WAY_ROUND` times its straight walk (a way round the pillars, the sarcophagus and the pit).
const SECONDS: float = 10.0
const WAY_ROUND: float = 1.6
## Within its reach: a touch, the brain's least close reach (24 px, `AIBrain.reaches`) and a body's
## width between their middles.
const REACH: float = 24.0 + 16.0
## The spots round a pit a wizard is stood at: the middles of the 16 px cells this near a hole, where
## a wizard's body (`BODY`, a square round its middle) touches no wall, hole or prop's ground.
const NEAR_PIT: float = 48.0
const SPOT_CELL: float = 16.0
const BODY: float = 24.0

## The staged room's world (`_stage`), and the mite of its last chase (null before the first).
var fx: Fixture
var _mite: Actor = null


func after_each() -> void:
	if fx != null:
		fx.free_all()
		fx = null
	_mite = null


func test_the_rooms_with_a_pit_are_found() -> void:
	var rooms: Array[RoomBase] = _pit_rooms()
	check(rooms.size() >= 1, "a template has a pit (%d)" % rooms.size())
	for room in rooms:
		check(_spots_round_pits(room).size() >= 2, "%s: a wizard is stood round its pits (%d spots)" % [room.id, _spots_round_pits(room).size()])


## How many tests the rooms are dealt over (`_rooms_part`): as many as the file's shards.
const ROOM_PARTS: int = 4


func test_no_enemy_is_pinned_in_any_room_1() -> void:
	_rooms_part(0)


func test_no_enemy_is_pinned_in_any_room_2() -> void:
	_rooms_part(1)


func test_no_enemy_is_pinned_in_any_room_3() -> void:
	_rooms_part(2)


func test_no_enemy_is_pinned_in_any_room_4() -> void:
	_rooms_part(3)


## Every ROOM_PARTS-th room from the `part`-th, in the rooms' order: no enemy is pinned in it.
func _rooms_part(part: int) -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var rooms: Array[RoomBase] = RoomScan.templates(registry)
	check(rooms.size() >= ROOM_PARTS, "it finds the rooms (%d)" % rooms.size())
	for at in range(part, rooms.size(), ROOM_PARTS):
		var room: RoomBase = rooms[at]
		var places: RoomPlaces = room.places()
		var pinned: PackedStringArray = PackedStringArray()
		_stage(room)
		var targets: PackedVector2Array = places.player_spawns + _spots_round_pits(room)
		for enemy_at: Vector2 in places.enemy_spawns:
			for player_at: Vector2 in targets:
				var missed: String = _chase(enemy_at, player_at)
				if missed != "":
					pinned.append(missed)
		check(pinned.is_empty(), "%s: every enemy spawn reaches every player spawn and every spot round a pit in time; not: %s" % [room.id, "; ".join(pinned)])


## The open spots round `room`'s pits a wizard may stand at (see `NEAR_PIT`), in order.
func _spots_round_pits(room: RoomBase) -> PackedVector2Array:
	var layout: Node = own(room.scene.instantiate()) as Node
	var holes: Array[Rect2] = RoomPlaces.hole_rects(layout)
	var blocked: Array[Rect2] = RoomPlaces.wall_rects(layout) + holes
	var places: RoomPlaces = room.places()
	# No fight is ever on an island: it is warded till the room is cleared (docs/milestones/across-the-void.md).
	if places.zone(IsleKind.ZONE_ISLE).has_area():
		blocked.append(places.zone(IsleKind.ZONE_ISLE))
	for i in places.of_kind(PropBase):
		var prop: PropBase = places.placed[i] as PropBase
		if prop.footprint_size.x > 0.0:
			blocked.append(Rect2(places.placed_at[i] + prop.footprint_offset - prop.footprint_size * 0.5, prop.footprint_size))
	var spots := PackedVector2Array()
	for y in range(0, int(places.size.y), int(SPOT_CELL)):
		for x in range(0, int(places.size.x), int(SPOT_CELL)):
			var middle := Vector2(x, y) + Vector2.ONE * SPOT_CELL * 0.5
			var body := Rect2(middle - Vector2.ONE * BODY * 0.5, Vector2.ONE * BODY)
			if not holes.any(func(hole: Rect2) -> bool: return hole.grow(NEAR_PIT).has_point(middle)):
				continue
			if not blocked.any(func(r: Rect2) -> bool: return r.intersects(body)):
				spots.append(middle)
	return spots


## Every template the registry finds whose layout has holes.
func _pit_rooms() -> Array[RoomBase]:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var found: Array[RoomBase] = []
	for room: RoomBase in RoomScan.templates(registry):
		if not RoomPlaces.hole_rects(own(room.scene.instantiate()) as Node).is_empty():
			found.append(room)
	return found


## A world of `room` (its walls, holes and props, as Flow lays them) with one wizard, for all of its
## chases: no chase changes it (only the mite is stepped, and it stops at its wind-up), and making it
## (the registry scanned, every prop stood) took five times as long as a chase.
func _stage(room: RoomBase) -> void:
	if fx != null:
		fx.free_all()
	_mite = null
	fx = Fixture.new(root)
	# Read for its walls and holes, then freed.
	var layout: Node = room.scene.instantiate()
	var size: Vector2 = room.places().size
	var mgr: Fixture.ProjectileManagerScript = fx.projectiles
	mgr.set_bounds(Rect2(Vector2(-64.0, -64.0), size + Vector2(128.0, 128.0)))
	mgr.set_walls(RoomPlaces.wall_rects(layout))
	mgr.set_holes(RoomPlaces.hole_rects(layout))
	layout.free()
	mgr.set_holes_outside(Rect2(Vector2.ZERO, size))
	_stand_props(room.places())


## In the staged room (`_stage`), a wizard standing still at `player_at` and a new crypt mite at
## `enemy_at` (the last chase's is gone), played up to ten seconds (or its way round's time). Empty
## when the mite came within its reach of the wizard and never fell; else what went wrong.
func _chase(enemy_at: Vector2, player_at: Vector2) -> String:
	if _mite != null:
		fx.enemies.erase(_mite)
		_mite.free()
	fx.board = TeamBoard.new()
	var wizard: Actor = fx.players[0]
	wizard.set_local_place(player_at)
	var mite: Actor = MiteData.scene.instantiate() as Actor
	Fixture.ai(mite).profile = MiteData.profile
	mite.data = MiteData
	mite.position = enemy_at
	fx.wire(mite)
	root.add_child(mite)
	mite.ticking = false
	_mite = mite
	fx.enemies.append(mite)
	var closest: float = INF
	var seconds: float = maxf(SECONDS, WAY_ROUND * enemy_at.distance_to(player_at) / MiteData.move_speed)
	for i in int(seconds / Fixture.STEP):
		mite.tick_step(Fixture.STEP)
		fx.combat.step(Fixture.STEP)
		fx.projectiles.step(Fixture.STEP)
		fx.board.step(Fixture.STEP)
		if mite.is_falling():
			return "%s to %s fell at %s" % [enemy_at, player_at, mite.global_position]
		closest = minf(closest, mite.global_position.distance_to(wizard.global_position))
		# In its reach: it touches, or it winds up its swing at the wizard (the brain winds up only
		# where the swing reaches, `AIBrain.reaches`: from up to its arc's length off).
		if closest <= REACH or Fixture.ai(mite).state == AIController.State.WINDUP:
			return ""
	return "%s to %s held at %s after %.0f s (%.0f px off)" % [enemy_at, player_at, mite.global_position, seconds, closest]


## The room's placed props stood as Flow stands them (`RoomContents.make_body`), in this world: a
## pillar's ground stops a walk as the game's does.
func _stand_props(places: RoomPlaces) -> void:
	for i in places.of_kind(PropBase):
		var body: Actor = RoomContents.make_body(places.placed[i]) as Actor
		if body == null:
			continue
		body.set_local_place(places.placed_at[i])
		fx.wire(body)
		root.add_child(body)
		body.ticking = false
		fx.enemies.append(body)
