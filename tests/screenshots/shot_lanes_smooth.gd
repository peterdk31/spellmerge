extends "res://tests/support/screenshot.gd"
## A cast warning's start and end (gameplay/feel/lanes.gd; the owner, 2026-12-02, "Smooth": none
## comes or goes in one frame), frames in a row of strays in the hub, player 1's wizard their target:
##
## - `lane_<kind>_open`, `lane_<kind>_end` for `shot` (the Cinder Rod's bolt), `cone` (the
##   Spitter's spray) and `dash` (the Splinter's pass, on the floor): one frame a row, top to
##   bottom. `_open`: the frame before its wind-up begins, then the lane out from its caster's end
##   to its reach, its arrowhead at its front. `_end`: the last frames of its wind-up, the lane
##   whole, then its tail running forward into its arrowhead, which stays where it is, then gone.
## - `ring_hop_open`, `ring_leap_open`: the Tomb Cudgel's hop (a plain leap: the ring where it will
##   land) and its big homing leap (the ring round its feet), one frame a column: the frame before
##   its wind-up begins, then the ring out from its middle to its width.
## (A ring's end is `tomb_cudgel_hop_ring_end` and `tomb_cudgel_leap_ring_end`, shot_tomb_cudgel.gd.)

const ROD := preload("res://content/enemies/ember_imp/ember_imp.tres")
const SPITTER := preload("res://content/enemies/spitter/spitter.tres")
const SPLINTER := preload("res://content/enemies/splinter/splinter.tres")
const CUDGEL := preload("res://content/enemies/tomb_cudgel/tomb_cudgel.tres")
## The frames in a row of a start: before the wind-up begins, and from then on.
const OPEN_BEFORE: int = 1
const OPEN_AFTER: int = 10
## The frames in a row of an end: before the cast leaves, and from then on.
const END_BEFORE: int = 2
const END_AFTER: int = 10
## The half height of a lane's frame, and the half size of a ring's (layout pixels).
const LANE_HALF: int = 30
const RING_HALF: Vector2i = Vector2i(52, 44)
## How far past each end of a lane its frame shows.
const PAST: float = 26.0
## How far east of where it lands in the hub the wizard is set (the island's ground reaches about
## 256 px west of the landing on its row, and the hop starts 300 px west of the wizard).
const EAST_STEP: Vector2 = Vector2(96.0, 0.0)


func take() -> void:
	if not need(["PlayerInput", "Flow", "Events", "Feel"]):
		return
	var flow: Node = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	EventBus.of(root).emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	# The hub is a small island (hub awakening HA4): the wizard steps east, so the hop's start,
	# 300 px to its west, stands on its ground and not over the void.
	Actor.set_place_of(wizard, wizard.global_position + EAST_STEP)
	await settle(10)
	# Regular foes' lines are off unless the player asks for them (`TelegraphLanes`).
	EventBus.of(root).enemy_telegraphs_changed.emit(true)
	await _lane(wizard, ROD, 0, 90.0, "shot")
	await _lane(wizard, SPITTER, 0, 50.0, "cone")
	await _lane(wizard, SPLINTER, 0, 70.0, "dash")
	await _ring(wizard, 1, 300.0, "hop")
	await _ring(wizard, 0, 110.0, "leap")
	EventBus.of(root).enemy_telegraphs_changed.emit(false)


## The stray `data`, `from` pixels left of the wizard, winds up its staff `staff`: its lane's start
## and its end, a frame a row.
func _lane(wizard: Actor, data: EnemyBase, staff: int, from: float, kind: String) -> void:
	var body: Actor = _stray(data, wizard.global_position - Vector2(from, 0.0))
	var winding: Callable = func() -> bool: return body.caster.is_winding(staff)
	var opening: Array[Image] = await _round(winding, OPEN_BEFORE, OPEN_AFTER, 400)
	if opening.is_empty():
		fail("%s: it did not wind up" % kind)
		return
	# The lane as it is now, whole: from its caster's staff to its reach along its aim.
	var lanes: Node = root.get_node("Feel").call("lanes") as Node
	var sprite: Sprite2D = lanes.call("sprite_of", body.id) as Sprite2D
	if sprite == null:
		fail("%s: its wind-up shows no lane" % kind)
		return
	var reach: float = float(lanes.call("reach_of", body.id))
	var way: Vector2 = Vector2.RIGHT.rotated(sprite.rotation)
	var middle: Vector2 = on_screen(sprite.global_position + way * reach * 0.5)
	var half := Vector2i(int(reach * 0.5 + PAST), LANE_HALF)
	save(_stack(opening, middle, half), "lane_%s_open" % kind)
	var ending: Array[Image] = await _round(func() -> bool: return not body.caster.is_winding(staff), END_BEFORE, END_AFTER, 200)
	if ending.is_empty():
		fail("%s: its cast did not leave" % kind)
		return
	save(_stack(ending, middle, half), "lane_%s_end" % kind)
	body.queue_free()
	await settle(40)


## The Tomb Cudgel, `from` pixels left of the wizard, winds up its staff `staff`: its ring's start,
## a frame a column.
func _ring(wizard: Actor, staff: int, from: float, kind: String) -> void:
	var body: Actor = _stray(CUDGEL, wizard.global_position - Vector2(from, 0.0))
	var opening: Array[Image] = await _round(func() -> bool: return body.caster.is_winding(staff), OPEN_BEFORE, OPEN_AFTER, 400)
	if opening.is_empty():
		fail("%s: it did not wind up" % kind)
		return
	var lanes: Node = root.get_node("Feel").call("lanes") as Node
	var sprite: Sprite2D = lanes.call("sprite_of", body.id) as Sprite2D
	if sprite == null:
		fail("%s: its wind-up shows no ring" % kind)
		return
	var at: Vector2 = on_screen(sprite.global_position)
	var moments: Array[Image] = []
	for image: Image in opening:
		moments.append(crop_round(image, at, RING_HALF))
	var strip: Image = Image.create_empty(moments[0].get_width() * moments.size(), moments[0].get_height(), false, moments[0].get_format())
	for i in moments.size():
		strip.blit_rect(moments[i], Rect2i(Vector2i.ZERO, moments[i].get_size()), Vector2i(moments[0].get_width() * i, 0))
	save(strip, "ring_%s_open" % kind)
	body.queue_free()
	await settle(40)


## Every frame in a row from `before` frames before `event` first holds to `after` frames from then
## on (the frame it holds in first). Empty when it does not hold within `most` frames.
func _round(event: Callable, before: int, after: int, most: int) -> Array[Image]:
	var frames: Array[Image] = []
	var held: int = -1
	for frame in most:
		frames.append(await grab())
		if held < 0 and event.call():
			held = frames.size() - 1
		if held < 0 and frames.size() > before:
			frames.pop_front()
		if held >= 0 and frames.size() >= held + after:
			return frames
	frames.clear()
	return frames


## `frames` one under the other, in their order, each cropped to `half` round the screen point `at`.
func _stack(frames: Array[Image], at: Vector2, half: Vector2i) -> Image:
	var first: Image = crop_round(frames[0], at, half)
	var stack: Image = Image.create_empty(first.get_width(), first.get_height() * frames.size(), false, first.get_format())
	for i in frames.size():
		var row: Image = crop_round(frames[i], at, half)
		stack.blit_rect(row, Rect2i(Vector2i.ZERO, row.get_size()), Vector2i(0, first.get_height() * i))
	return stack


## The enemy `data` at `at` in the hub, playing by its own profile.
func _stray(data: EnemyBase, at: Vector2) -> Actor:
	var body := data.scene.instantiate() as Actor
	body.data = data
	(body.get_node(^"AIController") as AIController).profile = data.profile
	root.add_child(body)
	body.set_place(at)
	return body
