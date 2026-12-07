extends "res://tests/support/screenshot.gd"
## THROWAWAY (shots/hud-style-mockups only, never merged): today's HUD on the five screens the HUD
## style mockups redraw (tests/screenshots/shot_hud_style_mockups.gd), for comparison: a boss fight
## with four players' corner panels and the boss bar (today_play), the pause menu's Gameplay tab
## (today_pause), then in the hub a staff on the ground with its item card (today_hint) and P1's radial
## builder (today_radial). The Equipment screen has no today: its mock (shots/equipment-mockups,
## layout A) is copied as today_equipment.

const DevHub := preload("res://tests/support/dev_hub.gd")
const GlyphsScript := preload("res://core/input/input_glyphs.gd")
const Stage := preload("res://tests/screenshots/mock/hud_style_stage.gd")


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry", "Spells", "Combat", "UIFocus"]):
		return
	var stage := Stage.new(self)
	if not await stage.boss_fight():
		return
	await shot("today_play")
	var hud: Node = root.get_node("Hud")
	var ui_focus: Node = root.get_node("UIFocus")
	tap(0, &"pause")
	await settle(30)
	var menu: Control = hud.call("get_pause_menu") as Control
	if not menu.call("is_open"):
		fail("the pause menu did not open")
		return
	ui_focus.call("focus", 0, menu.call("button", "Settings"))
	tap(0, &"accept")
	await settle(30)
	for step in 4:
		tap(0, &"page_next")
		await settle(20)
	await shot("today_pause")
	tap(0, &"pause")
	await settle(30)
	if not await stage.hub():
		return
	var ground: Vector2 = stage.ground_staff(true)
	await settle(24)
	await shot("today_hint")
	stage.clear_ground()
	await settle(10)
	hud.call("_on_builder_options_changed", 0, true)
	tap(0, &"back")
	if not await wait_for(func() -> bool: return hud.call("get_radial", 0).call("is_open")):
		fail("the radial builder did not open")
		return
	root.get_node("PlayerInput").call("send_virtual_aim", 0, hud.call("get_radial", 0).call("direction_to", &"atom"))
	await settle(10)
	await shot("today_radial")
	root.get_node("Flow").call("stop_run")
	await create_timer(0.3).timeout
