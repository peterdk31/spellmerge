extends "res://tests/support/screenshot.gd"
## The six sigils of run-loop RL2 (docs/milestones/run-loop.md, "Sigils found, and new conditions") in the
## hub: player 1's RT staff gets Cast when Still, Cast when Full and Cast every Beat, and the wizard
## stands still, so its staff casts by itself (`sigil_conditions_play`: the corner panel's row with the
## three icons, glowing); then the inventory open on the Sigils bag holding all six
## (`sigil_conditions_bag`).

const DevHub := preload("res://tests/support/dev_hub.gd")
const ON_STAFF: Array[StringName] = [&"cast_when_still", &"cast_when_full", &"cast_every_beat"]
const IN_BAG: Array[StringName] = [&"cast_on_kill", &"cast_after_dash", &"cast_when_drained"]


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events"]):
		return
	var hud: Node = root.get_node("Hud")
	var flow: Node = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	if not DevHub.start(flow, root.get_node("Registry")):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("the hub did not start with a wizard")
		return
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	var number: int = wizard.inventory.hands()[1]
	for id: StringName in ON_STAFF:
		wizard.inventory.add(ItemStack.of(ItemKinds.SIGIL, id, 2))
		wizard.inventory.put_sigil(number, id)
	for id: StringName in IN_BAG:
		wizard.inventory.add(ItemStack.of(ItemKinds.SIGIL, id, 1))
	await settle(40)
	await shot("sigil_conditions_play")
	var inventory: Node = hud.call("get_inventory", 0)
	inventory.call("open_inventory")
	await settle(4)
	inventory.call("point_at", inventory.call("entry_of", "bag", &"sigils"))
	inventory.call("enter_pointed")
	await settle(4)
	inventory.call("point_at", 0)
	await settle(8)
	await shot("sigil_conditions_bag")
	inventory.call("close_inventory")
	await settle(4)
	flow.call("stop_run")
	await create_timer(0.3).timeout
