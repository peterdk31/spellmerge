extends "res://tests/support/screenshot.gd"
## Screenshots of the corner panels and the boss bar in B "Dock" (HUD redesign H3, the owner's
## decisions of 2026-12-07): the panels flush in their corners, open on the screen's sides, the seat
## told by its mark and pips; health a big number with its line and the stagger line under it; each
## staff a tile (its chip, its next card, its casts as pips, its mana along its foot, a delay's shade
## falling from its top) and the quick-use block beside them; the boss bar hanging from the top edge.
##
## The hub with the dev staffs (tests/support/dev_hub.gd), a boss told to the HUD on the bus. Shots:
## one player and four players in play with the boss bar, at Normal and Large text
## (`hud_dock_1p_normal`, `hud_dock_1p_large`, `hud_dock_4p_normal`, `hud_dock_4p_large`); the strip of
## casts' tab moving from one staff to another as it casts, two frames side by side, 3x
## (`hud_dock_tab_move`: the frame of the cast, and a few frames on); one panel 3x
## (`hud_dock_panel_zoom`, and `hud_dock_panel_zoom_large`); and two players on the equal split, parted
## (`hud_dock_split_2p`).
##
## godot --path . --fixed-fps 60 --script res://tests/screenshots/shot_hud_dock.gd

const DevHub := preload("res://tests/support/dev_hub.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")

## The staffs every wizard starts with: a dash; three casts; one with a wasted card; a long one.
const CARDS: Array = [
	[&"dash"],
	[&"fire", &"bolt", &"frost", &"nova", &"bolt", &"bolt"],
	[&"fire", &"on_hit", &"on_expire", &"bolt", &"lightning", &"nova", &"bolt", &"homing"],
	[&"bolt", &"fire", &"bolt", &"frost", &"bolt", &"lightning", &"bolt", &"void", &"bolt", &"storm", &"bolt", &"pierce", &"bolt", &"chain", &"bolt", &"bigger", &"orbit"],
]
## Which staffs each player casts before the shot, so the corners show a delay, a recharge and a
## cycle moved on.
const CASTS: Array = [[&"staff_2", &"staff_1"], [&"staff_4", &"staff_1"], [&"staff_3", &"staff_2"], [&"staff_2"]]
## The boss told to the HUD: an actor id no body has, its name, its phases' marks.
const BOSS: int = 9000
const BOSS_NAME: String = "The Old Broom"
const MARKS: PackedFloat32Array = [0.66, 0.33]

var _input: Node = null
var _flow: Node = null
var _events: EventBus = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry", "Feel"]):
		return
	_input = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	_events = EventBus.of(root)
	_input.call("add_virtual_device", 0)
	if not await _start_hub(1):
		return
	await _cast_all(1)
	_show_boss()
	await settle(12)
	await _both_sizes("hud_dock_1p")
	var hud: Node = root.get_node("Hud")
	var panel: Control = hud.call("get_panel", 0)
	var image: Image = await grab()
	save_crop(image, _centre(panel), "hud_dock_panel_zoom", _half(panel), 3)
	await _tab_move(hud, panel)
	_text_size(TextSize.LARGE)
	await settle(4)
	image = await grab()
	save_crop(image, _centre(panel), "hud_dock_panel_zoom_large", _half(panel), 3)
	_text_size(TextSize.NORMAL)
	_flow.call("stop_run")
	await settle(3)
	_input.call("add_virtual_device", 1)
	if not await _split_two():
		return
	_flow.call("stop_run")
	root.get_node("Feel").call("set_split_mode", SplitScreenSetting.DEFAULT)
	await settle(3)
	for index in range(2, 4):
		_input.call("add_virtual_device", index)
	if not await _start_hub(4):
		return
	await _cast_all(4)
	_show_boss()
	await settle(12)
	await _both_sizes("hud_dock_4p")
	_flow.call("stop_run")
	await settle(3)


## The dev hub started with `players` wizards, each protected; false (and failed) if it did not.
func _start_hub(players: int) -> bool:
	if not DevHub.start(_flow, root.get_node("Registry"), CARDS):
		fail("the hub did not start for %d players" % players)
		return false
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", players - 1) != null):
		fail("the hub has no wizard %d" % players)
		return false
	for index in players:
		Downed.of(_flow.call("get_wizard", index) as Node).protect(60.0)
	await settle(5)
	return true


## A boss in play as the bus tells it: its bar at 62%, its stagger meter part full with its notch.
func _show_boss() -> void:
	_events.boss_shown.emit(BOSS, BOSS_NAME, "", MARKS, false)
	_events.boss_health_changed.emit(BOSS, 62.0, 100.0)
	_events.stagger_changed.emit(BOSS, 0.4, 0.8, false)


## The screen now at Normal text and at Large (`<prefix>_normal`, `<prefix>_large`).
func _both_sizes(prefix: String) -> void:
	await shot(prefix + "_normal")
	_text_size(TextSize.LARGE)
	await settle(6)
	await shot(prefix + "_large")
	_text_size(TextSize.NORMAL)
	await settle(6)


func _text_size(size: int) -> void:
	_events.text_size_changed.emit(size)


## Player 1's strip of casts moving its tab from the staff shown to staff 4 as it casts: the frame after
## the cast and three frames on (the neck sliding, the sequences cross-fading), side by side (3x).
func _tab_move(hud: Node, panel: Control) -> void:
	hud.set_process(false)
	var strip: Object = panel.call("cast_strip")
	strip.call("show_staff", 1, true)
	await settle(2)
	var row: Object = panel.call("staff_row", 3)
	row.call("set_timing", 0, 0.0)
	row.call("set_timing", 0, 1.0)
	strip.call("step")
	await settle(1)
	var first: Image = crop_round(await grab(), _centre(panel), _half(panel))
	for frame in 3:
		row.call("set_timing", 0, 1.0 - (frame + 1) * 0.02)
		strip.call("step")
	await settle(1)
	var later: Image = crop_round(await grab(), _centre(panel), _half(panel))
	var pair := Image.create(first.get_width() * 2 + 4, first.get_height(), false, first.get_format())
	pair.blit_rect(first, Rect2i(Vector2i.ZERO, first.get_size()), Vector2i.ZERO)
	pair.blit_rect(later, Rect2i(Vector2i.ZERO, later.get_size()), Vector2i(first.get_width() + 4, 0))
	pair.resize(pair.get_width() * 3, pair.get_height() * 3, Image.INTERPOLATE_NEAREST)
	save(pair, "hud_dock_tab_move")
	hud.set_process(true)
	await settle(2)


## Two players on the equal split, parted into the split map's two side rooms; false (and failed) if
## the map did not start.
func _split_two() -> bool:
	var feel: Node = root.get_node("Feel")
	var registry: Node = root.get_node("Registry")
	feel.call("set_split_mode", SplitScreenSetting.EQUAL)
	var map: BiomeMap = BiomeMaps.split(registry)
	var west: Vector2 = BiomeMaps.socket_point(registry, map, 1, RoomSocket.Facing.EAST)
	var east: Vector2 = BiomeMaps.socket_point(registry, map, 2, RoomSocket.Facing.WEST)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	if not _flow.call("start_biome", 0, map, fights):
		fail("the split map did not start")
		return false
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 1) != null):
		fail("no second wizard on the split map")
		return false
	await settle(30)
	Actor.set_place_of(_flow.call("get_wizard", 0) as Node2D, west - Vector2(120.0, 0.0))
	Actor.set_place_of(_flow.call("get_wizard", 1) as Node2D, east + Vector2(120.0, 0.0))
	_show_boss()
	await settle(150)
	await shot("hud_dock_split_2p")
	return true


## Each of the first `players` players casts their staffs in CASTS, a few frames apart.
func _cast_all(players: int) -> void:
	for index in players:
		_input.call("send_virtual_aim", index, Vector2.UP)
	for round in 2:
		for index in players:
			var casts: Array = CASTS[index]
			if round < casts.size():
				tap(index, casts[round])
		await settle(8)
	await settle(6)


## A panel's centre and half its size round it, padded, in the 640x360 layout.
func _centre(panel: Control) -> Vector2:
	return panel.get_global_rect().get_center()


func _half(panel: Control) -> Vector2i:
	return Vector2i(ceili(panel.size.x * 0.5) + 6, ceili(panel.size.y * 0.5) + 6)
