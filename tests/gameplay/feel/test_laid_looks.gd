extends "res://tests/support/suite.gd"
## The laid pieces' slow looks drawn nearest the picture first (gameplay/feel/laid_looks.gd, open world
## OW10 "No hitch"): a job whose piece the picture (grown by its margin) reaches is done before the
## frame is shown, the others nearest first, at least one a frame; with no picture all at once; a new
## world drops the last one's. And the ground a piece is drawn with that way is the ground drawn as it
## is laid, pixel for pixel, in every mirroring, and so is a drawing kept and put on again
## (ground_layout.gd, `_drawn`: "laying a template again draws nothing").
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")
const LayoutScript := preload("res://gameplay/feel/ground/ground_layout.gd")
const ShapeScript := preload("res://gameplay/feel/ground/ground_shape.gd")
const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const ROOMS: StringName = &"rooms"
## A picture of the shipped size in world pixels, at the world's origin.
const PICTURE := Rect2(0.0, 0.0, 640.0, 360.0)
## Rooms whose ground is compared (a few of the crypt's: a fight, the start, a walkway).
const COMPARED: Array[StringName] = [&"arena_04", &"crypt_start", &"crypt_bridge_64"]
const MIRRORINGS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]


func _registry() -> RegistryScript:
	return root.get_node("/root/Registry") as RegistryScript


func _looks() -> LaidLooksScript:
	return own(LaidLooksScript.new()) as LaidLooksScript


func test_what_the_picture_reaches_is_done_before_the_frame_and_the_rest_nearest_first() -> void:
	var looks: LaidLooksScript = _looks()
	var order: Array[String] = []
	looks.want(Rect2(5000.0, 0.0, 600.0, 400.0), func() -> void: order.append("far"))
	looks.want(Rect2(100.0, 100.0, 600.0, 400.0), func() -> void: order.append("in view"))
	looks.want(Rect2(900.0, 0.0, 300.0, 300.0), func() -> void: order.append("near the edge"))
	looks.want(Rect2(2000.0, 0.0, 600.0, 400.0), func() -> void: order.append("nearer"))
	check(order.is_empty(), "nothing is done as it is handed over")
	check_equal(looks.waiting(), 4, "all four wait")
	looks.step(PICTURE)
	check(order.has("in view"), "a piece in the picture is done in the frame")
	check(order.has("near the edge"), "so is one within the margin past its edge (half a picture)")
	check(not order.has("far") or order.find("nearer") < order.find("far"), "the far ones nearest first")
	check(order.find("in view") < order.find("nearer") or not order.has("nearer"), "the ones the picture reaches before the others")
	var steps: int = 0
	while looks.waiting() > 0 and steps < 8:
		looks.step(PICTURE)
		steps += 1
	check_equal(order, ["in view", "near the edge", "nearer", "far"] as Array[String], "every job done, the picture's first and then nearest first")
	check_equal(looks.step(PICTURE), 0, "nothing more to do")


## Behind the loading screen (`paced`) nothing of the picture is seen: its looks too keep to the frame's budget
## and wait for their workers, so no frame stands still (a run's first was 400 ms on the web, 2026-12-27).
func test_paced_the_pictures_looks_keep_to_the_budget_too() -> void:
	var looks: LaidLooksScript = _looks()
	var done: Array[int] = [0]
	var ready: Array[bool] = [false]
	looks.want(Rect2(50.0, 0.0, 100.0, 100.0), func() -> void: done[0] += 100, func() -> bool: return ready[0])
	for k in 3:
		looks.want(Rect2(100.0 * k, 0.0, 100.0, 100.0), func() -> void:
			done[0] += 1
			OS.delay_usec(looks.budget_usec + 500))
	looks.paced = true
	for frame in 3:
		looks.step(PICTURE)
		check_equal(done[0], frame + 1, "one a frame, each longer than the budget")
	looks.step(PICTURE)
	check_equal(done[0], 3, "the one not ready waits for its worker")
	ready[0] = true
	looks.step(PICTURE)
	check_equal(done[0], 103, "and is done once it is")
	ready[0] = false
	looks.want(Rect2(50.0, 0.0, 100.0, 100.0), func() -> void: done[0] += 100, func() -> bool: return ready[0])
	looks.paced = false
	looks.step(PICTURE)
	check_equal(done[0], 203, "seen: done before the frame is drawn, ready or not")


func test_a_job_a_job_hands_over_waits_for_the_next_frame() -> void:
	# A piece's floor drawn in one frame and baked in the next (ground_layout.gd; the room-load hitches
	# of 2026-12-14): a job handed over during a step, even for a piece in the picture, is done at the
	# next step, never in the same one; `finish` does it at once.
	var looks: LaidLooksScript = _looks()
	var order: Array[String] = []
	var box := Rect2(100.0, 100.0, 200.0, 200.0)
	looks.want(box, func() -> void:
		order.append("drawn")
		looks.want(box, func() -> void: order.append("baked")))
	looks.step(PICTURE)
	check_equal(order, ["drawn"] as Array[String], "the first job alone in its frame")
	check_equal(looks.waiting(), 1, "the one it handed over waits")
	looks.step(PICTURE)
	check_equal(order, ["drawn", "baked"] as Array[String], "and is done the next frame")
	looks.want(box, func() -> void:
		order.append("drawn again")
		looks.want(box, func() -> void: order.append("baked again")))
	check_equal(looks.finish(), 2, "finish does both")
	check_equal(order.slice(2), ["drawn again", "baked again"] as Array[String], "in order")


func test_a_far_job_waits_but_at_least_one_is_done_a_frame() -> void:
	var looks: LaidLooksScript = _looks()
	var done: Array[int] = [0]
	for k in 3:
		looks.want(Rect2(4000.0 + 1000.0 * k, 0.0, 100.0, 100.0), func() -> void:
			done[0] += 1
			# Each costs more than a frame's budget, so one is done a frame.
			var until: int = Time.get_ticks_usec() + LaidLooksScript.BUDGET_USEC + 1000
			while Time.get_ticks_usec() < until:
				pass)
	check_equal(looks.step(PICTURE), 1, "one far job a frame when it takes the budget")
	check_equal(looks.step(PICTURE), 1, "and the next frame the next")
	check_equal(done[0], 2, "two done in two frames")


func test_with_no_picture_everything_is_done_at_once() -> void:
	var looks: LaidLooksScript = _looks()
	var done: Array[int] = [0]
	for k in 3:
		looks.want(Rect2(4000.0 * k, 0.0, 100.0, 100.0), func() -> void: done[0] += 1)
	check_equal(looks.step(Rect2()), 3, "no camera yet: nothing can be told apart, so all are done")
	check_equal(done[0], 3, "every job ran")


func test_not_deferred_does_it_at_once() -> void:
	var looks: LaidLooksScript = _looks()
	looks.deferred = false
	var done: Array[int] = [0]
	looks.want(Rect2(9000.0, 0.0, 10.0, 10.0), func() -> void: done[0] += 1)
	check_equal(done[0], 1, "done as it is handed over")
	check_equal(looks.waiting(), 0, "nothing waits")


func test_a_new_world_drops_the_last_ones_jobs() -> void:
	var events: EventsScript = own(EventsScript.new()) as EventsScript
	var looks: LaidLooksScript = _looks()
	looks.events = events
	looks._ready()
	var done: Array[int] = [0]
	looks.want(Rect2(9000.0, 0.0, 10.0, 10.0), func() -> void: done[0] += 1)
	events.room_built.emit(&"crypt_start", 3, null)
	check_equal(looks.waiting(), 1, "a later piece laid keeps what waits")
	events.room_built.emit(&"crypt_start", EventsScript.FIRST_ROOM, null)
	check_equal(looks.waiting(), 0, "a new world's first piece drops it")
	looks.finish()
	check_equal(done[0], 0, "never done")
	ViewLater.unhear(events.room_built, looks._on_room_built)


func test_its_laying_reach_is_flows() -> void:
	check_equal(LaidLooksScript.LAY_REACH, PieceLaying.LAY_DISTANCE.x, "the look-ahead starts from Flow's laying distance")
	check(LaidLooksScript.AHEAD > 0.0 and LaidLooksScript.AHEAD_LEAVE > 0.0, "and looks farther, with room to leave")


## The pieces that come near on one frame are prepared nearest first (a world's start names them all).
func test_pieces_coming_near_together_are_prepared_nearest_first() -> void:
	var looks: LaidLooksScript = _looks()
	var order: Array[int] = []
	for number: int in [3, 1, 2, 4]:
		looks.ahead(number, Rect2(float(number) * 500.0, 0.0, 100.0, 100.0), func() -> void: order.append(number))
	looks.ahead(9, Rect2(-300.0, 0.0, 100.0, 100.0), func() -> void: order.append(9))
	check_equal(looks.look_ahead(PackedVector2Array([Vector2(1000.0, 50.0)]), 1), 5, "every piece in reach")
	check_equal(order, [2, 1, 3, 4, 9] as Array[int], "nearest first")


## A piece's distance squared from the nearest wizard as the look-ahead last read them (what a part
## ranks its work by: `GroundLayout._rank_of`), INF before any and after a new world.
func test_a_box_is_told_its_distance_from_the_wizards_last_read() -> void:
	var looks: LaidLooksScript = _looks()
	var box := Rect2(500.0, 0.0, 100.0, 100.0)
	check_equal(looks.distance_squared(box), INF, "no wizards read yet")
	looks.look_ahead(PackedVector2Array([Vector2(300.0, 50.0), Vector2(450.0, 50.0), Vector2(510.0, 50.0)]), 2)
	check_equal(looks.distance_squared(box), 2500.0, "the nearest of the first `count` places")
	looks.drop_all()
	check_equal(looks.distance_squared(box), INF, "a new world: none")


func test_a_piece_coming_near_a_wizard_is_prepared_once_until_it_goes_away() -> void:
	var looks: LaidLooksScript = _looks()
	var prepared: Array[int] = [0, 0]
	var box := Rect2(0.0, 0.0, 400.0, 300.0)
	looks.ahead(7, box, func() -> void: prepared[0] += 1)
	looks.ahead(7, Rect2(9000.0, 0.0, 1.0, 1.0), func() -> void: prepared[1] += 1)
	check_equal(looks.ahead_count(), 1, "a piece named again keeps its first naming")
	var points := PackedVector2Array([Vector2(box.end.x + LaidLooksScript.AHEAD_REACH + 64.0, 0.0), Vector2.ZERO])
	check_equal(looks.look_ahead(points, 1), 0, "out of reach: nothing")
	points[0] = Vector2(box.end.x + LaidLooksScript.AHEAD_REACH - 1.0, 0.0)
	check(points[0].x > box.end.x + LaidLooksScript.LAY_REACH, "a place the laying does not reach yet")
	check_equal(looks.look_ahead(points, 1), 1, "within the look-ahead's reach: prepared")
	check_equal(looks.look_ahead(points, 1), 0, "once")
	points[0] = Vector2(box.end.x + LaidLooksScript.AHEAD_REACH + LaidLooksScript.AHEAD_LEAVE * 0.5, 0.0)
	looks.look_ahead(points, 1)
	points[0] = Vector2(box.end.x + 10.0, 0.0)
	check_equal(looks.look_ahead(points, 1), 0, "not again before it has gone away")
	points[0] = Vector2(box.end.x + LaidLooksScript.AHEAD_REACH + LaidLooksScript.AHEAD_LEAVE + 64.0, 0.0)
	looks.look_ahead(points, 1)
	points[0] = Vector2(box.end.x + 10.0, 0.0)
	check_equal(looks.look_ahead(points, 1), 1, "gone away and back: prepared again")
	points[0] = Vector2(99999.0, 0.0)
	points[1] = Vector2(box.position.x, box.position.y)
	looks.look_ahead(points, 1)
	looks.look_ahead(points, 1)
	check_equal(prepared, [2, 0] as Array[int], "only the first `count` places are read; the second naming never runs")
	check_equal(looks.prepared, 2, "counted")
	looks.want(Rect2(5000.0, 0.0, 1.0, 1.0), func() -> void: prepared[1] += 10, func() -> bool: return true)
	looks.drop_all()
	check_equal(looks.ahead_count(), 0, "a new world drops the pieces looked at ahead")
	check_equal(looks.waiting(), 0, "and the jobs with their readiness")
	looks.want(Rect2(5000.0, 0.0, 1.0, 1.0), func() -> void: prepared[1] += 1)
	check_equal(looks.step(PICTURE), 1, "a job handed over after is done as before")
	check_equal(prepared[1], 1, "the dropped one never ran")


## Wizards standing, or going less than AHEAD_STEP, have nothing looked over again; a piece named, a wizard come or a new
## world has it done at once, and where they are is always the last place told (`distance_squared`).
func test_the_pieces_ahead_are_looked_over_again_only_as_a_wizard_goes() -> void:
	var looks: LaidLooksScript = _looks()
	var prepared: Array[int] = [0]
	var prepare: Callable = func() -> void: prepared[0] += 1
	var reach: float = LaidLooksScript.AHEAD_REACH
	looks.ahead(0, Rect2(reach + 10.0, 0.0, 100.0, 100.0), prepare)
	var points := PackedVector2Array([Vector2.ZERO, Vector2(reach, 0.0)])
	check_equal(looks.look_ahead(points, 1), 0, "just out of reach")
	points[0].x = LaidLooksScript.AHEAD_STEP - 1.0
	check_equal(looks.look_ahead(points, 1), 0, "a few steps: not looked over")
	check_equal(looks.distance_squared(Rect2(0.0, 0.0, 1.0, 1.0)), pow(points[0].x - 1.0, 2.0), "but its place is known")
	points[0].x = LaidLooksScript.AHEAD_STEP + 1.0
	check_equal(looks.look_ahead(points, 1), 1, "a step on: prepared")
	looks.ahead(1, Rect2(0.0, 200.0, 10.0, 10.0), prepare)
	check_equal(looks.look_ahead(points, 1), 1, "a piece named is looked at though nobody moved")
	looks.ahead(2, Rect2(reach * 1.9, 0.0, 10.0, 10.0), prepare)
	check_equal(looks.look_ahead(points, 1), 0, "one out of the first wizard's reach is not prepared")
	check_equal(looks.look_ahead(points, 2), 1, "a second wizard come near it: prepared")
	looks.drop_all()
	for number in 3:
		looks.ahead(number, Rect2(0.0, 0.0, 10.0, 10.0), prepare)
	check_equal(looks.look_ahead(points, 2), 3, "a new world of as many pieces is looked over from where they stand")


func test_a_job_not_ready_waits_unless_the_picture_reaches_it() -> void:
	var looks: LaidLooksScript = _looks()
	var order: Array[String] = []
	var ready: Array[bool] = [false]
	looks.want(Rect2(4000.0, 0.0, 100.0, 100.0), func() -> void: order.append("far, not ready"), func() -> bool: return ready[0])
	looks.want(Rect2(100.0, 100.0, 100.0, 100.0), func() -> void: order.append("in view, not ready"), func() -> bool: return false)
	check_equal(looks.step(PICTURE), 1, "the one in view is done at once, ready or not")
	check_equal(looks.step(PICTURE), 0, "the far one waits while it is not ready, past the one a frame")
	check_equal(looks.waiting(), 1, "and stays")
	ready[0] = true
	check_equal(looks.step(PICTURE), 1, "done once ready")
	check_equal(order, ["in view, not ready", "far, not ready"] as Array[String], "both done")


## In the margin round the picture a job not ready waits for its drawing (done once ready, at once);
## one that touches the picture is done at once, ready or not.
func test_a_job_not_ready_in_the_margin_waits_for_its_drawing() -> void:
	var looks: LaidLooksScript = _looks()
	var order: Array[String] = []
	var ready: Array[bool] = [false]
	var margin := Rect2(PICTURE.end.x + 20.0, PICTURE.position.y, 100.0, 100.0)
	check(not margin.intersects(PICTURE, true) and margin.intersects(PICTURE.grow(PICTURE.size.x * LaidLooksScript.READY_MARGIN), true), "the box lies in the margin alone")
	looks.want(margin, func() -> void: order.append("margin"), func() -> bool: return ready[0])
	check_equal(looks.step(PICTURE), 0, "not ready in the margin: it waits")
	ready[0] = true
	check_equal(looks.step(PICTURE), 1, "ready: done")
	check_equal(order, ["margin"] as Array[String], "once")


func test_a_piece_drawn_later_or_again_is_drawn_exactly_as_before() -> void:
	var registry: RegistryScript = _registry()
	for room_id: StringName in COMPARED:
		var room := registry.get_resource(ROOMS, room_id) as RoomBase
		check(room != null and room.ground_shape != null, "%s: a room with a shape" % room_id)
		if room == null or room.ground_shape == null:
			continue
		for mirror: Vector2i in MIRRORINGS:
			var name: String = "%s mirrored %s" % [room_id, mirror]
			# As before: drawn as it is laid, by a part that keeps nothing.
			var plain_part: LayoutScript = own(LayoutScript.new()) as LayoutScript
			plain_part.registry = registry
			var before: Node = _laid(room, mirror)
			check(plain_part.lay(room, before), "%s: drawn as it is laid" % name)
			# Now: heard, waiting for its frame, then drawn; then a second piece laid the same way.
			var events: EventsScript = own(EventsScript.new()) as EventsScript
			var looks: LaidLooksScript = _looks()
			var part: LayoutScript = own(LayoutScript.new()) as LayoutScript
			part.registry = registry
			part.events = events
			part.later = looks
			part._ready()
			var later: Node = _laid(room, mirror)
			var baked: Texture2D = (later.get_node("Floor") as Sprite2D).texture
			events.room_built.emit(room.id, 2, later)
			check((later.get_node("Floor") as Sprite2D).texture == baked, "%s: not drawn as it is heard" % name)
			check_equal(looks.waiting(), 1, "%s: its drawing waits for its frame" % name)
			looks.finish()
			check_equal(part.drawn, 1, "%s: drawn once its frame comes" % name)
			var kept: bool = part.is_kept(room, mirror)
			if room.walkway:
				check(kept, "%s: a walkway's drawing is kept" % name)
			var again: Node = _laid(room, mirror)
			events.room_built.emit(room.id, 3, again)
			looks.finish()
			check_equal(part.drawn, 1 if kept else 2, "%s: laid again the same way, drawn again only when not kept" % name)
			check_equal(part.reused, 1 if kept else 0, "%s: a kept drawing is put on" % name)
			_check_same(before, later, "%s, drawn later" % name)
			_check_same(before, again, "%s, laid again" % name)
			ViewLater.unhear(events.room_built, part._on_room_built)
			for node: Node in [before, later, again]:
				node.free()


## The room laid as a biome lays a piece, mirrored by `mirror`.
func _laid(room: RoomBase, mirror: Vector2i) -> Node:
	var layout: Node = room.build()
	layout.set_meta(ShapeScript.MIRROR_META, mirror)
	return layout


## Every drawn picture of `a`'s ground the same as `b`'s, byte for byte, and its mote lines.
func _check_same(a: Node, b: Node, name: String) -> void:
	var ground_a := a.get_node("Floor") as Sprite2D
	var ground_b := b.get_node("Floor") as Sprite2D
	for path: String in [".", "Detail", "Glow"]:
		_check_texture(ground_a.get_node_or_null(path) as Sprite2D, ground_b.get_node_or_null(path) as Sprite2D, "%s: %s" % [name, path])
	for part: String in ["Underside", "WallArt"]:
		_check_texture(ground_a.find_child(part, true, false) as Sprite2D, ground_b.find_child(part, true, false) as Sprite2D, "%s: %s" % [name, part])
	var lines_a: Array = _lines(ground_a)
	var lines_b: Array = _lines(ground_b)
	check(lines_a == lines_b, "%s: the same rims and drips" % name)


func _check_texture(a: Sprite2D, b: Sprite2D, name: String) -> void:
	if a == null or b == null:
		check(a == null and b == null, "%s: in both or neither" % name)
		return
	check_equal(a.visible, b.visible, "%s: shown alike" % name)
	if a.texture == null or b.texture == null:
		check(a.texture == null and b.texture == null, "%s: a picture in both or neither" % name)
		return
	check(a.texture.get_image().get_data() == b.texture.get_image().get_data(), "%s: the same pixels" % name)


func _lines(ground: Node) -> Array:
	var found: Array = []
	for child: Node in ground.get_children():
		if child is Line2D and child.is_in_group(MoteSource.GROUP):
			found.append([String(child.name), (child as Line2D).points])
	return found


## A world's many pieces (the performance pass of 2026-12-13): a frame asks only the pieces by a
## wizard's square of the world and the ones prepared, never every piece, and prepares each exactly as
## a walk over every piece would: once within AHEAD_REACH, again only after going past AHEAD_REACH +
## AHEAD_LEAVE.
func test_a_walk_past_many_pieces_prepares_each_as_every_piece_were_asked() -> void:
	var looks: LaidLooksScript = _looks()
	var prepared: Array[int] = []
	prepared.resize(300)
	var boxes: Array[Rect2] = []
	for number in 300:
		var box := Rect2(float(number % 30) * 900.0, float(number / 30) * 700.0, 600.0, 400.0)
		boxes.append(box)
		looks.ahead(number, box, func() -> void: prepared[number] += 1)
	var expected: Array[int] = []
	expected.resize(300)
	var done: Array[bool] = []
	done.resize(300)
	var points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
	for frame in 400:
		# Two wizards walking across the world and back, apart.
		points[0] = Vector2(float(frame) * 120.0 if frame < 200 else float(400 - frame) * 120.0, 1500.0)
		points[1] = Vector2(13000.0, float(frame) * 15.0)
		for number in 300:
			var nearest: float = INF
			for k in 2:
				var p: Vector2 = points[k]
				nearest = minf(nearest, (p.clamp(boxes[number].position, boxes[number].end) - p).length_squared())
			if not done[number] and nearest <= LaidLooksScript.AHEAD_REACH * LaidLooksScript.AHEAD_REACH:
				done[number] = true
				expected[number] += 1
			elif done[number] and nearest > pow(LaidLooksScript.AHEAD_REACH + LaidLooksScript.AHEAD_LEAVE, 2.0):
				done[number] = false
		looks.look_ahead(points, 2)
		if prepared != expected:
			break
	check_equal(prepared, expected, "every piece prepared as a walk over every piece prepares it")
	check(expected.max() >= 2, "(some piece prepared again after going away)")


## While the picture is drawn dark (a far move's fade, `hidden`), a job in it that is not ready waits
## for its drawing too, rather than be drawn on the game's thread; it is told as waiting in the picture.
func test_a_job_in_a_dark_picture_waits_for_its_drawing() -> void:
	var looks: LaidLooksScript = _looks()
	var ready: Array[bool] = [false]
	looks.want(Rect2(100.0, 100.0, 100.0, 100.0), func() -> void: pass, func() -> bool: return ready[0])
	looks.hidden = true
	check_equal(looks.step(PICTURE), 0, "in view but dark and not ready: it waits")
	check(looks.waiting_shown(PICTURE), "told as waiting in the picture (the view stays dark for it)")
	ready[0] = true
	check_equal(looks.step(PICTURE), 1, "ready: done")
	check(not looks.waiting_shown(PICTURE), "nothing waits")
