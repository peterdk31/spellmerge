extends "res://tests/support/suite.gd"
## A biome that borrows another's rooms (`MapRules.borrows`, docs/milestones/graveyard.md, GY6), on the
## made-up moor (tests/support/borrowing_biome.gd), the second biome of a world after the crypt's Vaults:
## a kind it has rooms of its own for uses only those, a kind it lacks, its bridges and its seams are the
## crypt's; its foes, boss and lair are its own in every room; its worlds keep every rule, are the same
## from the same seed, and leave the Vaults' map as the crypt's run makes it; and a biome that lacks a
## kind, borrows none or borrows wrongly is named with its fix. (That the crypt's own worlds are as they
## were before a biome could borrow: test_world_pinned.gd.)

const RegistryScript := preload("res://core/registry/registry.gd")
const BorrowingBiome := preload("res://tests/support/borrowing_biome.gd")
const MadeUpBiome := preload("res://tests/support/made_up_biome.gd")
const SEEDS: int = 10
const MOOR: StringName = BorrowingBiome.BIOME

var _registry: RegistryScript = null
var _run: RunDefinition = null
var _content: RunContent = null
var _shapes: Dictionary = {}


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()
	_run = BorrowingBiome.add_to(_registry)
	_content = _registry.run_content()
	_shapes = _registry.run_shapes(_run)


func _moor() -> MapRules:
	return _run.biomes[1]


func _template(id: StringName) -> RoomBase:
	return _registry.get_resource(&"rooms", id) as RoomBase


func _problems() -> String:
	return "\n".join(_run.biome_problems(_content, _shapes))


func test_worlds_keep_every_rule_with_borrowed_rooms() -> void:
	check_equal(_problems(), "", "the moor's run can be made")
	var own: Array = BorrowingBiome.own_kinds().values()
	var borrowed: Dictionary = {}
	var mirrored: int = 0
	var pockets: int = 0
	for seed_value in SEEDS:
		var world: WorldMap = WorldGenerator.generate(_run, _content, _shapes, Sim.seeded(seed_value), 1)
		check_equal(WorldGenerator.rule_problems(world, _run, _content, _shapes), PackedStringArray(), "seed %d: every rule kept" % seed_value)
		if not world.is_made():
			continue
		var maps: Array[BiomeMap] = [world.biome_maps[1]]
		for pocket in world.pockets():
			if world.pocket_hosts[pocket] == 1:
				maps.append(world.pocket_maps[pocket])
				pockets += 1
		for map: BiomeMap in maps:
			for room in map.rooms():
				var kind: StringName = map.room_kinds[room]
				var from: StringName = _template(map.room_templates[room]).biome
				check_equal(from, MOOR if own.has(kind) else BorrowingBiome.LENDER, "seed %d: a '%s' is %s" % [seed_value, kind, map.room_templates[room]])
				if from != MOOR:
					borrowed[kind] = true
					mirrored += 1 if map.room_mirrors[room] != 0 else 0
				for foe: StringName in map.enemies_of(room):
					check(String(foe).begins_with(BorrowingBiome.PREFIX), "seed %d: %s, in a '%s', is the moor's" % [seed_value, foe, kind])
			for template: StringName in map.bridge_templates:
				check_equal(_template(template).biome, BorrowingBiome.LENDER, "seed %d: its bridge %s is borrowed" % [seed_value, template])
		# The world as one map says which biome each room stands in, a borrowed one's the moor.
		var whole: BiomeMap = world.combined()
		for room in whole.rooms():
			var biome: int = whole.biome_of(room)
			var in_moor: bool = biome == 1 or (biome >= whole.world_biomes() and whole.pocket_hosts[biome - whole.world_biomes()] == 1)
			check_equal(whole.biome_id_of(room), MOOR if in_moor else BorrowingBiome.LENDER, "seed %d: the biome room %d stands in" % [seed_value, room])
		check(whole.copy().same_as(whole), "seed %d: a copy keeps the biomes' ids" % seed_value)
	for kind: StringName in [&"shop", &"spellmerger", &"secret", &"treasure", &"rune_hollow", &"puzzle", &"lair"]:
		check(borrowed.has(kind), "a borrowed '%s' stood in some moor" % kind)
	check(mirrored > 0, "borrowed rooms stand mirrored too")
	check(pockets > 0, "some moor opened a pocket")


func test_the_same_seed_makes_the_same_world_and_the_vaults_are_the_crypts() -> void:
	var crypt := _registry.get_resource(&"runs", &"crypt") as RunDefinition
	for seed_value in 3:
		var world: WorldMap = WorldGenerator.generate(_run, _content, _shapes, Sim.seeded(seed_value), 1)
		check(WorldGenerator.generate(_run, _registry.run_content(), _registry.run_shapes(_run), Sim.seeded(seed_value), 1).same_as(world), "seed %d: the same world again" % seed_value)
		var plain: WorldMap = WorldGenerator.generate(crypt, _content, _registry.run_shapes(crypt), Sim.seeded(seed_value), 1)
		check(plain.biome_maps[0].same_as(world.biome_maps[0]), "seed %d: the Vaults before a moor are the Vaults of the crypt's run" % seed_value)


## A template hosting two kinds stands only for the one the biome lacks (the crypt's arena_10, a fight
## and a rune hollow), and a biome that borrows none never sees another's rooms.
func test_a_kind_is_filled_by_its_own_rooms_or_borrowed_ones_never_both() -> void:
	var rules: MapRules = _moor()
	check_equal(rules.rooms_from(_content, &"fight"), [MOOR] as Array[StringName], "its fights are its own")
	check_equal(rules.rooms_from(_content, &"rune_hollow"), [BorrowingBiome.LENDER] as Array[StringName], "its rune hollows borrowed")
	var both: RoomBase = _template(&"arena_10")
	check(both.hosts(&"fight") and both.hosts(&"rune_hollow"), "arena_10 hosts both")
	check(not rules.biome_templates(_content, _shapes, &"fight", 1).has(both), "it is no fight of the moor's")
	check(rules.biome_templates(_content, _shapes, &"rune_hollow", 1).has(both), "but a rune hollow of it")
	rules.borrows.clear()
	check(rules.biome_templates(_content, _shapes, &"rune_hollow", 0).is_empty(), "borrowing none, it has none")
	check(rules.biome_walkways(_content, _shapes).is_empty(), "and no bridge")
	var crypt: MapRules = _run.biomes[0]
	for room: RoomBase in crypt.biome_templates(_content, _shapes, &"fight", 1):
		check_equal(room.biome, BorrowingBiome.LENDER, "the crypt, lending, takes none back")


func test_every_biome_borrowed_from_fills_a_kind_together() -> void:
	var third := _template(&"crypt_shop").duplicate() as RoomBase
	third.id = &"fen_shop"
	third.biome = &"fen"
	_registry.add(&"rooms", third)
	_moor().borrows = [&"fen", BorrowingBiome.LENDER] as Array[StringName]
	_content = _registry.run_content()
	_shapes = _registry.run_shapes(_run)
	var shops: Array[StringName] = []
	for room: RoomBase in _moor().biome_templates(_content, _shapes, &"shop", 1):
		shops.append(room.id)
	check(shops.has(&"fen_shop") and shops.has(&"crypt_shop"), "both lenders' shops: %s" % [shops])
	check_equal(_run.rooms_biomes(), [BorrowingBiome.LENDER, MOOR, &"fen"] as Array[StringName], "every biome whose rooms the run may use, once")


func test_a_kind_lacked_and_not_borrowed_is_named_with_its_fix() -> void:
	_moor().borrows.clear()
	var found: String = _problems()
	check(found.contains("no moor room with a socket hosts 'shop' (it has none of its own and borrows from no biome"), "the kind, the biome and the fix: %s" % found)
	check(found.contains("no moor walkway"), "and its bridges")
	_moor().borrows = [&"hub"] as Array[StringName]
	found = _problems()
	check(found.contains("no moor or borrowed hub room with a socket hosts 'shop'"), "borrowing from a biome that lacks it too: %s" % found)


## A room of its own that does not fit is a problem to mend, never filled over by a borrowed one.
func test_its_own_room_that_does_not_fit_is_named_not_filled_over() -> void:
	var rest: StringName = BorrowingBiome.named(&"crypt_start")
	_shapes[rest] = MadeUpBiome.room_shape(rest, Vector2(320, 320), 0)
	check(_moor().biome_templates(_content, _shapes, &"rest", 1).is_empty(), "no borrowed rest room steps in")
	check(_problems().contains("no moor room with a socket hosts the start room's kind 'rest'."), "it is named: %s" % _problems())


func test_borrows_that_name_no_other_biome_are_named() -> void:
	_moor().borrows = [&"", MOOR, &"crypt", &"crypt", &"crpyt"] as Array[StringName]
	var found: String = _problems()
	for line: String in ["borrows names an empty biome", "borrows names the biome itself", "borrows names 'crypt' twice", "borrows from 'crpyt', a biome no room is of"]:
		check(found.contains(line), "%s: %s" % [line, found])


func test_a_copy_of_the_rules_keeps_its_own_borrows() -> void:
	var copy: MapRules = _moor().copied()
	check_equal(copy.borrows, _moor().borrows, "copied")
	copy.borrows.clear()
	check_equal(_moor().borrows, [BorrowingBiome.LENDER] as Array[StringName], "changing the copy changes nothing else")


## A kind that stands in another's rooms (`RoomKind.hosted_as`) stands in a room that lists it itself, where the biome or
## its lender has one: a boss hall made for one boss, and nowhere else changed by it.
func test_a_room_made_for_a_hosted_kind_takes_it_where_it_may_stand() -> void:
	check_equal(_moor().hosted_by(_content, &"boss_first"), &"boss", "none made for it here: the boss's halls")
	var hall := _template(BorrowingBiome.named(&"boss_broom")).duplicate() as RoomBase
	hall.id = &"moor_first_hall"
	hall.kinds = [&"boss_first"] as Array[StringName]
	_registry.add(&"rooms", hall)
	_content = _registry.run_content()
	_shapes = _registry.run_shapes(_run)
	var halls: Array[RoomBase] = _moor().biome_templates(_content, _shapes, &"boss_first", 1)
	check_equal(halls.map(func(room: RoomBase) -> StringName: return room.id), [&"moor_first_hall"], "the moor's own hall")
	check_equal(_run.biomes[0].hosted_by(_content, &"boss_first"), &"boss", "the crypt, which does not hold it, as before")
