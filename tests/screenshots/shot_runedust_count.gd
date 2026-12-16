extends "res://tests/support/screenshot.gd"
## Screenshots of the hub's Runedust counter (meta progression MP5d, hud/widgets/runedust_count.gd): a
## save in play holding 125 Runedust (a slot of the shot's own), the party lands in the hub and the
## counter shows the pile's icon and the balance at the bottom middle; then a pile of 15 is the save's
## (`currency_changed`) and the number rolls to 140.
##
## Shots: runedust_hub (the hub on landing), runedust_hub_3x (a 3x crop round the counter),
## runedust_hub_rolled_3x (the counter after the change).

const PREFIX: String = "user://shot_runedust_slot_"
const SLOT: int = 0
const BALANCE: int = 125


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var hud: Node = root.get_node("Hud")
	var events: EventBus = EventBus.of(root)
	var keeper: Node = hud.get("_save_keeper") as Node
	if keeper == null:
		fail("the HUD has no save keeper")
		return
	var slots := SaveSlots.new(PREFIX)
	slots.delete(SLOT)
	slots.create(SLOT)
	slots.open(SLOT).add_runedust(BALANCE)
	keeper.set("slots", slots)
	events.emit_signal("save_slot_chosen", SLOT)
	input.call("add_virtual_device", 0)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(40)
	var count := hud.find_child("RunedustCount", true, false) as Control
	if count == null or not count.visible or int(count.call("shown_balance")) != BALANCE:
		fail("the counter does not show %d" % BALANCE)
		return
	var image: Image = await grab()
	save(image, "runedust_hub")
	var middle: Vector2 = (count.get_global_rect().get_center() * 2.0).round()
	save_crop(image, middle, "runedust_hub_3x", Vector2i(40, 16), 3)
	events.emit_signal("currency_changed", &"runedust", 15)
	await settle(60)
	if int(count.call("shown_balance")) != BALANCE + 15:
		fail("the counter did not roll to %d" % (BALANCE + 15))
		return
	image = await grab()
	save_crop(image, middle, "runedust_hub_rolled_3x", Vector2i(40, 16), 3)
	slots.delete(SLOT)
