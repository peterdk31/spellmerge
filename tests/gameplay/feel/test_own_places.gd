extends "res://tests/support/suite.gd"
## The places in a room's art shaped like the players' staffs (gameplay/feel/own_places.gd): the one like the staff a player
## holds stirs in that player's colour as it is stepped onto, once each time, and comes to rest without a jump.

const OwnPlacesScript := preload("res://gameplay/feel/own_places.gd")
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")

const FRAME: float = 1.0 / 60.0
const AT: Vector2 = Vector2(200, 100)

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


## A layout with one place, shaped like `staff`.
func _layout(staff: StringName) -> Node2D:
	var layout := Node2D.new()
	var decor := Node2D.new()
	decor.name = "Decor"
	var place := Node2D.new()
	place.position = AT
	place.add_to_group(OwnPlacesScript.PLACES)
	place.set_meta(OwnPlacesScript.STAFF_META, staff)
	var glow := Sprite2D.new()
	glow.name = "Glow"
	place.add_child(glow)
	decor.add_child(place)
	layout.add_child(decor)
	root.add_child(own(layout))
	return layout


func _wizard(at: Vector2) -> Actor:
	var wizard: Actor = _world.wizard(0, at)
	check(wizard.seen.staff != null, "it holds a staff")
	return wizard


func _glow(layout: Node2D) -> Sprite2D:
	return layout.find_child("Glow", true, false) as Sprite2D


func test_the_place_like_ones_own_staff_stirs_once_as_it_is_stepped_onto() -> void:
	var wizard: Actor = _wizard(AT + Vector2(200, 0))
	var layout: Node2D = _layout(wizard.seen.staff.id)
	var places := OwnPlacesScript.new()
	check_equal(places.lay(layout), 1, "the one place")
	check_equal(places.lay(layout), 0, "known when heard of again")
	places.step(FRAME, _world.actors.view)
	check(not _glow(layout).visible, "still while nobody stands there")
	wizard.set_place(AT)
	var most: float = 0.0
	var was: float = 0.0
	for i in roundi(OwnPlacesScript.SECONDS / FRAME) + 2:
		places.step(FRAME, _world.actors.view)
		var now: float = _glow(layout).modulate.a if _glow(layout).visible else 0.0
		check(absf(now - was) < 0.45, "no jump: %.2f to %.2f" % [was, now])
		was = now
		most = maxf(most, now)
	check(most > 0.95 and not _glow(layout).visible, "it glowed, and went out")
	for i in 60:
		places.step(FRAME, _world.actors.view)
	check(not _glow(layout).visible, "not again for one who stays")
	wizard.set_place(AT + Vector2(200, 0))
	places.step(FRAME, _world.actors.view)
	wizard.set_place(AT)
	places.step(FRAME, _world.actors.view)
	places.step(FRAME, _world.actors.view)
	check(_glow(layout).visible, "but for one who comes back")


func test_another_staffs_place_stays_still_and_a_place_goes_with_its_room() -> void:
	_wizard(AT)
	var layout: Node2D = _layout(&"no_such_staff")
	var places := OwnPlacesScript.new()
	places.lay(layout)
	places.step(FRAME, _world.actors.view)
	check(not _glow(layout).visible, "not its own")
	layout.free()
	places.step(FRAME, _world.actors.view)
	check_equal(places._places.size(), 0, "gone with the room")
