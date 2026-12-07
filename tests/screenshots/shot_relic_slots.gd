extends "res://tests/support/screenshot.gd"
## Screenshots of the relic slots (the owner, 2026-12-07: only a worn relic does anything), in the
## hub: P1 takes three wards with two slots, so the first two are worn and the third waits in the bag;
## the inventory's Relics ring pointed at a worn one (relic_slots_worn: its gold line, "worn", A "Take
## off") and at the one carried (relic_slots_carried: "not worn", A "Wear"), then A on it with every
## slot full (relic_slots_full: the refusal's note).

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
	await open_inventory_tab(0)
	var menu: Node = _hud.call("get_inventory", 0)
	if not await wait_for(func() -> bool: return menu.call("is_open")):
		fail("the inventory did not open")
		return
	await _point(menu, "bag", relics)
	tap(0, &"accept")
	await settle(6)
	await _point(menu, "item", &"ember_ward")
	await settle(6)
	await shot("relic_slots_worn")
	await _point(menu, "item", &"spark_ward")
	await shot("relic_slots_carried")
	tap(0, &"accept")
	if not await wait_for(func() -> bool: return menu.call("note_text") != ""):
		fail("wearing a third ward was not refused")
		return
	await settle(2)
	await shot("relic_slots_full")
	tap(0, &"inventory")
	await settle(8)
	flow.call("stop_run")
	await create_timer(0.3).timeout


## Point P1's right stick at the entry of `menu` whose `key` is `value`, and hold it there.
func _point(menu: Node, key: String, value: Variant) -> void:
	var entry: int = menu.call("entry_of", key, value)
	if entry < 0:
		fail("%s %s is not on P1's ring" % [key, value])
		return
	_input.call("send_virtual_aim", 0, menu.call("menu").call("direction_to", entry))
	await settle(6)
