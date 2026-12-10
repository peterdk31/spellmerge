extends "res://tests/support/suite.gd"
## The crypt's puzzle zones (open-world OW6, docs/milestones/open-world.md; `GateRule.PUZZLE_ZONE`,
## gameplay/flow/puzzles.gd): a fight template marks at most one, of `Puzzles.SIZE` on the grid's cells,
## clear of fights' comings and goings and of the room's own places so a puzzle laid there is never
## in the way and always walked round: off its walls, holes and water (with room to walk round it, so
## a stone is pushed from any side), off its spawns, props and doorways, off its rune zone and its
## cover fields. Enough fight templates mark one that a puzzle gate is placed (the generator's test).

const RegistryScript := preload("res://core/registry/registry.gd")
const CRYPT: StringName = &"crypt"
## How far a zone keeps off a wall, hole or water (room to walk round it), a spawn, a prop's box and a
## doorway's socket, in pixels.
const OFF_SOLID: float = 16.0
const OFF_SPAWN: float = 32.0
const OFF_PROP: float = 12.0
## The box a prop may draw round its feet (a pillar's shaft over them), in pixels.
const PROP_RISE: Vector2 = Vector2(28.0, 80.0)
const PROP_BOX: Vector2 = Vector2(56.0, 92.0)
const OFF_DOORWAY: float = 72.0
## The fewest fight templates marking a puzzle zone.
const LEAST: int = 8

var _registry: RegistryScript = null


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


func test_the_crypts_puzzle_zones_lie_clear_in_its_fight_rooms() -> void:
	var marked: int = 0
	for item: Resource in _registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room == null or room.biome != CRYPT:
			continue
		var places: RoomPlaces = room.places()
		var count: int = places.zone_names.count(GateRule.PUZZLE_ZONE)
		if count == 0:
			continue
		check_equal(count, 1, "%s marks one puzzle zone at most" % room.id)
		check(room.kinds.has(&"fight") and not room.walkway, "%s: a fight room's template" % room.id)
		marked += 1
		var zone: Rect2 = places.zone(GateRule.PUZZLE_ZONE)
		var what: String = String(room.id)
		check_equal(zone.size, Puzzles.SIZE, "%s: its zone is a puzzle's size" % what)
		check(is_zero_approx(fmod(zone.position.x, RoomGrid.WALL_CELL)) and is_zero_approx(fmod(zone.position.y, RoomGrid.WALL_CELL)), "%s: on the grid's cells" % what)
		var layout: Node = own(room.scene.instantiate())
		var solid: Array[Rect2] = RoomPlaces.wall_rects(layout) + RoomPlaces.hole_rects(layout) + RoomPlaces.water_rects(layout)
		for rect: Rect2 in solid:
			check(not rect.intersects(zone.grow(OFF_SOLID)), "%s: clear of its walls, holes and water, with room round it (%s)" % [what, rect])
		for spawn: Vector2 in places.player_spawns + places.enemy_spawns + places.joiner_spawns:
			check(not zone.grow(OFF_SPAWN).has_point(spawn), "%s: off its spawn at %s" % [what, spawn])
		for prop: Vector2 in places.placed_at:
			# A prop's place is its feet: what it draws rises over them (a pillar's shaft).
			check(not Rect2(prop - PROP_RISE, PROP_BOX).intersects(zone.grow(OFF_PROP)), "%s: off its prop at %s" % [what, prop])
		for socket: Vector2 in places.socket_at:
			check(not zone.grow(OFF_DOORWAY).has_point(socket), "%s: off its doorway at %s" % [what, socket])
		for at in places.zone_names.size():
			if places.zone_names[at] != GateRule.PUZZLE_ZONE:
				check(not places.zone_rects[at].intersects(zone.grow(OFF_SOLID)), "%s: off its zone '%s'" % [what, places.zone_names[at]])
		var shape: PieceShape = PieceShape.of_room(room)
		check_equal(shape.puzzle, zone, "%s: its shape knows its zone" % what)
		for mirror: int in PieceShape.MIRRORINGS:
			check_equal(shape.mirrored(mirror).puzzle, places.placed_in(Vector2.ZERO, mirror, shape.size).zone(GateRule.PUZZLE_ZONE), "%s: mirrored %d, where its places put it" % [what, mirror])
	check(marked >= LEAST, "%d fight templates mark a puzzle zone (%d at least)" % [marked, LEAST])
