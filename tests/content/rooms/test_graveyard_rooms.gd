extends "res://tests/support/suite.gd"
## The graveyard's rooms (docs/milestones/graveyard.md, GY8), found by their biome: a quiet rest, a
## boss's hall, eight fight rooms, and special, treasure and secret rooms of its own, in one light, mist and sound; and the hall's numbers, which its
## boss's fight counts on (cover, which staffs wake, how far they stand from its beams). Each
## template's own rules are test_room_sockets.gd's, test_template_layout.gd's and
## test_template_art.gd's.

const RegistryScript := preload("res://core/registry/registry.gd")
const BIOME: StringName = &"graveyard"
const TOMBSTONE: String = "tombstone_"
## The plan's sizes of a fight room, and the hall's.
const FIGHT_LEAST := Vector2(704.0, 416.0)
const FIGHT_MOST := Vector2(960.0, 576.0)
const HALL_SIZE := Vector2(672.0, 352.0)
## Where the hall's boss rests for its beams (its feet: midway between the sides, 64 px from the
## floor's south edge), how far over them its heart is, and how far from it a staff to be raised
## stands at least (past its beams' tips).
const RESTING := Vector2(336.0, 256.0)
const HEART: float = 42.0
const RAISED_LEAST: float = 285.0
## How far from it the players start at least.
const PLAYERS_LEAST: float = 200.0
## How far round it nothing stands or lies.
const CLEAR: float = 90.0
## The look of each Fallen Staff's element, as its role ends.
const LOOKS: Array[String] = ["crook", "claw", "ring"]
## No holding or raised staff within this much of a corner of the hall's floor.
const CORNER := Vector2(140.0, 60.0)
const LIP: float = 32.0
## A chest as drawn, standing on its spot, and how far from one a portal opens at least.
const CHEST := Vector2(28.0, 26.0)
const PORTAL_OFF: float = 40.0
## The special rooms it has of its own.
const SPECIAL: Array[StringName] = [&"shop", &"spellmerger", &"fountain", &"challenge"]
## An altar's picture from its spot: half as wide, and as tall, its item floating over it.
const ALTAR_HALF: float = 12.0
const ALTAR_TALL: float = 32.0
## How wide a wizard's footprint is.
const WIZARD: float = 12.0
## How many worlds are laid to see them stand.
const WORLDS: int = 10

var _registry: RegistryScript = null


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


## The rooms of `kind` of the graveyard and of the castle gardens, whose special rooms are laid as the graveyard's.
func _of_both(kind: StringName) -> Array[RoomBase]:
	return _rooms(kind) + _rooms(kind, &"gardens")


func _rooms(kind: StringName = &"", biome: StringName = BIOME) -> Array[RoomBase]:
	var found: Array[RoomBase] = []
	for item: Resource in _registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room != null and room.biome == biome and (kind == &"" or room.hosts(kind)):
			found.append(room)
	return found


func test_it_has_a_rest_a_hall_and_eight_fights() -> void:
	check_equal(_rooms(&"rest").size(), 1, "one rest")
	check_equal(_rooms(&"boss").size(), 1, "one boss's hall")
	check(_rooms(&"fight").size() >= 8, "eight fight rooms at least: %d" % _rooms(&"fight").size())
	for room: RoomBase in _rooms(&"fight"):
		var size: Vector2 = PieceShape.of_room(room).size
		check(size.x >= FIGHT_LEAST.x and size.y >= FIGHT_LEAST.y and size.x <= FIGHT_MOST.x and size.y <= FIGHT_MOST.y, "%s is of the plan's sizes: %s" % [room.id, size])
		var sockets: int = room.places().socket_at.size()
		check(sockets == 2 or sockets == 3, "%s has two or three sockets: %d" % [room.id, sockets])
	check(_rooms(&"rest")[0].places().socket_at.size() >= 2, "the rest is walked through")


## Its own chest rooms, as many as a biome holds, each with the doorways of the crypt's it stands for
## (every number, socket and gate a map asks of the kind: gameplay/run/README.md, "Borrowed rooms").
func test_its_treasure_and_secret_rooms_are_its_own() -> void:
	var rules: MapRules = (_registry.get_resource(&"runs", &"crypt") as RunDefinition).biomes[1]
	for kind: StringName in [&"treasure", &"pocket_chest", &"secret"]:
		check_equal(rules.rooms_from(_registry.run_content(), kind), [BIOME] as Array[StringName], "no '%s' is borrowed" % kind)
	for kind: StringName in [&"treasure", &"secret"]:
		var most: int = 0
		for line: KindRule in rules.kinds:
			most = line.max_per_run if line.kind == kind else most
		check(most > 0 and _rooms(kind).size() >= most, "a '%s' room for each a biome holds: %d of %d" % [kind, _rooms(kind).size(), most])
		check_equal(_doorways(_rooms(kind)), _doorways(_crypt_rooms(kind)), "the '%s' rooms have the crypt's sizes and doorways" % kind)


func _crypt_rooms(kind: StringName) -> Array[RoomBase]:
	var found: Array[RoomBase] = []
	for item: Resource in _registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room != null and room.biome == &"crypt" and room.hosts(kind):
			found.append(room)
	return found


## Each room's size and which way its doorways face, in an order of their own.
func _doorways(rooms: Array[RoomBase]) -> Array[String]:
	var out: Array[String] = []
	for room: RoomBase in rooms:
		var facings: Array = Array(PieceShape.of_room(room).socket_facing)
		facings.sort()
		out.append("%s %s" % [PieceShape.of_room(room).size, facings])
	out.sort()
	return out


## A chest is easy to see (docs/milestones/run-loop.md): in each mirroring, no prop's picture stands in
## front of one, and the portal (`Flow.ZONE_PORTAL`) keeps off them all.
func test_nothing_hides_a_chest() -> void:
	for room: RoomBase in _of_both(&"treasure") + _of_both(&"secret"):
		var size: Vector2 = PieceShape.of_room(room).size
		for mirror: int in PieceShape.MIRRORINGS:
			var places: RoomPlaces = room.places().placed_in(Vector2.ZERO, mirror, size)
			var props: Array[Resource] = places.placed_of(PropBase)
			var at: PackedVector2Array = places.placed_at_of(PropBase)
			for chest: Vector2 in SpecialPlaces.reward_spots(places, size * 0.5):
				var box := Rect2(chest - Vector2(CHEST.x * 0.5, CHEST.y), CHEST)
				for i in props.size():
					var prop := props[i] as PropBase
					var drawn: Rect2 = _drawn(prop)
					if not drawn.has_area() or at[i].y < chest.y:
						continue
					check(not Rect2(at[i] + drawn.position, drawn.size).intersects(box), "%s mirrored %d: the %s at %s stands before the chest at %s" % [room.id, mirror, prop.id, at[i], chest])
				check(places.zone(&"portal").get_center().distance_to(chest) >= PORTAL_OFF, "%s mirrored %d: its portal keeps off the chest at %s" % [room.id, mirror, chest])


## Nor a portal: a rift's in a secret room, the way out of a pocket's last room (`Flow._pocket_spot`).
func test_nothing_hides_or_blocks_a_portal() -> void:
	for room: RoomBase in _of_both(&"treasure") + _of_both(&"secret"):
		var size: Vector2 = PieceShape.of_room(room).size
		for mirror: int in PieceShape.MIRRORINGS:
			var places: RoomPlaces = room.places().placed_in(Vector2.ZERO, mirror, size)
			check(places.zone(&"portal").has_area(), "%s says where its portal opens" % room.id)
			var middle: Vector2 = places.zone(&"portal").get_center()
			var portal := Rect2(middle - GatherDoors.PORTAL_SIZE * 0.5, GatherDoors.PORTAL_SIZE)
			var props: Array[Resource] = places.placed_of(PropBase)
			var at: PackedVector2Array = places.placed_at_of(PropBase)
			for i in props.size():
				var prop := props[i] as PropBase
				var drawn: Rect2 = _drawn(prop)
				if not drawn.has_area():
					continue
				var ground := Rect2(at[i] + prop.footprint_offset - prop.footprint_size * 0.5, prop.footprint_size)
				var hides: bool = at[i].y > middle.y and Rect2(at[i] + drawn.position, drawn.size).intersects(portal)
				check(not hides and not ground.intersects(portal), "%s mirrored %d: the %s at %s stands in its portal at %s" % [room.id, mirror, prop.id, at[i], middle])


func test_its_rooms_share_one_light_mist_and_sound() -> void:
	var first: RoomBase = _rooms()[0]
	check(is_equal_approx(first.ambient, 0.55), "the owner's pick, clearly darker: %s" % first.ambient)
	check(first.body_lift * first.ambient > 0.9, "and its bodies lifted out of it: %.2f" % first.body_lift)
	for room: RoomBase in _rooms():
		check_equal([room.ambient, room.shade, room.soft_light, room.body_lift], [first.ambient, first.shade, first.soft_light, first.body_lift], "%s: one light" % room.id)
		check_equal(room.kind_tint, 0.0, "%s: its blue its own, no kind's red or yellow in it" % room.id)
		check(room.air != null and room.air == first.air, "%s: one air" % room.id)
		check(room.mist != null and room.mist == first.mist, "%s: one mist" % room.id)
		check(room.ambience != null and room.ambience == first.ambience, "%s: one ambience" % room.id)
		check(room.hosts(&"boss") == (room.music == null), "%s: the rooms' music, the hall's is its boss's" % room.id)


## The graveyard's air (docs/milestones/graveyard.md, "Sound"): a far bell, wood and a chain over the wind, each
## with its file; all of them quiet, and the bell rare.
func test_the_graveyards_air_has_its_own_sounds() -> void:
	var heard: Dictionary[StringName, AmbienceAccent] = {}
	var ambience: Ambience = _rooms()[0].ambience
	for accent: AmbienceAccent in ambience.accents:
		for id: StringName in accent.sounds:
			heard[id] = accent
			check(_registry.get_sound(id) != null, "%s has its file" % id)
	for id: StringName in [&"amb_graveyard_bell", &"amb_graveyard_wood", &"amb_graveyard_chain"]:
		var accent: AmbienceAccent = heard.get(id)
		check(accent != null and ambience.volume + accent.volume + accent.volume_spread <= -6.0, "%s is heard, and quiet" % id)
	var bell: AmbienceAccent = heard.get(&"amb_graveyard_bell")
	check(bell != null and bell.gap_min >= 45.0, "the bell is rare")


## The special rooms of its own, each the crypt's room of its kind in another look: wherever the
## crypt's fitted (its size, its sockets, its zones), so does this one, and no more is borrowed.
func test_its_own_special_rooms_hold_what_the_crypts_do() -> void:
	for kind: StringName in SPECIAL:
		var rooms: Array[RoomBase] = _rooms(kind)
		check_equal(rooms.size(), 1, "one %s" % kind)
		if rooms.is_empty():
			continue
		var lent := _registry.get_resource(&"rooms", StringName("crypt_%s" % kind)) as RoomBase
		var places: RoomPlaces = rooms[0].places()
		check_equal(rooms[0].kinds, lent.kinds, "%s hosts that kind alone" % rooms[0].id)
		check_equal(places.size, lent.places().size, "%s: its size" % rooms[0].id)
		check_equal(places.socket_at.size(), 4, "%s: a socket on every side" % rooms[0].id)
		for socket: Vector2 in lent.places().socket_at:
			check(places.socket_at.has(socket), "%s: a socket at %s" % [rooms[0].id, socket])
		for zone: StringName in lent.places().zone_names:
			check_equal(places.zone_names.count(zone), lent.places().zone_names.count(zone), "%s: its '%s' zones" % [rooms[0].id, zone])


## What is sold is never behind a grave slab or a lantern, however the shop is mirrored: nothing solid stands on
## an altar or in front of one, near enough to be drawn over it.
func test_nothing_hides_the_shops_altars() -> void:
	for shop: RoomBase in _of_both(&"shop"):
		for mirror: int in PieceShape.MIRRORINGS:
			var places: RoomPlaces = shop.places().placed_in(Vector2.ZERO, mirror, shop.places().size)
			var props: Array[Resource] = places.placed_of(PropBase)
			var at: PackedVector2Array = places.placed_at_of(PropBase)
			for spot: Vector2 in SpecialPlaces.shelf(places, places.size * 0.5):
				var altar := Rect2(spot, Vector2.ZERO).grow_individual(ALTAR_HALF, ALTAR_TALL, ALTAR_HALF, 0.0)
				for i in props.size():
					var box: Rect2 = _drawn(props[i] as PropBase)
					check(not box.has_area() or not altar.intersects(Rect2(at[i] + box.position, box.size)), "%s mirrored %d: the %s at %s is clear of the altar at %s" % [shop.id, mirror, (props[i] as PropBase).id, at[i], spot])


## What a prop's first look draws, from its feet: its layers standing on them (none for one lying on the
## floor, under everything), their clear margins left out.
func _drawn(prop: PropBase) -> Rect2:
	var box := Rect2()
	for layer: PropLayer in prop.looks[0].layers:
		if layer.drawn >= PropLayer.Drawn.ON_FLOOR or layer.texture == null:
			continue
		var wide: int = layer.texture.get_width() / layer.frames
		var high: int = layer.texture.get_height()
		var used := Rect2(layer.texture.get_image().get_region(Rect2i(0, 0, wide, high)).get_used_rect())
		var art := Rect2(layer.offset + (used.position - Vector2(wide * 0.5, high)) * 0.5, used.size * 0.5)
		box = art if not box.has_area() else box.merge(art)
	return box


## Along each fence of the challenge's plot, from lip to lip, one gap a wizard fits through: before
## the doorway there. So with its one bridge the plot has one way in, however it is mirrored.
func test_the_challenges_plot_is_walled_in() -> void:
	var room: RoomBase = _rooms(&"challenge")[0]
	for mirror: int in PieceShape.MIRRORINGS:
		var shape: PieceShape = PieceShape.of_room(room, mirror)
		var places: RoomPlaces = room.places().placed_in(Vector2.ZERO, mirror, shape.size)
		var solid: Array[Rect2] = shape.walls.duplicate()
		var rows: Dictionary[float, bool] = {}
		var props: Array[Resource] = places.placed_of(PropBase)
		for i in props.size():
			var prop := props[i] as PropBase
			if String(prop.id).begins_with("iron_fence"):
				var at: Vector2 = places.placed_at_of(PropBase)[i]
				solid.append(Rect2(at + prop.ground_rect().position, prop.ground_rect().size))
				rows[at.y + prop.ground_rect().get_center().y] = true
		check_equal(rows.size(), 2, "mirrored %d: a fence north and one south" % mirror)
		for y: float in rows:
			var gaps: Array[Vector2] = _gaps_along(solid, y, shape.size.x)
			check_equal(gaps.size(), 1, "mirrored %d: one gap in the fence at %s: %s" % [mirror, y, gaps])
			if gaps.size() == 1:
				check(gaps[0].x <= shape.size.x * 0.5 - RoomSocket.MOUTH * 0.5 and gaps[0].y >= shape.size.x * 0.5 + RoomSocket.MOUTH * 0.5, "mirrored %d: as wide as the doorway before it: %s" % [mirror, gaps[0]])


## The open spans (from x to y) a wizard fits through between `solid` along the line at `y`.
func _gaps_along(solid: Array[Rect2], y: float, width: float) -> Array[Vector2]:
	var crossed: Array[Rect2] = solid.filter(func(rect: Rect2) -> bool: return rect.position.y <= y and rect.end.y > y)
	crossed.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
	crossed.append(Rect2(width, y, 0.0, 0.0))
	var gaps: Array[Vector2] = []
	var from: float = 0.0
	for rect: Rect2 in crossed:
		if rect.position.x - from >= WIZARD:
			gaps.append(Vector2(from, rect.position.x))
		from = maxf(from, rect.end.x)
	return gaps


## The run's own graveyards, over some worlds: each kind it has a room for stands in that room, every
## one of its chest rooms stands in some, treasure behind gates of several kinds and secrets behind
## their rock, and each world keeps every rule.
func test_the_run_lays_its_own_special_rooms() -> void:
	var run := _registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = _registry.run_content()
	var shapes: Dictionary = _registry.run_shapes(run)
	check_equal(run.biome_problems(content, shapes), PackedStringArray(), "the run can be made")
	var stood: Dictionary[StringName, int] = {}
	var laid: Dictionary[StringName, bool] = {}
	var gates: Dictionary[StringName, bool] = {}
	for seed_value in WORLDS:
		var world: WorldMap = WorldGenerator.generate(run, content, shapes, Sim.seeded(seed_value), 1)
		check_equal(WorldGenerator.rule_problems(world, run, content, shapes), PackedStringArray(), "seed %d: every rule kept" % seed_value)
		if not world.is_made():
			continue
		var map: BiomeMap = world.biome_maps[1]
		for room in map.rooms():
			var kind: StringName = map.room_kinds[room]
			if SPECIAL.has(kind):
				stood[kind] = stood.get(kind, 0) + 1
				check_equal(map.room_templates[room], _rooms(kind)[0].id, "seed %d: its %s is its own" % [seed_value, kind])
			laid[map.room_templates[room]] = true
			if kind == &"treasure":
				gates[map.gate_of(room)] = true
			if kind == &"secret":
				check_equal(map.gate_of(room), GateRule.GATE_ROCK, "seed %d: its secret room %d is behind a rock" % [seed_value, room])
	for kind: StringName in SPECIAL:
		check(stood.has(kind), "a %s stood in some graveyard: %s" % [kind, stood])
	for room: RoomBase in _of_both(&"treasure") + _of_both(&"secret"):
		check(laid.has(room.id), "%s stood in some graveyard" % room.id)
	check(gates.size() >= 3 and not gates.has(&""), "its treasure behind gates of several kinds: %s" % [gates.keys()])


## An open grave is flat decor and nobody falls in one (the plan: a hole in a bullet hell's floor would
## be a second thing to watch). The one hole is the gap round an island in a fight room's corner
## (docs/milestones/across-the-void.md; tests/content/rooms/test_isles_drawn.gd), never in the hall.
func test_nobody_falls_in_a_grave() -> void:
	for room: RoomBase in _rooms():
		if room.places().zone(IsleKind.ZONE_ISLE).has_area():
			check(not room.kinds.has(&"boss"), "%s is no boss's hall" % room.id)
			continue
		check(RoomPlaces.hole_rects(own(room.scene.instantiate())).is_empty(), "%s has no hole" % room.id)


func test_the_run_s_second_level_is_the_graveyard() -> void:
	var run := _registry.get_resource(&"runs", &"crypt") as RunDefinition
	var rules: MapRules = run.biomes[1]
	check_equal([rules.biome, rules.level], [BIOME, &"deep_vaults"], "the second level, its id kept for the saves and the tests")
	check_equal(rules.borrows, [&"crypt"] as Array[StringName], "the kinds it has no room for are old vaults")
	check_equal([run.biomes[0].biome, run.biomes[2].biome], [&"crypt", &"crypt"], "the levels round it stay the crypt")
	check_equal(rules.pocket_rules.biome, BIOME, "a pocket opened from it is of it")
	var content: RunContent = _registry.run_content()
	check(not content.boss_pool(BIOME, EnemyBase.MOST_MIN_DEPTH).is_empty(), "a boss for its hall")
	check(not content.mini_boss_pool(BIOME, EnemyBase.MOST_MIN_DEPTH).is_empty(), "a mini boss for its lair")


## The hall's props by what they are for: each place by role.
func _hall_places() -> Dictionary:
	var places: RoomPlaces = _rooms(&"boss")[0].places()
	var props: Array[Resource] = places.placed_of(PropBase)
	var at: PackedVector2Array = places.placed_at_of(PropBase)
	var found: Dictionary = {&"stones": PackedVector2Array()}
	for i in props.size():
		var prop := props[i] as PropBase
		var key: StringName = &"stones" if String(prop.id).begins_with(TOMBSTONE) else prop.role
		var those: PackedVector2Array = found.get(key, PackedVector2Array())
		those.append(at[i])
		found[key] = those
	return found


func test_the_hall_has_its_stones_and_its_staffs() -> void:
	check_equal(PieceShape.of_room(_rooms(&"boss")[0]).size, HALL_SIZE, "low and wide, for the camera")
	var places: Dictionary = _hall_places()
	check_equal((places[&"stones"] as PackedVector2Array).size(), 8, "eight tombstones")
	for look: String in LOOKS:
		check_equal((places.get(StringName(PropBase.ROLE_WAKES + look), []) as PackedVector2Array).size(), 2, "two %s staffs to be raised" % look)
		check_equal((places.get(StringName(PropBase.ROLE_WAKES + "holding_" + look), []) as PackedVector2Array).size(), 1, "one %s staff to hold" % look)
	check_equal((places.get(&"wakes_lying", []) as PackedVector2Array).size(), 3, "three more lie about")


## The boss rises from the ground in the middle (the owner, 2026-12-22): clear, open floor round its place.
func test_the_hall_s_middle_is_clear() -> void:
	var hall: RoomBase = _rooms(&"boss")[0]
	check_equal(hall.places().enemy_spawns[0], RESTING, "the boss's place")
	var props: PackedVector2Array = hall.places().placed_at_of(PropBase)
	check(props.size() >= 20, "the hall's props are found: %d" % props.size())
	for at: Vector2 in props:
		check(at.distance_to(RESTING) >= CLEAR, "the prop at %s is %.0f px from it" % [at, at.distance_to(RESTING)])


## A wizard who comes through the boss's gate late lands on a player's spot: never at the boss's feet.
func test_the_hall_s_players_start_away_from_its_boss() -> void:
	for at: Vector2 in _rooms(&"boss")[0].places().player_spawns:
		check(at.distance_to(RESTING) >= PLAYERS_LEAST, "the player's spot at %s is %.0f px from the boss" % [at, at.distance_to(RESTING)])


func test_the_staffs_stand_where_the_fight_needs_them() -> void:
	var places: Dictionary = _hall_places()
	var heart: Vector2 = RESTING - Vector2(0.0, HEART)
	var floor_box := Rect2(Vector2.ZERO, HALL_SIZE).grow(-LIP)
	for look: String in LOOKS:
		for at: Vector2 in places[StringName(PropBase.ROLE_WAKES + look)]:
			check(at.distance_to(heart) >= RAISED_LEAST, "the staff to be raised at %s is out of the beams' reach: %.1f px" % [at, at.distance_to(heart)])
			_check_no_corner(floor_box, at)
		for at: Vector2 in places[StringName(PropBase.ROLE_WAKES + "holding_" + look)]:
			_check_no_corner(floor_box, at)
			for stone: Vector2 in places[&"stones"]:
				check(at.distance_to(stone) >= 40.0, "the holding staff at %s stands in the open, not at the stone at %s" % [at, stone])


func _check_no_corner(floor_box: Rect2, at: Vector2) -> void:
	var in_from := Vector2(minf(at.x - floor_box.position.x, floor_box.end.x - at.x), minf(at.y - floor_box.position.y, floor_box.end.y - at.y))
	check(in_from.x >= CORNER.x or in_from.y >= CORNER.y, "the staff at %s stands in no corner" % at)
