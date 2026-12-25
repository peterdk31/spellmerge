extends "res://tests/support/suite.gd"
## The game's ground cover in its rooms (ground cover GC8, docs/milestones/ground-cover.md): the hub
## is bare (hub awakening HA4: its grass gone); every crypt room holds a few
## cobwebs, few enough not to crowd its fights, and no moss (crypt rework, docs/milestones/
## crypt-rework.md: the owner, 2026-11-16, "Not even sure it is needed at all"); every room with cover holds a `CoverPreview`, so
## the editor shows it; and every kind's fill reaches a room. Rooms and kinds are found by folder.
const RegistryScript := preload("res://core/registry/registry.gd")

## The most of a crypt room's open floor its cobwebs may hold (GC7: the AI walks round them).
const MOST_COBWEBS: float = 0.06

var _registry: RegistryScript


func before_each() -> void:
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


## The kinds that grow (the floor's own cover, `fills_floor`, lies on every open cell and is checked by
## content/cover/floor/test_floor.gd and tests/core/test_cover_layout.gd, not here).
func _kinds() -> Array[CoverKind]:
	var kinds: Array[CoverKind] = []
	for item: Resource in _registry.get_all(&"cover"):
		if item is CoverKind and not (item as CoverKind).fills_floor:
			kinds.append(item as CoverKind)
	return kinds


func _rooms() -> Array[RoomBase]:
	var rooms: Array[RoomBase] = []
	for item: Resource in _registry.get_all(&"rooms"):
		if item is RoomBase:
			rooms.append(item as RoomBase)
	return rooms


func _cover_of(room: RoomBase) -> CoverLayout:
	return CoverLayout.of(own(room.build()), room, _kinds())


func test_every_room_with_cover_shows_it_in_the_editor() -> void:
	var covered: int = 0
	for room in _rooms():
		if _cover_of(room).count() == 0:
			continue
		covered += 1
		var scene: Node = own(room.scene.instantiate())
		check_equal(scene.find_children("*", "CoverPreview", true, false).size(), 1, "%s has cover and one CoverPreview" % room.id)
	check(covered >= 5, "the four arenas and the boss's arena have cover (%d rooms)" % covered)


## The hub is bare (hub awakening HA4, docs/milestones/hub-awakening.md, "The ground": the owner,
## 2026-12-03, "Just dark with some sparse motes"): no kind grows there, by its biome's fill or a
## field, and its scene holds no `CoverPreview`; only the floor's own cover lies on it.
func test_the_hub_has_no_cover() -> void:
	var hub := _registry.get_resource(&"rooms", &"hub") as RoomBase
	check_equal(hub.biome, &"hub", "the hub's biome")
	check(hub.kinds.is_empty(), "and no room kind, so no run is offered it")
	check_equal(_cover_of(hub).count(), 0, "nothing grows in the hub")
	for kind: CoverKind in _kinds():
		check(not kind.biomes.has(&"hub"), "%s fills no hub" % kind.id)
	var scene: Node = own(hub.scene.instantiate())
	check_equal(scene.find_children("*", "CoverPreview", true, false).size(), 0, "no CoverPreview in the hub")
	check_equal(scene.find_children("*", "CoverField", true, false).size(), 0, "nor a field")


func test_every_crypt_room_holds_a_few_cobwebs_and_no_moss() -> void:
	var rooms: int = 0
	for room in _rooms():
		if room.biome != &"crypt" or room.kinds.is_empty():
			continue
		rooms += 1
		var layout: CoverLayout = _cover_of(room)
		var open: int = 0
		for cell in layout.blocked.size():
			if layout.blocked[cell] == 0:
				open += 1
		check(layout.count(&"cobweb") > 0, "%s has cobwebs" % room.id)
		var share: float = float(layout.count(&"cobweb")) / float(maxi(open, 1))
		check(share <= MOST_COBWEBS, "%s: its cobwebs hold %.1f%% of its floor, at most %.0f%%" % [room.id, share * 100.0, MOST_COBWEBS * 100.0])
	check(rooms >= 5, "the four arenas and the boss's arena (%d)" % rooms)


## No cover that harms at rest (cobwebs) on a spawn's or a door's cell or the eight round it, hand-placed fields
## too (the fill keeps its own `keep_gap`; a field keeps only the spawn's own cell bare): nobody
## starts in a web, nor walks through one coming in.
func test_no_harmful_cover_beside_a_spawn_or_a_door() -> void:
	for room in _rooms():
		var layout: CoverLayout = _cover_of(room)
		var places: RoomPlaces = room.places()
		var points := PackedVector2Array()
		points.append_array(places.player_spawns)
		points.append_array(places.enemy_spawns)
		points.append_array(places.doors)
		points.append_array(places.joiner_spawns)
		for point in points:
			var own: int = layout.cell_of(point)
			var reach := layout.cell_rect(own).grow(float(CoverLayout.CELL)) if own >= 0 else Rect2(point, Vector2.ZERO)
			var near := PackedStringArray()
			for cell in layout.cells.size():
				var kind: CoverKind = layout.kind_at(cell)
				if kind != null and kind.states[0].status != &"" and reach.has_point(layout.cell_rect(cell).get_center()):
					near.append(String(kind.id))
			check_equal(near, PackedStringArray(), "%s: nothing harmful on or beside the cell of %s" % [room.id, point])


## Every mote a cover state gives off is a mote kind there is (content/motes).
func test_every_cover_states_motes_are_mote_kinds() -> void:
	for kind in _kinds():
		for state in kind.states:
			for look: MoteSource in state.motes:
				check(_registry.get_resource(&"motes", look.kind) != null, "%s: %s gives off '%s', a mote kind" % [kind.id, state.state_id, look.kind])


## By its biome's fill, or, for one with no biome (the gardens' flower beds), by a room's own field.
func test_every_kind_reaches_a_room() -> void:
	var biomes: Array[StringName] = []
	var placed: Array[StringName] = []
	for room in _rooms():
		for patch: CoverPatch in room.places().zone_data.filter(func(data: Resource) -> bool: return data is CoverPatch):
			placed.append(patch.kind)
		if room.biome != &"" and not biomes.has(room.biome):
			biomes.append(room.biome)
	for kind in _kinds():
		check(not kind.biomes.is_empty() or placed.has(kind.id), "%s fills a biome by itself, or a room's field places it" % kind.id)
		for biome in kind.biomes:
			check(biomes.has(biome), "%s fills %s, a biome of some room" % [kind.id, biome])
