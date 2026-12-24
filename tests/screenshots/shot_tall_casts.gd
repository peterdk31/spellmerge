extends "res://tests/support/screenshot.gd"
## The tall living staffs' wind-ups, daze and damage numbers (gameplay/ai/creature_look.gd, `cast_rise`;
## `BodyView.top`), in the hub, player 1's wizard their target:
##
## - `tall_casts`: a row a staff, a cell every 4 frames through the end of its wind-up and past its
##   release: the gathering, glow and flash at its head, its shot from its hand.
## - `tall_dazes`: each dazed, then hit: the sparks over its eyes, the number from its top.

const STAFFS: Array[EnemyBase] = [
	preload("res://content/enemies/spitter/spitter.tres"),
	preload("res://content/enemies/bone_scepter/bone_scepter.tres"),
	preload("res://content/enemies/storm_fork/storm_fork.tres"),
	preload("res://content/enemies/ember_imp/ember_imp.tres"),
	preload("res://content/enemies/bone_husk/bone_husk.tres"),
	preload("res://content/enemies/tomb_cudgel/tomb_cudgel.tres"),
]
const EventsScript := preload("res://core/events/events.gd")
const HALF: Vector2i = Vector2i(44, 36)
const CELLS: int = 9
## Cells kept from before the release.
const BEFORE: int = 5
const MIDDLE: Vector2 = Vector2(0.0, -24.0)


func take() -> void:
	if not need(["PlayerInput", "Flow", "Events", "Feel", "Spells", "Combat"]):
		return
	var flow: Node = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	EventBus.of(root).emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	Actor.set_place_of(wizard, wizard.global_position + Vector2(96.0, 0.0))
	await settle(10)
	var casts: Array[Image] = []
	var dazes: Array[Image] = []
	for data in STAFFS:
		var body: Actor = _stray(data, wizard.global_position - Vector2(62.0, 0.0))
		casts.append(await _cast(body))
		dazes.append(await _daze(body))
		if is_instance_valid(body):
			body.queue_free()
		wizard.health.heal(100.0)
		await settle(40)
	save(_joined(casts, true), "tall_casts")
	save(_joined(dazes, false), "tall_dazes")


## A wind-up's last cells and the first past its release.
func _cast(body: Actor) -> Image:
	var frames: Array[Image] = []
	if not await wait_for(func() -> bool: return body.caster.is_winding(0) or body.caster.is_winding(1), 600):
		fail("%s did not wind up" % body.data.id)
	var after: int = 0
	while after < CELLS - BEFORE and frames.size() < 60:
		frames.append(crop_round(await grab(), on_screen(body.global_position + MIDDLE), HALF))
		if after > 0 or not (body.caster.is_winding(0) or body.caster.is_winding(1)):
			after += 1
		await settle(3)
	return _joined(frames.slice(-CELLS), false)


func _daze(body: Actor) -> Image:
	var combat: Node = root.get_node("Combat")
	var stagger: CombatStagger = combat.get("stagger") as CombatStagger
	stagger.open(body.id, &"boss", true, 50.0)
	stagger.fill(body.id, stagger.whole_of(body.id))
	await settle(24)
	var cells: Array[Image] = [crop_round(await grab(), on_screen(body.global_position + MIDDLE), HALF)]
	combat.call("hit", EventsScript.NO_PLAYER, body, 1.0)
	await settle(12)
	cells.append(crop_round(await grab(), on_screen(body.global_position + MIDDLE), HALF))
	return _joined(cells, true)


## `images` side by side, or one under the other (`down`).
func _joined(images: Array[Image], down: bool) -> Image:
	var size: Vector2i = Vector2i.ZERO
	for image in images:
		size = size.max(image.get_size())
	var sheet: Image = Image.create_empty(size.x * (1 if down else images.size()), size.y * (images.size() if down else 1), false, images[0].get_format())
	for i in images.size():
		sheet.blit_rect(images[i], Rect2i(Vector2i.ZERO, images[i].get_size()), Vector2i(0, size.y * i) if down else Vector2i(size.x * i, 0))
	return sheet


func _stray(data: EnemyBase, at: Vector2) -> Actor:
	var body := data.scene.instantiate() as Actor
	body.data = data
	var mind: AIController = body.get_node_or_null(^"AIController") as AIController
	if mind != null:
		mind.profile = data.profile
	root.add_child(body)
	body.set_place(at)
	return body
