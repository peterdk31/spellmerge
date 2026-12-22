extends "res://tests/support/suite.gd"
## The looks of a body that hovers (`LeapLook`) and of one that fades out and in again elsewhere
## (`fade_look.gd`; graveyard GY13), drawn from their state: smooth from frame to frame, never a jump,
## and the body's node left alone.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const FadeLookScript := preload("res://gameplay/feel/fade_look.gd")
const HoverEndLookScript := preload("res://gameplay/feel/hover_end_look.gd")
const BodyShadowsScript := preload("res://gameplay/feel/body_shadows.gd")
const FALLEN: EnemyBase = preload("res://content/enemies/fallen_fire/fallen_fire.tres")
const FRAME: float = 1.0 / 60.0

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))


func after_each() -> void:
	fx.free_all()


func _body(hovers: bool, fades: bool) -> Actor:
	var data: EnemyBase = Fixture.staffed([])
	data.relics = Array([&"trailing_hem"] if hovers else [], TYPE_STRING_NAME, &"", null)
	if fades:
		data.profile = Fixture.exact().duplicate() as AIProfile
		data.profile.fade = FadeMove.new()
		data.profile.fade.clearance = 0.0
	var body: Actor = fx.imp(Vector2(200.0, 200.0), data)
	body.drive(null)
	return body


func test_a_hovering_body_floats_and_bobs() -> void:
	var look := LeapLook.new()
	var body: Actor = _body(true, false)
	for i in 40:
		body.tick_step(FRAME)
	look.step(fx.actors, null, FRAME)
	check(look.height_of(body) >= LeapLook.HOVER - LeapLook.BOB, "seen standing it is up already: %s" % look.height_of(body))
	var low: float = INF
	var high: float = 0.0
	var last: float = look.height_of(body)
	for i in int(LeapLook.BOB_SECONDS / FRAME) + 1:
		look.step(fx.actors, null, FRAME)
		var now: float = look.height_of(body)
		check(absf(now - last) < 0.2, "a smooth bob: %s after %s" % [now, last])
		last = now
		low = minf(low, now)
		high = maxf(high, now)
	check(high - low > LeapLook.BOB * 1.8, "up and down: %s to %s" % [low, high])
	check_equal(body.global_position, Vector2(200.0, 200.0), "its node stays")
	body.mover.hover_worn = false
	last = look.height_of(body)
	for i in 40:
		look.step(fx.actors, null, FRAME)
		check(absf(look.height_of(body) - last) < 0.8, "it sinks smoothly: %s after %s" % [look.height_of(body), last])
		last = look.height_of(body)
	check_equal(look.drawn(), 0, "one that hovers no more is on the floor")


func test_over_a_prop_it_is_drawn_over_it() -> void:
	var look := LeapLook.new()
	var body: Actor = _body(true, false)
	look.step(fx.actors, null, FRAME)
	check_equal(fx.actors.view.drawn.lower[body.id], 0.0, "on clear floor it is sorted where it stands")
	fx.projectiles.grid().set_footprint(200, body.place() + Vector2(0.0, 4.0), Vector2(32.0, 16.0), 0.0)
	body.tick_step(FRAME)
	check(body.mover.over_props, "over a prop's ground")
	look.step(fx.actors, null, FRAME)
	check(fx.actors.view.drawn.lower[body.id] > 32.0, "it is sorted past the prop's feet")
	check(look.height_of(body) < 10.0, "and drawn no higher for it")
	fx.projectiles.grid().set_footprint(200, Vector2.ZERO, Vector2.ZERO, 0.0)
	body.tick_step(FRAME)
	look.step(fx.actors, null, FRAME)
	check_equal(fx.actors.view.drawn.lower[body.id], 0.0, "past it, where it stands again")


func test_it_rises_as_its_spawn_ends() -> void:
	var look := LeapLook.new()
	var body: Actor = _body(true, false)
	body.spawn_left = 0.5
	look.step(fx.actors, null, FRAME)
	check_equal(look.height_of(body), 0.0, "its spawn is its style's to draw")
	body.spawn_left = 0.0
	var last: float = 0.0
	for i in 40:
		look.step(fx.actors, null, FRAME)
		check(absf(look.height_of(body) - last) < 0.8, "it eases up: %s after %s" % [look.height_of(body), last])
		last = look.height_of(body)
	check(last >= LeapLook.HOVER - LeapLook.BOB, "to its height: %s" % last)


func test_a_fade_is_smooth_and_glows_where_it_will_appear() -> void:
	var look := FadeLookScript.new()
	root.add_child(look)
	var cues: Array = []
	look.play_cue = func(id: StringName, _actor: int, at: Vector2) -> void: cues.append([id, at])
	var body: Actor = _body(false, true)
	look.step(fx.actors)
	check_equal(look.drawn(), 0, "whole, nothing is drawn")
	body.fade.rested = 100.0
	check(body.fade.start(body.data.profile.fade), "it starts")
	var last: float = 1.0
	var width: float = 0.0
	var glowed: int = 0
	for i in 200:
		body.tick_step(FRAME)
		look.step(fx.actors)
		var shown: float = body.seen.fade_shown()
		check(absf(shown - last) < 0.1, "it fades: %s after %s" % [shown, last])
		last = shown
		var now: float = 0.0
		if look.glows() > 0:
			glowed += 1
			now = look.glow(0).region_rect.size.x - 2.0 * FadeLookScript.GLOW_EDGE
			check_equal(look.glow(0).position, body.place().round(), "the glow is where it will be")
		check(absf(now - width) <= 8.0, "the glow opens and closes: %s after %s" % [now, width])
		width = now
		if not body.fade.is_fading():
			break
	check(glowed > 40, "it glows while it is gone: %d frames" % glowed)
	check_equal(cues.size(), 2, "two cues: %s" % [cues])
	if cues.size() == 2:
		check(cues[0][0] == &"vanish" and cues[0][1] == Vector2(200.0, 200.0), "it goes where it stood")
		check(cues[1][0] == &"appear" and cues[1][1] == body.place(), "it comes where it is")
	look.step(fx.actors)
	check_equal(look.drawn(), 0, "whole again it is its own")
	check_equal(look.glows(), 0, "and the glow is gone")
	look.free()


func test_the_glow_of_one_that_dies_while_gone_closes() -> void:
	var look := FadeLookScript.new()
	root.add_child(look)
	var body: Actor = _body(false, true)
	body.fade.rested = 100.0
	body.fade.start(body.data.profile.fade)
	for i in 70:
		body.tick_step(FRAME)
		look.step(fx.actors, null, FRAME)
	check(body.is_gone() and look.glows() == 1, "it glows")
	var width: float = look.glow(0).region_rect.size.x
	body.die(-1)
	var frames: int = 0
	for i in 60:
		look.step(fx.actors, null, FRAME)
		if look.glows() == 0:
			break
		frames += 1
		var now: float = look.glow(0).region_rect.size.x
		check(now <= width and width - now <= 6.0, "it closes: %s after %s" % [now, width])
		width = now
	check(frames >= 10, "over some frames: %d" % frames)
	check_equal(look.drawn(), 0, "and the body is let go")
	look.free()


func test_a_hoverer_far_from_every_view_is_let_go() -> void:
	var look := LeapLook.new()
	var body: Actor = _body(true, false)
	for i in 40:
		body.tick_step(FRAME)
	look.step(fx.actors, null, FRAME)
	check_equal(look.drawn(), 1, "drawn up")
	var near := LeapLook.NearBodiesScript.new()
	near.count = 0
	look.step(fx.actors, near, FRAME)
	check_equal(look.drawn(), 0, "far, it is let go")
	look.step(fx.actors, null, FRAME)
	check(look.height_of(body) >= LeapLook.HOVER - LeapLook.BOB, "and near again it is up already")


func test_a_machine_that_joins_in_the_middle_draws_it_as_it_is() -> void:
	var body: Actor = _body(false, true)
	body.fade.rested = 100.0
	body.fade.start(body.data.profile.fade)
	while not body.is_gone():
		body.tick_step(FRAME)
	for i in 20:
		body.tick_step(FRAME)
	var look := FadeLookScript.new()
	root.add_child(look)
	var cues: Array = []
	look.play_cue = func(id: StringName, _actor: int, _at: Vector2) -> void: cues.append(id)
	look.step(fx.actors)
	check(look.glows() == 1 and cues.is_empty(), "its glow, and no cue it did not see")
	look.free()


## A hover for a while (a relic's, `Mover.hover_for`): it eases up, dips as its end comes, with a ring that
## closes under it, and sinks to the floor after: no step of it a jump.
func test_a_hover_for_a_while_rises_warns_and_sinks_smoothly() -> void:
	var look := LeapLook.new()
	var sign := HoverEndLookScript.new()
	root.add_child(sign)
	var body: Actor = _body(false, false)
	look.step(fx.actors, null, FRAME)
	check_equal(look.height_of(body), 0.0, "on its feet")
	body.mover.hover_for(3.0)
	var last: float = 0.0
	var width: float = 0.0
	var signed_from: float = 0.0
	var highest: float = 0.0
	var lowest_warned: float = INF
	for i in 300:
		body.tick_step(FRAME)
		look.step(fx.actors, null, FRAME)
		sign.step(fx.actors, null, FRAME)
		var now: float = look.height_of(body)
		check(absf(now - last) < 1.0, "it moves smoothly: %s after %s (frame %d)" % [now, last, i])
		last = now
		highest = maxf(highest, now)
		var ring: float = 0.0
		if sign.rings() > 0:
			if signed_from == 0.0:
				signed_from = body.mover.hover_left
			ring = sign.ring(0).region_rect.size.x - 2.0 * HoverEndLookScript.RING_EDGE
			if body.mover.hover_left > 0.1:
				lowest_warned = minf(lowest_warned, now)
			check_equal(sign.ring(0).position, body.place().round(), "the ring lies under it")
		check(absf(ring - width) <= 8.0, "the ring opens and closes: %s after %s" % [ring, width])
		width = ring
	check(highest > LeapLook.HOVER - 0.1, "up at its height: %s" % highest)
	check(signed_from > 1.0 and signed_from <= HoverEndLookScript.WARN, "the sign begins about a second before its end: %s" % signed_from)
	check(lowest_warned < LeapLook.HOVER * 0.6, "it dips: %s" % lowest_warned)
	check(not body.hovers() and look.height_of(body) == 0.0 and look.drawn() == 0 and sign.rings() == 0, "down on its feet, nothing left drawn")
	sign.free()


## The warning cut short: a relic put on, another hover begun, the relic off with little time left, the
## body downed. The dip and the ring ease to what they are now.
func test_a_warning_cut_short_is_smooth() -> void:
	var cuts: Dictionary[String, Callable] = {
		"worn": func(body: Actor) -> void: body.mover.hover_worn = true,
		"again": func(body: Actor) -> void: body.mover.hover_for(3.0),
		"taken off": func(body: Actor) -> void: body.mover.hover_worn = false,
		"over": func(body: Actor) -> void: body.mover.drop(),
	}
	for cut: String in cuts:
		var look := LeapLook.new()
		var sign := HoverEndLookScript.new()
		root.add_child(sign)
		var body: Actor = _body(false, false)
		body.mover.hover_worn = cut == "taken off"
		body.mover.hover_for(1.5)
		var last: float = 0.0
		var width: float = 0.0
		var warned: bool = false
		look.step(fx.actors, null, FRAME)
		for i in 90:
			if i == 55:
				warned = sign.rings() > 0
				cuts[cut].call(body)
			body.tick_step(FRAME)
			look.step(fx.actors, null, FRAME)
			sign.step(fx.actors, null, FRAME)
			var now: float = look.height_of(body)
			var ring: float = sign.ring(0).region_rect.size.x - 2.0 * HoverEndLookScript.RING_EDGE if sign.rings() > 0 else 0.0
			check(absf(now - last) < 1.6 and absf(ring - width) <= 10.0, "%s, frame %d: height %s after %s, ring %s after %s" % [cut, i, now, last, ring, width])
			last = now
			width = ring
		check(warned != (cut == "taken off"), "%s: cut in the warning" % cut)
		sign.free()
		body.queue_free()
		await root.get_tree().process_frame


func test_a_machine_that_joins_in_the_middle_of_a_hover_draws_it_as_it_is() -> void:
	var body: Actor = _body(false, false)
	body.mover.hover_for(3.0)
	for i in 15:
		body.tick_step(FRAME)
	var look := LeapLook.new()
	look.step(fx.actors, null, FRAME)
	check(look.height_of(body) > 2.0 and look.height_of(body) < 5.0, "half way up: %s" % look.height_of(body))
	for i in 100:
		body.tick_step(FRAME)
	look = LeapLook.new()
	look.step(fx.actors, null, FRAME)
	check(look.height_of(body) >= LeapLook.HOVER - LeapLook.BOB - 0.1, "all the way up: %s" % look.height_of(body))


func test_one_that_hovers_for_good_shows_no_end() -> void:
	var sign := HoverEndLookScript.new()
	root.add_child(sign)
	_body(true, false)
	sign.step(fx.actors)
	check_equal(sign.rings(), 0, "no ring")
	sign.free()


## A Fallen Staff (GY7: planted in the ground) beside one that hovers and one that fades: neither
## look lifts it, clears it or gives it a shadow, all through the other's fade.
func test_a_planted_body_stays_as_it_is_beside_them() -> void:
	var leap := LeapLook.new()
	var shadows := BodyShadowsScript.new(0)
	root.add_child(own(shadows))
	var planted: Actor = fx.enemy(FALLEN.scene, FALLEN, Vector2(100.0, 200.0))
	planted.drive(null)
	var hovering: Actor = _body(true, false)
	var fading: Actor = _body(false, true)
	fading.fade.rested = 100.0
	check(fading.fade.start(fading.data.profile.fade), "it starts")
	var sprite := planted.get_node(^"Sprite") as Sprite2D
	var fewest: int = 9
	for i in 200:
		for body: Actor in [planted, hovering, fading]:
			body.tick_step(FRAME)
		leap.step(fx.actors, null, FRAME)
		shadows.step(fx.actors, float(i) * FRAME, Rect2(), null)
		fewest = mini(fewest, shadows.count)
		check(not shadows._shown.slice(0, shadows._shown_count).has(planted.id), "no shadow under the planted one")
		check_equal(leap.height_of(planted), 0.0, "nor is it lifted")
		check(planted.seen.fade_shown() == 1.0 and sprite.offset == Vector2.ZERO, "it shows whole, where it stands")
		if not fading.fade.is_fading():
			break
	check(leap.height_of(hovering) > 0.0, "the other hovers")
	check_equal(planted.place(), Vector2(100.0, 200.0), "and it has not moved")
	check_equal(fewest, 2, "while one is gone, the hovering one and the wizard alone have a shadow")
