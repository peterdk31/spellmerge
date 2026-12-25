extends "res://tests/screenshots/shot_flyers.gd"
## A room of the shore's look round in play, for picking its look (docs/milestones/third-place.md): `SHOTS_ROOM` (`beach`,
## `jungle`, `grave`), `SHOTS_WHAT` (`calm`, `up`, `fight`, comma separated) and `SHOTS_NAME`, what the pictures are named after.

const ROOMS_OF: Dictionary[String, String] = {
	"beach": "res://content/rooms/shore/shore_long/shore_long.tres",
	"jungle": "res://content/rooms/shore/jungle_ring/jungle_ring.tres",
	"grave": "res://content/rooms/graveyard/grave_open/grave_open.tres",
	"slope": "res://content/rooms/shore/shore_slope/shore_slope.tres",
	"spit": "res://content/rooms/shore/shore_spit/shore_spit.tres",
	"crossroads": "res://content/rooms/shore/jungle_crossroads/jungle_crossroads.tres",
}
## Where the wizard stands, and its foes round it, by room.
const STANDS: Dictionary[String, Vector2] = {"beach": Vector2(440.0, 296.0), "jungle": Vector2(400.0, 326.0)}
const FOES_AT: Dictionary[String, Array] = {
	"beach": [Vector2(-170.0, -40.0), Vector2(150.0, -84.0), Vector2(190.0, 40.0), Vector2(-90.0, 74.0), Vector2(20.0, -120.0)],
	"jungle": [Vector2(-70.0, -90.0), Vector2(60.0, -96.0), Vector2(90.0, -30.0), Vector2(-90.0, -20.0), Vector2(0.0, -120.0)],
}
const FOES: Dictionary[String, Array] = {
	"beach": ["paddle", "parasol", "ember_imp", "paddle", "palm_crook"],
	"jungle": ["blowpipe", "torch", "rain_stick", "blowpipe", "palm_crook"],
}
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")


func take() -> void:
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Feel").call("set_spell_light", true)
	var what: String = OS.get_environment("SHOTS_ROOM")
	var named: String = "%s_%s" % [OS.get_environment("SHOTS_NAME"), what]
	if not await _start(ResourceLoader.load(ROOMS_OF[what])):
		return
	if STANDS.has(what):
		_wizard.set_place(STANDS[what])
	await settle(200)
	for kind in OS.get_environment("SHOTS_WHAT").split(","):
		match kind:
			"calm":
				await shot(named)
			"up":
				_wizard.set_place(Vector2(440.0, 176.0) if what == "beach" else Vector2(400.0, 200.0))
				await settle(150)
				await shot(named + "_up")
				_wizard.set_place(STANDS[what])
				await settle(150)
			"fight":
				await _fight(what, named)


func _start(room: RoomBase) -> bool:
	_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), room, &"", RoomKind.FILL_NONE))
	if not _flow.call("start_run", 0) or not await wait_for(func() -> bool: return _flow.call("get_wizard", 0) != null, 600):
		fail("%s did not start" % room.id)
		return false
	_wizard = _flow.call("get_wizard", 0) as Actor
	_wizard.health.max_health = 1.0e6
	_wizard.health.health = 1.0e6
	await settle(150)
	for body: Variant in (_flow.get("_enemies") as Array) + (_flow.call("dummies") as Array):
		if is_instance_valid(body):
			(body as Node).queue_free()
	var run: TideRun = root.get_node("Tide").call("run_of", 0) as TideRun
	if run != null:
		run.wait = 1.0e9
	await settle(60)
	return true


func _fight(what: String, named: String) -> void:
	EventBus.of(root).enemy_telegraphs_changed.emit(true)
	var spells: Node = root.get_node("Spells")
	for n in FOES_AT[what].size():
		_foe(ResourceLoader.load("res://content/enemies/%s/%s.tres" % [FOES[what][n], FOES[what][n]]), _wizard.global_position + FOES_AT[what][n])
	spells.call("install_staff", _wizard.id, 1, spells.call("compile_staff", [&"fire", &"bolt"] as Array[StringName], STAFF))
	spells.call("install_staff", _wizard.id, 2, spells.call("compile_staff", [&"frost", &"bolt"] as Array[StringName], STAFF))
	spells.call("install_staff", _wizard.id, 3, spells.call("compile_staff", [&"storm", &"bolt"] as Array[StringName], STAFF))
	var stood: Vector2 = STANDS[what]
	if what == "beach":
		var run: TideRun = root.get_node("Tide").call("run_of", 0) as TideRun
		run.wait = run.clock + 0.3
	await settle(60)
	for beat in 13:
		_wizard.set_place(stood)
		spells.call("cast_staff", _wizard.id, 1 + beat % 3, stood, Vector2.from_angle(-0.5 * PI + 0.9 * (beat % 7 - 3)), 100.0)
		await settle(8)
		if beat == 6:
			await shot(named + "_fight_a")
	await shot(named + "_fight_b")
	if what == "beach":
		await settle(12)
		await shot(named + "_fight_c")
		await settle(80)
		await shot(named + "_fight_d")
