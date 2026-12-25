extends "res://tests/support/suite.gd"
## The bodies near the views (gameplay/feel/near_bodies.gd, the performance pass of 2026-12-13): a
## run's world of many biomes stands its far rooms' props too, and Feel's per-body looks walk only
## the bodies within MARGIN of a view's box. Gathered in the table's order; every open body with no
## view box. The light's blockers read through it take the props near the views first, so the props
## of far rooms never take the MAX boxes; and a switched-off cover view far from the picture rests
## (gameplay/feel/cover.gd `rests_outside`, cover_rooms.gd's REST_MARGIN).

const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const LightBlockersScript := preload("res://gameplay/feel/light_blockers.gd")
const CoverScript := preload("res://gameplay/feel/cover.gd")
const CoverRoomsScript := preload("res://gameplay/feel/cover_rooms.gd")
const UnseenRoomsScript := preload("res://gameplay/feel/unseen_rooms.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")
const UnseenStandingScript := preload("res://gameplay/feel/unseen_standing.gd")
const MistScript := preload("res://gameplay/feel/mist.gd")
const PILLAR: PropBase = preload("res://content/props/crypt_pillar/crypt_pillar.tres")
var fixture_grass: CoverKind = preload("res://tests/core/fixtures/cover_content/cover/test_grass/test_grass.tres")

## A view's box (a picture at the shipped size).
const VIEW := Rect2(0.0, 0.0, 640.0, 360.0)

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


func _boxes(box: Rect2) -> ViewBoxesScript:
	var seen := ViewBoxesScript.new()
	seen.set_one(box)
	return seen


func _gathered(near: NearBodiesScript) -> Array[int]:
	var out: Array[int] = []
	for n in near.count:
		out.append(near.ids[n])
	return out


func test_only_the_bodies_within_its_margin_of_a_view_are_near() -> void:
	var inside: Actor = _world.actor(Vector2(100.0, 100.0), [&"mover"])
	var at_margin: Actor = _world.actor(Vector2(VIEW.end.x + NearBodiesScript.MARGIN - 8.0, 100.0), [&"mover"])
	var far: Actor = _world.actor(Vector2(VIEW.end.x + NearBodiesScript.MARGIN + 200.0, 100.0), [&"mover"])
	var near := NearBodiesScript.new()
	near.gather(_world.table.view, _boxes(VIEW))
	check_equal(_gathered(near), [inside.id, at_margin.id] as Array[int], "the body in the view and the one within the margin, in id order")
	check(not _gathered(near).has(far.id), "the body far past the margin is not near")


func test_with_no_view_box_every_open_body_is_near() -> void:
	var one: Actor = _world.actor(Vector2(100.0, 100.0), [&"mover"])
	var two: Actor = _world.actor(Vector2(90000.0, 100.0), [&"mover"])
	var near := NearBodiesScript.new()
	near.gather(_world.table.view, _boxes(Rect2()))
	check_equal(_gathered(near), [one.id, two.id] as Array[int], "no box: everyone")
	near.gather(_world.table.view, null)
	check_equal(near.count, 2, "no boxes at all: everyone")
	near.gather(null, _boxes(VIEW))
	check_equal(near.count, 0, "no table: nobody")


func test_each_split_view_gathers_round_its_own_box() -> void:
	var left: Actor = _world.actor(Vector2(100.0, 100.0), [&"mover"])
	var between: Actor = _world.actor(Vector2(6000.0, 100.0), [&"mover"])
	var right: Actor = _world.actor(Vector2(12000.0, 100.0), [&"mover"])
	var seen := ViewBoxesScript.new()
	seen.set_one(VIEW)
	seen.add(Rect2(Vector2(11800.0, 0.0), VIEW.size))
	var near := NearBodiesScript.new()
	near.gather(_world.table.view, seen)
	check_equal(_gathered(near), [left.id, right.id] as Array[int], "each view's own bodies; none of the world between them")
	check(not _gathered(near).has(between.id), "the middle of the world is near no view")


func test_the_far_rooms_pillars_never_take_the_light_blockers() -> void:
	# More far pillars than the light has boxes, made first (lower ids), then one in the view.
	for k in LightBlockersScript.MAX + 4:
		_world.add(PropBody.make(PILLAR), Vector2(20000.0 + 64.0 * k, 100.0))
	var seen: Actor = _world.add(PropBody.make(PILLAR), Vector2(200.0, 200.0))
	var ground: Rect2 = seen.footprint.rect_at(seen.global_position)
	var mine := Vector4(ground.position.x, ground.position.y, ground.end.x, ground.end.y)
	var all := LightBlockersScript.new()
	all.step(_world.table, 0.0)
	check_equal(all.count, LightBlockersScript.MAX, "read from the whole table the far pillars fill every box")
	check(not _has_box(all, mine), "and the one in the view is left out")
	var near := NearBodiesScript.new()
	near.gather(_world.table.view, _boxes(VIEW))
	var blockers := LightBlockersScript.new()
	blockers.step(_world.table, 0.0, near)
	check_equal(blockers.count, 1, "through the near bodies: the pillar in the view alone")
	check(_has_box(blockers, mine), "it blocks the light")


## A still prop (no Mover) can neither move, jump, hover, fade nor be tied, so the looks of those never ask
## it: `movers` leaves it out, a prop with a Mover and every other body in it.
func test_the_movers_are_the_near_bodies_but_the_still_props() -> void:
	var walker: Actor = _world.actor(Vector2(100.0, 100.0), [&"mover"])
	var pillar: Actor = _world.add(PropBody.make(PILLAR), Vector2(200.0, 100.0))
	var plain: Actor = _world.actor(Vector2(300.0, 100.0), [])
	var bare: Actor = _world.prop(Vector2(400.0, 100.0))
	var near := NearBodiesScript.new()
	near.gather(_world.table.view, _boxes(VIEW))
	check_equal(near.count, 4, "all four are near")
	check(NearBodiesScript.is_still(pillar) and not NearBodiesScript.is_still(walker), "a pillar is still, a walker is not")
	pillar.seen.is_made = false
	check(not NearBodiesScript.is_still(pillar), "one not set up yet is not told still")
	pillar.seen.is_made = true
	pillar.seen.has_fade = true
	check(not NearBodiesScript.is_still(pillar), "nor one that can fade")
	pillar.seen.has_fade = false
	var listed: Array[int] = []
	for n in near.mover_count:
		listed.append(near.movers[n])
	check_equal(listed, [walker.id, plain.id, bare.id] as Array[int], "all but the pillar (a body with no prop's data is not told still), in id order")
	var before: int = near.changes
	near.gather(_world.table.view, _boxes(VIEW))
	check_equal(near.changes, before, "the same bodies again: no change")
	near.gather(_world.table.view, _boxes(Rect2(Vector2(90000.0, 0.0), VIEW.size)))
	check(near.changes > before and near.mover_count == 0, "a picture elsewhere: changed, nobody near")


## What stands unseen asks a still prop only as the mask or the near bodies change: one is still hidden as
## the void covers it, shown as it lifts, and hidden as it comes near.
func test_a_still_prop_is_hidden_and_shown_as_the_mask_changes() -> void:
	var pillar: Actor = _world.add(PropBody.make(PILLAR), Vector2(200.0, 100.0))
	var mask := UnseenMaskScript.new()
	var standing := UnseenStandingScript.new()
	var near := NearBodiesScript.new()
	var none: Array[MistScript] = []
	var cover: Array[Rect2] = [Rect2(150.0, 50.0, 100.0, 100.0)]
	var elsewhere: Array[Rect2] = [Rect2(5000.0, 50.0, 100.0, 100.0)]
	near.gather(_world.table.view, _boxes(Rect2(Vector2(90000.0, 0.0), VIEW.size)))
	mask.lay(cover, cover)
	standing.step(mask, _world.table, null, none, near)
	check(pillar.visible, "far from every view: not asked")
	near.gather(_world.table.view, _boxes(VIEW))
	standing.step(mask, _world.table, null, none, near)
	check(not pillar.visible, "near, in the void: hidden")
	pillar.visible = true
	standing.step(mask, _world.table, null, none, near)
	check(pillar.visible, "with nothing changed it is not asked again")
	pillar.visible = false
	mask.lay(elsewhere, elsewhere)
	standing.step(mask, _world.table, null, none, near)
	check(pillar.visible, "the void lifted: drawn again")


func test_a_switched_off_cover_view_far_from_the_picture_rests() -> void:
	var view := CoverScript.new(0)
	root.add_child(view)
	own(view)
	var laid := CoverLayout.new()
	laid.origin = Vector2(5000.0, 0.0)
	laid.columns = 4
	laid.rows = 4
	laid.size = Vector2(4 * CoverLayout.CELL, 4 * CoverLayout.CELL)
	laid.kinds = [fixture_grass] as Array[CoverKind]
	laid.cells.resize(16)
	laid.cells.fill(1)
	view.lay(laid)
	var picture: Rect2 = VIEW.grow(CoverRoomsScript.REST_MARGIN)
	check(not view.rests_outside(picture), "shown: it is stepped")
	view.visible = false
	check(not view.rests_outside(picture), "switched off but never stepped so: stepped once first")
	view.step_with(PackedVector2Array(), 0, 0.0)
	check(view.rests_outside(picture), "switched off, stepped so once, its cells far past the picture: it rests")
	check(not view.rests_outside(Rect2(Vector2(4800.0, 0.0), VIEW.size).grow(CoverRoomsScript.REST_MARGIN)), "a picture near its cells: stepped")
	check(CoverRoomsScript.REST_MARGIN > UnseenRoomsScript.MARGIN * 2.0, "it rests only far past where a room is shown again")
	# Shown again after resting: it takes the bodies kept for it, as after a switched-off step.
	var found := PackedVector2Array([Vector2(5010.0, 10.0), Vector2(5020.0, 12.0)])
	view.rest_with(found, 2, 1.0)
	view.visible = true
	check_equal(view.body_count(), 2, "shown: the bodies kept while it rested are taken")


static func _has_box(blockers: LightBlockersScript, box: Vector4) -> bool:
	for k in blockers.count:
		if blockers.boxes[k] == box:
			return true
	return false
