class_name PocketMaker
extends RefCounted
## A world's pocket worlds (open-world OW13, docs/milestones/open-world.md, "D. Pocket worlds"; the
## owner's answer J): which sources have one and each one's map, made with the world (`WorldGenerator`)
## so nothing is generated mid-run and every machine has them, but each rolled under purposes of its
## own keyed by its source, so a pocket made or opened never shifts any other roll of the world.
##
## - **A secret room's portal:** each secret room (a kind entering by a secret, `RoomKind.DOOR_SECRET`,
##   that stands no foe: a lair's mini boss keeps its own room) of a biome whose rules have pocket rules
##   holds one by `MapRules.pocket_chance` (about one in four), rolled under PORTAL_PURPOSE keyed by the
##   room's world-wide number. Its source is that number.
## - **A rift shard's:** the start biome's `MapRules.pocket_shards` pockets, in turn, each a shard's
##   use opens (Flow's `PocketWorlds`). Their sources are -1, -2, ... (`shard_source`).
## - **Its map:** by its host biome's `MapRules.pocket_rules` (`BiomeGenerator.made_pocket`, purpose
##   `pocket` and its kin, keyed by the source), 2 to 4 rooms ending in a chest room.
## - **Its scale:** lifted `MapRules.pocket_steps` of the world's depth steps (`WorldRules.depth_step`)
##   above the biome it opens from (`WorldMap.pocket_lifts`; Flow fixes it as it opens).
## - **Its place:** out past every biome (below the world's area, GAP clear of it and of each other, in
##   a row), on the 32 px grid, so it is laid in the world space like any biome and joined to nothing:
##   its portals are its only ways in and out. A pocket whose map could not be made is left out (its
##   source has none).
##
## Static only; it keeps nothing.

## What a secret room's portal is rolled under (keyed by the room's world-wide number).
const PORTAL_PURPOSE: StringName = &"pocket_portal"
## The dark between the world and its pockets, and between two pockets, in world pixels.
const GAP: float = 512.0
## A pocket's scaling step where the world has none of its own (the crypt's `WorldRules.depth_step`).
const STEP: float = 0.125
## The world's grid (offsets are whole cells of it).
const GRID: float = 32.0


## The source of the `index`-th rift shard's pocket (0 first): -1, -2, ...
static func shard_source(index: int) -> int:
	return -(index + 1)


## True when `source` is a rift shard's (not a secret room's).
static func is_shard(source: int) -> bool:
	return source < 0


## Every pocket of `world` added to it (`WorldMap.add_pocket`): its secret rooms' portals rolled, then
## the start biome's shard pockets, each map made and placed (the class doc). `definition`'s biomes'
## rules, `content`, `shapes` and `sim` as the world was made with, for `players` players. `tables`:
## the book of `GrowthTables` the world's making shares (empty: this call's).
static func add_pockets(world: WorldMap, definition: RunDefinition, content: RunContent, shapes: Dictionary, sim: Sim, players: int = 1, tables: Dictionary = {}) -> void:
	if world == null or not world.is_made() or definition == null:
		return
	var sources := PackedInt32Array()
	var hosts := PackedInt32Array()
	var firsts: PackedInt32Array = world.first_rooms()
	for biome in world.biomes():
		var rules: MapRules = definition.biomes[biome]
		if rules.pocket_rules == null or rules.pocket_chance <= 0.0:
			continue
		var map: BiomeMap = world.biome_maps[biome]
		for room in map.rooms():
			if not _holds_portal(content, map.room_kinds[room]):
				continue
			var world_room: int = firsts[biome] + room
			if sim.chance(PORTAL_PURPOSE, world_room, 0) < rules.pocket_chance:
				sources.append(world_room)
				hosts.append(biome)
	var start: MapRules = definition.biomes[0]
	if start.pocket_rules != null:
		for index in start.pocket_shards:
			sources.append(shard_source(index))
			hosts.append(0)
	if sources.is_empty():
		return
	# Its scale's lift: its steps of the world's depth step (a run with no world steps: STEP's).
	var depth_step: float = definition.world.depth_step if definition.world != null and definition.world.depth_step > 0.0 else STEP
	var area: Rect2 = world_area(world, shapes)
	var x: float = area.position.x
	var y: float = area.end.y + GAP
	for at in sources.size():
		if sim.is_given_up():
			return
		var rules: MapRules = definition.biomes[hosts[at]].pocket_rules
		var made: BiomeMap = BiomeGenerator.made_pocket(definition, rules, sources[at], content, shapes, sim, players, tables)
		if not made.is_made():
			if sim.is_given_up():
				return
			push_warning("PocketMaker: no pocket for source %d: %s" % [sources[at], "; ".join(made.not_made)])
			continue
		var box: Rect2 = map_area(made, Vector2.ZERO, shapes)
		var offset := Vector2(floorf((x - box.position.x) / GRID) * GRID, ceilf((y - box.position.y) / GRID) * GRID)
		world.add_pocket(made, offset, sources[at], hosts[at], float(definition.biomes[hosts[at]].pocket_steps) * depth_step)
		x = offset.x + box.end.x + GAP


## True when a room of kind `kind_id` may hold a pocket's portal: a secret room standing no foe.
static func _holds_portal(content: RunContent, kind_id: StringName) -> bool:
	var kind: RoomKind = content.kind(kind_id) if content != null else null
	return kind != null and kind.door == RoomKind.DOOR_SECRET and kind.fill == RoomKind.FILL_NONE


## What `world`'s biomes (its pockets left out) cover together, from `shapes`.
static func world_area(world: WorldMap, shapes: Dictionary) -> Rect2:
	var whole := Rect2()
	var first: bool = true
	for biome in world.biomes():
		var box: Rect2 = map_area(world.biome_maps[biome], world.offsets[biome], shapes)
		whole = box if first else whole.merge(box)
		first = false
	for join in world.joins():
		var shape: PieceShape = shapes.get(world.join_templates[join]) as PieceShape
		if shape != null:
			whole = whole.merge(shape.rect_at(world.join_places[join]))
	return whole


## What `map`'s rooms and bridges cover at `offset`, from `shapes`.
static func map_area(map: BiomeMap, offset: Vector2, shapes: Dictionary) -> Rect2:
	var whole := Rect2()
	var first: bool = true
	for room in map.rooms():
		var shape: PieceShape = map.room_shape(room, shapes)
		if shape == null:
			continue
		var box: Rect2 = shape.rect_at(offset + map.room_places[room])
		whole = box if first else whole.merge(box)
		first = false
	for bridge in map.bridges():
		var shape: PieceShape = map.bridge_shape(bridge, shapes)
		if shape != null:
			whole = whole.merge(shape.rect_at(offset + map.bridge_places[bridge]))
	return whole
