extends "res://tests/support/screenshot.gd"
## A pool from its cast to its landing (the owner, 2026-12-23: "it sometimes "flickers" on the floor,
## right at the cast, before it has even landed on the floor"), in the crypt's arena:
## - `pool_cast`: a row a cast, a column a frame (`SHOWN`) from the one it is cast in. Until it lands
##   (`SpellLimits.POOL_LAND`) nothing of it lies on the floor, only its thrown blobs show; in the last
##   row a second pool is thrown beside one lying there, which keeps its shape until the other lands.
## - Then (`_check_neighbour`, no picture) a pool in the air is taken away with nothing stepped: no
##   pixel of the pool lying beside it may change.
## It fails when a cast is drawn as landed too soon.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const POOL: Shader = preload("res://content/spells/carriers/pool/pool.gdshader")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
## What each row casts, and whether the pool of the row before still lies there.
const CASTS: Array[Array] = [
	[[&"pool"], false], [[&"fire", &"pool"], false], [[&"frost", &"pool"], false], [[&"fire", &"pool"], true],
]
## The frames shown: the cast's and some after it, on to the landing.
const SHOWN: Array[int] = [0, 1, 3, 8, 14, 17, 19]
## The crop, half its size each way in layout pixels.
const HALF := Vector2i(50, 28)
## Where a second pool flies to from the one that lies there, in `_check_neighbour`.
const BESIDE: Array[Vector2] = [Vector2(24.0, 0.0), Vector2(38.0, 0.0), Vector2(0.0, 20.0)]

## The youngest pool's age as drawn, by its still clock, of the last frame drawn.
var _age: float = INF


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Projectiles"]):
		return
	var spells: Node = root.get_node("Spells")
	var projectiles: ProjectilesScript = root.get_node("Projectiles") as ProjectilesScript
	root.get_node("Feel").set("drive_engine", false)
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Flow").call("start_run", 0)
	await settle(30)
	var wizard: Actor = root.get_node("Flow").call("get_wizard", 0) as Actor
	if wizard == null:
		fail("there is no wizard for player 1")
		return
	var body: int = projectiles.shot_view.body_of(POOL, ProjectilesScript.MESH_QUAD)
	projectiles.shot_view.watch_body(body, true)
	projectiles.still_shots_drawn.connect(func(view: StillShotView) -> void:
		if view.body == body:
			for n in view.count:
				_age = minf(_age, view.clock(n).x))
	for node: Node in root.find_children("*", "Actor", true, false):
		if node != wizard:
			(node as Actor).set_place((node as Actor).place() + Vector2(0.0, 2000.0))
	var at: Vector2 = wizard.global_position
	var sheet: Image = null
	for row in CASTS.size():
		var cards: Array[StringName] = []
		cards.assign(CASTS[row][0])
		if not CASTS[row][1]:
			projectiles.clear()
		await settle(45)
		spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", cards, STAFF))
		Actor.set_place_of(wizard, at)
		var way: Vector2 = Vector2.RIGHT.rotated(0.45) if CASTS[row][1] else Vector2.RIGHT
		spells.call("cast_staff", wizard.id, 3, at, way, 100.0)
		var cast_in: int = Engine.get_process_frames()
		for column in SHOWN.size():
			var frame: int = SHOWN[column]
			while Engine.get_process_frames() - cast_in < frame:
				await process_frame
			_age = INF
			var crop: Image = crop_round(await grab(), on_screen(at + Vector2(40.0, 10.0)), HALF)
			if absf(_age - frame / 60.0) > 0.03:
				fail("row %d (%s), frame %d: the pool is drawn as %f s old" % [row, cards, frame, _age])
				return
			if sheet == null:
				sheet = Image.create(crop.get_width() * SHOWN.size(), crop.get_height() * CASTS.size(), false, crop.get_format())
			sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, crop.get_size()), Vector2i(crop.get_width() * column, crop.get_height() * row))
	save(sheet, "pool_cast")
	await _check_neighbour()


## Two pools of a manager of its own, one lying and one in the air: with the second taken away and
## nothing stepped, the picture is the same.
func _check_neighbour() -> void:
	var manager: ProjectilesScript = ProjectilesScript.new()
	for child: Node in root.get_children():
		if child is CanvasItem:
			(child as CanvasItem).hide()
	root.add_child(manager)
	manager.set_process(false)
	manager.set_bounds(Rect2(Vector2.ZERO, SCREEN))
	var card := load("res://content/spells/carriers/pool/pool.tres") as CarrierCard
	var body: int = manager.register_body(POOL)
	manager.set_body_shape(body, card.look_shape, Vector2(card.look_open, card.look_fade))
	manager.set_body_ground(body, false, true)
	paused = true
	root.canvas_transform = Transform2D.IDENTITY
	for off: Vector2 in BESIDE:
		manager.clear()
		_lay(manager, body, SCREEN * 0.5, 1)
		for i in 60:
			manager.step(1.0 / 60.0)
		_lay(manager, body, SCREEN * 0.5 + off, 2)
		manager.step(1.0 / 60.0)
		manager.update_draw(1.0)
		var beside: Image = await grab()
		manager.remove_by_tag(2)
		manager.update_draw(1.0)
		var alone: Image = await grab()
		if beside.get_data() != alone.get_data():
			fail("a pool in the air %s from one lying there changes how that one is drawn" % off)
			return
	manager.free()


func _lay(manager: ProjectilesScript, body: int, at: Vector2, tag: int) -> void:
	var slot: int = manager.spawn(0, at, Vector2.ZERO, 5.0, 16.0, ProjectilesScript.LAYER_ENEMY, 0, tag, ProjectilesScript.MOTION_STILL)
	manager.set_core(slot, Color("e0592f"))
	manager.set_carrier_card(slot, &"pool", body)
	manager.set_facing(slot, Vector2.RIGHT)
