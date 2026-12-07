extends "res://tests/support/screenshot.gd"
## Screenshots of card levels (docs/milestones/run-loop.md, RL6a), in the hub: P1's cards at levels 1,
## 2 and 3, each a tile of its own with its pips, and RB's staff holding a bolt at each level, the
## level 2 tile pointed at and the info panel saying what its level does (card_levels_builder); the
## inventory's carriers with a bolt entry a level, the level 2 one pointed at (card_levels_inventory);
## and an altar offering a level 2 bolt, its hint naming its level and its price a level's
## (card_levels_altar), from a shop table of one card line at level 2.

const DevHub := preload("res://tests/support/dev_hub.gd")
const ROOM: int = 901
const CARDS: StringName = &"cards"

var _input: Node = null
var _hud: Node = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Rewards", "Registry"]):
		return
	_input = root.get_node("PlayerInput")
	_hud = root.get_node("Hud")
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var events: EventBus = EventBus.of(root)
	_input.call("add_virtual_device", 0)
	if not DevHub.start(flow, registry):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(10)
	var wizard: Actor = flow.call("get_wizard", 0)
	var inventory: Inventory = wizard.inventory
	# P1's bag: a few cards, the bolt and the fire at every level.
	for stack: ItemStack in inventory.stacks_in(CARDS):
		inventory.take(CARDS, stack.id, stack.count)
	for level in [1, 2, 3]:
		inventory.add(ItemStack.card(&"bolt", 2, level))
		inventory.add(ItemStack.card(&"fire", 1, level))
	for id: StringName in [&"plus_two", &"homing", &"double", &"on_hit", &"atom", &"frost"]:
		inventory.add(ItemStack.card(id, 1, 2 if id == &"homing" else 1))
	var rb: int = inventory.hands()[0]
	if inventory.set_cards(rb, [&"fire", &"bolt", &"bolt", &"bolt"] as Array[StringName], PackedInt32Array([2, 1, 2, 3])) != Inventory.Refusal.NONE:
		fail("RB's staff was not built")
		return
	await settle(10)
	# The builder: the level 2 bolt pointed at, the marker on the level 3 bolt.
	tap(0, &"back")
	if not await wait_for(func() -> bool: return _hud.call("get_radial", 0).call("is_open")):
		fail("the builder did not open")
		return
	var radial: Node = _hud.call("get_radial", 0)
	radial.call("_show_staff", rb)
	radial.call("mark_slot", 3)
	_input.call("send_virtual_aim", 0, radial.call("direction_to", &"bolt", 2))
	await settle(12)
	await shot("card_levels_builder")
	_input.call("send_virtual_aim", 0, Vector2.ZERO)
	tap(0, &"back")
	await settle(12)
	# The inventory: the carriers, a bolt entry a level.
	await open_inventory_tab(0)
	if not await wait_for(func() -> bool: return _hud.call("get_inventory", 0).call("is_open")):
		fail("the inventory did not open")
		return
	var menu: Node = _hud.call("get_inventory", 0)
	await _point(menu, "bag", CARDS)
	tap(0, &"accept")
	await settle(4)
	await _point(menu, "kind", &"carrier")
	tap(0, &"accept")
	await settle(4)
	var entries: Array = menu.call("entries")
	var at: int = -1
	for index in entries.size():
		if entries[index].get("card") == &"bolt" and int(entries[index].get("level", 1)) == 2:
			at = index
	if at < 0:
		fail("no level 2 bolt on the inventory's ring")
		return
	_input.call("send_virtual_aim", 0, menu.call("menu").call("direction_to", at))
	await settle(8)
	await shot("card_levels_inventory")
	_input.call("send_virtual_aim", 0, Vector2.ZERO)
	tap(0, &"inventory")
	await settle(12)
	# An altar of one card line at level 2.
	var table := RewardTable.new()
	table.id = &"levelled_shelf"
	var line := RewardEntry.make(ItemKinds.CARD, &"bolt")
	line.level = 2
	table.entries = [line] as Array[RewardEntry]
	registry.call("add", &"rewards", table)
	var middle: Vector2 = wizard.place() + Vector2(0, -24)
	var spots := PackedVector2Array([(middle + Vector2(-16, -8)).floor(), (middle + Vector2(16, -8)).floor()])
	events.special_room_opened.emit(ROOM, RoomKind.FILL_SHOP, table.id, Rect2(), spots, (middle + Vector2(0, 400)).floor())
	inventory.add(ItemStack.of(ItemKinds.COIN, CoinBase.ID, 120))
	Actor.set_place_of(wizard, spots[0] + Vector2(0, 10))
	await settle(30)
	await shot("card_levels_altar")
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
