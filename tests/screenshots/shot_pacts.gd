extends "res://tests/support/screenshot.gd"
## Screenshots of the pacts (meta progression MP13, docs/milestones/meta-progression.md, "Pacts"): a
## save that rescued the Binder, raised its islet, won a run (Lean Purse's deed) and holds 200 Runedust
## lands in the hub; seat 0 buys Thin Veil at the pact stone, which turns it on, and turns Lean Purse on (the one
## place command, as the menu sends it), then its A at the stone opens the pact stone's menu: Thin Veil
## and Lean Purse "On", Brittle Staff locked by its deed. Then it walks into the rune circle, where the
## circle's line says which pacts the run takes.
##
## Shots: pact_menu (the screen, the menu open), pact_menu_3x (the menu), pact_line (the circle, its
## line and the prompt, 3x), pact_line_screen.

const PREFIX: String = "user://shot_pacts_slot_"
const SLOT: int = 0
const BALANCE: int = 200


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Run", "Progression"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var hud: Node = root.get_node("Hud")
	var progression: Node = root.get_node("Progression")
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
	save.add_meta_id(SaveMeta.FOLK, &"binder")
	save.add_meta_id(SaveMeta.ISLETS, &"binder_islet")
	save.add_meta_id(SaveMeta.DEEDS, &"run_won")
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
	var binder: IsletBase = islets.islet(&"binder_islet") if islets != null else null
	if binder == null:
		fail("no Binder's islet")
		return
	var wizard := flow.call("get_wizard", 0) as Actor
	Actor.set_local_place_of(wizard, islets.origin_of(binder) + binder.place_at + Vector2(4.0, 22.0))
	await settle(30)
	# Bought is on, and an unlocked one turns on, as the menu's A sends each (the one place command).
	for id: StringName in [&"thin_veil", &"lean_purse"]:
		events.emit_signal("place_act_requested", 0, PactBase.PLACE, id, 0)
		await settle(3)
	var on: Array[StringName] = (progression.call("hub_meta") as RunMeta).ids(RunMeta.PACTS_ON)
	if on != ([&"lean_purse", &"thin_veil"] as Array[StringName]):
		fail("the pacts on are %s, not Lean Purse and Thin Veil" % [on])
		return
	var menu: Control = hud.call("get_place", 0) as Control
	tap(0, &"take")
	if not await wait_for(func() -> bool: return bool(menu.call("is_open")) and not bool(menu.call("is_moving")), 60):
		fail("A at the pact stone did not open its menu")
		return
	await settle(10)
	var image: Image = await grab()
	save(image, "pact_menu")
	save_crop(image, (menu.get_global_rect().get_center() * 2.0).round(), "pact_menu_3x", Vector2i(132, 90), 3)
	tap(0, &"back")
	await settle(24)
	var circle: Array[Node2D] = (flow.get("contents") as RoomContents).with_role(HubRules.ROLE_RUN_START)
	if circle.is_empty():
		fail("the hub stands no rune circle")
		return
	var middle: Vector2 = circle[0].global_position
	Actor.set_place_of(wizard, middle + Vector2(-16.0, 10.0))
	if not await wait_for(func() -> bool: return bool(flow.call("is_stone_lit"))):
		fail("the circle did not light with the wizard in it")
		return
	await settle(60)
	var line: Control = hud.call("get_pact_line") as Control
	if line == null or not line.visible or String(line.call("words")) != "Pacts: Thin Veil, Lean Purse":
		fail("the circle's line does not say the pacts (%s)" % (line.call("words") if line != null else "no line"))
		return
	image = await grab()
	save_crop(image, on_screen(middle + Vector2(0.0, -10.0)), "pact_line", Vector2i(130, 84), 3)
	save(image, "pact_line_screen")
	slots.delete(SLOT)
