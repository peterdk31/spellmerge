extends "res://tests/support/screenshot.gd"
## THROWAWAY MOCKUP (shots/hud-style-mockups only, never merged): three styles of a new HUD look
## (the owner, 2026-12-07: "more modern and sharp"; clean flat panels, text at the screen's
## resolution), each on the same five screens over the real game with the HUD hidden: a boss fight
## with four players' corner panels and the boss bar (play), the pause menu's Gameplay tab (pause),
## then in the hub the Equipment screen (layout A), the item hint over a staff on the ground (hint) and
## P1's radial builder (radial). Plus the glass style's play and hint with the game's own pixel face at
## native size in place of Departure Mono, and a sheet of the fonts (fonts). Drawn by
## tests/screenshots/mock/hud_style_mock.gd; today's look by shot_hud_style_today.gd.

const Mock := preload("res://tests/screenshots/mock/hud_style_mock.gd")
const Stage := preload("res://tests/screenshots/mock/hud_style_stage.gd")
const NAMES: Array[String] = ["v1_minimal", "v2_glass", "v3_accent"]

var _layer: CanvasLayer = null
var _mock: Control = null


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
	_layer = CanvasLayer.new()
	_layer.layer = 60
	root.add_child(_layer)
	_mock = Mock.new()
	_layer.add_child(_mock)
	_mock.call("setup", root.get_node("Spells"))
	for style in 3:
		await _show(style, Mock.Screen.PLAY, "%s_play" % NAMES[style])
		await _show(style, Mock.Screen.PAUSE, "%s_pause" % NAMES[style])
	await _show(Mock.Style.GLASS, Mock.Screen.PLAY, "v2_glass_play_pixelfont", Mock.FontMode.PIXEL)
	await _show(Mock.Style.GLASS, Mock.Screen.FONTS, "fonts")
	_mock.visible = false
	hud.visible = true
	if not await stage.hub():
		return
	hud.visible = false
	_mock.visible = true
	var ground: Vector2 = stage.ground_staff(false)
	await settle(20)
	_mock.set("hint_at", on_screen(ground))
	for style in 3:
		await _show(style, Mock.Screen.HINT, "%s_hint" % NAMES[style])
		await _show(style, Mock.Screen.EQUIPMENT, "%s_equipment" % NAMES[style])
		await _show(style, Mock.Screen.RADIAL, "%s_radial" % NAMES[style])
	await _show(Mock.Style.GLASS, Mock.Screen.HINT, "v2_glass_hint_pixelfont", Mock.FontMode.PIXEL)
	root.get_node("Flow").call("stop_run")
	await create_timer(0.3).timeout


func _show(style: int, which: int, shot_name: String, font: int = Mock.FontMode.DEPARTURE) -> void:
	_mock.set("style", style)
	_mock.set("screen", which)
	_mock.set("font_mode", font)
	_mock.call("refresh")
	await settle(3)
	await shot(shot_name)
