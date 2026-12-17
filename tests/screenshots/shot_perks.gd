extends "res://tests/support/screenshot.gd"
## Screenshots of the perks (meta progression MP14, docs/milestones/meta-progression.md, "Perks:
## unlocks in groups"): a save that rescued the Steward and the Binder, raised their islets and holds 200
## Runedust lands in the hub; seat 0 buys Pocket Key and then Dowsing Rod at the perk satchel (the one
## place command, as the menu sends it: bought is set, so Dowsing Rod takes Pocket Key's place, one a
## group) and turns Thin Veil on at the pact stone; then its A at the satchel opens the satchel's menu:
## Pocket Key "Off", Dowsing Rod "Set", Cartographer priced 20 (a third Pathfinder). It walks into the
## rune circle, where the circle's line says the pact and, under it, the perk the run takes. The perks
## at work in a run: `shot_perk_runs.gd`.
##
## Shots: perk_menu (the screen, the menu open), perk_menu_3x (the menu), perk_line (the circle, its
## two lines and the prompt, 3x), perk_line_screen.

const PREFIX: String = "user://shot_perks_slot_"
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
	for folk: StringName in [&"steward", &"binder"]:
		save.add_meta_id(SaveMeta.FOLK, folk)
		save.add_meta_id(SaveMeta.ISLETS, StringName("%s_islet" % folk))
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
	var steward: IsletBase = islets.islet(&"steward_islet") if islets != null else null
	if steward == null:
		fail("no Steward's islet")
		return
	var wizard := flow.call("get_wizard", 0) as Actor
	Actor.set_local_place_of(wizard, islets.origin_of(steward) + steward.place_at + Vector2(4.0, 22.0))
	await settle(30)
	# Bought (and so set), as the menu's A sends each (the one place command); then a pact on.
	for act: Array in [[PerkBase.PLACE, &"pocket_key"], [PerkBase.PLACE, &"dowsing_rod"], [PactBase.PLACE, &"thin_veil"], [PactBase.PLACE, &"thin_veil"]]:
		events.emit_signal("place_act_requested", 0, act[0], act[1], 0)
		await settle(3)
	var meta: RunMeta = progression.call("hub_meta") as RunMeta
	if meta.ids(RunMeta.PERKS_ON) != ([&"dowsing_rod"] as Array[StringName]) or not meta.has(RunMeta.PACTS_ON, &"thin_veil"):
		fail("the perks set are %s and the pacts on %s, not Dowsing Rod and Thin Veil" % [meta.ids(RunMeta.PERKS_ON), meta.ids(RunMeta.PACTS_ON)])
		return
	var menu: Control = hud.call("get_place", 0) as Control
	tap(0, &"take")
	if not await wait_for(func() -> bool: return bool(menu.call("is_open")) and not bool(menu.call("is_moving")), 60):
		fail("A at the perk satchel did not open its menu")
		return
	await settle(10)
	var image: Image = await grab()
	save(image, "perk_menu")
	save_crop(image, (menu.get_global_rect().get_center() * 2.0).round(), "perk_menu_3x", Vector2i(132, 90), 3)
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
	if line == null or not line.visible or String(line.call("words")) != "Pacts: Thin Veil\nPerks: Dowsing Rod":
		fail("the circle's line does not say the pact and the perk (%s)" % (line.call("words") if line != null else "no line"))
		return
	image = await grab()
	save_crop(image, on_screen(middle + Vector2(0.0, -4.0)), "perk_line", Vector2i(130, 84), 3)
	save(image, "perk_line_screen")
	flow.call("stop_run")
	slots.delete(SLOT)
	await create_timer(0.3).timeout
