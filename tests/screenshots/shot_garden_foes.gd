extends "res://tests/support/screenshot.gd"
## The gardens' four foes at work in their own place (docs/milestones/castle-gardens.md, CG4), a strip of moments
## each, from left to right: its wind-up, its cast and what comes after.
##
## - `garden_foes_dibber`: across a bed of each element;
## - `garden_foes_hoe`: its strike; `garden_foes_can`: it waters a burnt bed, and its bolt;
## - `garden_foes_topiary`: asleep, getting up, its ring and its bare twigs, and the elite's below;
## - `garden_foes_asleep`: a sleeping one of each between two bushes of the place, close up;
## - `garden_foes_crowd`: forty of them round the wizard.
##
## `SHOTS_PART=dibber,topiary`: those alone.

const TRIAL: StringName = &"gardens_trial"
const GAP: int = 4
const SOLID: float = 1.0e6
## What a strip shows round the foe (half, layout px), and how far over its feet its middle is.
const HALF: Vector2i = Vector2i(48, 48)
const OVER: Vector2 = Vector2(14.0, -20.0)
## Bare ground in the room, no bed nor post near.
const CLEAR: Vector2 = Vector2(790.0, 340.0)
## The wind-up's moments (its share), and the frames between the ones after the cast.
const WIND: Array[float] = [0.1, 0.5, 0.92]
const AFTER: Array[int] = [2, 4, 6, 10, 22]

var _flow: Node = null
var _wizard: Actor = null


func _init() -> void:
	pin_room = false


func _wants(part: String) -> bool:
	var asked: String = OS.get_environment("SHOTS_PART")
	return asked == "" or asked.split(",").has(part)


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Cover"]):
		return
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Feel").call("set_spell_light", true)
	var registry: Node = root.get_node("Registry")
	_flow.set("run_id_to_play", PinnedRun.pin(registry, registry.call("get_resource", &"rooms", TRIAL) as RoomBase, &"", RoomKind.FILL_NONE))
	if not _flow.call("start_run", 0):
		fail("no run in the gardens")
		return
	await settle(120)
	_wizard = _flow.call("get_wizard", 0) as Actor
	# The room's own foes go: these alone are in the picture.
	for body: Variant in (_flow.get("_enemies") as Array) + (_flow.call("dummies") as Array):
		if is_instance_valid(body):
			(body as Node).queue_free()
	_wizard.health.max_health = SOLID
	_wizard.health.health = SOLID
	if _wants("dibber"):
		save(_sheet([await _attack("dibber", Vector2(290.0, 150.0), Vector2(450.0, 150.0)), await _attack("dibber", Vector2(530.0, 200.0), Vector2(690.0, 200.0)), await _attack("dibber", Vector2(290.0, 420.0), Vector2(450.0, 420.0))]), "garden_foes_dibber")
	if _wants("hoe"):
		save(_sheet([await _attack("hoe", CLEAR, CLEAR + Vector2(62.0, 0.0)), await _attack("hoe", CLEAR, CLEAR + Vector2(-62.0, 0.0))]), "garden_foes_hoe")
	if _wants("can"):
		var burnt := Vector2(368.0, 190.0)
		EventBus.of(root).floor_touched.emit(_wizard.id, &"fire", burnt, 90.0, 0)
		await settle(420)
		save(_sheet([await _attack("watering_can", Vector2(295.0, 200.0), Vector2(290.0, 330.0), false, 1), await _attack("watering_can", CLEAR, CLEAR + Vector2(80.0, 0.0), false, 0)]), "garden_foes_can")
	if _wants("topiary"):
		save(_sheet([await _wakes(false), await _attack("topiary", CLEAR, CLEAR + Vector2(50.0, 0.0)), await _wakes(true), await _attack("topiary", CLEAR, CLEAR + Vector2(50.0, 0.0), true)]), "garden_foes_topiary")
	if _wants("asleep"):
		await _asleep()
	if _wants("crowd"):
		await _crowd()


## `id`'s first wind-up (of its staff `staff`; -1: any) and cast from `at` at the wizard at `target`, a strip.
func _attack(id: String, at: Vector2, target: Vector2, elite: bool = false, staff: int = -1) -> Array[Image]:
	_wizard.set_place(target)
	await settle(70)
	var foe: Actor = _foe(id, at, elite)
	var strip: Array[Image] = []
	if not await wait_for(func() -> bool: return foe.seen.is_telegraphing() and foe.seen.telegraph_progress() < 0.1 and (staff < 0 or foe.seen.staff_current == staff), 900):
		print("SHOT: %s wound nothing up" % id)
		return strip
	for share in WIND:
		await wait_for(func() -> bool: return not foe.seen.is_telegraphing() or foe.seen.telegraph_progress() >= share, 120)
		strip.append(await _view(foe))
	await wait_for(func() -> bool: return not foe.seen.is_telegraphing(), 120)
	for frames in AFTER:
		await settle(frames)
		strip.append(await _view(foe))
	foe.queue_free()
	await settle(80)
	return strip


## A Topiary asleep, then getting up as the wizard comes near.
func _wakes(elite: bool) -> Array[Image]:
	_wizard.set_place(CLEAR + Vector2(-260.0, 0.0))
	await settle(70)
	var foe: Actor = _foe("topiary", CLEAR, elite)
	await settle(60)
	var strip: Array[Image] = [await _view(foe)]
	_wizard.set_place(CLEAR + Vector2(74.0, 0.0))
	await wait_for(func() -> bool: return not foe.seen.is_lying(), 60)
	for frames: int in [2, 4, 5, 6, 6, 8, 12]:
		await settle(frames)
		strip.append(await _view(foe))
	foe.queue_free()
	await settle(80)
	return strip


func _asleep() -> void:
	_wizard.set_place(CLEAR + Vector2(-260.0, 0.0))
	await settle(70)
	var images: Array[Image] = []
	for elite: bool in [false, true]:
		var foe: Actor = _foe("topiary", CLEAR, elite)
		for side: float in [-44.0, 44.0]:
			var bush: Actor = PropBody.make(root.get_node("Registry").call("get_resource", &"props", &"bush_balls" if elite else &"bush_cone") as PropBase) as Actor
			root.add_child(bush)
			bush.set_place(CLEAR + Vector2(side, 0.0))
			bush.add_to_group(&"shot_bush")
		await settle(90)
		images.append(crop_round(await grab(), on_screen(CLEAR + Vector2(0.0, -25.0)), Vector2i(80, 44)))
		foe.queue_free()
		for bush: Node in get_nodes_in_group(&"shot_bush"):
			bush.queue_free()
		await settle(60)
	save(_sheet([images]), "garden_foes_asleep")


func _crowd() -> void:
	_wizard.set_place(Vector2(440.0, 300.0))
	await settle(70)
	var ids: Array[String] = ["dibber", "hoe", "watering_can", "topiary"]
	for i in 40:
		var way: Vector2 = Vector2.from_angle(TAU * float(i) / 40.0 + 0.1)
		_foe(ids[i % 4], _wizard.global_position + way * Vector2(80.0 + 40.0 * float(i % 5), 50.0 + 24.0 * float(i % 5)), i % 8 == 3)
	await settle(140)
	await shot("garden_foes_crowd")


func _foe(id: String, at: Vector2, elite: bool = false) -> Actor:
	var data := root.get_node("Registry").call("get_resource", &"enemies", StringName(id)) as EnemyBase
	var body := RoomContents.make_body(data, elite) as Actor
	root.add_child(body)
	body.set_place(at)
	body.health.max_health = SOLID
	body.health.health = SOLID
	if elite:
		var ring := EliteLook.new()
		ring.name = "EliteLook"
		body.add_child(ring)
	return body


func _view(foe: Actor) -> Image:
	return crop_round(await grab(), on_screen(foe.global_position + OVER), HALF)


## The strips under each other.
func _sheet(rows: Array) -> Image:
	var cell: Vector2i = (rows[0] as Array[Image])[0].get_size()
	var most: int = rows.map(func(row: Array) -> int: return row.size()).max()
	var sheet := Image.create_empty((cell.x + GAP) * most, (cell.y + GAP) * rows.size(), false, (rows[0] as Array[Image])[0].get_format())
	sheet.fill(Color(0.05, 0.05, 0.07))
	for r in rows.size():
		for i in (rows[r] as Array).size():
			sheet.blit_rect(rows[r][i], Rect2i(Vector2i.ZERO, cell), Vector2i((cell.x + GAP) * i, (cell.y + GAP) * r))
	return sheet
