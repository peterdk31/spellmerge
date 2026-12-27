extends "res://tests/support/suite.gd"
## The castle's halls (docs/milestones/wizards-castle.md, CS2, CS4a; content/rooms/README.md, "The castle"): the Corridor,
## the Kitchen, the Wax Room and the Post Room, each a trial of its own from the developer menu. Read as they are laid.

const RegistryScript := preload("res://core/registry/registry.gd")
const PropStandIn := preload("res://tools/prop_stand_in.gd")
const OwnPlacesScript := preload("res://gameplay/feel/own_places.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const EyesScript := preload("res://gameplay/feel/watching_eyes.gd")
const BakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const PassersScript := preload("res://gameplay/feel/passers.gd")

const HALLS: Dictionary[StringName, StringName] = {&"castle_corridor": &"corridor_trial", &"castle_kitchen": &"kitchen_trial", &"castle_wax": &"wax_trial", &"castle_post": &"post_trial"}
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
		check(run != null and run.biomes.size() == 1 and run.biomes[0].start_room == id, "%s: that run is this room" % id)


func test_they_begin_with_no_candle_lit_and_have_no_more_than_a_hall_may() -> void:
	for id: StringName in HALLS:
		var layout: Node = own(_room(id).scene.instantiate())
		var candles: int = 0
		for node: Node in layout.get_node(^"Props").get_children():
			if node.get_script() == PropStandIn and _is_candle(node.get("prop") as PropBase):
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
			var candle: bool = _is_candle(prop)
			check_equal(prop.blocks_light, not candle, "%s: %s throws a shadow, unless it is the light" % [id, prop.id])
		for node: Node in layout.get_node(^"Lying").get_children():
			check(node is Sprite2D and node.get_child_count() == 0, "%s: %s is a picture on the floor" % [id, node.name])


## A candle is what is lit as the party comes in, and by walking up to it.
static func _is_candle(prop: PropBase) -> bool:
	return prop.states != null and prop.states.on_entry == &"lit"


func test_none_has_a_pit_in_the_dark() -> void:
	for id: StringName in HALLS:
		check(_room(id).places().holes.is_empty(), "%s: solid floor" % id)


func test_the_heap_of_wax_sleeps_until_its_candles_are_lit_and_is_no_body() -> void:
	var layout: Node = own(_room(&"castle_wax").scene.instantiate())
	check_equal(_in_group(layout, EyesScript.EYES), 1, "the old staff in the heap")
	var eyes := layout.get_node(^"Decor/HeapEyes") as Node2D
	var reach: float = float(eyes.get_meta(EyesScript.WAKES_BY_META, 0.0))
	var light: float = 0.0
	for node: Node in layout.get_node(^"Props").get_children():
		var prop := node.get("prop") as PropBase
		if _is_candle(prop) and ((node as Node2D).position + prop.looks[1].light_at).distance_to(eyes.position) < reach:
			light += prop.looks[1].light_strength
	check(light >= float(eyes.get_meta(EyesScript.WAKES_AT_META, INF)), "the candles round it are enough to wake it (%.1f)" % light)


func test_the_post_room_has_new_staffs_looking_out_and_a_letter_that_comes() -> void:
	var layout: Node = own(_room(&"castle_post").scene.instantiate())
	check_equal(_in_group(layout, EyesScript.EYES), 3, "the new staffs in the wall")
	var shapes: Array[StringName] = []
	for node: Node in layout.get_node(^"Decor").get_children():
		if node.is_in_group(OwnPlacesScript.PLACES):
			shapes.append(node.get_meta(OwnPlacesScript.STAFF_META) as StringName)
	check_equal(shapes, FlowScript.STARTER_HEADS, "the straw's places, one for each staff a player starts with")
	var players: Array[Node] = layout.find_children("*", "AnimationPlayer", true, false)
	check_equal(players.size(), 1, "the slide's letter")
	check((players[0] as AnimationPlayer).autoplay != "", "it comes by itself")


## One picture that cannot be copied (a cut one, `region_enabled`) leaves the whole floor as it is drawn: what lies on it
## then runs out past its edge, and each piece is a draw call of its own. The front hall is left out: its walls are cut
## on purpose, and its floor ends under them.
func test_every_room_of_the_castle_has_its_floor_baked() -> void:
	var seen: int = 0
	for item: Resource in _registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room.biome != &"castle" or room.walkway or room.id == &"castle_hall":
			continue
		seen += 1
		check(BakeScript.bakeable(own(room.scene.instantiate())), "%s: baked" % room.id)
	check(seen >= 12, "the castle's rooms are found")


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


## A shade must fall away from the light one sees.
func test_the_long_shades_run_from_what_burns() -> void:
	for id: StringName in [&"castle_kitchen", &"castle_wax", &"castle_corridor", &"castle_post", &"castle_round"]:
		var room: RoomBase = _room(id)
		var layout: Node = own(room.build()) as Node
		check(room.shade_light != null and room.shade_light.flames, "%s: its flames are its lights" % id)
		var places: int = 0
		for node: Node in layout.find_children("*", "Node2D", true, false):
			var prop: PropBase = node.get("prop") as PropBase
			if prop != null and prop.looks.any(func(look: PropStateLook) -> bool: return look != null and look.light_reach > 0.0):
				places += 1
			elif node.is_in_group(LightSpot.GROUP) and node.has_meta(LightSpot.FOOT):
				places += 1
		check(places >= 2 and places <= ShadeLight.MOST, "%s: %d places burn, each one of its lights" % [id, places])
	var moon: ShadeLight = (load("res://content/rooms/gardens/gardens_moon.tres") as ShadeLight)
	for id: StringName in [&"castle_roof", &"castle_roof_way", &"castle_doorstep"]:
		var sky: ShadeLight = _room(id).shade_light
		check(sky != null and sky.stays and sky.way == moon.way and sky.away == 0.0, "%s: the gardens' moon" % id)


## One light on its wall a hall, that no one lights: a pool with its own long shades, wider than any candle's and far from
## filling the hall, whose far end stays black until candles are lit (the owner, 2026-12-27: "New lights, but keep the dark").
func test_a_hall_has_one_light_of_its_own_and_stays_dark_beyond_it() -> void:
	for id: StringName in [&"castle_corridor", &"castle_post", &"castle_round"]:
		var layout: Node = own(_room(id).scene.instantiate())
		var own_lights: Array[Node] = layout.get_node(^"Decor").get_children().filter(func(node: Node) -> bool: return node.is_in_group(LightSpot.GROUP) and node.has_meta(LightSpot.FOOT))
		check_equal(own_lights.size(), 1, "%s: one" % id)
		check(LightSpot.problems(own_lights[0]).is_empty(), "%s: it is sound" % id)
		var reach: float = LightSpot.reach_of(own_lights[0])
		check(reach < PieceShape.extent_of(layout).x * 0.36, "%s: a pool, not the hall: %.0f px" % [id, reach])
		check(_room(id).dark_hall and _room(id).ambient < 0.02, "%s: black beyond it" % id)
		for node: Node in layout.get_node(^"Props").get_children():
			var prop := node.get("prop") as PropBase
			for look: PropStateLook in prop.looks:
				check(look == null or look.light_reach < reach, "%s: it reaches farther than %s" % [id, prop.id])


## Where he goes over the roof he is out in its moon, no darker nor warmer than on the roof.
func test_the_way_over_the_roof_lies_in_the_roofs_light() -> void:
	var way: RoomBase = _room(&"castle_roof_way")
	var roof: RoomBase = _room(&"castle_roof")
	check(way.own_way and way.shade_light == roof.shade_light, "the same moon")
	check_equal([way.ambient, way.shade, way.soft_light, way.body_lift, way.kind_tint], [roof.ambient, roof.shade, roof.soft_light, roof.body_lift, roof.kind_tint], "the same light")


func test_they_are_never_laid_upside_down() -> void:
	for id: StringName in HALLS:
		check((_registry.get_resource(&"rooms", id) as RoomBase).upright, "%s: its north is drawn as a wall" % id)


func test_its_wall_is_its_own_art_and_no_void() -> void:
	for id: StringName in HALLS:
		var layout: Node = own(_room(id).scene.instantiate())
		check_equal(PieceShape.ground_wall_rects(layout).size(), 0, "%s: the painted wall counts as no void" % id)


## The way in (CS8a): the doorstep is left by the flap alone, whose walkway is long enough to come out past the front as it
## is drawn, into the hall's south doorway; neither room is ever laid upside down.
func test_the_flap_leads_from_the_doorstep_to_the_hall() -> void:
	var step: PieceShape = PieceShape.of_room(_room(&"castle_doorstep"))
	var hall: PieceShape = PieceShape.of_room(_room(&"castle_hall"))
	var way: PieceShape = PieceShape.of_room(_room(&"castle_flap_way"))
	check(step.upright and hall.upright and _room(&"castle_flap_way").own_way, "upright, by a way of its own")
	check(step.way_on() >= 0 and step.socket_walkway[step.way_on()] == &"castle_flap_way", "the doorstep's one way on")
	check_equal(step.socket_facing[step.way_on()], RoomSocket.Facing.NORTH, "through the door")
	check_equal(hall.way_on(), -1, "the hall is left by any doorway")
	var south: int = hall.socket_facing.find(RoomSocket.Facing.SOUTH)
	check_equal(way.size.y, step.socket_at[step.way_on()].y + hall.size.y - hall.socket_at[south].y, "as long as the front is high and the hall's south wall deep")


func test_the_front_hall_is_lit_and_has_the_four_the_pair_need() -> void:
	var room: RoomBase = _room(&"castle_hall")
	check(not room.dark_hall and room.hosts(&"boss_first"), "no dark hall, the first boss's")
	var layout: Node = own(room.scene.instantiate())
	var men: Array[Vector2] = []
	for node: Node in layout.get_node(^"Props").get_children():
		var named: String = String((node.get("prop") as PropBase).id)
		if named.begins_with("castle_stick"):
			check_equal(node.get("starts") as StringName, &"lit", "%s is lit" % node.name)
		if named.begins_with("castle_man"):
			men.append((node as Node2D).position)
	check_equal(men.size(), 4, "four chess men for pillars")
	check_equal(_in_group(layout, EyesScript.EYES), 3, "his portrait, and somebody up two sleeves")


func _in_group(layout: Node, group: StringName) -> int:
	var found: int = 0
	for node: Node in layout.find_children("*", "", true, false):
		found += 1 if node.is_in_group(group) else 0
	return found


## A curve through its keys may leave the place two of them hold: the letter lies where it fell till it is gone.
func test_the_letter_that_came_down_lies_still() -> void:
	var letter := own((load("res://content/rooms/castle/decals/letter_comes.tscn") as PackedScene).instantiate()) as Node
	var player := letter.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var way: Animation = player.get_animation(player.get_animation_list()[0])
	var at: int = way.find_track(^"Letter:position", Animation.TYPE_VALUE)
	var rests := way.track_get_key_value(at, way.track_get_key_count(at) - 1) as Vector2
	for i in 45:
		var second: float = 10.0 + 0.2 * float(i)
		var lies := way.value_track_interpolate(at, second) as Vector2
		check(lies.distance_to(rests) < 0.5, "at %.1f s at %s, not %s" % [second, lies, rests])
