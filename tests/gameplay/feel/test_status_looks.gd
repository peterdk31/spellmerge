extends "res://tests/support/suite.gd"
## The statuses as things on bodies (gameplay/feel/status_looks.gd, content/statuses/): every status has
## a look, what Combat's view says is on a body is drawn on it, comes and goes in motion and is let go with
## it; the weaker ones shrink on a crowded body; and nothing but a see-through look may draw over a body's
## eyes, whose box is measured for every enemy and boss. (That no pixel does is drawn and counted by
## tests/smoke/status_eyes.gd, which needs a display.)

const ActorFixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")
const StatusLooksScript := preload("res://gameplay/feel/status_looks.gd")
const StatusBodiesScript := preload("res://gameplay/feel/status_bodies.gd")
const BatchViewsScript := preload("res://gameplay/feel/batch_views.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const ViewReadersScript := preload("res://gameplay/feel/view_readers.gd")
const BodyOutlinesScript := preload("res://gameplay/feel/body_outlines.gd")
const STEP: float = 0.05
## The bodies with no eyes: posts of straw.
const NO_EYES: Array[StringName] = [&"training_dummy", &"shooting_dummy"]
## A boss whose fight came before its body: a plain picture with no eyes yet. It leaves this list with its body.
const PLAIN: Array[StringName] = [&"wizard"]

var _world: ActorFixture
var _looks: StatusLooksScript


func before_each() -> void:
	_world = ActorFixture.new(root)
	_looks = own(StatusLooksScript.new()) as StatusLooksScript
	root.add_child(_looks)
	_looks.take_looks(_world.registry)
	_looks.combat = _world.combat


func after_each() -> void:
	_world.free_all()


func _body(health: float = 100.0) -> Node2D:
	var body := own(Node2D.new()) as Node2D
	root.add_child(body)
	_world.combat.register_actor(body, health, 10.0)
	return body


## The looks' frames over `seconds`, Combat standing still.
func _run(seconds: float) -> void:
	for i in ceili(seconds / STEP):
		_looks.step(STEP, float(i) * STEP, null)


func test_every_status_has_a_look() -> void:
	var found: Dictionary[StringName, StatusLook] = {}
	for one: Resource in _world.registry.get_all(StatusLooksScript.FOLDER):
		found[(one as StatusLook).id] = one as StatusLook
	for id in CombatScript.STATUSES:
		check(found.has(id), "%s has a look in content/statuses/%s/" % [id, id])
	for id: StringName in found:
		check(CombatScript.STATUS_AT.has(id), "%s is a status" % id)
		check(found[id].resource_path == "res://content/statuses/%s/%s.tres" % [id, id], "%s in its own folder" % id)
		check(found[id].problems().is_empty(), "%s: %s" % [id, found[id].problems()])


func test_a_look_that_may_hide_the_eyes_is_a_problem() -> void:
	var look := StatusLook.new()
	look.id = &"test"
	var shader := Shader.new()
	shader.code = "shader_type canvas_item;\nvoid fragment() { COLOR = vec4(1.0); }"
	look.front = shader
	check(not look.problems().is_empty(), "a front that never keeps the eyes clear")
	look.see_through = true
	check(look.problems().is_empty(), "but one seen through may")


func test_a_status_put_on_shows_on_its_body_and_goes_with_it() -> void:
	var body: Node2D = _body()
	_world.combat.apply_status(0, body, CombatScript.BURN, 3.0, 2.0)
	_run(0.2)
	check(_looks.shows(body, CombatScript.BURN), "it burns")
	check(not _looks.shows(body, CombatScript.SOAK), "and only that")
	_world.combat._status_left.fill(0.0)
	_run(0.15)
	check(not _looks.shows(body, CombatScript.BURN), "run out: it shows no more")
	check_equal(_looks.count, 1, "but dies down in motion")
	_run(1.0)
	check_equal(_looks.count, 0, "and is gone")


func test_every_status_is_drawn() -> void:
	for id in CombatScript.STATUSES:
		var body: Node2D = _body()
		# (A body freezes by its third chill.)
		for n in 3 if id == CombatScript.FREEZE else 1:
			_world.combat.apply_status(0, body, CombatScript.CHILL if id == CombatScript.FREEZE else id, 3.0, 25.0)
		_run(0.3)
		check(_looks.shows(body, id), "%s shows" % id)
		var st: int = CombatScript.STATUS_AT[id]
		for batch: int in [_looks._front_of[st], _looks._floor_of[st]]:
			check(batch < 0 or _looks._used[batch] > 0, "%s is drawn" % id)


## The screen split in four: a status is drawn in the views that see a body with it and in no other (each
## status's batch was a draw call in every view: 30 of a web frame's 290, 2026-12-26).
func test_a_status_is_drawn_only_in_the_views_that_see_it() -> void:
	var places: Array[Vector2] = [Vector2.ZERO, Vector2(3000.0, 0.0), Vector2(0.0, 3000.0), Vector2(3000.0, 3000.0)]
	var views := ViewBoxesScript.new()
	for at in places:
		views.add(Rect2(at - Vector2(300.0, 170.0), Vector2(600.0, 340.0)))
	var burning: Array[int] = [1, 3]
	for k in burning:
		var body: Node2D = _body()
		body.global_position = places[k]
		_world.combat.apply_status(0, body, CombatScript.BURN, 9.0, 2.0)
	var soaked: Node2D = _body()
	soaked.global_position = places[2]
	_world.combat.apply_status(0, soaked, CombatScript.SOAK, 9.0, 2.0)
	for i in 10:
		_looks.step(STEP, float(i) * STEP, views)
	var burn: int = BatchViewsScript.layer_of(1) | BatchViewsScript.layer_of(3)
	check_equal(_layers_of(CombatScript.BURN), PackedInt32Array([burn]), "the flames in the two views with a burning body")
	check_equal(_layers_of(CombatScript.SOAK), PackedInt32Array([BatchViewsScript.layer_of(2), BatchViewsScript.layer_of(2)]), "the water, on the body and under it, in the third alone")
	# It follows its body into another view in the frame it comes there.
	soaked.global_position = places[0]
	_looks.step(STEP, 1.0, views)
	check_equal(_layers_of(CombatScript.SOAK)[0], BatchViewsScript.layer_of(0), "walked into the first view: drawn there")
	# Just past every view's box (its row is still written): in every view, as a twin's part of the screen may show it.
	soaked.global_position = Vector2(300.0 + StatusLooksScript.MARGIN + 20.0, 0.0)
	_looks.step(STEP, 1.02, views)
	for layers: int in _layers_of(CombatScript.SOAK):
		check(layers != 0, "a batch that draws is on some view's layer")
	check_equal(BatchViewsScript.layers_of(PackedFloat32Array([10.0, 0.0, 0.0, 900.0, 0.0, 10.0, 0.0, 900.0]), 1, 8, views, 0.0), BatchViewsScript.ALL, "seen by none: on every view's")
	# One picture again: any of the world's.
	views.set_one(Rect2(-300.0, -170.0, 600.0, 340.0))
	_looks.step(STEP, 1.05, views)
	check_equal(_layers_of(CombatScript.SOAK)[0], ViewReadersScript.WORLD_LAYER, "in one picture it is on the world's layer")


## The visibility layers of status `id`'s batches that draw now.
func _layers_of(id: StringName) -> PackedInt32Array:
	var found := PackedInt32Array()
	var st: int = CombatScript.STATUS_AT[id]
	for batch: int in [_looks._front_of[st], _looks._floor_of[st]]:
		if batch >= 0 and _looks._nodes[batch].visible:
			found.append(_looks._nodes[batch].visibility_layer)
	return found


## A look let go while it still comes goes back the way it came: it is never all there for a frame.
func test_a_look_let_go_early_never_fills_out() -> void:
	var body: Node2D = _body()
	_world.combat.apply_status(0, body, CombatScript.HEX, 3.0, 25.0)
	_looks.step(0.016, 0.0, null)
	_looks.step(0.1, 0.0, null)
	_world.combat._status_left.fill(0.0)
	var front: int = _looks._front_of[CombatScript.STATUS_AT[CombatScript.HEX]]
	var was: float = 1.0
	for i in 60:
		_looks.ask_now()
		_looks.step(0.016, 0.0, null)
		if _looks.count == 0:
			break
		var phase: float = floorf(_looks._rows[front][10] / 32.0)
		check(phase <= was * 31.0 + 1.0 and phase < 31.0, "as drawn it only shrinks (%s)" % phase)
		was = phase / 31.0
	check_equal(_looks.count, 0, "and is gone")


## A new status is shown at the next step in a crowd too, however far the asking has come, and those
## asked after later are not let go meanwhile.
func test_a_new_status_shows_at_once_in_a_crowd() -> void:
	for i in 60:
		_world.combat.apply_status(0, _body(), CombatScript.BURN, 9.0, 1.0)
	_run(1.0)
	for i in 20:
		if _looks._next < _looks._told:
			break
		_looks.step(STEP, 0.0, null)
	check(_looks._next < _looks._told, "the asking is under way")
	var body: Node2D = _body()
	_world.combat.apply_status(0, body, CombatScript.HEX, 3.0, 25.0)
	_looks.ask_now()
	_looks.step(STEP, 0.0, null)
	check(_looks.shows(body, CombatScript.HEX), "shown at the next step")
	for i in 20:
		_looks.step(STEP, 0.0, null)
		check_equal(_looks.count, 61, "none let go")


## What a crowd's look is owed on its body is not taken for time it has been leaving.
func test_a_look_let_go_in_a_crowd_leaves_from_the_start() -> void:
	_world.combat.apply_status(0, _body(), CombatScript.HEX, 9.0, 25.0)
	_run(1.0)
	check_equal(_looks.count, 1, "it shows")
	_world.combat._status_left.fill(0.0)
	for i in 20:
		if _looks._at[0] < 0:
			break
		_looks._owed[0] = 0.05
		_looks.step(STEP, 0.0, null)
	check(_looks._gone[0] <= STEP / _looks._looks[_looks._st[0]].leaves + 0.001, "a frame gone (%s)" % _looks._gone[0])


## Another picture on the same body (a player's staff swapped) is measured anew.
func test_a_swapped_picture_is_measured_anew() -> void:
	var body: Node2D = _body()
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	body.add_child(sprite)
	var bodies := StatusBodiesScript.new()
	var kinds: PackedInt32Array = PackedInt32Array()
	for size: Vector2i in [Vector2i(8, 40), Vector2i(30, 40)]:
		var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		sprite.texture = ImageTexture.create_from_image(image)
		bodies.begin_frame(1)
		kinds.append(bodies.kind[bodies.line_of(body)])
	check(kinds[0] != kinds[1], "its outline is the new one's")


func test_a_look_comes_and_never_jumps() -> void:
	var body: Node2D = _body()
	_world.combat.apply_status(0, body, CombatScript.BURN, 3.0, 2.0)
	var was: float = 0.0
	for i in 20:
		_looks.step(1.0 / 60.0, 0.0, null)
		check(_looks._shown[0] - was <= 1.0 / 60.0 / 0.05 + 0.001, "a frame's step of its coming at most")
		was = _looks._shown[0]
	check(was > 0.9, "and there it is")


func test_a_body_freed_lets_its_looks_go() -> void:
	var body: Node2D = _body()
	_world.combat.apply_status(0, body, CombatScript.BURN, 9.0, 2.0)
	_run(0.3)
	_world.combat.unregister_actor(body)
	body.free()
	_run(1.5)
	check_equal(_looks.count, 0, "nothing is left of a freed body's")


func test_a_new_room_leaves_what_was_going() -> void:
	var stays: Node2D = _body()
	var goes: Node2D = _body()
	_world.combat.apply_status(0, stays, CombatScript.HEX, 9.0, 25.0)
	_world.combat.apply_status(0, goes, CombatScript.HEX, 9.0, 25.0)
	_run(0.3)
	_world.combat.unregister_actor(goes)
	_run(0.15)
	check_equal(_looks.count, 2, "one on, one going")
	_looks.leave_world()
	check_equal(_looks.count, 1, "the one going stays behind")
	check(_looks.shows(stays, CombatScript.HEX), "and the other goes with its body")


func test_with_three_on_a_body_only_the_strongest_is_full() -> void:
	var crowded: Node2D = _body()
	var plain: Node2D = _body()
	_world.combat.apply_status(0, crowded, CombatScript.HEX, 9.0, 25.0)
	_world.combat.apply_status(0, plain, CombatScript.HEX, 9.0, 25.0)
	_world.combat.apply_status(0, crowded, CombatScript.STATIC, 9.0, 60.0)
	_run(0.5)
	check_equal(_small_ones(), 0, "two on one body: both in full")
	_world.combat.apply_status(0, crowded, CombatScript.GUST, 9.0, 40.0)
	_run(0.6)
	check_equal(_small_ones(), 2, "three: two in their smallest form")
	for i in _looks.count:
		if _looks._body[i] == plain.get_instance_id():
			check_equal(_looks._small[i], 0.0, "another body's is as it was")


func test_a_prop_that_asks_for_it_burns_low() -> void:
	var tower: Actor = _world.prop(Vector2(40, 0))
	var other: Actor = _world.prop(Vector2(90, 0))
	tower.prop = PropBase.new()
	tower.prop.statuses_small = true
	for body: Actor in [tower, other]:
		_world.combat.apply_status(0, body, CombatScript.BURN, 9.0, 6.0)
	_run(0.6)
	check_equal(_looks.count, 2, "both burn")
	for i in _looks.count:
		check_equal(_looks._small[i], 1.0 if _looks._body[i] == tower.get_instance_id() else 0.0, "small on the one that asks alone")


func _small_ones() -> int:
	var small: int = 0
	for i in _looks.count:
		small += 1 if _looks._small[i] >= 1.0 else 0
	return small


func test_more_statuses_than_there_is_room_for_are_left_out() -> void:
	for i in 300:
		_world.combat.apply_status(0, _body(), CombatScript.BURN, 9.0, 2.0)
	# (They are asked after some a frame.)
	_run(1.5)
	check_equal(_looks.count, StatusLooksScript.MOST, "at most MOST")


## In a crowd a body is measured every few frames, and its rows moved along in between: each row stays
## its own body's, as they move and as some are gone from among them.
func test_a_crowds_looks_stay_on_their_bodies() -> void:
	var bodies: Array[Actor] = []
	for i in 50:
		bodies.append(_world.actor(Vector2(20.0 * float(i), 7.0 * float(i)), [&"health", &"hurtbox"]))
		_world.combat.apply_status(0, bodies[i], CombatScript.SOAK, 9.0, 1.0)
	_run(3.0)
	check(_looks._detail < StatusLooksScript.ROUGH, "a crowd")
	var drawn: DrawnPlaces = _world.table.view.drawn
	var floor_batch: int = _looks._floor_of[CombatScript.STATUS_AT[CombatScript.SOAK]]
	var front_batch: int = _looks._front_of[CombatScript.STATUS_AT[CombatScript.SOAK]]
	var kept: int = 0
	for frame in 12:
		if frame == 5:
			bodies[10].free()
			bodies.remove_at(10)
		for i in bodies.size():
			bodies[i].set_place(bodies[i].place() + Vector2(3.0, -2.0 if i % 2 == 0 else 4.0))
			drawn.at[bodies[i].id] = bodies[i].place()
			drawn.now[bodies[i].id] = bodies[i].place()
			drawn.node_ids[bodies[i].id] = bodies[i].get_instance_id()
		_looks.step(0.016, 0.0, null, drawn)
		for i in _looks.count:
			kept += 1 if _looks._owed[i] > 0.0 else 0
		var rows: PackedFloat32Array = _looks._rows[floor_batch]
		var strays: int = 0
		for body in bodies:
			var near: float = INF
			for n in _looks._used[floor_batch]:
				near = minf(near, BodyView.drawn_of(body).distance_to(Vector2(rows[n * StatusLooksScript.STRIDE + 3], rows[n * StatusLooksScript.STRIDE + 7])))
			strays += 1 if near > 1.0 else 0
		check_equal(strays, 0, "frame %d: a puddle under every body" % frame)
		var fronts: PackedFloat32Array = _looks._rows[front_batch]
		var apart: int = 0
		for n in _looks._used[front_batch]:
			var off := Vector2(fronts[n * StatusLooksScript.STRIDE + 3] - rows[n * StatusLooksScript.STRIDE + 3], fronts[n * StatusLooksScript.STRIDE + 7] - rows[n * StatusLooksScript.STRIDE + 7])
			off -= Vector2(fronts[3] - rows[3], fronts[7] - rows[7])
			apart += 1 if off.length() > 1.0 else 0
		check_equal(apart, 0, "frame %d: its drops over its puddle" % frame)
	check(kept > 200, "most of them only moved along (%d)" % kept)


## Every enemy and boss as its scene has it: its outline is measured from its art, and the box the looks
## keep clear holds its eyes.
func test_every_body_is_measured() -> void:
	for folder: StringName in [&"enemies", &"bosses"]:
		for one: Resource in _world.registry.get_all(folder):
			var data := one as EnemyBase
			if data == null or data.scene == null:
				continue
			var body := data.scene.instantiate() as Actor
			body.data = data
			own(body)
			root.add_child(body)
			var bodies := StatusBodiesScript.new()
			bodies.begin_frame()
			var at: int = bodies.line_of(body)
			check(bodies.kind[at] > 0, "%s: measured from its art, no plain staff" % data.id)
			check(bodies.tail[at].y > bodies.head[at].y and bodies.widest[at] >= bodies.radius[at] * 0.99, "%s: foot under head, and as wide as it is" % data.id)
			var eyes: Rect2 = bodies.eyes[at]
			check(eyes.has_area() or data.id in NO_EYES or data.id in PLAIN, "%s: its eyes are found" % data.id)
			check(not eyes.has_area() or data.id not in PLAIN, "%s: it has eyes now: take it out of PLAIN" % data.id)
			# (As `status_look.gdshaderinc` makes it of the half width it is handed.)
			var kept: float = clampf(ceilf(eyes.size.x * 0.25), 0.0, 15.0) * 2.0
			check(not eyes.has_area() or absf(eyes.get_center().x - (bodies.tail[at].x + bodies.head[at].x) * 0.5) < 63.0, "%s: its eyes near enough its line to be told" % data.id)
			check(kept * 2.0 >= eyes.size.x and kept * 0.5 + 3.0 >= eyes.size.y * 0.5, "%s: the box kept clear (%s) holds its eyes (%s)" % [data.id, kept, eyes.size])


## A turned part's rows run aslant across the body's, so all of its pixels are looked at, not their ends.
func test_a_turned_part_is_measured_by_all_of_it() -> void:
	var image := Image.create_empty(20, 20, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var sprite := own(Sprite2D.new()) as Sprite2D
	var part := BodyPart.new()
	part.texture = ImageTexture.create_from_image(image)
	sprite.add_child(part)
	var outlines := BodyOutlinesScript.new()
	outlines._look_at(sprite, Transform2D.IDENTITY, true)
	check_equal(outlines._points.size(), 40, "level, the two ends of each row")
	outlines._points.clear()
	part.rotation = 0.4
	outlines._look_at(sprite, Transform2D.IDENTITY, true)
	check_equal(outlines._points.size(), 400, "turned, every pixel")


## An upright body's outline is measured from the ends of its art's rows alone (a boss of 24 parts stood the
## web's game still for up to 18 ms at its first status, 2026-12-25): the same as from every pixel of them.
func test_the_ends_of_the_rows_measure_a_body_as_all_of_it() -> void:
	var by_ends: int = 0
	var by_all: int = 0
	for folder: StringName in [&"enemies", &"bosses"]:
		for one: Resource in _world.registry.get_all(folder):
			var data := one as EnemyBase
			if data == null or data.scene == null:
				continue
			var body := own(data.scene.instantiate()) as Actor
			body.data = data
			root.add_child(body)
			var sprite := body.get_node_or_null(^"Sprite") as Sprite2D
			if sprite == null:
				continue
			var outlines := BodyOutlinesScript.new()
			var row: int = outlines.measure(7, sprite)
			by_ends += outlines._points.size()
			outlines._points.clear()
			outlines._look_at(sprite, Transform2D.IDENTITY, false)
			by_all += outlines._points.size()
			var whole: int = outlines._measure(Vector2.ZERO)
			check(row > 0 and whole > row, "%s: measured both ways" % data.id)
			check(outlines.tail[row] == outlines.tail[whole] and outlines.head[row] == outlines.head[whole], "%s: the same line" % data.id)
			check(outlines.common[row] == outlines.common[whole] and outlines.widest[row] == outlines.widest[whole], "%s: the same widths" % data.id)
			for band in BodyOutlinesScript.BANDS:
				check(outlines._image.get_pixel(band, row) == outlines._image.get_pixel(band, whole), "%s: band %d the same" % [data.id, band])
	check(by_ends * 3 < by_all, "from far fewer points (%d of %d)" % [by_ends, by_all])


func test_an_outline_is_as_wide_as_the_art() -> void:
	var image := Image.create_empty(20, 40, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(8, 0, 4, 20), Color.WHITE)
	image.fill_rect(Rect2i(0, 20, 20, 20), Color.WHITE)
	var sprite := own(Sprite2D.new()) as Sprite2D
	sprite.texture = ImageTexture.create_from_image(image)
	var outlines := BodyOutlinesScript.new()
	check_equal(outlines.row_of(7), -1, "not known yet")
	var row: int = outlines.measure(7, sprite)
	check_equal(outlines.row_of(7), row, "known from then on")
	check(absf(outlines.tail[row].y - outlines.head[row].y - 39.0) <= 1.0, "as tall as it")
	var data: Image = outlines._image
	var foot: Color = data.get_pixel(1, row)
	var top: Color = data.get_pixel(BodyOutlinesScript.BANDS - 2, row)
	check(foot.r > 0.2 and foot.g > 0.2, "broad at its foot, to both sides")
	check(top.r < 0.08 and top.g < 0.08, "thin at its top")


## A prop that shows what was done to it by its own state (`PropBase.statuses_shown`: a candle put out) has none drawn on it.
func test_a_prop_may_keep_its_statuses_to_itself() -> void:
	var shown: Dictionary[bool, bool] = {}
	for on: bool in [true, false] as Array[bool]:
		var data: PropBase = (load("res://content/props/hall_candle/hall_candle.tres") as PropBase).duplicate() as PropBase
		data.statuses_shown = on
		var prop: Actor = _world.add(PropBody.make(data), Vector2(200.0, 200.0))
		_world.combat.apply_status(0, prop, &"hex", 3.0, 2.0)
		_run(0.2)
		shown[on] = _looks.shows(prop, &"hex")
		check_equal(StatusLooksScript.shows_on(prop), on, "asked of the prop")
	check_equal(shown[true], true, "as over any body")
	check_equal(shown[false], false, "nothing over it")


## A body burns in the same pattern in every run: by its place in the actor table, not by its instance id, which every object
## made before it moves (2026-12-27: a change of the rooms' pictures drew 34 screenshots' flames anew).
func test_a_bodys_pattern_is_the_same_whatever_was_made_before_it() -> void:
	var patterns: Dictionary[int, bool] = {}
	for n in 5:
		var prop: Actor = _world.add(PropBody.make(load("res://content/props/crate/crate.tres") as PropBase), Vector2(80.0 * n, 200.0))
		_world.combat.apply_status(0, prop, &"burn", 3.0, 2.0)
		_run(0.1)
		var i: int = _looks._body.find(prop.get_instance_id())
		check(i >= 0 and i < _looks.count, "crate %d burns" % n)
		if i < 0:
			return
		# As the shader reads it (status_look.gdshaderinc, `seed`).
		var rows: PackedFloat32Array = _looks._rows[_looks._front_of[_looks._st[i]]]
		var drawn: int = floori(rows[_looks._front_row[i] * StatusLooksScript.STRIDE + 9] / 64.0) % StatusLooksScript.PATTERNS
		check_equal(drawn, prop.id % StatusLooksScript.PATTERNS, "crate %d drawn by its actor id" % n)
		patterns[drawn] = true
	check_equal(patterns.size(), 5, "bodies beside each other differ")
	check_equal(StatusLooksScript.pattern_of(-1, 8 * 5), 5, "no actor's: by its instance id")
