extends "res://tests/support/suite.gd"
## What stands where nobody has seen yet is hidden one by one (the owner, 2026-11-21, on #899: no
## cover over an unvisited room, no layer of void motes over it), on the real autoloads and the split
## test map (the nave the start room, the antechamber west, the ossuary court east;
## tests/support/biome_maps.gd), Feel's parts stepped by hand: nothing in an unvisited room is drawn
## (its bodies, what lies on its floor, its mist, its light spots), though since run loop RL10 the
## room itself is drawn dimmed (no black over its bridges' ends), and all of it is drawn again from
## its lift's first frame; a secret room and its hidden way stay the void until found.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const UnseenDarkScript := preload("res://gameplay/feel/unseen_dark.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")
const UnseenStandingScript := preload("res://gameplay/feel/unseen_standing.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const MistScript := preload("res://gameplay/feel/mist.gd")
const MoteRegionsScript := preload("res://gameplay/feel/mote_regions.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const DT: float = 1.0 / 60.0
const IMP: StringName = &"ember_imp"
const START: int = 0
const WEST: int = 1
const EAST: int = 2

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var registry: Node
var projectiles: Node
var feel: Node


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	registry = root.get_node("Registry")
	projectiles = root.get_node("Projectiles")
	feel = root.get_node("Feel")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


func _start(map: BiomeMap) -> void:
	input.add_virtual_device(0)
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.new())
	check(flow.start_biome(0, map, fights), "the biome starts")
	tick.run(DT)


func _grid() -> RoomGrid:
	return projectiles.call(&"grid") as RoomGrid


func _dark() -> UnseenDarkScript:
	return feel.call(&"unseen_dark") as UnseenDarkScript


## An imp standing in place `place`'s middle (the run's world; asleep there until a wizard comes).
func _imp_in(place: int) -> Actor:
	var data: EnemyBase = registry.call("get_resource", &"enemies", IMP) as EnemyBase
	var imp := data.scene.instantiate() as Actor
	imp.data = data
	Actor.set_local_place_of(imp, _grid().nearest_ground(_grid().place_rect(place).get_center(), 10.0))
	(flow.get("world") as Node2D).add_child(imp)
	return imp


## Feel's frame twice: the dark's mask laid (its rooms step), then what stands by it hidden (before
## the shadows, by the mask laid last frame).
func _step() -> void:
	feel.call(&"step", 0.0)
	feel.call(&"step", 0.0)


func test_an_unvisited_rooms_bodies_and_what_lies_there_are_hidden_until_its_reveal() -> void:
	var map: BiomeMap = BiomeMaps.split(registry)
	_start(map)
	var in_start: Actor = _imp_in(START)
	var in_west: Actor = _imp_in(WEST)
	var in_east: Actor = _imp_in(EAST)
	tick.run(DT)
	_step()
	var dark: UnseenDarkScript = _dark()
	var mask: UnseenMaskScript = dark.mask
	var standing: UnseenStandingScript = feel.call(&"unseen_standing") as UnseenStandingScript
	check(mask.hides(_grid().place_rect(WEST).get_center()) and mask.hides(_grid().place_rect(EAST).get_center()), "the unvisited rooms are hidden")
	check(not mask.hides(_grid().place_rect(START).get_center()), "the start room is not")
	check(in_start.visible, "a foe in the start room is drawn")
	check(not in_west.visible and not in_east.visible, "the foes in the unvisited rooms are not")
	check(standing.hides_body(in_west.id) and not standing.hides_body(in_start.id), "hidden by what stands unseen")
	# The antechamber's props (the world's team: its pillars) are part of its look: drawn, dimmed.
	var view: ActorsView = (feel.call(&"_actor_table") as Object).get(&"view") as ActorsView
	var ids := PackedInt32Array()
	var props: int = 0
	for at in view.open_ids(ids):
		var body := view.node_of(ids[at]) as Node2D
		if view.team_of(ids[at]) == ActorsScript.TEAM_WORLD and body != null and _grid().place_rect(WEST).has_point(body.global_position):
			props += 1
			check(body.visible and not standing.hides_body(ids[at]), "a prop in the dimmed antechamber is drawn")
	check(props > 0, "the antechamber has props (%d)" % props)
	# Every look that draws what lies on a floor leaves out what lies there.
	var looks: Array[CanvasItem] = (feel.get(&"_masked_looks") as Array[CanvasItem]).duplicate()
	for name_of: String in ["GroundItems", "SpecialRoomLooks", "RewardItems"]:
		looks.append(feel.get_node(name_of) as CanvasItem)
	check(looks.size() >= 8, "the looks of what lies on a floor (%d)" % looks.size())
	for look in looks:
		check(look.get(&"unseen") == mask, "%s is told the dark's mask" % look.name)
	# A dimmed room is drawn: no void's black over the bridges' ends reaching into it (RL10).
	check(dark.landing_rects().is_empty(), "no black over a dimmed room's floor: %s" % [dark.landing_rects()])
	check(UnseenDarkScript.LANDING_Z < 1 and UnseenDarkScript.LANDING_Z > RoomBase.FLOOR_Z, "over the floors, under the bodies and every look")
	# The antechamber entered: from its lift's first frame all of it is drawn again; the court not.
	var wizard := flow.get_wizard(0) as Actor
	Actor.set_place_of(wizard, _grid().nearest_ground(_grid().place_rect(WEST).get_center() + Vector2(24.0, 0.0), 10.0))
	tick.run(DT)
	dark.step(0.0, _grid())
	dark.advance()
	check(dark.lift_of(WEST) > 0 and not dark.is_dim(WEST), "a frame into its lift")
	_step()
	check(not mask.hides(_grid().place_rect(WEST).get_center()), "the antechamber is no longer hidden")
	check(in_west.visible, "its foe is drawn again, under the lifting dim")
	check(not in_east.visible, "the court's still is not")


## A player's wizard on a bridge's end inside an unvisited room's rectangle (still the bridge's
## place, the room not entered) was hidden there as the dark covered it (the owner, 2026-11-21, on
## #901); since RL10 the room is drawn dimmed, so the wizard walking over its lip is drawn (dimmed with
## it), while a foe standing there stays hidden.
func test_a_wizard_on_a_bridges_end_inside_a_dimmed_room_is_drawn() -> void:
	var map: BiomeMap = BiomeMaps.split(registry)
	_start(map)
	var bridge: int = map.rooms()
	var end_of: Rect2 = _grid().place_rect(WEST).intersection(_grid().place_rect(bridge))
	var wizard := flow.get_wizard(0) as Actor
	Actor.set_place_of(wizard, _grid().nearest_ground(end_of.get_center(), 4.0))
	var imp: Actor = _imp_in(WEST)
	tick.run(DT)
	_step()
	check(_dark().mask.hides(wizard.global_position) and not _dark().mask.hides_void(wizard.global_position), "its feet are in the dimmed room's rectangle, not the void")
	check(_dark().is_dim(WEST), "the room not entered")
	check(wizard.visible, "the wizard is drawn there")
	check(not imp.visible, "a foe in the dimmed room is not")


func test_items_coins_and_light_spots_in_an_unvisited_room_are_left_out() -> void:
	var map: BiomeMap = BiomeMaps.split(registry)
	_start(map)
	_step()
	var mask: UnseenMaskScript = _dark().mask
	var west: Vector2 = _grid().nearest_ground(_grid().place_rect(WEST).get_center(), 6.0)
	var home: Vector2 = _grid().nearest_ground(_grid().place_rect(START).get_center(), 6.0)
	check(mask.hides(west) and not mask.hides(home), "the antechamber hidden, the start room not")
	# A light spot there gives no light (no glow over the void).
	var spectacle: Node = feel.call(&"spectacle")
	var was_lit: bool = spectacle.get(&"light") != null
	if not was_lit:
		events.emit_signal(&"spell_light_changed", true)
	var light: SpellLightScript = spectacle.get(&"light") as SpellLightScript
	check(light != null, "the spell light is on")
	if light == null:
		return
	var spot := Marker2D.new()
	spot.position = west
	spot.add_to_group(LightSpot.GROUP)
	root.add_child(own(spot))
	light.hide_unseen(null)
	light.draw_spots()
	var all: int = light.spot_count()
	var hidden: int = 0
	for node: Node in root.get_tree().get_nodes_in_group(LightSpot.GROUP):
		if node is Node2D and node.is_inside_tree() and not node.is_queued_for_deletion() and mask.hides((node as Node2D).global_position):
			hidden += 1
	check(hidden >= 1, "a spot in the antechamber")
	light.hide_unseen(mask)
	light.draw_spots()
	check_equal(light.spot_count(), all - hidden, "the spots in the unvisited rooms give no light")
	_step()
	check(light.unseen == mask, "Feel hands the light the mask each frame")
	if not was_lit:
		events.emit_signal(&"spell_light_changed", false)


func test_an_unvisited_rooms_mist_is_hidden_until_its_reveal() -> void:
	var standing := UnseenStandingScript.new()
	var mask := UnseenMaskScript.new()
	var room := Rect2(Vector2(640.0, 0.0), Vector2(320.0, 256.0))
	var mist := MistScript.new(RoomBase.FLOOR_Z + 1)
	add_child_of_root(mist)
	var data := RoomMist.new()
	# Laid wider than its room (a room laid before its size is known): judged by its room's corner.
	var o: Vector2 = room.position
	var sea: Array[Rect2] = [Rect2(o, Vector2(640.0, 32.0)), Rect2(o + Vector2(0.0, 328.0), Vector2(640.0, 32.0)), Rect2(o, Vector2(32.0, 360.0)), Rect2(o + Vector2(608.0, 0.0), Vector2(32.0, 360.0))]
	mist.lay(Vector2(640.0, 360.0), [] as Array[Rect2], sea, o)
	mist.use(data)
	check(mist.visible, "a room's mist is drawn")
	var covers: Array[Rect2] = [room]
	mask.lay(covers)
	standing.step(mask, null, null, [mist] as Array[MistScript])
	check(not mist.visible, "not while its room is unseen")
	covers[0] = Rect2()
	mask.lay(covers)
	standing.step(mask, null, null, [mist] as Array[MistScript])
	check(mist.visible, "drawn again from its reveal")


func add_child_of_root(node: Node) -> void:
	root.add_child(own(node))


## The owner's secret ways (2026-11-20): a wall-to-wall secret room's seam is hidden (its rectangle in
## the mask, its layout not drawn, what stands on it not drawn) until found.
func test_a_secret_rooms_hidden_way_stays_hidden() -> void:
	var map: BiomeMap = BiomeMaps.wall_secret(registry)
	_start(map)
	_step()
	var dark: UnseenDarkScript = _dark()
	var seam: int = map.rooms()
	check_equal(dark.build_of(seam), UnseenDarkScript.HIDDEN, "the seam is hidden")
	var cover: Rect2 = dark.covered_of(seam)
	check(cover.has_area(), "what it hides")
	check(dark.mask.rects.has(cover), "in the mask: nothing on it is drawn")
	check(not dark.landing_rects().has(cover), "no black over it: its layout is not drawn (the owner, 2026-12-08)")
	check(dark.mask.hides(_grid().place_rect(1).get_center()), "the secret room hidden")
	check(dark.covers_whole(1) and dark.mask.hides_void(_grid().place_rect(1).get_center()), "the void itself, not dimmed")
	check(not dark.mask.hides(_grid().place_rect(0).get_center()), "the nave not")
	var imp: Actor = _imp_in(1)
	tick.run(DT)
	_step()
	check(not imp.visible, "a body in the secret room is not drawn")
	# The way's own drawing is off, its layout too: its rim's motes never show over the void (the
	# review's: a hidden bridge's pit dust gave it away).
	var rooms: Object = feel.call(&"unseen_rooms")
	var pool: Object = feel.call(&"spectacle").get(&"pool")
	pool.call(&"use_places", _grid())
	feel.call(&"step", 0.0)
	var regions: MoteRegionsScript = pool.get(&"regions") as MoteRegionsScript
	check(bool(rooms.call(&"is_hidden", seam)), "the way's drawing is switched off")
	check(bool(rooms.call(&"is_hidden", 1)), "and the secret room's")
	check(regions != null and regions.places > seam, "the motes are drawn by place")
	if regions != null and regions.places > seam:
		check(not regions.region_shown(seam + 1), "its motes are not drawn")
		check(regions.region_shown(1), "the nave's are")


## The mask: a point in a hidden rectangle; written in place, empty ones left out.
func test_the_mask_hides_points_in_its_rectangles() -> void:
	var mask := UnseenMaskScript.new()
	check(mask.is_empty() and not mask.hides(Vector2.ZERO), "nothing hidden at first")
	var covers: Array[Rect2] = [Rect2(), Rect2(Vector2(10.0, 10.0), Vector2(20.0, 20.0)), Rect2()]
	mask.lay(covers)
	check_equal(mask.rects.size(), 1, "the empty ones left out")
	check(mask.hides(Vector2(15.0, 15.0)) and not mask.hides(Vector2(5.0, 5.0)), "a point inside is hidden, one outside not")
	var changes: int = mask.changes
	covers[1] = Rect2()
	mask.lay(covers)
	check(mask.is_empty() and mask.changes == changes + 1, "laid again: none hidden, counted")
	# The void apart: hidden, and where no wizard is drawn either.
	var voids: Array[Rect2] = [Rect2(Vector2(40.0, 40.0), Vector2(8.0, 8.0))]
	covers[1] = Rect2(Vector2(10.0, 10.0), Vector2(20.0, 20.0))
	covers[2] = voids[0]
	mask.lay(covers, voids)
	check(mask.hides(Vector2(15.0, 15.0)) and not mask.hides_void(Vector2(15.0, 15.0)), "a dimmed room's point: hidden, not the void")
	check(mask.hides(Vector2(44.0, 44.0)) and mask.hides_void(Vector2(44.0, 44.0)), "the void's point: both")


## Regression (the owner, 2026-12-08: "The bridge to a secret room should not be visible when the
## secret has not been found. Right now it is very clear where there are secret rooms"): the hidden
## way's floor reached past the lip of the room it leaves, short of the dark's black (LANDING out of
## the socket), and that black bit into the lip round it, so the doorway showed as a squared notch a
## free socket has not. Until found, by a bridge or wall to wall, nothing of the way is drawn (its
## layout off), and no black lies on the room it leaves: the doorway is drawn as a free socket is,
## the room's lip whole (the rock's faint cracks the secret's one hint). Found, the layout fades in a
## step a frame as the nearest band opens (Smooth), and is whole once built.
func test_an_unfound_secrets_way_draws_nothing_a_free_socket_does_not() -> void:
	var bridge_map: BiomeMap = BiomeMaps.split(registry)
	bridge_map.room_kinds[WEST] = &"secret"
	var ways: Array[BiomeMap] = [bridge_map, BiomeMaps.wall_secret(registry)]
	var secrets: Array[int] = [WEST, 1]
	for i in ways.size():
		var map: BiomeMap = ways[i]
		var secret: int = secrets[i]
		var label: String = ["by a bridge", "wall to wall"][i]
		_start(map)
		_step()
		var dark: UnseenDarkScript = _dark()
		var rooms: Object = feel.call(&"unseen_rooms")
		var way: int = -1
		for bridge in map.bridges():
			if map.end_room(bridge, 0) == secret or map.end_room(bridge, 1) == secret:
				way = map.rooms() + bridge
		check(way >= 0, "%s: a way to the secret room" % label)
		check_equal(dark.build_of(way), UnseenDarkScript.HIDDEN, "%s: hidden" % label)
		check_equal(float(rooms.call(&"drawn_of", way)), 0.0, "%s: nothing of its layout drawn, its floor in the doorway neither" % label)
		var nave: Rect2 = _grid().place_rect(START)
		for rect: Rect2 in dark.landing_rects():
			check(not rect.intersects(nave), "%s: no black bites the nave's lip round the doorway: %s" % [label, rect])
		check_equal(float(rooms.call(&"drawn_of", START)), 1.0, "%s: the nave drawn whole" % label)
		var hidden := Snapshot.take(tick.state_areas(), root)
		# Found: the layout fades in as the dark's nearest band opens, never in one jump.
		flow.locks.open(secret, _grid())
		dark.step(0.0, _grid())
		var fades: Array[float] = []
		var last: float = 0.0
		while dark.is_moving() and fades.size() < 200:
			dark.advance()
			feel.call(&"step", 0.0)
			var drawn: float = float(rooms.call(&"drawn_of", way))
			check(drawn >= last, "%s: it only ever fades in" % label)
			last = drawn
			if fades.size() < UnseenDarkScript.BLOCK_SIDES.size():
				fades.append(drawn)
		check_equal(fades, [0.25, 0.5, 0.75, 1.0, 1.0] as Array[float], "%s: found, its layout fades in a step a frame (Smooth)" % label)
		check_equal(float(rooms.call(&"drawn_of", way)), 1.0, "%s: whole once built" % label)
		# A restore draws it as it stands: off again before it was found, whole after.
		var found := Snapshot.take(tick.state_areas(), root)
		check(hidden.restore(tick.state_areas(), root).is_empty(), "%s: restored to before it was found" % label)
		_step()
		check_equal(float(rooms.call(&"drawn_of", way)), 0.0, "%s: restored hidden, nothing of it drawn" % label)
		check(found.restore(tick.state_areas(), root).is_empty(), "%s: restored to after" % label)
		_step()
		check_equal(float(rooms.call(&"drawn_of", way)), 1.0, "%s: restored found, whole at once" % label)
		flow.stop_run()
		tick.begin_run()


## Regression (the owner, 2026-12-08): a secret room reached by a rune has no way to it, so the dark
## knew it as a secret room only by a bridge's end and drew it dimmed across the dark, plain to see.
## However it is reached, a secret room not found is the void, nothing of it drawn; found, it opens
## from the void in stages as any.
func test_a_secret_room_reached_by_a_rune_is_the_void_until_found() -> void:
	var map: BiomeMap = BiomeMaps.rune_secret(registry)
	_start(map)
	_step()
	var dark: UnseenDarkScript = _dark()
	var room: Rect2 = _grid().place_rect(1)
	check(dark.covers_whole(1), "covered whole: the void, not dimmed")
	check(dark.void_covers().has(room), "the void's motes drift over it")
	check(dark.mask.hides_void(room.get_center()), "nothing standing there drawn")
	check(bool(feel.call(&"unseen_rooms").call(&"is_hidden", 1)), "its layout not drawn")
	flow.locks.open(1, _grid())
	dark.step(0.0, _grid())
	var stages: Array[int] = []
	while dark.is_moving() and stages.size() < 200:
		dark.advance()
		stages.append(dark.stage_of(1))
	check_equal(stages.slice(0, 4), [3, 2, 1, 0] as Array[int], "found: it opens from the void a stage a frame (Smooth)")
	check(not dark.covers_whole(1) and dark.is_dim(1), "then dimmed, as any room not entered")


## The dark that looks at no place once every far place is settled (the performance pass of 2026-12-14,
## `UnseenDark._quiet_turns`) wakes when the rooms are told (`RoomHearing.told`): Feel's dark beside a
## twin that looks every frame (`asks_every_frame`, its rooms and near places Feel's), both settled over
## a secret room still the void, then the secret found (a rooms opened told), stand stage for stage as
## it opens from the void, frame after frame.
func test_the_settled_dark_wakes_when_the_rooms_are_told() -> void:
	var map: BiomeMap = BiomeMaps.rune_secret(registry)
	_start(map)
	_step()
	var dark: UnseenDarkScript = _dark()
	var twin := own(UnseenDarkScript.new()) as UnseenDarkScript
	root.add_child(twin)
	twin.pieces = dark.pieces
	twin.near_places = dark.near_places
	twin.asks_every_frame = true
	twin.bind(events)
	twin._on_rooms_seen(dark.get(&"_seen"), false)
	var grid: RoomGrid = _grid()
	var seen := preload("res://gameplay/feel/view_boxes.gd").new()
	seen.set_one(grid.place_rect(0))
	var quiet_before_found: bool = false
	var differing: int = 0
	for frame in 120:
		if frame == 40:
			quiet_before_found = dark.get(&"_quiet_turns") == (1 << dark.near_places.EVERY) - 1
			flow.locks.open(1, grid)
			ViewLater.run()
		dark.near_places.gather(grid, seen)
		var stood: Array = []
		for side: UnseenDarkScript in [dark, twin]:
			side.step(1.0 / 12.0, grid)
			stood.append([side.stage_of(1), side.covers_whole(1), side.is_dim(1), side.build_of(1)])
		if stood[0] != stood[1]:
			check(false, "frame %d: settled %s, every frame %s" % [frame, stood[0], stood[1]])
			return
		if frame > 40 and stood[0][0] != 3:
			differing += 1
	check(quiet_before_found, "the dark was settled, looking at no place, before the secret was found")
	check(differing > 0 and not dark.covers_whole(1), "found: it opened from the void (%d frames moving)" % differing)
	twin.queue_free()
