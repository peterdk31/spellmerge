extends "res://tests/support/screenshot.gd"
## The beach's own foes (BJ3 and BJ4, docs/milestones/third-place.md) in the beach's trial room (`-- --only=torch,paddle`:
## those alone):
##
## - `foe_<id>_<staff>`: a wind-up of each staff on the sand, a moment a cell, left to right: at rest,
##   four through the wind-up, and four after the cast;
## - `foe_torch_hedge`: the Torch's fire poured at a wizard beside a hedge, which burns down;
## - `shore_foes_room`: the trial room with them in it.

const FOES: Array[EnemyBase] = [
	preload("res://content/enemies/paddle/paddle.tres"),
	preload("res://content/enemies/blowpipe/blowpipe.tres"),
	preload("res://content/enemies/rain_stick/rain_stick.tres"),
	preload("res://content/enemies/palm_crook/palm_crook.tres"),
	preload("res://content/enemies/torch/torch.tres"),
]
const TRIAL: RoomBase = preload("res://content/rooms/shore/shore_trial/shore_trial.tres")
## Dry sand above the tide's reach, and how far each staff's target stands.
const SAND_AT: Vector2 = Vector2(480.0, 396.0)
const GAPS: Dictionary[StringName, Array] = {&"paddle": [70.0, 26.0], &"blowpipe": [110.0], &"rain_stick": [80.0], &"palm_crook": [36.0], &"torch": [54.0]}
## Frames after the cast each later cell is taken.
const AFTER: Array[int] = [2, 8, 16, 45]
## Beside the trial room's western hedge, and the frames after the fire is poured each cell is taken.
const HEDGE_AT: Vector2 = Vector2(614.0, 256.0)
const BURNS: Array[int] = [20, 60, 110, 170, 260]
const HALF := Vector2i(90, 50)
const GAP: int = 4

var _flow: Node = null
var _wizard: Actor = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Tide", "Hud"]):
		return
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), TRIAL))
	if not _flow.call("start_run", 0) or not await wait_for(func() -> bool: return _flow.call("get_wizard", 0) != null, 600):
		fail("the trial room did not start")
		return
	_wizard = _flow.call("get_wizard", 0) as Actor
	_wizard.health.max_health = 1.0e6
	_wizard.health.health = 1.0e6
	await settle(150)
	_wizard.set_place(Vector2(700.0, 260.0))
	await settle(60)
	await shot("shore_foes_room")
	for body: Variant in (_flow.get("_enemies") as Array) + (_flow.call("dummies") as Array):
		if is_instance_valid(body):
			(body as Node).queue_free()
	(root.get_node("Tide").call("run_of", 0) as TideRun).wait = 1.0e9
	await settle(200)
	var only: PackedStringArray = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	for data in FOES:
		if not only.is_empty() and not only.has(String(data.id)):
			continue
		for staff in data.staffs.size():
			await _strip(data, staff)
		if data.id == &"torch":
			await _burn_a_hedge(data)


func _burn_a_hedge(data: EnemyBase) -> void:
	_wizard.set_place(HEDGE_AT)
	var foe := RoomContents.make_body(data) as Actor
	_wizard.get_parent().add_child(foe)
	foe.set_place(HEDGE_AT - Vector2(54.0, 0.0))
	foe.mover.speed = 0.0
	if not await wait_for(func() -> bool: return foe.caster.is_winding(0), 1200):
		fail("the Torch did not wind up by the hedge")
		return
	await settle(40)
	var images: Array[Image] = [await _cell(HEDGE_AT - Vector2(0.0, 14.0))]
	await wait_for(func() -> bool: return not foe.caster.is_winding(0), 300)
	var gone: int = 0
	for at in BURNS:
		await settle(at - gone)
		gone = at
		images.append(await _cell(HEDGE_AT - Vector2(0.0, 14.0)))
	foe.queue_free()
	_sheet(images, "foe_torch_hedge")


func _strip(data: EnemyBase, staff: int) -> void:
	var gap: float = GAPS[data.id][staff]
	var middle: Vector2 = SAND_AT + Vector2(-gap / 2.0, -14.0)
	_wizard.set_place(SAND_AT)
	var foe := RoomContents.make_body(data) as Actor
	_wizard.get_parent().add_child(foe)
	foe.set_place(SAND_AT + Vector2(-gap, 0.0))
	foe.mover.speed = 0.0
	# Caught before its first wind-up begins (a held spray has no second one).
	await settle(3)
	var images: Array[Image] = [await _cell(middle)]
	if not await wait_for(func() -> bool: return foe.caster.is_winding(staff), 1200):
		fail("%s did not wind up staff %d" % [data.id, staff])
		return
	var frames: int = int(data.staffs[staff].staff.wind_up * 60.0)
	for part in 4:
		await settle(maxi(frames / 4 - 3, 1))
		images.append(await _cell(middle))
	# (`cast_done` is told at the press.)
	if not await wait_for(func() -> bool: return not foe.caster.is_winding(staff), 300):
		fail("%s did not let staff %d go" % [data.id, staff])
		return
	var gone: int = 0
	for at in AFTER:
		await settle(at - gone)
		gone = at
		images.append(await _cell(middle))
	foe.queue_free()
	# Long enough for the puddles it left to dry before the next strip.
	await settle(1500)
	_sheet(images, "foe_%s_%d" % [data.id, staff])


func _sheet(images: Array[Image], named: String) -> void:
	var rows: int = ceili(images.size() / 3.0)
	var sheet := Image.create((images[0].get_width() + GAP) * 3, (images[0].get_height() + GAP) * rows, false, images[0].get_format())
	for at in images.size():
		sheet.blit_rect(images[at], Rect2i(Vector2i.ZERO, images[0].get_size()), Vector2i((at % 3) * (images[0].get_width() + GAP), (at / 3) * (images[0].get_height() + GAP)))
	save(sheet, named)


func _cell(at: Vector2) -> Image:
	return crop_round(await grab(), on_screen(at), HALF)
