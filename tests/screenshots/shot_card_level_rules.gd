extends "res://tests/support/screenshot.gd"
## Screenshots of cards' own level rules (docs/milestones/run-loop.md, RL6c), in the hub: RB's staff
## holding a level 3 chain and a level 3 echo, each on a bolt; the builder's info panel says what each
## card's level does by its own rule ("Level 3: jumps +2", card_level_rules_chain; "Level 3: echo wait
## -0.2s", card_level_rules_echo) above its numbers at that level.

const DevHub := preload("res://tests/support/dev_hub.gd")
const CARDS: StringName = &"cards"

var _input: Node = null
var _hud: Node = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Registry"]):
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
		fail("the hub did not start")
		return
	await settle(10)
	var wizard: Actor = flow.call("get_wizard", 0)
	var inventory: Inventory = wizard.inventory
	for stack: ItemStack in inventory.stacks_in(CARDS):
		inventory.take(CARDS, stack.id, stack.count)
	inventory.add(ItemStack.card(&"chain", 1, 3))
	inventory.add(ItemStack.card(&"echo", 1, 3))
	inventory.add(ItemStack.card(&"bolt", 2, 1))
	var rb: int = inventory.hands()[0]
	if inventory.set_cards(rb, [&"chain", &"bolt", &"echo", &"bolt"] as Array[StringName], PackedInt32Array([3, 1, 3, 1])) != Inventory.Refusal.NONE:
		fail("RB's staff was not built")
		return
	await settle(10)
	tap(0, &"back")
	if not await wait_for(func() -> bool: return _hud.call("get_radial", 0).call("is_open")):
		fail("the builder did not open")
		return
	var radial: Node = _hud.call("get_radial", 0)
	radial.call("_show_staff", rb)
	radial.call("mark_slot", 0)
	await settle(12)
	await shot("card_level_rules_chain")
	radial.call("mark_slot", 2)
	await settle(12)
	await shot("card_level_rules_echo")
	tap(0, &"back")
	flow.call("stop_run")
	await create_timer(0.3).timeout
