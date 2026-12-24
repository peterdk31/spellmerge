extends "res://tests/support/screenshot.gd"
## The beach's bright sand (docs/milestones/third-place.md, "Bright sand"), in its trial room:
##
## - `sand_calm`: four wizards on it at rest, coins and a card on the ground;
## - `sand_fight`: a full fight: four wizards casting, twelve foes with their warnings shown;
## - `sand_close`: the middle of it, twice as big;
## - `sand_boss`: the Castaway standing on it, with rings of every kind of foe's bolt, a beam and a slam;
## - `sand_wave`: the wet sand a wave leaves, gleaming as it dries, moment by moment.

const TRIAL: RoomBase = preload("res://content/rooms/shore/shore_trial/shore_trial.tres")
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DUMMY: EnemyBase = preload("res://content/enemies/shooting_dummy/shooting_dummy.tres")
const FOES: Array[EnemyBase] = [preload("res://content/enemies/paddle/paddle.tres"), preload("res://content/enemies/rain_stick/rain_stick.tres"), preload("res://content/enemies/blowpipe/blowpipe.tres"), preload("res://content/enemies/ember_imp/ember_imp.tres")]
const BOSS: PackedScene = preload("res://content/bosses/castaway/castaway.tscn")
const MIDDLE: Vector2 = Vector2(420.0, 300.0)
## What each seat casts in the fight.
const LOADS: Array = [[&"storm", &"bolt"], [&"frost", &"beam"], [&"fire", &"bolt"], [&"void", &"hammer"]]
const RINGS: Array[StringName] = [&"fire", &"frost", &"storm", &"lightning", &"", &"void"]

var _flow: Node = null
var _spells: Node = null
var _wizards: Array[Actor] = []


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Tide"]):
		return
	_flow = root.get_node("Flow")
	_spells = root.get_node("Spells")
	for seat in 4:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), TRIAL, &"", RoomKind.FILL_NONE))
	if not _flow.call("start_run", 0) or not await wait_for(func() -> bool: return _flow.call("get_wizard", 3) != null, 600):
		fail("the trial room did not start")
		return
	await settle(150)
	(root.get_node("Hud") as CanvasLayer).visible = false
	for body: Variant in (_flow.get("_enemies") as Array) + (_flow.call("dummies") as Array):
		if is_instance_valid(body):
			(body as Node).queue_free()
	var run: TideRun = root.get_node("Tide").call("run_of", 0) as TideRun
	run.wait = 1.0e9
	for seat in 4:
		var wizard := _flow.call("get_wizard", seat) as Actor
		wizard.set_place(MIDDLE + [Vector2(-60.0, -46.0), Vector2(-90.0, 14.0), Vector2(-30.0, 46.0), Vector2(20.0, -4.0)][seat])
		_wizards.append(wizard)
	for n in 7:
		root.get_node("Rewards").call("lay_coin", MIDDLE + Vector2(60.0 + 14.0 * n, 60.0 + 6.0 * (n % 2)))
	await settle(200)
	await shot("sand_calm")
	await _boss()
	await _wave(run)
	await _fight()


func _boss() -> void:
	var data: EnemyBase = DUMMY.duplicate() as EnemyBase
	data.scene = BOSS
	var foe: Actor = await _foe(data, MIDDLE + Vector2(110.0, -30.0))
	await settle(60)
	for ring in RINGS.size():
		var with: Array[StringName] = [&"nova", &"slow", &"bolt"]
		if RINGS[ring] != &"":
			with.push_front(RINGS[ring])
		_spells.call("install_staff", foe.id, ring + 1, _spells.call("compile_staff", with, STAFF))
		_spells.call("cast_staff", foe.id, ring + 1, foe.global_position, Vector2.from_angle(0.1 * ring), 100.0)
		await settle(11)
	_spells.call("install_staff", foe.id, 7, _spells.call("compile_staff", [&"frost", &"beam"] as Array[StringName], STAFF))
	_spells.call("cast_staff", foe.id, 7, foe.global_position, Vector2(-1.0, 0.25).normalized(), 100.0)
	await settle(4)
	await shot("sand_boss")
	foe.queue_free()
	await settle(300)


func _wave(run: TideRun) -> void:
	run.wait = run.clock
	if not await wait_for(func() -> bool: return run.phase == TideRun.Phase.COMING, 300):
		fail("no wave came")
		return
	run.wait = 1.0e9
	var images: Array[Image] = []
	for frames: int in [250, 420, 130, 130, 130, 130]:
		await settle(frames)
		images.append(crop_round(await grab(), on_screen(Vector2(190.0, 300.0)), Vector2i(210, 90)))
	var cell: Vector2i = images[0].get_size()
	var sheet := Image.create(cell.x * 2, cell.y * 3, false, images[0].get_format())
	for at in images.size():
		sheet.blit_rect(images[at], Rect2i(Vector2i.ZERO, cell), Vector2i(at % 2, at / 2) * cell)
	save(sheet, "sand_wave")


func _fight() -> void:
	EventBus.of(root).enemy_telegraphs_changed.emit(true)
	for n in 12:
		await _foe(FOES[n % FOES.size()], MIDDLE + Vector2.from_angle(TAU * n / 12.0) * Vector2(170.0, 110.0) + Vector2(20.0, 0.0))
	for seat in 4:
		var with: Array[StringName] = []
		with.assign(LOADS[seat])
		_spells.call("install_staff", _wizards[seat].id, 1, _spells.call("compile_staff", with, STAFF))
	for beat in 14:
		for seat in 4:
			_spells.call("cast_staff", _wizards[seat].id, 1, _wizards[seat].global_position, Vector2.from_angle(TAU * (0.25 * seat + 0.09 * beat)), 100.0)
		await settle(9)
	await shot("sand_fight")
	var near: Image = crop_round(await grab(), on_screen(MIDDLE + Vector2(-20.0, -10.0)), Vector2i(160, 90))
	near.resize(near.get_width() * 2, near.get_height() * 2, Image.INTERPOLATE_NEAREST)
	save(near, "sand_close")
	EventBus.of(root).enemy_telegraphs_changed.emit(false)


func _foe(data: EnemyBase, at: Vector2) -> Actor:
	var foe: Actor = RoomContents.make_body(data) as Actor
	_wizards[0].get_parent().add_child(foe)
	foe.set_place(at)
	await settle(2)
	return foe
