extends "res://tests/support/screenshot.gd"
## The castle's dark hall to try (CS1, docs/milestones/wizards-castle.md), entered as the owner enters it:
## the hub, then the developer menu's trial run.
##
## - `castle_menu`: the developer menu on its Trial runs; `castle_enter`: the hall as the party comes in;
## - `castle_carried`: a wizard in a corner no candle lights, by its own small light alone;
## - `castle_black`, `castle_half`, `castle_lit`: a fight with no candle lit but the first, with half of
##   them, with all; `castle_dim`: the first of these with "Darkness in dark halls" on;
## - `castle_players_2`, `castle_players_4`: two and four players in the fight, each in a view of their own.

const TRIAL: StringName = &"castle_trial"
const PLACES: PackedVector2Array = [Vector2(500.0, 400.0), Vector2(720.0, 330.0), Vector2(300.0, 540.0), Vector2(930.0, 560.0)]
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const FOES: Array[EnemyBase] = [
	preload("res://content/enemies/ember_imp/ember_imp.tres"),
	preload("res://content/enemies/rime_crook/rime_crook.tres"),
	preload("res://content/enemies/bone_scepter/bone_scepter.tres"),
	preload("res://content/enemies/splinter/splinter.tres"),
	preload("res://content/enemies/tomb_cudgel/tomb_cudgel.tres"),
	preload("res://content/enemies/storm_fork/storm_fork.tres"),
]
const FOREVER: float = 1.0e9

var _flow: Node = null
var _spells: Node = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Hud"]):
		return
	_flow = root.get_node("Flow")
	_spells = root.get_node("Spells")
	await _at_players(1)
	await _at_players(2)
	await _at_players(4)


func _at_players(players: int) -> void:
	_flow.call("stop_run")
	for seat in players:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	EventBus.of(root).hub_requested.emit(0)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", players - 1) != null, 300):
		fail("the hub did not start for %d" % players)
		return
	await settle(60)
	if players == 1:
		await _menu()
	else:
		EventBus.of(root).apply_command(&"dev_run_requested", [0, TRIAL])
	if not await wait_for(func() -> bool: return _in_trial(), 900):
		fail("the trial run did not start from the hub")
		return
	await settle(150)
	for seat in players:
		_wizard(seat).health.invincible = true
	if players > 1:
		await _fight(players)
		await shot("castle_players_%d" % players)
		return
	await shot("castle_enter")
	_clear_foes()
	_wizard(0).set_place(Vector2(700.0, 380.0))
	await settle(200)
	await shot("castle_carried")
	await _fight(1)
	_light(1)
	await settle(50)
	await shot("castle_black")
	EventBus.of(root).dark_halls_dim_changed.emit(true)
	await settle(40)
	await shot("castle_dim")
	EventBus.of(root).dark_halls_dim_changed.emit(false)
	_light(6)
	await settle(50)
	await shot("castle_half")
	_light(12)
	await settle(50)
	await shot("castle_lit")


func _menu() -> void:
	var menu: Node = (root.get_node("Hud").call("get_dev_menus") as Node).call("menu", 0)
	menu.call("open_menu")
	menu.call("show_tab", 2)
	menu.call("move", Vector2i.DOWN)
	menu.call("move", Vector2i.DOWN)
	menu.call("accept")
	await shot("castle_menu")
	menu.call("close_menu")
	EventBus.of(root).apply_command(&"dev_run_requested", [0, TRIAL])


func _in_trial() -> bool:
	var biome: Variant = _flow.get("biome")
	return _flow.get("mode") == &"run" and biome != null and biome.map != null and biome.map.room_templates[0] == TRIAL and _flow.call("get_wizard", 0) != null


func _wizard(seat: int) -> Actor:
	return _flow.call("get_wizard", seat) as Actor


func _clear_foes() -> void:
	for body: Variant in (_flow.get("_enemies") as Array) + (_flow.call("dummies") as Array):
		if is_instance_valid(body):
			(body as Node).queue_free()


## The players at their places, casting, with foes round each.
func _fight(players: int) -> void:
	_clear_foes()
	await settle(5)
	for seat in players:
		_wizard(seat).set_place(PLACES[seat])
		_spells.call("install_staff", _wizard(seat).id, 2, _spells.call("compile_staff", [&"lightning", &"bolt"] as Array[StringName], STAFF))
	var count: int = 10 + 4 * players
	for i in count:
		var data: EnemyBase = FOES[i % FOES.size()]
		var foe: Actor = RoomContents.make_body(data) as Actor
		_wizard(0).get_parent().add_child(foe)
		foe.set_place(PLACES[i % players] + Vector2.from_angle(TAU * float(i) / float(count) * 2.0) * Vector2(170.0, 110.0))
		foe.health.max_health = FOREVER
		foe.health.health = FOREVER
	for i in 70:
		if i % 25 == 20:
			for seat in players:
				var at: Vector2 = Actor.place_of(_wizard(seat))
				_spells.call("cast_staff", _wizard(seat).id, 2, at + Vector2(0.0, -14.0), Vector2.from_angle(float(i + seat)), 100.0)
		await settle(1)


## The first `lit` candles lit, the others out.
func _light(lit: int) -> void:
	var at: int = 0
	for body: Variant in _flow.get("contents").bodies:
		if is_instance_valid(body) and body is Actor and (body as Actor).prop != null and (body as Actor).prop.id == &"hall_candle":
			(body as Actor).state_triggers.enter(&"lit" if at < lit else &"unlit")
			at += 1
