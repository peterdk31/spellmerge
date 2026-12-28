extends "res://tests/support/screenshot.gd"
## The stagger meter (gameplay/combat/README.md, "Stagger"; the owner's decision of 2026-12-07), in
## the hub, player 1's wizard the strays' target:
##
## - `stagger_fizzle`: the Cinder Rod's bolt winding up, its lane whole, then hit past its mark: its
##   lane breaks apart where it is and `wind_broken` puffs on its staff tip, one frame a row.
## - `stagger_settle`: a Rod holding a slam, its hammer raised in the wind-up, then hit past its
##   mark: its staff eases back to rest from where it was (`StaffPoses.settle`), a frame every three
##   frames, one row each.
## - `stagger_bar`: a stray whose meter is half full, its Gold bar under its feet; and
##   `stagger_bar_panel`, player 1's corner panel with the Gold stagger line under its health.
## - `stagger_dazed`: the Old Broom dazed by a full meter, the sparks over its head, frames a row
##   (`stagger_dazed_wide`: the whole picture, with the boss bar's stagger line).

const ROD := preload("res://content/enemies/ember_imp/ember_imp.tres")
const BROOM := preload("res://content/bosses/old_broom/old_broom.tres")
const EAST_STEP: Vector2 = Vector2(96.0, 0.0)
const EventsScript := preload("res://core/events/events.gd")


func take() -> void:
	if not need(["PlayerInput", "Flow", "Events", "Feel", "Combat"]):
		return
	var flow: Node = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	EventBus.of(root).emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	Actor.set_place_of(wizard, wizard.global_position + EAST_STEP)
	await settle(10)
	await _fizzle(wizard)
	await _settle_staff(wizard)
	await _bar(wizard)
	await _dazed(wizard)


func _combat() -> Node:
	return root.get_node("Combat")


## The Rod winds up, then a hit past its mark breaks it: a frame a row of the break.
func _fizzle(wizard: Actor) -> void:
	var body: Actor = _stray(ROD, wizard.global_position - Vector2(90.0, 0.0))
	if not await wait_for(func() -> bool: return body.caster.is_winding(0), 400):
		fail("the Rod did not wind up")
		return
	await settle(6)
	var lanes: Node = root.get_node("Feel").call("lanes") as Node
	var sprite: Sprite2D = lanes.call("sprite_of", body.id) as Sprite2D
	var reach: float = float(lanes.call("reach_of", body.id)) if sprite != null else 60.0
	var way: Vector2 = Vector2.RIGHT.rotated(sprite.rotation) if sprite != null else Vector2.RIGHT
	var middle: Vector2 = on_screen((sprite.global_position if sprite != null else body.global_position) + way * reach * 0.5)
	var half := Vector2i(int(reach * 0.5 + 26.0), 30)
	var frames: Array[Image] = [await grab()]
	var mark: float = float(_combat().get("stagger").call("mark_of", body.id))
	_combat().call("hit", EventsScript.NO_PLAYER, body, mark)
	for i in 10:
		frames.append(await grab())
	var first: Image = crop_round(frames[0], middle, half)
	var stack: Image = Image.create_empty(first.get_width(), first.get_height() * frames.size(), false, first.get_format())
	for i in frames.size():
		var row: Image = crop_round(frames[i], middle, half)
		stack.blit_rect(row, Rect2i(Vector2i.ZERO, row.get_size()), Vector2i(0, first.get_height() * i))
	save(stack, "stagger_fizzle")
	body.queue_free()
	await settle(40)


## A Rod holding a slam winds it up, then a hit past its mark breaks it: its staff eases back to
## rest, a frame every three frames.
func _settle_staff(wizard: Actor) -> void:
	var data: EnemyBase = ROD.duplicate() as EnemyBase
	var entry := StaffCards.new()
	entry.staff = ROD.staffs[0].staff
	entry.cards = [&"hammer"] as Array[StringName]
	data.staffs = [entry] as Array[StaffCards]
	var body: Actor = _stray(data, wizard.global_position - Vector2(70.0, 0.0))
	await settle(4)
	body.caster.cast(0)
	if not await wait_for(func() -> bool: return body.caster.is_winding(0), 60):
		fail("the Rod did not wind up its slam")
		return
	await settle(roundi(body.caster.wind_left(0) * 60.0 * 0.5))
	if not body.caster.is_winding(0):
		fail("the slam left before it was broken")
		return
	var at: Vector2 = on_screen(body.global_position + Vector2(0.0, -14.0))
	var frames: Array[Image] = [await grab()]
	_combat().call("hit", EventsScript.NO_PLAYER, body, float(_combat().get("stagger").call("mark_of", body.id)))
	for i in 6:
		await settle(3)
		frames.append(await grab())
	var half := Vector2i(40, 32)
	var first: Image = crop_round(frames[0], at, half)
	var strip: Image = Image.create_empty(first.get_width() * frames.size(), first.get_height(), false, first.get_format())
	for i in frames.size():
		var cell: Image = crop_round(frames[i], at, half)
		strip.blit_rect(cell, Rect2i(Vector2i.ZERO, cell.get_size()), Vector2i(first.get_width() * i, 0))
	strip.resize(strip.get_width() * 2, strip.get_height() * 2, Image.INTERPOLATE_NEAREST)
	save(strip, "stagger_settle")
	body.queue_free()
	await settle(40)


## A stray's meter half full, its bar under its feet; the wizard's own line in the corner panel.
func _bar(wizard: Actor) -> void:
	var body: Actor = _stray(ROD, wizard.global_position - Vector2(70.0, 30.0))
	await settle(4)
	_combat().get("stagger").call("fill", body.id, float(_combat().get("stagger").call("mark_of", body.id)) * 0.5)
	_combat().get("stagger").call("fill", wizard.id, float(_combat().get("stagger").call("mark_of", wizard.id)) * 0.6)
	await settle(20)
	snap(body.global_position + Vector2(0.0, -10.0), "stagger_bar", Vector2i(32, 28), 4)
	await settle(2)
	save(await grab(), "stagger_bar_panel")
	body.queue_free()
	await settle(40)


## The Old Broom dazed: frames a row of its sparks, and the whole picture with its bar.
func _dazed(wizard: Actor) -> void:
	var body: Actor = _stray(BROOM, wizard.global_position - Vector2(150.0, 0.0))
	await settle(30)
	var meters: Object = _combat().get("stagger")
	# (Nothing breaks its first attack, `AttackPlan.takes_stagger`.)
	_combat().call("set_stagger_rate", body, 1.0)
	meters.call("fill", body.id, float(meters.call("whole_of", body.id)))
	if not bool(meters.call("is_dazed", body.id)):
		fail("the broom did not daze")
		return
	var at: Vector2 = on_screen(body.global_position + Vector2(0.0, -30.0 * body.seen.size))
	var frames: Array[Image] = []
	for i in 5:
		await settle(6)
		frames.append(await grab())
	var half := Vector2i(48, 44)
	var first: Image = crop_round(frames[0], at, half)
	var strip: Image = Image.create_empty(first.get_width() * frames.size(), first.get_height(), false, first.get_format())
	for i in frames.size():
		var cell: Image = crop_round(frames[i], at, half)
		strip.blit_rect(cell, Rect2i(Vector2i.ZERO, cell.get_size()), Vector2i(first.get_width() * i, 0))
	save(strip, "stagger_dazed")
	save(frames[frames.size() - 1], "stagger_dazed_wide")
	body.queue_free()
	await settle(20)


## The enemy `data` at `at` in the hub, playing by its own profile.
func _stray(data: EnemyBase, at: Vector2) -> Actor:
	var body := data.scene.instantiate() as Actor
	body.data = data
	var mind: AIController = body.get_node_or_null(^"AIController") as AIController
	if mind != null:
		mind.profile = data.profile
	root.add_child(body)
	body.set_place(at)
	return body
