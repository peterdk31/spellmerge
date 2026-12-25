extends "res://tests/support/suite.gd"
## The looks of a body that hovers (`LeapLook`) and of one that fades out and in again elsewhere
## (`fade_look.gd`; graveyard GY13), drawn from their state: smooth from frame to frame, never a jump,
## and the body's node left alone.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const FadeLookScript := preload("res://gameplay/feel/fade_look.gd")
const GlimmerSwarmScript := preload("res://gameplay/feel/glimmer_swarm.gd")
const BodyDissolveScript := preload("res://gameplay/feel/body_dissolve.gd")
const HoverEndLookScript := preload("res://gameplay/feel/hover_end_look.gd")
const BodyShadowsScript := preload("res://gameplay/feel/body_shadows.gd")
const FALLEN: EnemyBase = preload("res://content/enemies/fallen_fire/fallen_fire.tres")
const FRAME: float = 1.0 / 60.0

var fx: Fixture


## Drives a body right.
class Walker:
	extends ActorController

	func think(actor: Actor, _delta: float) -> void:
		actor.intent.move = Vector2.RIGHT


func before_each() -> void:
	fx = Fixture.new(root)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))


func after_each() -> void:
	fx.free_all()


func _body(hovers: bool, fades: bool) -> Actor:
	var data: EnemyBase = Fixture.staffed([])
	data.relics = Array(([&"trailing_hem"] if hovers else []) + ([&"glimmer_cape"] if fades else []), TYPE_STRING_NAME, &"", null)
	var body: Actor = fx.imp(Vector2(200.0, 200.0), data)
	body.drive(null)
	return body


## A vanish slow enough to look at.
func _move() -> FadeMove:
	var move := FadeMove.new()
	move.out_seconds = 0.6
	move.glow_seconds = 0.8
	move.in_seconds = 0.4
	return move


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


func _fade_look() -> FadeLookScript:
	var look := FadeLookScript.new()
	root.add_child(own(look))
	return look


## Out, away steered along, and in again: no glimmer jumps, all of them are home when the body is whole.
func test_a_fade_is_smooth_and_its_swarm_is_where_it_will_appear() -> void:
	var look: FadeLookScript = _fade_look()
	var body: Actor = _body(false, true)
	var walker := Walker.new()
	body.drive(walker)
	look.step(fx.actors, null, FRAME)
	check_equal(look.drawn(), 0, "whole, nothing is drawn")
	check(body.fade.start(_move()), "it starts")
	var last := PackedVector2Array()
	var loose: PackedFloat32Array = PackedFloat32Array()
	var away: int = 0
	var narrowest: float = INF
	var widest: float = 0.0
	var reach: float = -1.0
	for i in 200:
		body.tick_step(FRAME)
		look.step(fx.actors, null, FRAME)
		var swarm: GlimmerSwarmScript = look.swarm_of(body)
		if swarm == null:
			break
		check(reach < 0.0 or absf(swarm.reach() - reach) < 1.0, "the swarm draws in smoothly (frame %d): %s after %s" % [i, swarm.reach(), reach])
		reach = swarm.reach()
		if last.is_empty():
			last.resize(swarm.count())
			loose.resize(swarm.count())
			for at in swarm.count():
				check(swarm.loose(at) < 0.1, "it begins at its place in the body")
				last[at] = swarm.place(at)
		for at in swarm.count():
			var now: Vector2 = swarm.place(at)
			check(now.distance_to(last[at]) < 9.0, "glimmer %d moves smoothly (frame %d): %s after %s" % [at, i, now, last[at]])
			check(absf(swarm.loose(at) - loose[at]) < 0.25, "and shows and goes smoothly: %s after %s" % [swarm.loose(at), loose[at]])
			last[at] = now
			loose[at] = swarm.loose(at)
		if body.is_gone():
			away += 1
			check_equal(swarm.feet, body.place(), "the swarm is where it will be")
			narrowest = minf(narrowest, swarm.reach())
			widest = maxf(widest, swarm.reach())
			for at in swarm.count():
				check(now_near(swarm, at, body), "glimmer %d keeps with it" % at)
	check(away > 40, "it is away a while: %d frames" % away)
	check(body.place().x > 260.0, "and went where it was steered: %s" % body.place())
	check(narrowest < widest * 0.7, "the swarm draws in before it comes back: %s of %s" % [narrowest, widest])
	for at in loose.size():
		check(loose[at] < 0.1, "glimmer %d is home at the end: %s" % [at, loose[at]])
	check_equal(look.drawn(), 0, "whole again it is its own")
	body.drive(null)
	walker.free()


static func now_near(swarm: GlimmerSwarmScript, at: int, body: Actor) -> bool:
	return swarm.place(at).distance_to(body.place()) < 80.0


## What it is drawn with goes through the dissolve, what has a material of its own does not and grows clear,
## a hit's flash is no own material, a body of light is left to its own shader; no node is written.
func test_what_a_body_is_made_of_comes_apart() -> void:
	var look: FadeLookScript = _fade_look()
	var body: Actor = _body(false, true)
	var glow := Sprite2D.new()
	glow.material = CanvasItemMaterial.new()
	body.add_child(glow)
	var flashed := Sprite2D.new()
	flashed.material = ShaderMaterial.new()
	flashed.material.set_meta(StaffForms.HIT_FLASH, true)
	body.add_child(flashed)
	var lit := Sprite2D.new()
	lit.material = ShaderMaterial.new()
	lit.material.set_meta(ActorLook.PASSING, true)
	body.add_child(lit)
	var light := SpiritBody.new()
	light.material = ShaderMaterial.new()
	body.get_node(^"Sprite").add_child(light)
	var piece := Sprite2D.new()
	light.add_child(piece)
	var echo := Sprite2D.new()
	echo.material = ShaderMaterial.new()
	light.add_child(echo)
	var sprite := body.get_node(^"Sprite") as Sprite2D
	var material: Material = sprite.material
	body.fade.start(_move())
	for i in 20:
		body.fade.step(FRAME)
	look.step(fx.actors, null, FRAME)
	var dissolve: BodyDissolveScript = look.dissolve_of(body)
	check(dissolve._items.has(sprite) and dissolve._items.has(flashed) and dissolve._items.has(lit) and dissolve._items.has(piece), "its sprites come apart")
	check(dissolve._own == ([glow] as Array[CanvasItem]), "its glow grows clear, its light is left alone: %s" % [dissolve._own])
	check(not dissolve._items.has(light) and not dissolve._items.has(echo), "a body of light has its own")
	check(is_equal_approx(dissolve.material.get_shader_parameter(&"gone"), 1.0 - body.seen.fade_shown()), "as far as it has faded")
	check(sprite.material == material and glow.self_modulate == Color.WHITE and body.modulate == Color.WHITE, "no node is written")
	body.fade.cancel()
	for i in 60:
		body.fade.step(FRAME)
	look.step(fx.actors, null, FRAME)
	check_equal(dissolve.items(), 0, "whole again, it is let go")


## A foe's glimmers leave it in its body's colour; a swarm is the colour of its body's spells.
func test_its_colours() -> void:
	var look: FadeLookScript = _fade_look()
	var body: Actor = _body(false, true)
	body.fade.start(_move())
	for i in 5:
		body.tick_step(FRAME)
	look.step(fx.actors, null, FRAME)
	var swarm: GlimmerSwarmScript = look.swarm_of(body)
	check_equal(swarm.tint, FadeLookScript.ProjectileManagerScript.ramp_light(fx.actors.view.ramp_of(body.id)), "its spells'")
	check_equal(swarm.body_tint, body.data.hit_color, "its body's")


func test_the_swarm_of_one_that_dies_while_gone_goes_out() -> void:
	var look: FadeLookScript = _fade_look()
	var body: Actor = _body(false, true)
	body.fade.start(_move())
	for i in 70:
		body.tick_step(FRAME)
		look.step(fx.actors, null, FRAME)
	check(body.is_gone() and look.drawn() == 1, "it drifts")
	body.die(-1)
	var last: float = 1.0
	var frames: int = 0
	for i in 60:
		look.step(fx.actors, null, FRAME)
		check_equal(look.drawn(), 0, "the body is let go")
		if look.swarms_left().is_empty():
			break
		frames += 1
		var now: float = look.swarms_left()[0].left()
		check(now <= last and last - now < 0.1, "it goes out: %s after %s" % [now, last])
		last = now
	check(frames >= 15 and last < 0.1, "over some frames: %d" % frames)


func test_a_machine_that_joins_in_the_middle_draws_it_as_it_is() -> void:
	var body: Actor = _body(false, true)
	body.fade.start(_move())
	while not body.is_gone():
		body.tick_step(FRAME)
	for i in 20:
		body.tick_step(FRAME)
	var look: FadeLookScript = _fade_look()
	look.step(fx.actors, null, FRAME)
	var swarm: GlimmerSwarmScript = look.swarm_of(body)
	check(swarm != null and swarm.gone == 1.0 and swarm.feet == body.place(), "its swarm, where it is")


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
	check(fading.fade.start(_move()), "it starts")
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
