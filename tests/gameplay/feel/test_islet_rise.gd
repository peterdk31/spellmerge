extends "res://tests/support/suite.gd"
## The hub's islets drawn (meta progression MP7, gameplay/feel/islet_rise.gd) and the field's reach per
## islet (gameplay/feel/hub_field.gd): an islet climbs out of the void by whole art pixels, eased, never
## jumping back down, fading in from the dark (Smooth); its bridge's glyphs light a tick each after the
## climb, the last one the tick before it is up; ring 3's front runs on to the farthest floor of every
## islet up (within its staff's reach since MP8); and in the real hub an islet up is drawn at its place, whole, its
## 2x art and its field put on.
# unit-test-heavy

const IsletRiseScript := preload("res://gameplay/feel/islet_rise.gd")
const HubFieldScript := preload("res://gameplay/feel/hub_field.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const HUB: RoomBase = preload("res://content/rooms/hub/hub.tres")
const WRIGHT: IsletBase = preload("res://content/islets/wright/wright_islet.tres")
const DT: float = 1.0 / 60.0


func test_an_islet_climbs_by_whole_art_pixels_eased_and_never_back() -> void:
	check_equal(IsletRiseScript.rise_offset(0), Vector2(0.0, IsletRiseScript.DEPTH), "it starts DEPTH under its place")
	check_equal(IsletRiseScript.rise_offset(IsletBase.RISE_TICKS), Vector2.ZERO, "it ends at its place")
	var last: float = INF
	var biggest: float = 0.0
	for ticks in IsletBase.RISE_TICKS + 1:
		var y: float = IsletRiseScript.rise_offset(ticks).y
		check(is_equal_approx(fposmod(y, IsletRiseScript.ART_PIXEL), 0.0), "tick %d: a whole art pixel (%s)" % [ticks, y])
		check(y <= last, "tick %d: never back down" % ticks)
		if last < INF:
			biggest = maxf(biggest, last - y)
		last = y
	check(biggest <= 3.0, "no jump: at most %.1f px a tick" % biggest)
	check(IsletRiseScript.rise_offset(IsletBase.RISE_TICKS / 2).y < IsletRiseScript.DEPTH * 0.25, "eased: fast first, slow last")


func test_an_islet_fades_in_from_the_dark() -> void:
	var last: float = -1.0
	for ticks in IsletBase.RISE_TICKS + 1:
		var tint: Color = IsletRiseScript.rise_tint(ticks)
		check(tint.a >= last, "tick %d: never fading back" % ticks)
		last = tint.a
	check_equal(IsletRiseScript.rise_tint(0).a, 0.0, "out of the dark at first")
	check_equal(IsletRiseScript.rise_tint(IsletBase.RISE_TICKS), Color.WHITE, "itself at its place")


func test_the_bridge_lights_a_glyph_a_tick_after_the_climb() -> void:
	var count: int = CoastSocket.glyphs(WRIGHT.bridge)
	check(count >= 4, "a bridge has glyphs (%d)" % count)
	check_equal(IsletRiseScript.glyphs_lit(IsletBase.RISE_TICKS, count), 0, "none during the climb")
	for i in count:
		check_equal(IsletRiseScript.glyphs_lit(IsletBase.RISE_TICKS + i + 1, count), i + 1, "glyph %d lit at its tick" % i)
	check_equal(WRIGHT.lit_at(), IsletBase.RISE_TICKS + count, "up the tick its last glyph is lit")
	for i in count - 1:
		check_equal(CoastSocket.glyph_at(Vector2.ZERO, RoomSocket.Facing.WEST, i + 1).distance_to(CoastSocket.glyph_at(Vector2.ZERO, RoomSocket.Facing.WEST, i)), CoastSocket.GLYPH, "glyphs a glyph apart")


## The reach per islet: ring 3's front runs to the farthest floor of every islet up, which since MP8 is
## within its staff's reach (the Runekeeper's Fasters and Bigger: its gameplay pulse reaches every islet).
func test_ring_3_reaches_the_farthest_islet_floor_up() -> void:
	var field: HubFieldScript = own(HubFieldScript.new()) as HubFieldScript
	root.add_child(field)
	var keeper: Vector2 = Vector2.INF
	var places: RoomPlaces = HUB.places()
	for i in places.of_kind(PropBase):
		if (places.placed[i] as PropBase).id == &"runekeeper":
			keeper = places.placed_at[i]
	field.rings.centre = keeper + HubFieldScript.HAND
	check_equal(field.islet_reach(), HubFieldScript.REACH[2], "no islet: the staff's reach")
	var probe := HubIslets.new()
	probe.read(places, root.get_node("Registry"))
	var farthest: float = 0.0
	for data: IsletBase in probe.islets():
		var origin: Vector2 = probe.origin_of(data)
		for rect: Rect2 in data.floor_rects():
			for corner: Vector2 in [rect.position, rect.end, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y)]:
				farthest = maxf(farthest, field.rings.centre.distance_to(corner + origin))
		field.call(&"_on_islet_shown", data.id, IsletBase.Stage.UP, 0, probe.socket_at(data), probe.facing_of(data), probe.bridge_of(data), probe.floor_of(data))
	# Since MP8 the staff's ring itself reaches every islet (its gameplay pulse wakes the props on them).
	check(farthest < HubFieldScript.REACH[2], "every islet floor within the staff's reach (%.0f < %.0f)" % [farthest, HubFieldScript.REACH[2]])
	check(field.islet_reach() >= farthest, "ring 3 reaches the farthest islet floor (%.0f >= %.0f)" % [field.islet_reach(), farthest])
	field.call(&"_on_islet_shown", WRIGHT.id, IsletBase.Stage.HIDDEN, 0, Vector2.ZERO, 0, Rect2(), Rect2())
	check(not field.call(&"islet_sprites").has(WRIGHT.id), "no field for an islet never found")


func test_an_islet_up_is_drawn_whole_at_its_place_in_the_hub() -> void:
	var flow := root.get_node("Flow") as FlowScript
	var input: Node = root.get_node("PlayerInput")
	var frames: Node = root.get_node("Frames")
	var tick := root.get_node("Tick") as TickScript
	var feel: Node = root.get_node("Feel")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	var meta := RunMeta.new()
	meta.add(RunMeta.ISLETS, WRIGHT.id)
	frames.call(&"hold_meta", meta)
	input.add_virtual_device(0)
	EventBus.of(root).emit_signal("hub_requested", 0)
	tick.run(DT)
	var rise: IsletRiseScript = feel.call(&"islet_rise") as IsletRiseScript
	rise.call(&"_process", DT)
	check_equal(rise.shown().get(WRIGHT.id, []), [IsletBase.Stage.UP, 0], "told up")
	var ground: Node2D = null
	for node: Node in root.get_tree().get_nodes_in_group(IsletBase.LOOK_GROUP):
		if node.get_meta(IsletBase.ID_META, &"") == WRIGHT.id:
			ground = node as Node2D
	check(ground != null, "its ground laid")
	if ground != null:
		check_equal(ground.position, Vector2.ZERO, "at its place")
		check_equal(ground.modulate, Color.WHITE, "whole")
		var detail := ground.get_node_or_null(^"Detail") as Sprite2D
		check(detail != null and detail.texture != null, "its 2x floor put on")
	var field: HubFieldScript = (feel.call(&"hub_dark") as Node).call(&"field") as HubFieldScript
	check(field.islet_sprites().has(WRIGHT.id), "its field joined the hub's")
	flow.stop_run()
	rise.call(&"_process", DT)
	check(rise.shown().is_empty(), "the hub left: no islet drawn (regression: a left hub's bridge drawn over the run)")
	check(field.islet_sprites().is_empty(), "the hub left: no islet field")
	# A new landing lays a new ground: dressed again, its field joined again (regression).
	EventBus.of(root).emit_signal("hub_requested", 0)
	tick.run(DT)
	rise.call(&"_process", DT)
	var again: Node2D = null
	for node: Node in root.get_tree().get_nodes_in_group(IsletBase.LOOK_GROUP):
		if node.get_meta(IsletBase.ID_META, &"") == WRIGHT.id and node.is_inside_tree():
			again = node as Node2D
	check(again != null and (again.get_node(^"Detail") as Sprite2D).texture != null, "the new landing's ground dressed")
	check(field.islet_sprites().has(WRIGHT.id), "its field joined again")
	flow.stop_run()
	flow.world_parent = null
	frames.call(&"hold_meta", null)
	input.leave(0)
	await commands_applied()
