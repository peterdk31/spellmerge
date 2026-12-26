extends "res://tests/support/suite.gd"
## Eyes in a room's own art (gameplay/feel/watching_eyes.gd): taken in once, they turn to the nearest player's body
## without a jump and no further than they may, rest where nobody is near, blink, and go with their room.

const EyesScript := preload("res://gameplay/feel/watching_eyes.gd")
const EventsScript := preload("res://core/events/events.gd")
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")

const FRAME: float = 1.0 / 60.0
const AT: Vector2 = Vector2(200, 100)
const PICTURE: Rect2 = Rect2(0, 0, 640, 360)

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


func _layout() -> Node2D:
	var layout := Node2D.new()
	var decor := Node2D.new()
	decor.name = "Decor"
	var holder := Node2D.new()
	holder.position = AT
	var eyes := Node2D.new()
	eyes.name = "Eyes"
	eyes.add_to_group(EyesScript.EYES)
	eyes.set_meta(EyesScript.LOOKS_META, 4.0)
	for part: String in ["Pupils", "Lids"]:
		var sprite := Sprite2D.new()
		sprite.name = part
		eyes.add_child(sprite)
	holder.add_child(eyes)
	decor.add_child(holder)
	layout.add_child(decor)
	root.add_child(own(layout))
	return layout


func test_a_rooms_eyes_are_taken_in_once_and_go_with_it() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var eyes := EyesScript.new()
	eyes.bind(bus)
	var layout: Node2D = _layout()
	bus.room_built.emit(&"any", 1, layout)
	check_equal(eyes.count(), 1, "the one pair")
	check_equal(eyes.lay(layout), 0, "heard of again: known")
	check_equal(eyes.lay(null), 0, "no layout, no eyes")
	layout.free()
	eyes.step(FRAME, PICTURE)
	check_equal(eyes.count(), 0, "gone with the room")


func test_they_turn_to_the_nearest_player_without_a_jump() -> void:
	var eyes := EyesScript.new()
	var layout: Node2D = _layout()
	eyes.lay(layout)
	var pupils := layout.find_child("Pupils", true, false) as Sprite2D
	for i in 60:
		eyes.step(FRAME, PICTURE, _world.actors.view)
	check(pupils.position.length() < 0.01, "nobody there: they rest")
	var wizard: Actor = _world.wizard(0, AT + Vector2(120, 0))
	var was: Vector2 = pupils.position
	for i in 120:
		eyes.step(FRAME, PICTURE, _world.actors.view)
		check(pupils.position.distance_to(was) < 0.5, "no jump")
		was = pupils.position
	check(pupils.position.x > 3.5 and pupils.position.length() <= 4.0, "on the wizard: %s" % pupils.position)
	wizard.set_place(AT + Vector2(-120, 0))
	for i in 120:
		eyes.step(FRAME, PICTURE, _world.actors.view)
	check(pupils.position.x < -3.5, "and after it: %s" % pupils.position)


func test_a_sleeper_wakes_as_the_flames_near_it_are_lit() -> void:
	var eyes := EyesScript.new()
	var layout: Node2D = _layout()
	var pair := layout.find_child("Eyes", true, false) as Node2D
	pair.set_meta(EyesScript.WAKES_BY_META, 100.0)
	pair.set_meta(EyesScript.WAKES_AT_META, 2.0)
	pair.set_meta(EyesScript.OPENS_META, 0.6)
	var flames: Array[Marker2D] = []
	for off: Vector2 in [Vector2(60, 0), Vector2(-60, 0), Vector2(300, 0)]:
		var flame := Marker2D.new()
		flame.position = AT + off
		LightSpot.mark(flame, 100.0, 0.0)
		root.add_child(own(flame))
		flames.append(flame)
	eyes.lay(layout)
	var lids := layout.find_child("Lids", true, false) as Sprite2D
	check(lids.visible and is_equal_approx(lids.scale.y, 1.0), "asleep as the room is laid")
	LightSpot.set_strength(flames[2], 1.0)
	check(absf(_lids_after(eyes, lids) - 1.0) < 0.001, "a flame far off wakes nobody")
	LightSpot.set_strength(flames[0], 1.0)
	check(absf(_lids_after(eyes, lids) - 0.7) < 0.02, "one of two: half as far as they go")
	LightSpot.set_strength(flames[1], 1.0)
	check(absf(_lids_after(eyes, lids) - 0.4) < 0.02, "both: as far as a tired one's go")
	LightSpot.set_strength(flames[0], 0.0)
	LightSpot.set_strength(flames[1], 0.0)
	check(absf(_lids_after(eyes, lids) - 1.0) < 0.02, "and shut again in the dark")


## How far down the lids are some seconds on, between two blinks; they never go in a jump but as a blink does.
func _lids_after(eyes: EyesScript, lids: Sprite2D) -> float:
	var least: float = 1.0
	for i in 360:
		eyes.step(FRAME, PICTURE)
	for i in roundi(EyesScript.BLINK / FRAME) + 2:
		eyes.step(FRAME, PICTURE)
		least = minf(least, lids.scale.y)
	return least


func test_they_blink() -> void:
	var eyes := EyesScript.new()
	var layout: Node2D = _layout()
	eyes.lay(layout)
	var lids := layout.find_child("Lids", true, false) as Sprite2D
	check(not lids.visible, "open as the room is laid")
	var shut: int = 0
	var most: float = 0.0
	for i in roundi(EyesScript.BLINKS.y * 2.0 / FRAME):
		eyes.step(FRAME, PICTURE)
		shut += 1 if lids.visible else 0
		most = maxf(most, lids.scale.y if lids.visible else 0.0)
	check(shut > 5 and shut < 120, "now and then, shortly: %d frames" % shut)
	check(most > 0.9, "all the way shut")
