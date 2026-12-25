extends "res://tests/support/screenshot.gd"
## Screenshots of the tome (meta progression MP10): a save that rescued the Scribe, raised its islet and
## holds 200 Runedust lands in the hub; seat 0's wizard walks to the Scribe's place, where the tome
## stands on its lectern, and its A opens the tome's menu (Vitality, Might, Focus and Stride, each with
## its icon, rank and price). Its health is shown on its panel before (100) and after A buys
## Vitality's first rank (110, whole: most health +10%).
##
## Shots: tome_place (the Scribe's islet, the tome on its lectern), tome_menu (the tome's menu),
## tome_menu_3x, tome_health_before (seat 0's panel, its health before), tome_health_after (after
## Vitality's first rank).

const PREFIX: String = "user://shot_tome_slot_"
const SLOT: int = 0
const BALANCE: int = 200


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Feel", "Events", "Run", "Registry"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var hud: Node = root.get_node("Hud")
	var events: EventBus = EventBus.of(root)
	var keeper_node: Node = hud.get("_save_keeper") as Node
	if keeper_node == null:
		fail("the HUD has no save keeper")
		return
	var slots := SaveSlots.new(PREFIX)
	slots.delete(SLOT)
	slots.create(SLOT)
	var save: SaveFile = slots.open(SLOT)
	save.add_runedust(BALANCE)
	save.add_meta_id(SaveMeta.FOLK, &"scribe")
	save.add_meta_id(SaveMeta.ISLETS, &"scribe_islet")
	keeper_node.set("slots", slots)
	root.get_node("Run").set("slots", slots)
	input.call("add_virtual_device", 0)
	events.emit_signal("save_slot_chosen", SLOT)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(60)
	var islets: HubIslets = flow.get("islets") as HubIslets
	var scribe: IsletBase = islets.islet(&"scribe_islet") if islets != null else null
	if scribe == null:
		fail("no Scribe's islet")
		return
	var wizard := flow.call("get_wizard", 0) as Actor
	var place: Vector2 = islets.origin_of(scribe) + scribe.place_at
	Actor.set_local_place_of(wizard, place + Vector2(4.0, 22.0))
	await settle(30)
	await shot("tome_place")
	var panel: Control = hud.call("get_panel", 0)
	var panel_half := Vector2i(ceili(panel.size.x * 0.5) + 6, ceili(panel.size.y * 0.5) + 6)
	var image: Image = await grab()
	save_crop(image, panel.get_global_rect().get_center(), "tome_health_before", panel_half, 3)
	var before: float = wizard.health.max_health
	var menu: Control = hud.call("get_place", 0) as Control
	tap(0, &"take")
	if not await wait_for(func() -> bool: return bool(menu.call("is_open")) and not bool(menu.call("is_moving")), 60):
		fail("A at the tome did not open its menu")
		return
	await settle(10)
	image = await grab()
	save(image, "tome_menu")
	var middle: Vector2 = (menu.get_global_rect().get_center() * 2.0).round()
	save_crop(image, middle, "tome_menu_3x", Vector2i(132, 90), 3)
	tap(0, &"accept")
	if not await wait_for(func() -> bool: return wizard.health.max_health > before, 60):
		fail("Vitality's first rank did not raise the wizard's health (%s)" % menu.call("title_text"))
		return
	tap(0, &"back")
	await settle(24)
	image = await grab()
	save_crop(image, panel.get_global_rect().get_center(), "tome_health_after", panel_half, 3)
	slots.delete(SLOT)
