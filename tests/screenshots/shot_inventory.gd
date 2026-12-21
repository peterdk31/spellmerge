extends "res://tests/support/screenshot.gd"
## Screenshots of the Inventory tab (hud/menus/inventory/; the owner, 2026-12-07: "the inventory is
## just to view and drop items"), in the hub (the dev staffs, tests/support/dev_hub.gd): P1 alone, with
## two staffs, sigils (one on RT's staff), three wards (two worn) and potions, the Inventory over the
## whole view: the Staffs list with a bag staff picked and its card comparing it (inventory_staffs),
## the Cards list (inventory_cards), the Relics list with WORN beside the worn (inventory_relics), the
## Sigils list with the one on a staff marked with its hand (inventory_sigils); then four players, each
## Inventory in its quarter on another bag (inventory_four_players).

const DevHub := preload("res://tests/support/dev_hub.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

var _input: Node = null
var _hud: Node = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry"]):
		return
	_input = root.get_node("PlayerInput")
	_hud = root.get_node("Hud")
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	_input.call("add_virtual_device", 0)
	if not DevHub.start(flow, registry):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("the hub did not start with a wizard")
		return
	_fill((flow.call("get_wizard", 0) as Actor).inventory, registry)
	await settle(10)
	if not await _open([0]):
		return
	await enter_inventory_bag(0, &"staffs")
	var menu: Node = _hud.call("get_inventory", 0)
	var rows: Array = menu.call("rows")
	if not await pick_inventory_row(0, "hand", -1):
		fail("no bag staff in the Staffs list (%d rows)" % rows.size())
		return
	await settle(12)
	await shot("inventory_staffs")
	for bag: StringName in [&"cards", &"relics", &"sigils"]:
		tap(0, &"back")
		await settle(2)
		await enter_inventory_bag(0, bag)
		if bag == &"sigils":
			await pick_inventory_row(0, "hand", 1)
		await settle(12)
		await shot("inventory_%s" % bag)
	tap(0, &"inventory")
	await settle(8)
	for index in range(1, 4):
		_input.call("add_virtual_device", index)
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 3) != null):
		fail("the other three wizards did not come")
		return
	for index in range(1, 4):
		_fill((flow.call("get_wizard", index) as Actor).inventory, registry)
	await settle(30)
	if not await _open([0, 1, 2, 3]):
		return
	var bags: Array[StringName] = [&"staffs", &"cards", &"relics", &"potions"]
	for index in 4:
		await enter_inventory_bag(index, bags[index])
	await settle(12)
	await shot("inventory_four_players")
	for index in 4:
		tap(index, &"inventory")
	await settle(8)
	flow.call("stop_run")
	await create_timer(0.3).timeout


## Two staffs in the bag, two sigils (one on RT's staff), three wards (the first two worn), potions.
func _fill(inventory: Inventory, registry: Node) -> void:
	inventory.registry = registry as RegistryScript
	for id: StringName in [&"crystal", &"moon"]:
		var staff: StaffBase = registry.call("get_resource", &"wizard", id) as StaffBase
		if staff != null:
			inventory.add(ItemStack.of_staff(staff, [&"bolt", &"plus_two"] as Array[StringName]))
	inventory.add(ItemStack.of(ItemKinds.SIGIL, &"cast_when_hurt", 2))
	inventory.add(ItemStack.of(ItemKinds.SIGIL, &"cast_on_kill", 1))
	inventory.put_sigil(inventory.hands()[1], &"cast_when_hurt")
	var relics: StringName = ItemKinds.bag_of(ItemKinds.RELIC)
	for id: StringName in inventory.worn_relics():
		if id != &"":
			inventory.take(relics, id, inventory.count_of(relics, id))
	for id: StringName in [&"ember_ward", &"rime_ward", &"spark_ward"]:
		inventory.add(ItemStack.of(ItemKinds.RELIC, id, 1))
	inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 2))
	inventory.add(ItemStack.of(ItemKinds.POTION, &"vigor", 1))


## Open each of `players`' Inventory (Select opens the tab last shown: from Equipment, RB goes on to the
## Inventory); fails unless every one opened.
func _open(players: Array[int]) -> bool:
	for player in players:
		tap(player, &"inventory")
	await settle(2)
	for player in players:
		if _hud.call("get_equipment", player).call("is_open"):
			tap(player, &"page_next")
	var opened: bool = await wait_for(func() -> bool: return players.all(func(player: int) -> bool: return _hud.call("get_inventory", player).call("is_open")))
	if not opened:
		fail("the inventories of players %s did not all open" % str(players.map(func(player: int) -> int: return player + 1)))
	return opened
