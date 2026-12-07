extends "res://tests/support/screenshot.gd"
## THROWAWAY MOCKUP (shots/equipment-mockups only): the Equipment screen's three layouts over the
## hub, each full-screen (one player) and in four quarters (four players), then the comparison card
## over a staff on the ground. Drawn by tests/screenshots/mock/equipment_mock.gd.

const DevHub := preload("res://tests/support/dev_hub.gd")
const Mock := preload("res://tests/screenshots/mock/equipment_mock.gd")
const GlyphsScript := preload("res://core/input/input_glyphs.gd")

var _layer: CanvasLayer = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry", "Spells"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var spells: Node = root.get_node("Spells")
	for index in 4:
		input.call("add_virtual_device", index)
	var kinds: Array[int] = input.get("_pad_kind")
	for index in 4:
		kinds[index] = GlyphsScript.Kind.XBOX
	if not DevHub.start(flow, root.get_node("Registry")):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 3) != null):
		fail("the hub did not start with four wizards")
		return
	await settle(30)
	var hud: CanvasLayer = root.get_node("Hud") as CanvasLayer
	hud.visible = false
	_layer = CanvasLayer.new()
	_layer.layer = 60
	root.add_child(_layer)
	var names: Array[String] = ["a_rows", "b_figure", "c_bands"]
	var layouts: Array[int] = [Mock.Layout.ROWS, Mock.Layout.FIGURE, Mock.Layout.BANDS]
	for at in layouts.size():
		_show([0], layouts[at], true, spells, input)
		await shot("equipment_%s_full" % names[at])
		_show([0, 1, 2, 3], layouts[at], false, spells, input)
		await shot("equipment_%s_quarter" % names[at])
	_clear()
	hud.visible = true
	# The card over a staff on the ground, beside P1's wizard.
	for index in range(1, 4):
		var other: Node2D = flow.call("get_wizard", index) as Node2D
		if other != null:
			other.visible = false
	var wizard: Node2D = flow.call("get_wizard", 0) as Node2D
	var crystal: StaffBase = load("res://content/wizard/staffs/crystal/crystal.tres") as StaffBase
	var ground: Vector2 = wizard.global_position + Vector2(40.0, 26.0)
	var view: Dictionary = {"kind": &"staff", "id": &"crystal", "name": "Keen Crystal staff", "icon": null, "tier": 1, "head": crystal.head,
		"slots": crystal.slots, "cooldown": crystal.cooldown, "max_mana": crystal.max_mana, "mana_regen": crystal.mana_regen, "damage_mult": 1.0,
		"cards": [&"fire", &"bolt", &"bolt", &"plus_two"]}
	EventBus.of(root).emit_signal("ground_item_changed", 9100, ground, view)
	await settle(20)
	var mock: Control = _add(0, Mock.Layout.HINT, Rect2(0, 0, 640, 360), spells, input)
	mock.set("hint_at", on_screen(ground) / 2.0)
	mock.call("setup", spells, input)
	await shot("equipment_ground_hint")
	flow.call("stop_run")
	await create_timer(0.3).timeout


func _clear() -> void:
	for child in _layer.get_children():
		child.queue_free()


func _add(seat: int, layout: int, region: Rect2, spells: Node, input: Node) -> Control:
	var mock: Control = Mock.new()
	mock.set("seat", seat)
	mock.set("layout", layout)
	mock.set("region", region)
	mock.scale = Vector2(2, 2)
	mock.size = Vector2(640, 360)
	_layer.add_child(mock)
	return mock


func _show(seats: Array[int], layout: int, full: bool, spells: Node, input: Node) -> void:
	_clear()
	var focus: Array[int] = [0, 1, 2, 0]
	for seat in seats:
		var region := Rect2(0, 0, 640, 360)
		if not full:
			region = Rect2(Vector2(320.0 * (seat % 2), 180.0 * (seat / 2)), Vector2(320, 180))
		var mock: Control = _add(seat, layout, region, spells, input)
		mock.set("focus_hand", focus[seat])
		mock.call("setup", spells, input)
