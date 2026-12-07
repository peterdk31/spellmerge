extends "res://tests/support/screenshot.gd"
## THROWAWAY MOCKUP, round two (shots/hud-style-mockups only, never merged): the two layouts of
## tests/screenshots/mock/hud_style2_mock.gd (RAIL and DOCK) over the real game with the HUD hidden:
## a boss fight with four players and the boss bar (play), the pause menu's Gameplay tab (pause), then
## in the hub the Equipment screen full (equipment) and in four quarters (equipment_quarters), the
## item hint over a staff on the ground (hint) and P1's radial builder (radial).

const Mock := preload("res://tests/screenshots/mock/hud_style2_mock.gd")
const Stage := preload("res://tests/screenshots/mock/hud_style_stage.gd")
const NAMES: Array[String] = ["a_rail", "b_dock"]

var _mock: Control = null
## The game's HUD under a menu (PLAY), so a menu's backdrop dims it as a whole.
var _base: Control = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry", "Spells", "Combat"]):
		return
	var stage := Stage.new(self)
	if not await stage.boss_fight():
		return
	var hud: CanvasLayer = root.get_node("Hud") as CanvasLayer
	hud.visible = false
	var layer := CanvasLayer.new()
	layer.layer = 60
	root.add_child(layer)
	_base = Mock.new()
	layer.add_child(_base)
	_base.call("setup", root.get_node("Spells"))
	_base.set("screen", Mock.Screen.PLAY)
	_base.visible = false
	_mock = Mock.new()
	layer.add_child(_mock)
	_mock.call("setup", root.get_node("Spells"))
	for look in 2:
		await _show(look, Mock.Screen.PLAY, "%s_play" % NAMES[look])
		await _show(look, Mock.Screen.PAUSE, "%s_pause" % NAMES[look])
	_mock.visible = false
	hud.visible = true
	if not await stage.hub():
		return
	hud.visible = false
	_mock.visible = true
	var ground: Vector2 = stage.ground_staff(false)
	await settle(20)
	_mock.set("hint_at", on_screen(ground))
	for look in 2:
		await _show(look, Mock.Screen.EQUIPMENT, "%s_equipment" % NAMES[look])
		await _show(look, Mock.Screen.EQUIPMENT_QUARTERS, "%s_equipment_quarters" % NAMES[look])
		await _show(look, Mock.Screen.HINT, "%s_hint" % NAMES[look])
		await _show(look, Mock.Screen.RADIAL, "%s_radial" % NAMES[look])
	root.get_node("Flow").call("stop_run")
	await create_timer(0.3).timeout


func _show(look: int, which: int, shot_name: String) -> void:
	_base.visible = which == Mock.Screen.PAUSE
	_base.set("look", look)
	_base.call("refresh")
	_mock.set("look", look)
	_mock.set("screen", which)
	_mock.call("refresh")
	await settle(3)
	await shot(shot_name)
