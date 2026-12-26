extends "res://tests/support/suite.gd"
## What lives in the castle's rooms (gameplay/feel/room_creatures.gd): the cat on the library's shelf and his hand under
## the table, as their rooms' scenes hold them. Taken in once and gone with their room; nothing of them jumps; the cat's
## ear flicks when it gets loud and it never wakes; the hand comes out seldom, stays under the bodies and goes again.

const CreaturesScript := preload("res://gameplay/feel/room_creatures.gd")
const CatScript := preload("res://gameplay/feel/sleeping_cat.gd")
const HandScript := preload("res://gameplay/feel/reaching_hand.gd")
const StirsScript := preload("res://gameplay/feel/stirs.gd")
const ClothScript := preload("res://gameplay/feel/hanging_cloth.gd")
const EventsScript := preload("res://core/events/events.gd")
const CAT: PackedScene = preload("res://content/rooms/castle/decals/sleeping_cat.tscn")
const HAND: PackedScene = preload("res://content/rooms/castle/decals/reaching_hand.tscn")
const CLOTH: PackedScene = preload("res://content/rooms/castle/decals/hanging_cloth.tscn")

const FRAME: float = 1.0 / 60.0
const AT: Vector2 = Vector2(200, 100)
const PICTURE: Rect2 = Rect2(0, 0, 640, 360)
const AWAY: Rect2 = Rect2(9000, 9000, 640, 360)
## The most a part moves in a frame (px), and turns (radians).
const MOVES: float = 2.5
const TURNS: float = 0.2


func _layout(scene: PackedScene) -> Node2D:
	var layout := Node2D.new()
	var decor := Node2D.new()
	decor.name = "Decor"
	var creature := scene.instantiate() as Node2D
	creature.name = "Creature"
	creature.position = AT
	decor.add_child(creature)
	layout.add_child(decor)
	root.add_child(own(layout))
	return layout


func _parts(layout: Node2D) -> Array[Node2D]:
	var parts: Array[Node2D] = []
	for node: Node in layout.find_children("*", "Node2D", true, false):
		parts.append(node as Node2D)
	return parts


func test_it_is_taken_in_once_and_goes_with_its_room() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var creatures := CreaturesScript.new()
	creatures.bind(bus)
	var layout: Node2D = _layout(CAT)
	bus.room_built.emit(&"any", 1, layout)
	check_equal(creatures.movers().size(), 1, "the cat")
	check_equal(creatures.lay(layout), 0, "heard of again: known")
	check_equal(creatures.lay(null), 0, "no layout, nobody")
	layout.free()
	creatures.step(FRAME, PICTURE)
	check_equal(creatures.movers().size(), 0, "gone with the room")


func test_nothing_of_them_jumps() -> void:
	for scene: PackedScene in [CAT, HAND, CLOTH]:
		var creatures := CreaturesScript.new()
		var layout: Node2D = _layout(scene)
		creatures.lay(layout)
		var parts: Array[Node2D] = _parts(layout)
		creatures.step(FRAME, PICTURE)
		var were: Array[Transform2D] = []
		for part in parts:
			were.append(part.transform)
		var moved: float = 0.0
		var turned: float = 0.0
		for frame in 60 * 60:
			creatures.step(FRAME, PICTURE)
			for i in parts.size():
				if parts[i].is_visible_in_tree():
					moved = maxf(moved, parts[i].position.distance_to(were[i].origin))
					turned = maxf(turned, absf(angle_difference(parts[i].rotation, were[i].get_rotation())))
					turned = maxf(turned, absf(parts[i].skew - were[i].get_skew()))
				were[i] = parts[i].transform
		check(moved <= MOVES and turned <= TURNS, "%s: at most %.2f px and %.3f radians a frame" % [scene.resource_path.get_file(), moved, turned])
		check(turned > 0.0, "%s: it moves" % scene.resource_path.get_file())


func test_an_ear_flicks_when_it_gets_loud_and_only_then_at_once() -> void:
	var creatures := CreaturesScript.new()
	creatures.lay(_layout(CAT))
	var cat := creatures.movers()[0] as CatScript
	var stirs := StirsScript.new()
	for frame in 30:
		creatures.step(FRAME, PICTURE, stirs, frame * FRAME)
	check_equal(cat.twitched, PackedFloat32Array([1.0, 1.0]), "all is quiet: both ears still")
	stirs.blast(AT + Vector2(cat.hears + 60.0, 0.0), 40.0, 0.5)
	creatures.step(FRAME, PICTURE, stirs, 0.5)
	check_equal(cat.twitched, PackedFloat32Array([1.0, 1.0]), "too far off to hear")
	stirs.blast(AT + Vector2(0.0, 160.0), 40.0, 0.5)
	creatures.step(FRAME, PICTURE, stirs, 0.5)
	check(cat.twitched[0] < 1.0 and cat.twitched[1] < 1.0, "a blast near: both ears")
	for frame in 120:
		creatures.step(FRAME, PICTURE, stirs, 0.5 + frame * FRAME)
	check_equal(cat.twitched, PackedFloat32Array([1.0, 1.0]), "once a noise, then it sleeps on")


func test_one_eye_opens_after_a_blast_and_shuts_again() -> void:
	var creatures := CreaturesScript.new()
	var layout: Node2D = _layout(CAT)
	creatures.lay(layout)
	var eye := layout.get_node(^"Decor/Creature/Eye") as Node2D
	var high: float = eye.scale.y
	var stirs := StirsScript.new()
	creatures.step(FRAME, PICTURE, stirs, 0.0)
	check(not eye.visible, "asleep: shut")
	stirs.blast(AT + Vector2(0.0, 160.0), 40.0, 0.0)
	var widest: float = 0.0
	var before: float = 0.0
	var opened: float = 0.0
	for frame in 240:
		creatures.step(FRAME, PICTURE, stirs, frame * FRAME)
		opened = maxf(opened, absf(eye.scale.y - before))
		before = eye.scale.y
		widest = maxf(widest, eye.scale.y)
	check(is_equal_approx(widest, high) and not eye.visible, "opened wide, and shut again")
	check(opened < high * 0.12, "never in one jump (%.3f of %.3f)" % [opened, high])


func test_the_cloth_swings_when_something_heavy_lands_and_comes_to_rest() -> void:
	var creatures := CreaturesScript.new()
	var layout: Node2D = _layout(CLOTH)
	creatures.lay(layout)
	var cloth := layout.get_node(^"Decor/Creature") as Node2D
	var stirs := StirsScript.new()
	# At the room's far end: it is one cloth.
	stirs.blast(AT + Vector2(480.0, 300.0), 40.0, 0.0)
	var early: float = 0.0
	var late: float = 0.0
	var step_most: float = 0.0
	var before: float = 0.0
	for frame in 60 * 10:
		creatures.step(FRAME, PICTURE, stirs, frame * FRAME)
		step_most = maxf(step_most, absf(cloth.skew - before))
		before = cloth.skew
		if frame < 90:
			early = maxf(early, absf(cloth.skew))
		elif frame > 60 * 8:
			late = maxf(late, absf(cloth.skew))
	check(early > ClothScript.DRIFTS * 2.0, "it swings (%.3f)" % early)
	check(late <= ClothScript.DRIFTS * 1.1, "and hangs still but for the draught (%.3f)" % late)
	check(step_most < 0.012, "never in one jump (%.4f a frame)" % step_most)


func test_a_blast_is_heard_the_louder_the_nearer_and_only_while_it_pushes() -> void:
	var stirs := StirsScript.new()
	stirs.blast(Vector2.ZERO, 40.0, 1.0)
	var near: float = stirs.loud_at(Vector2(50, 0), 500.0, 1.0)
	var far: float = stirs.loud_at(Vector2(400, 0), 500.0, 1.0)
	check(near > far and far > 0.0, "near %.2f, far %.2f" % [near, far])
	check_equal(stirs.loud_at(Vector2(600, 0), 500.0, 1.0), 0.0, "out of hearing")
	check_equal(stirs.loud_at(Vector2(50, 0), 500.0, 3.0), 0.0, "over")


func test_the_hand_waits_for_somebody_then_comes_and_goes_again() -> void:
	var creatures := CreaturesScript.new()
	var layout: Node2D = _layout(HAND)
	creatures.lay(layout)
	var hand := creatures.movers()[0] as HandScript
	var arm := layout.get_node(^"Decor/Creature/Under/Arm") as Node2D
	for frame in roundi((HandScript.FIRST.y + 1.0) / FRAME):
		creatures.step(FRAME, AWAY)
	check(hand.stop < 0 and not arm.visible, "out of the picture: it does not come")
	var waited: float = 0.0
	while hand.stop < 0 and waited < HandScript.FIRST.y + 1.0:
		creatures.step(FRAME, PICTURE)
		waited += FRAME
	check(hand.stop == 0 and waited >= HandScript.FIRST.x, "in it, it does, not at once (%.1f s)" % waited)
	var rests: float = arm.position.y
	var out: float = 0.0
	var reached: float = rests
	while hand.stop >= 0 and out < 60.0:
		creatures.step(FRAME, PICTURE)
		reached = maxf(reached, arm.position.y)
		out += FRAME
	check(reached > rests + 100.0, "it reached %.0f px" % (reached - rests))
	check(out > 10.0 and out < 25.0 and not arm.visible, "slowly out and in: %.1f s" % out)


## No pixel of it is over what matters: it is art of the room's `Decor`, cut off at the cloth, that no body and no rule meets.
func test_the_hand_is_only_a_picture() -> void:
	var layout: Node2D = _layout(HAND)
	check((layout.get_node(^"Decor/Creature/Under") as Control).clip_contents, "cut off at the cloth")
	for node: Node in layout.find_children("*", "", true, false):
		check(not node is CollisionObject2D and node.get_script() == null, "%s: art" % node.name)
		check(not node is CanvasItem or (node as CanvasItem).z_index == 0, "%s: no higher than its room's Decor" % node.name)


func test_the_spoon_lies_where_it_was_pushed_until_the_next_time() -> void:
	var creatures := CreaturesScript.new()
	var layout: Node2D = _layout(HAND)
	creatures.lay(layout)
	var hand := creatures.movers()[0] as HandScript
	var spoon := layout.get_node(^"Decor/Creature/Spoon") as Node2D
	var lay: Vector2 = spoon.position
	for time in 2:
		hand.set_off()
		while hand.stop >= 0:
			hand.step(FRAME, 0.0)
		check(spoon.position.is_equal_approx(lay + (HandScript.PUSHED if time == 0 else Vector2.ZERO)), "time %d: at %s" % [time, spoon.position])
