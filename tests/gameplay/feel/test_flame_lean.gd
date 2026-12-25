extends "res://tests/support/suite.gd"
## The candles' flames take notice (gameplay/feel/flame_lean.gd, docs/milestones/crypt-looks.md,
## "Small life"): a flame leans the way a body passes and away from a blast, never jumps, stays under
## its most and stands still again; nothing moves with the "Moving plants and props" setting off, nor
## in a room out of the views; a room that is gone is let go of. Every candle decal of the crypt has
## its flames on its wicks, each standing on its own foot.

const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const FlameLeanScript := preload("res://gameplay/feel/flame_lean.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const StirsScript := preload("res://gameplay/feel/stirs.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const DecalPagesScript := preload("res://gameplay/feel/decal_pages.gd")
const CANDLES: Array[PackedScene] = [
	preload("res://content/rooms/crypt/decals/candles.tscn"), preload("res://content/rooms/crypt/decals/candles_stand.tscn"),
	preload("res://content/rooms/crypt/decals/candles_skull.tscn"), preload("res://content/rooms/crypt/decals/candles_stubs.tscn"),
]
const FRAME: float = 1.0 / 60.0

var _world: Fixture
var _flames: FlameLeanScript
var _near: NearBodiesScript
var _stirs: StirsScript
var _room: Node2D
var _now: float = 0.0


func before_each() -> void:
	_world = Fixture.new(root)
	_flames = FlameLeanScript.new()
	_near = NearBodiesScript.new()
	_stirs = StirsScript.new()
	_now = 0.0
	_room = own(Node2D.new()) as Node2D
	root.add_child(_room)
	var candles := CANDLES[0].instantiate() as Node2D
	candles.position = Vector2(200.0, 200.0)
	_room.add_child(candles)
	_flames.take(_room)
	_step(1)


func after_each() -> void:
	_world.free_all()


func _step(frames: int, seen: ViewBoxesScript = null) -> void:
	for frame in frames:
		_now += FRAME
		_near.gather(_world.table.view, seen)
		_flames.step(_world.table.view, _near, _stirs, seen, _now)


func _most_lean() -> float:
	var most: float = 0.0
	for lean: float in _flames.rooms[0].leans:
		most = maxf(most, absf(lean))
	return most


## A body walked past just under the candles at 120 px/s, the most any flame's lean changed in a frame.
func _walk_past(body: Actor) -> float:
	var jump: float = 0.0
	for frame in 30:
		Actor.set_local_place_of(body, Vector2(186.0 + 2.0 * float(frame), 222.0))
		var before: PackedFloat32Array = _flames.rooms[0].leans.duplicate()
		_step(1)
		for at in before.size():
			jump = maxf(jump, absf(_flames.rooms[0].leans[at] - before[at]))
	return jump


func test_every_candles_flames_stand_on_their_wicks() -> void:
	for scene: PackedScene in CANDLES:
		var candles := own(scene.instantiate()) as Node2D
		check(DecalPagesScript.is_decal(candles), "%s is a decal" % scene.resource_path)
		check(candles.get_child(1).name == &"Core" and candles.get_child(3).name == &"Flame", "%s: Core and Flame where the rooms set them" % scene.resource_path)
		var wax: Rect2 = (candles.get_node("Wax") as Sprite2D).get_rect()
		var count: int = 0
		for node: Node in candles.find_children("Flame*", "AnimatedSprite2D", true, false):
			var flame := node as AnimatedSprite2D
			count += 1
			check(flame.offset.y < 0.0 and not flame.centered, "%s %s: its picture above its foot" % [scene.resource_path, flame.name])
			check(wax.has_point(flame.position * 2.0), "%s %s: over the wax" % [scene.resource_path, flame.name])
		check(count >= 3, "%s: a flame a wick (%d)" % [scene.resource_path, count])


func test_the_flames_lean_as_a_body_passes_and_stand_again() -> void:
	var body: Actor = _world.actor(Vector2(120.0, 222.0), [&"mover"])
	_step(2)
	check_equal(_most_lean(), 0.0, "still with nobody passing")
	var jump: float = _walk_past(body)
	var lean: float = _flames.rooms[0].leans[0]
	check(_flames.rooms[0].flames[0].skew == lean, "the flame is drawn as it leans")
	check(jump > 0.0 and jump < 0.3, "it never jumps (%.3f a frame at most)" % jump)
	_step(180)
	check_equal(_most_lean(), 0.0, "still again")
	check_equal(_flames.rooms[0].flames[0].skew, 0.0, "and upright")


func test_it_leans_the_way_the_body_goes() -> void:
	var body: Actor = _world.actor(Vector2(206.0, 218.0), [&"mover"])
	_step(1)
	for frame in 6:
		Actor.set_local_place_of(body, Vector2(208.0 + 2.0 * float(frame), 218.0))
		_step(1)
	check(_flames.rooms[0].leans[0] > 0.05, "to the right (%.2f)" % _flames.rooms[0].leans[0])
	check(_most_lean() <= FlameLeanScript.LEAN_MOST, "no more than LEAN_MOST")


func test_a_blast_blows_it_over() -> void:
	_stirs.blast(Vector2(180.0, 214.0), 40.0, _now)
	_step(14)
	check(_flames.rooms[0].leans[0] > 0.02, "away from the blast (%.2f)" % _flames.rooms[0].leans[0])


func test_nothing_stirs_with_the_setting_off_or_out_of_view() -> void:
	var body: Actor = _world.actor(Vector2(120.0, 222.0), [&"mover"])
	_stirs.enabled = false
	_step(2)
	_walk_past(body)
	check_equal(_most_lean(), 0.0, "off: still")
	_stirs.enabled = true
	var far := ViewBoxesScript.new()
	far.set_one(Rect2(700.0, 200.0, 320.0, 180.0))
	Actor.set_local_place_of(body, Vector2(120.0, 222.0))
	_step(2, far)
	for frame in 30:
		Actor.set_local_place_of(body, Vector2(186.0 + 2.0 * float(frame), 222.0))
		_step(1, far)
	check_equal(_most_lean(), 0.0, "out of the view: left as it is")


func test_a_room_that_is_gone_is_let_go_of() -> void:
	check_equal(_flames.rooms.size(), 1, "one room")
	_flames.take(_room)
	check_equal(_flames.rooms.size(), 1, "laid again: still one")
	var gone := Node2D.new()
	root.add_child(gone)
	gone.add_child(CANDLES[1].instantiate())
	_flames.take(gone)
	check_equal(_flames.rooms.size(), 2, "two rooms")
	gone.free()
	_step(1)
	_flames.take(null)
	check_equal(_flames.rooms.size(), 1, "the freed one is gone")


## A display faster than the ticks: the row stands still on most frames, the body is drawn between its
## ticks, and the flame leans by what is drawn: as far as at a frame a tick, with no stutter.
func test_it_leans_the_same_on_a_faster_display() -> void:
	var leans: Array[float] = []
	for frames: int in [1, 4]:
		var flames := FlameLeanScript.new()
		flames.take(_room)
		var body: Actor = _world.actor(Vector2(180.0, 218.0), [&"mover"])
		var view: ActorsView = _world.table.view
		var most: float = 0.0
		for tick in 24:
			var row := Vector2(180.0 + 2.0 * float(tick + 1), 218.0)
			Actor.set_local_place_of(body, row)
			for frame in frames:
				view.drawn.node_ids[body.id] = view.nodes()[body.id]
				view.drawn.now[body.id] = view.places[body.id]
				view.drawn.at[body.id] = row - Vector2(2.0 * (1.0 - float(frame + 1) / float(frames)), 0.0)
				_now += FRAME / float(frames)
				_near.gather(view, null)
				flames.step(view, _near, _stirs, null, _now)
			most = maxf(most, flames.rooms[0].leans[0])
		leans.append(most)
		_world.table.close(body.id)
		body.free()
	check(leans[0] > 0.1, "it leans at a frame a tick (%.3f)" % leans[0])
	check(absf(leans[1] - leans[0]) < 0.15 * leans[0], "and as far at four frames a tick (%.3f, %.3f)" % [leans[0], leans[1]])
