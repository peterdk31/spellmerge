extends "res://tests/support/screenshot.gd"
## Screenshots of the relic slots (the owner, 2026-12-07: only a worn relic does anything), in the
## hub: P1 takes three wards with two slots, so the first two are worn and the third waits in the bag;
## the Inventory's Relics list, WORN beside the two worn and the third picked (relic_slots_inventory),
## then the Equipment screen's first relic slot's list with every slot full, the card saying what
## putting the third on swaps out (relic_slots_full).

const DevHub := preload("res://tests/support/dev_hub.gd")
const WARDS: Array[StringName] = [&"ember_ward", &"rime_ward", &"spark_ward"]

var _input: Node = null
var _hud: Node = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry"]):
		return
	_input = root.get_node("PlayerInput")
	_hud = root.get_node("Hud")
	var flow: Node = root.get_node("Flow")
	_input.call("add_virtual_device", 0)
	if not DevHub.start(flow, root.get_node("Registry")):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("the hub did not start with a wizard")
		return
	var inventory: Inventory = (flow.call("get_wizard", 0) as Actor).inventory
	var relics: StringName = ItemKinds.bag_of(ItemKinds.RELIC)
	for id: StringName in inventory.worn_relics():
		if id != &"":
			inventory.take(relics, id, inventory.count_of(relics, id))
	for id: StringName in WARDS:
		inventory.add(ItemStack.of(ItemKinds.RELIC, id, 1))
	if inventory.worn_relics() != ([&"ember_ward", &"rime_ward"] as Array[StringName]):
		fail("the first two wards are not the ones worn: %s" % [inventory.worn_relics()])
		return
	# The Inventory's Relics: WORN on the two worn, the third carried.
	await open_inventory_tab(0)
	var menu: Node = _hud.call("get_inventory", 0)
	if not await wait_for(func() -> bool: return menu.call("is_open")):
		fail("the inventory did not open")
		return
	await enter_inventory_bag(0, relics)
	if not await pick_inventory_row(0, "id", &"spark_ward"):
		fail("the spark ward is not in the Relics list")
		return
	await settle(8)
	await shot("relic_slots_inventory")
	tap(0, &"inventory")
	await settle(8)
	# Equipment: the first relic slot's list, every slot full: putting one on swaps out the one there.
	tap(0, &"inventory")
	var screen: Node = _hud.call("get_equipment", 0)
	if not await wait_for(func() -> bool: return screen.call("is_open")):
		fail("the Equipment screen did not open")
		return
	for _step in 4:
		tap(0, &"quick_down")
		await settle(1)
	tap(0, &"accept")
	await settle(12)
	await shot("relic_slots_full")
	tap(0, &"back")
	tap(0, &"back")
	await settle(8)
	flow.call("stop_run")
	await create_timer(0.3).timeout
