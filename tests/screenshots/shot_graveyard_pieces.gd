extends "res://tests/support/empty_stage.gd"
## The graveyard's first pieces (graveyard GY5 and GY7, docs/milestones/graveyard.md).
##
## - `graveyard_tombstones`: every tombstone of the registry (`tombstone_*`), a row a shape, a column
##   a stage: whole, cracked, split, rubble. `graveyard_tombstones_1x` as a player sees it.
## - `graveyard_decor`: the props that only stand there: the broken staffs stuck, lying and leaning,
##   the stump, the open grave, the fence, the tree and the lantern, its flame lit.
## - `graveyard_rising`: in a crypt room, the three Fallen Staffs coming up, a row a moment, each
##   beside the ordinary stuck staff it looks like (on its left).
## - `graveyard_fallen_fight`: the same room, the three fighting a wizard with two strays beside them.
## - `graveyard_cast_<id>`: each of the three just after a cast, close up.

const FALLEN: Array[EnemyBase] = [
	preload("res://content/enemies/fallen_fire/fallen_fire.tres"),
	preload("res://content/enemies/fallen_frost/fallen_frost.tres"),
	preload("res://content/enemies/fallen_storm/fallen_storm.tres"),
]
const STUCK: Array[PropBase] = [
	preload("res://content/props/broken_crook_stuck/broken_crook_stuck.tres"),
	preload("res://content/props/broken_claw_stuck/broken_claw_stuck.tres"),
	preload("res://content/props/broken_ring_stuck/broken_ring_stuck.tres"),
]
const HELPERS: Array[EnemyBase] = [
	preload("res://content/enemies/bone_husk/bone_husk.tres"),
	preload("res://content/enemies/ember_imp/ember_imp.tres"),
]
const CRYPT: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
## The decor in its rows, each piece's middle and its feet.
const DECOR: Array[Array] = [
	[&"broken_crook_stuck", Vector2(150.0, 130.0)], [&"broken_claw_stuck", Vector2(190.0, 130.0)],
	[&"broken_ring_stuck", Vector2(230.0, 130.0)], [&"broken_leaf_leaning", Vector2(280.0, 130.0)],
	[&"broken_star_leaning", Vector2(325.0, 130.0)], [&"broken_moon_leaning", Vector2(370.0, 130.0)],
	[&"bare_tree", Vector2(450.0, 150.0)],
	[&"broken_crook_lying", Vector2(160.0, 180.0)], [&"broken_claw_lying", Vector2(220.0, 180.0)],
	[&"broken_ring_lying", Vector2(280.0, 180.0)], [&"staff_stump", Vector2(330.0, 180.0)],
	[&"iron_lantern", Vector2(380.0, 185.0)],
	[&"iron_fence", Vector2(160.0, 240.0)], [&"iron_fence", Vector2(192.0, 240.0)],
	[&"iron_fence_bent", Vector2(224.0, 240.0)], [&"iron_fence", Vector2(256.0, 240.0)],
	[&"iron_fence_side", Vector2(420.0, 240.0)], [&"open_grave", Vector2(340.0, 240.0)],
]
## Where the row of Fallen Staffs and the wizard stand in the crypt room, clear of its pillars.
const FALLEN_AT: Vector2 = Vector2(335.0, 118.0)
const WIZARD_AT: Vector2 = Vector2(280.0, 235.0)
const APART: float = 34.0
## The shares of the rise shown, the last past its end.
const SHARES: Array[float] = [0.3, 0.6, 0.85, 1.0]


func take() -> void:
	if not await open_stage():
		return
	await _tombstones()
	await close_stage()
	if not await open_stage():
		return
	await _decor()
	await close_stage()
	await _crypt()


func _tombstones() -> void:
	var row: int = 0
	for item: Variant in root.get_node("Registry").call("get_all", &"props"):
		var data := item as PropBase
		if data == null or not String(data.id).begins_with("tombstone_"):
			continue
		for column in data.states.list.size():
			var body: Actor = stand(PropBody.make(data), Vector2(245.0 + 50.0 * column, 130.0 + 52.0 * row)) as Actor
			if column > 0:
				body.state_triggers.enter(data.states.list[column].state_id)
		row += 1
	for i in 60:
		await physics_frame
	await snap(Vector2(320.0, 168.0), "graveyard_tombstones", Vector2i(106, 82), 4)
	await snap(Vector2(320.0, 168.0), "graveyard_tombstones_1x", Vector2i(106, 82), 1)


func _decor() -> void:
	for piece: Array in DECOR:
		stand(PropBody.make(root.get_node("Registry").call("get_resource", &"props", piece[0]) as PropBase), piece[1])
	for i in 60:
		await physics_frame
	await snap(Vector2(312.0, 156.0), "graveyard_decor", Vector2i(156, 86), 4)


## A run of one crypt room, its own enemies taken out, and the Fallen Staffs in it.
func _crypt() -> void:
	_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), CRYPT))
	if not _flow.call("start_run", 0):
		fail("the crypt room did not start")
		return
	await settle(30)
	wizard = _flow.call("get_wizard", 0) as Actor
	world = wizard.get_parent() as Node2D
	# The staffs before the room's own enemies go: the room is not won meanwhile.
	var middle: Vector2 = FALLEN_AT
	wizard.set_place(WIZARD_AT)
	var bodies: Array[Actor] = []
	var props: Array[Node2D] = []
	for i in FALLEN.size():
		var at: Vector2 = middle + Vector2(APART * (2.0 * i - 2.0), 0.0)
		props.append(stand(PropBody.make(STUCK[i]), at - Vector2(APART, 0.0)))
		var body := RoomContents.make_body(FALLEN[i]) as Actor
		var style: SpawnStyle = _flow.call("spawn_style_for", FALLEN[i])
		body.spawn(style.seconds, style.id)
		stand(body, at)
		bodies.append(body)
	for enemy: Node in _flow.get(&"_enemies"):
		if is_instance_valid(enemy) and not bodies.has(enemy):
			enemy.queue_free()
	var rows: Array[Image] = []
	for share: float in SHARES:
		while bodies[0].is_spawning() and bodies[0].spawn_share() < share:
			await physics_frame
		rows.append(crop_round(await grab(), on_screen(middle + Vector2(-APART * 0.5, -16.0)), Vector2i(104, 34)))
	var sheet := Image.create_empty(rows[0].get_width(), (rows[0].get_height() + 4) * rows.size(), false, rows[0].get_format())
	for i in rows.size():
		sheet.blit_rect(rows[i], Rect2i(Vector2i.ZERO, rows[i].get_size()), Vector2i(0, (rows[i].get_height() + 4) * i))
	sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	save(sheet, "graveyard_rising")
	for i in HELPERS.size():
		var helper := HELPERS[i].scene.instantiate() as Actor
		helper.data = HELPERS[i]
		stand(helper, middle + Vector2(-130.0 + 220.0 * i, 80.0))
	root.get_node("PlayerInput").call("send_virtual_aim", 0, Vector2.LEFT)
	root.get_node("PlayerInput").call("send_virtual", 0, &"staff_2", 1.0)
	for i in 2:
		if not is_instance_valid(bodies[i]):
			continue
		var mana: float = bodies[i].caster.mana_of(0)
		for frame in 300:
			await physics_frame
			if not is_instance_valid(bodies[i]) or bodies[i].caster.mana_of(0) < mana:
				break
			mana = bodies[i].caster.mana_of(0)
		await settle(16)
		var image: Image = await grab()
		if i == 0:
			save(image, "graveyard_fallen_fight")
			# The storm staff casts in the same moment (its nova flies out as the fire staff's pair does).
			_close(image, bodies[2])
		_close(image, bodies[i])
	root.get_node("PlayerInput").call("send_virtual", 0, &"staff_2", 0.0)


## `graveyard_cast_<id>`: `image` round `body`, close up.
func _close(image: Image, body: Actor) -> void:
	if not is_instance_valid(body):
		fail("a Fallen Staff fell before its cast was shot")
		return
	save_crop(image, on_screen(body.global_position + Vector2(0.0, 8.0)), "graveyard_cast_%s" % body.data.id, Vector2i(84, 60), 3)
