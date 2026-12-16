extends "res://tests/support/screenshot.gd"
## Screenshots of the blueprint table and the hub's bag (meta progression MP9): first a fresh save (a
## slot of the shot's own): the party lands in the hub and seat 0 opens its inventory: every card it
## holds, on its staffs or in its bag, is the core set's (the owner, 2026-12-16, "Unlocked only"). Then a second slot whose save has rescued the Wright,
## raised its islet, found three blueprints and holds 40 Runedust: the hub lands, seat 0's wizard walks to
## the Wright's place, its A opens the blueprint table's menu (the found blueprints, each with its
## icon, tier and price); A builds the first: its price is paid, the title says "Built" and the table
## lights. The card built is in the wizard's bag at once (meta progression MP9b, Flow's `HubBag`): its
## Inventory's Cards list, the built card picked.
##
## Shots: blueprint_hub_bag (a fresh save's equipment: only core cards), blueprint_hub_bag_cards (its bag's cards), blueprint_table_menu (the table's
## menu with the found blueprints), blueprint_table_menu_3x, blueprint_built (just after one was built),
## blueprint_built_3x, blueprint_built_bag (the built card in the bag at once).

const PREFIX: String = "user://shot_blueprint_slot_"
const FRESH: int = 0
const SLOT: int = 1
const BALANCE: int = 40
const FOUND: Array[StringName] = [&"frost", &"spray", &"echoing_bell"]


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
	for slot: int in [FRESH, SLOT]:
		slots.delete(slot)
		slots.create(slot)
	var save: SaveFile = slots.open(SLOT)
	save.add_runedust(BALANCE)
	save.add_meta_id(SaveMeta.FOLK, &"wright")
	save.add_meta_id(SaveMeta.ISLETS, &"wright_islet")
	for id: StringName in FOUND:
		save.add_meta_id(SaveMeta.BLUEPRINTS, id)
	keeper_node.set("slots", slots)
	root.get_node("Run").set("slots", slots)
	input.call("add_virtual_device", 0)
	# A fresh save's hub bag.
	events.emit_signal("save_slot_chosen", FRESH)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(40)
	var wizard := flow.call("get_wizard", 0) as Actor
	var core: Array[StringName] = root.get_node("Registry").call("core_set")
	var held: Array[StringName] = []
	for stack: ItemStack in wizard.inventory.stacks_in(&"cards"):
		held.append(stack.id)
	for number: int in wizard.inventory.numbers():
		held.append_array(wizard.inventory.cards_of(number))
	for id: StringName in held:
		if id != &"" and not core.has(id):
			fail("a fresh save's wizard holds %s, outside the core set" % id)
			return
	var screen: Node = hud.call("get_equipment", 0)
	tap(0, &"inventory")
	if not await wait_for(func() -> bool: return bool(screen.call("is_open"))):
		fail("the Equipment screen did not open")
		return
	await settle(12)
	await shot("blueprint_hub_bag")
	# Its bag's cards (the Inventory page).
	tap(0, &"page_next")
	await settle(6)
	await enter_inventory_bag(0, &"cards")
	await settle(12)
	await shot("blueprint_hub_bag_cards")
	tap(0, &"back")
	await settle(4)
	tap(0, &"back")
	await settle(12)
	# The second save: the Wright's islet up and three blueprints found.
	events.emit_signal("save_slot_chosen", SLOT)
	events.emit_signal("hub_requested", 0)
	await settle(10)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start again")
		return
	await settle(60)
	var islets: HubIslets = flow.get("islets") as HubIslets
	var wright: IsletBase = islets.islet(&"wright_islet") if islets != null else null
	if wright == null:
		fail("no Wright's islet")
		return
	var place: Vector2 = islets.origin_of(wright) + wright.place_at
	Actor.set_local_place_of(flow.call("get_wizard", 0) as Node2D, place + Vector2(4.0, 22.0))
	await settle(30)
	var menu: Control = hud.call("get_place", 0) as Control
	tap(0, &"take")
	if not await wait_for(func() -> bool: return bool(menu.call("is_open")) and not bool(menu.call("is_moving")), 60):
		fail("A at the blueprint table did not open its menu")
		return
	if String(menu.call("title_text")) == "Nothing here yet":
		fail("the table lists no blueprint")
		return
	await settle(10)
	var image: Image = await grab()
	save(image, "blueprint_table_menu")
	var middle: Vector2 = (menu.get_global_rect().get_center() * 2.0).round()
	save_crop(image, middle, "blueprint_table_menu_3x", Vector2i(132, 90), 3)
	tap(0, &"accept")
	if not await wait_for(func() -> bool: return String(menu.call("title_text")).begins_with("Built"), 60):
		fail("no blueprint was built (%s)" % menu.call("title_text"))
		return
	await settle(16)
	image = await grab()
	save(image, "blueprint_built")
	save_crop(image, middle, "blueprint_built_3x", Vector2i(132, 90), 3)
	# The card built is in the hub's bag at once: the Cards list, its row picked.
	var built: StringName = &""
	for id: StringName in FOUND:
		if (flow.call("get_wizard", 0) as Actor).inventory.lent_of(id) > 0:
			built = id
	if built == &"":
		fail("the card built is not in the hub's bag")
		return
	tap(0, &"back")
	await settle(12)
	tap(0, &"inventory")
	if not await wait_for(func() -> bool: return bool(screen.call("is_open"))):
		fail("the Equipment screen did not open again")
		return
	await settle(6)
	tap(0, &"page_next")
	await settle(6)
	await enter_inventory_bag(0, &"cards")
	if not await pick_inventory_row(0, "id", built):
		fail("the Cards list has no row of %s" % built)
		return
	await settle(12)
	await shot("blueprint_built_bag")
	for slot: int in [FRESH, SLOT]:
		slots.delete(slot)
