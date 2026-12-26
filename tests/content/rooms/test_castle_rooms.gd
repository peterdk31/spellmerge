extends "res://tests/support/suite.gd"
## The castle's halls (docs/milestones/wizards-castle.md, CS2; content/rooms/README.md, "The castle"): the Corridor and
## the Kitchen, each a trial of its own from the developer menu. Read as they are laid.

const RegistryScript := preload("res://core/registry/registry.gd")
const PropStandIn := preload("res://tools/prop_stand_in.gd")
const EyesScript := preload("res://gameplay/feel/watching_eyes.gd")
const PassersScript := preload("res://gameplay/feel/passers.gd")

const HALLS: Dictionary[StringName, StringName] = {&"castle_corridor": &"corridor_trial", &"castle_kitchen": &"kitchen_trial"}
## The most candles a dark hall has (docs/milestones/wizards-castle.md: what the lights cost on the web).
const CANDLES: int = 12
## What lies flat is no prop: these folders' names say so.
const FLAT: String = "res://content/rooms/castle/lying/"

var _registry: RegistryScript = null


func before_each() -> void:
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


func _room(id: StringName) -> RoomBase:
	return _registry.get_resource(&"rooms", id) as RoomBase


func test_each_is_a_dark_hall_of_a_trial_run() -> void:
	for id: StringName in HALLS:
		var room: RoomBase = _room(id)
		check(room != null and room.dark_hall, "%s: a dark hall" % id)
		var run := _registry.get_resource(&"runs", HALLS[id]) as RunDefinition
		check(run != null and run.trial, "%s: from the developer menu" % id)
		check(run != null and run.biomes.size() == 1 and run.biomes[0].biome == room.biome, "%s: that run is this room" % id)


func test_they_begin_with_no_candle_lit_and_have_no_more_than_a_hall_may() -> void:
	for id: StringName in HALLS:
		var layout: Node = own(_room(id).scene.instantiate())
		var candles: int = 0
		for node: Node in layout.get_node(^"Props").get_children():
			if node.get_script() == PropStandIn and String((node.get("prop") as PropBase).id).begins_with("castle_stick"):
				candles += 1
				check((node.get("starts") as StringName) == &"", "%s: %s is not lit" % [id, node.name])
		check(candles >= 4 and candles <= CANDLES, "%s: %d candles" % [id, candles])


## What stands up stops bodies and shots and throws a shadow; what lies flat does neither, and is only the floor's.
func test_what_stands_stops_and_what_lies_does_not() -> void:
	for id: StringName in HALLS:
		var layout: Node = own(_room(id).scene.instantiate())
		for node: Node in layout.get_node(^"Props").get_children():
			var prop := node.get("prop") as PropBase
			check(prop.has_footprint() and prop.invincible, "%s: %s stands on ground of its own, and stays" % [id, prop.id])
			var candle: bool = String(prop.id).begins_with("castle_stick")
			check_equal(prop.blocks_light, not candle, "%s: %s throws a shadow, unless it is the light" % [id, prop.id])
		for node: Node in layout.get_node(^"Lying").get_children():
			check(node is Sprite2D and node.get_child_count() == 0, "%s: %s is a picture on the floor" % [id, node.name])


func test_the_corridor_has_his_way_past_and_eyes_that_watch() -> void:
	var layout: Node = own(_room(&"castle_corridor").scene.instantiate())
	check_equal(_in_group(layout, PassersScript.WAY), 4, "four arches he goes by behind")
	check_equal(_in_group(layout, EyesScript.EYES), 3, "his three portraits")


func test_the_kitchen_lights_itself_and_its_soup_looks_out() -> void:
	var layout: Node = own(_room(&"castle_kitchen").scene.instantiate())
	check_equal(_in_group(layout, EyesScript.EYES), 1, "the soup")
	check(_in_group(layout, LightSpot.GROUP) >= 2, "the hearth's light, before any candle")
	var moving: int = 0
	for player: Node in layout.find_children("*", "AnimationPlayer", true, false):
		check((player as AnimationPlayer).autoplay != "", "%s moves by itself" % player.name)
		moving += 1
	check_equal(moving, 3, "the fire, the pot, the tap")


func test_they_are_never_laid_upside_down() -> void:
	for id: StringName in HALLS:
		check((_registry.get_resource(&"rooms", id) as RoomBase).upright, "%s: its north is drawn as a wall" % id)


func test_its_wall_is_its_own_art_and_no_void() -> void:
	for id: StringName in HALLS:
		var layout: Node = own(_room(id).scene.instantiate())
		check_equal(PieceShape.ground_wall_rects(layout).size(), 0, "%s: the painted wall counts as no void" % id)


func _in_group(layout: Node, group: StringName) -> int:
	var found: int = 0
	for node: Node in layout.find_children("*", "", true, false):
		found += 1 if node.is_in_group(group) else 0
	return found
