extends "res://tests/support/suite.gd"
## The runs and what they are made of (run generation RG1, docs/milestones/run-generation.md): every
## run definition's rules can make a map from the content there is, every room kind and every room
## template is sound, and the crypt run is found with the crypt's rooms and enemies. Deleting a
## room, an enemy or a boss keeps this passing while the run can still be made, and names what is
## missing when it cannot (`Registry.validate_runs`).
const RegistryScript := preload("res://core/registry/registry.gd")

var _registry: RegistryScript = null


func before_each() -> void:
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


func test_every_run_can_be_made_from_the_content() -> void:
	check(not _registry.get_all(&"runs").is_empty(), "at least one run is defined")
	check_equal(_registry.validate_runs(), PackedStringArray(), "every run, room kind and template is sound")


func test_the_crypt_run_has_its_biome_s_rooms() -> void:
	var crypt := _registry.get_resource(&"runs", &"crypt") as RunDefinition
	check(crypt != null and crypt.biomes.size() == 3, "the crypt run, its three levels (open-world OW11)")
	if crypt == null or crypt.biomes.is_empty():
		return
	var rules: MapRules = crypt.biomes[0]
	var content: RunContent = _registry.run_content()
	var shapes: Dictionary = _registry.run_shapes(crypt)
	check(rules.biome_templates(content, shapes, &"fight", 2).size() >= rules.fights_on_way, "the crypt has a two-socket fight room for every fight on the way")
	check_equal(rules.biome_templates(content, shapes, rules.start_kind, 1).size(), 1, "its start room")
	check_equal(rules.biome_templates(content, shapes, &"boss", 1).size(), 1, "its boss's room, with a socket")
	# The short bridges (the owner, 2026-12-08): a 64 px neck each way, and nothing longer.
	var ids: Array[StringName] = []
	for walkway: RoomBase in rules.biome_walkways(content, shapes):
		ids.append(walkway.id)
		check(MapRules.bridge_walk(shapes[walkway.id]) <= rules.longest_bridge, "%s walks no further than the crypt's longest bridge" % walkway.id)
	check_equal(ids, [&"crypt_bridge_64", &"crypt_bridge_v64"] as Array[StringName], "the crypt's bridges: the short neck west to east and north to south")
	check_equal(rules.room_gap, 0.0, "its rooms almost wall to wall, each template's own dark border between them")


func test_rooms_for_no_run_host_no_kind() -> void:
	for id: StringName in [&"hub"]:
		var room := _registry.get_resource(&"rooms", id) as RoomBase
		check(room != null and room.kinds.is_empty(), "%s is offered for no run" % id)


func test_the_room_kinds_are_not_rooms() -> void:
	# Room kinds have a folder of their own, so a list of rooms never holds one.
	for item: Resource in _registry.get_all(&"rooms"):
		check(item is RoomBase, "%s under rooms is a room" % item.resource_path)
	check(_registry.get_resource(&"room_kinds", &"fight") is RoomKind, "the fight kind is found")
	check(_registry.get_resource(&"room_kinds", &"boss") is RoomKind, "the boss kind is found")


## The beach and jungle is the third place of the chamber runs (docs/milestones/third-place.md, BJ4), with
## the Castaway in its hall and the Fishing Rod halfway. The world run waits: a third place's props are
## more than there are actor ids.
func test_the_chamber_runs_go_on_to_the_lost_shore() -> void:
	var content: RunContent = _registry.run_content()
	for id: StringName in [&"chambers", &"chambers_long"]:
		var played := _registry.get_resource(&"runs", id) as RunDefinition
		check_equal(played.world_biomes(), 3, "%s: three places" % id)
		var rules: MapRules = played.level_rules()[2]
		check_equal([rules.biome, rules.display_name], [&"shore", "The Lost Shore"], "%s: the last the beach" % id)
		var shapes: Dictionary = _registry.run_shapes(played)
		check(rules.biome_templates(content, shapes, &"boss", 1).any(func(room: RoomBase) -> bool: return room.id == &"boss_castaway"), "%s: its boss's hall" % id)
		check(played.chambers[2].mini_boss_row > 0, "%s: a mini boss halfway" % id)
		check_equal(rules.scale_depth, played.chambers[0].rows * 3 - 1, "%s: the scaling ends at the last boss" % id)
	for pair: Array in [[&"castaway", &"boss"], [&"fishing_rod", &"mini boss"]]:
		check((_registry.get_resource(&"bosses", pair[0]) as EnemyBase).biomes.has(&"shore"), "%s is the beach's %s" % pair)
