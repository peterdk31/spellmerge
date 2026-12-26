extends "res://tests/support/screenshot.gd"
## Screenshots of the developer menu (hud/menus/dev/; the owner, 2026-12-09), in the hub, P1 alone:
## the combo's fill halfway through the hold (dev_hold); the Give tab on the Cards list at level 2,
## each card with its icon, pips and tier (dev_give, with the scroll cue beside the long list); the Give tab on the Relics list (dev_give_relics);
## the Sounds tab on the new ones, one playing with half the candles lit (dev_sounds);
## the Spawn tab on the Bosses list (dev_spawn); then a boss spawned in front of the wizard, its
## intro moved past, fighting with its bar at the top (dev_boss).

const DevHub := preload("res://tests/support/dev_hub.gd")
const DevCombo := preload("res://hud/menus/dev/dev_combo.gd")
const Rows := preload("res://hud/menus/dev/dev_rows.gd")
const BOSS: StringName = &"old_broom"

var _hud: Node = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry"]):
		return
	var input: Node = root.get_node("PlayerInput")
	_hud = root.get_node("Hud")
	var flow: Node = root.get_node("Flow")
	input.call("add_virtual_device", 0)
	if not DevHub.start(flow, root.get_node("Registry")):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("the hub did not start with a wizard")
		return
	await settle(20)
	var menus: Node = _hud.call("get_dev_menus")
	menus.call("press_key", KEY_F12, true)
	await settle(roundi(DevCombo.HOLD_SECONDS * 60.0 * 0.5))
	await shot("dev_hold")
	var menu: Control = menus.call("menu", 0)
	if not await wait_for(func() -> bool: return menu.is_open(), 180):
		fail("the developer menu did not open")
		return
	menus.call("press_key", KEY_F12, false)
	if not await _enter(menu, ItemKinds.bag_of(ItemKinds.CARD)):
		return
	menu.call("step_level")
	# A screen on (RT) and a few rows: the scroll cue shows where the long list is.
	menu.call("page", 1)
	for _step in 3:
		menu.call("move", Vector2i(0, 1))
	await settle(20)
	await shot("dev_give")
	menu.call("back")
	if not await _enter(menu, ItemKinds.bag_of(ItemKinds.RELIC)):
		return
	await settle(20)
	await shot("dev_give_relics")
	menu.call("show_tab", Rows.SOUNDS)
	if not await _enter(menu, &"new_sounds"):
		return
	menu.call("move", Vector2i(0, 1))
	menu.call("accept")
	menu.call("light_candles", 0.5)
	await settle(20)
	await shot("dev_sounds")
	menu.call("show_tab", Rows.SPAWN)
	if not await _enter(menu, &"bosses"):
		return
	await settle(20)
	await shot("dev_spawn")
	var rows: Array = menu.call("rows")
	for at in rows.size():
		if (rows[at] as Dictionary)["id"] == BOSS:
			break
		menu.call("move", Vector2i(0, 1))
	menu.call("accept")
	await settle(4)
	menu.call("close_menu")
	var events: Node = root.get_node("Events")
	# Its intro, if it opened, is moved past as any seat's A would.
	for page in 6:
		await settle(10)
		if bool((flow.get(&"boss_intro") as BossIntroHold).opened):
			events.emit_signal("boss_intro_next_requested", 0, (flow.get(&"boss_intro") as BossIntroHold).page)
	await settle(150)
	await shot("dev_boss")
	flow.call("stop_run")
	await create_timer(0.3).timeout


## Down the open menu's column to `section`, then into its list; fails when it is not there.
func _enter(menu: Control, section: StringName) -> bool:
	for _step in 10:
		menu.call("move", Vector2i(0, -1))
	menu.call("move", Vector2i(0, 1))
	for _step in 10:
		if menu.call("focused_section") == section:
			break
		menu.call("move", Vector2i(0, 1))
	if menu.call("focused_section") != section:
		fail("no section %s in the developer menu" % section)
		return false
	menu.call("accept")
	await settle(2)
	return true
