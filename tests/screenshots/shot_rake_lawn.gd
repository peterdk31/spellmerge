extends "res://tests/support/screenshot.gd"
## The wizard's shadow and the gardens' bosses (gameplay/feel/window_watchers.gd; docs/milestones/castle-gardens.md,
## "He is watching"), on the Rake's lawn:
##
## - `rake_lawn_calm`: the lawn whole, before anybody woke the Rake: his window is empty;
## - `rake_lawn_fight`, `rake_lawn_fight_near`: its Comb flies, and he stands at the glass; whole, and as a player sees it;
## - `rake_lawn_ambush`, `rake_lawn_ambush_near`: it lies hidden, and he is gone;
## - `shears_hall_fight`, `shears_hall_fight_near`: the same as the Shears fights in its hall.
##
## `SHOTS_PART=rake` or `shears`: those alone; `film`: `watcher_comes_NNN`, twelve a second, of him coming to his window
## as the Rake wakes.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const WatcherScript := preload("res://gameplay/feel/window_watcher.gd")
const COMB: int = 1
## The film: a picture every so many ticks, and how many.
const FILM_EVERY: int = 5
const FILM_FRAMES: int = 110

var _flow: FlowScript = null
var _wizard: Actor = null
var _boss: Actor = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Spells"]):
		return
	_flow = root.get_node("Flow") as FlowScript
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	SessionRules.machine().boss_intros = 0
	var part: String = OS.get_environment("SHOTS_PART")
	if part in ["", "rake", "film"]:
		if not await _begin(&"rake_trial"):
			return
		if part == "film":
			await _film()
			return
		await _rake()
		_flow.stop_run()
		await settle(10)
	if part in ["", "shears"] and await _begin(&"shears_trial"):
		await _shears()


func _begin(run_id: StringName) -> bool:
	_flow.run_id_to_play = run_id
	if not _flow.start_run(0) or not await wait_for(func() -> bool: return _flow.get_wizard(0) != null and not _flow.entrances.bodies.is_empty(), 900):
		fail("'%s' did not start" % run_id)
		return false
	_wizard = _flow.get_wizard(0) as Actor
	_wizard.health.invincible = true
	_boss = _flow.entrances.bodies[0] as Actor
	(root.get_node("Hud") as CanvasLayer).visible = false
	await settle(60)
	return true


func _him() -> WatcherScript:
	# By a call, not by preloading window_watchers.gd: loaded first of the game, by the main script itself, it
	# leaves every script and texture in use at exit.
	var watchers: RefCounted = root.get_node("Feel").get("_window_watchers")
	var standing: Array[WatcherScript] = watchers.call("standing")
	if standing.is_empty():
		fail("he has no window here")
		return null
	return standing[0]


func _rake() -> void:
	var him: WatcherScript = _him()
	if him == null:
		return
	await _whole("rake_lawn_calm")
	await _wake()
	if not await wait_for(func() -> bool: return him.fight == WatcherScript.Fight.ON and him.act == WatcherScript.Act.LEAN, 1200):
		fail("he does not come")
		return
	_wizard.set_place(Vector2(420.0, 300.0))
	if not await wait_for(func() -> bool:
		_wizard.set_place(Vector2(420.0, 300.0))
		return _boss.caster.is_winding(COMB) and absf(him.aside) < 1.0, 3600):
		fail("it does not comb as he watches")
		return
	await wait_for(func() -> bool: return not _boss.caster.is_winding(COMB), 200)
	await settle(8)
	save(await grab(), "rake_lawn_fight_near")
	await _whole("rake_lawn_fight")
	if not await wait_for(func() -> bool:
		_wizard.set_place(Vector2(420.0, 300.0))
		return _boss.ambush.stage == Ambush.Stage.LIES and _boss.ambush.age > 1.2 and him.is_out(), 3600):
		fail("it does not lie hidden with him gone")
		return
	save(await grab(), "rake_lawn_ambush_near")
	await _whole("rake_lawn_ambush")


func _shears() -> void:
	var him: WatcherScript = _him()
	if him == null:
		return
	await _wake()
	if not await wait_for(func() -> bool: return him.fight == WatcherScript.Fight.ON and absf(him.aside) < 1.0 and him.act == WatcherScript.Act.LEAN and him.into > 3.0, 1800):
		fail("he does not come to the hall's window")
		return
	var at: Vector2 = him.global_position + Vector2(70.0, 60.0)
	await wait_for(func() -> bool:
		_wizard.set_place(at)
		return _boss.caster.is_casting(), 900)
	await settle(20)
	save(await grab(), "shears_hall_fight_near")
	await _whole("shears_hall_fight")


## The wizard walks up to it, and it comes in.
func _wake() -> void:
	_wizard.set_place(_boss.place() + Vector2(-120.0, 10.0))
	await wait_for(func() -> bool: return not _boss.is_spawning(), 900)


func _film() -> void:
	_wizard.set_place(_boss.place() + Vector2(-150.0, 30.0))
	for frame in FILM_FRAMES:
		await settle(FILM_EVERY - 1)
		save(await grab(), "watcher_comes_%03d" % frame)


## The whole room in one picture. Feel is held for it: its party camera eases the zoom back every frame.
func _whole(shot_name: String) -> void:
	var feel: Node = root.get_node("Feel")
	var tick: Node = root.get_node("Tick")
	feel.process_mode = Node.PROCESS_MODE_DISABLED
	tick.process_mode = Node.PROCESS_MODE_DISABLED
	var size: Vector2 = PieceShape.extent_of(_him().get_parent())
	var camera: Camera2D = root.get_viewport().get_camera_2d()
	var was: Vector2 = camera.zoom
	camera.limit_enabled = false
	Actor.set_place_of(camera, size * 0.5)
	camera.offset = Vector2.ZERO
	camera.zoom = Vector2.ONE * (minf(640.0 / size.x, 360.0 / size.y) * float(PictureGrid.scale_in(root)))
	camera.reset_smoothing()
	await settle(3)
	save(await grab(), shot_name)
	camera.zoom = was
	feel.process_mode = Node.PROCESS_MODE_INHERIT
	tick.process_mode = Node.PROCESS_MODE_INHERIT
