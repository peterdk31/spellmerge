extends "res://tests/support/screenshot.gd"
## Screenshots of the Armory's ranks (meta progression MP11): a save in play holding 60 Runedust (a slot
## of the shot's own), the party lands in the hub, seat 0's wizard walks to the Marksman's stand and its
## A takes the build; A again there, at its own pick's stand, opens its menu of the Armory (the Armory
## Kit: its icon, its two rank pips, what it does and its price). A buys its first rank (the one place
## command, applied by Progression on the tick): the pip fills, the next price shows, and the wizard is
## handed the Marksman's first rank card at once: its Inventory's Cards list shows it in the bag.
##
## Shots: armory_ranks_menu (the menu open), armory_ranks_menu_3x (a 3x crop of it),
## armory_ranks_bought_3x (just after the rank was bought), armory_ranks_bag (the Cards list, the rank
## card in it).

const PREFIX: String = "user://shot_armory_ranks_slot_"
const SLOT: int = 0
const BALANCE: int = 60
const BUILD: StringName = &"marksman"


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Feel", "Events", "Run"]):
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
	slots.delete(SLOT)
	slots.create(SLOT)
	slots.open(SLOT).add_runedust(BALANCE)
	keeper_node.set("slots", slots)
	# The Run area reads the same slot's meta into the hub's header (`Run.meta_now`).
	root.get_node("Run").set("slots", slots)
	events.emit_signal("save_slot_chosen", SLOT)
	input.call("add_virtual_device", 0)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(40)
	var armory: Armory = flow.get("armory") as Armory
	var stands: Array[Node2D] = Armory._sorted_stands(flow.get("contents") as RoomContents)
	var at: int = StarterBuild.all_of(root.get_node("Registry")).map(func(b: StarterBuild) -> StringName: return b.id).find(BUILD)
	if at < 0 or at >= stands.size():
		fail("no stand holds the %s" % BUILD)
		return
	var wizard := flow.call("get_wizard", 0) as Node2D
	Actor.set_local_place_of(wizard, Actor.local_place_of(stands[at]) + Vector2(0.0, 12.0))
	await settle(20)
	tap(0, &"take")
	if not await wait_for(func() -> bool: return armory.picks[0] == BUILD, 60):
		fail("A at the stand did not take the %s" % BUILD)
		return
	await settle(20)
	var menu: Control = hud.call("get_place", 0) as Control
	tap(0, &"take")
	if not await wait_for(func() -> bool: return bool(menu.call("is_open")) and not bool(menu.call("is_moving")), 60):
		fail("A at its own pick's stand did not open the Armory's menu")
		return
	if int(menu.call("balance")) != BALANCE:
		fail("the menu shows %d Runedust, not %d" % [int(menu.call("balance")), BALANCE])
		return
	await settle(10)
	var image: Image = await grab()
	save(image, "armory_ranks_menu")
	var middle: Vector2 = (menu.get_global_rect().get_center() * 2.0).round()
	save_crop(image, middle, "armory_ranks_menu_3x", Vector2i(132, 90), 3)
	tap(0, &"accept")
	if not await wait_for(func() -> bool: return int(menu.call("balance")) == BALANCE - 20 and armory.ranks == 1, 60):
		fail("the Armory Kit's first rank was not bought")
		return
	await settle(20)
	image = await grab()
	save_crop(image, middle, "armory_ranks_bought_3x", Vector2i(132, 90), 3)
	tap(0, &"back")
	await settle(10)
	tap(0, &"inventory")
	await settle(2)
	tap(0, &"inventory")
	if not await wait_for(func() -> bool: return bool(hud.call("get_equipment", 0).call("is_open"))):
		fail("the inventory did not open")
		return
	await enter_inventory_bag(0, &"cards")
	await settle(12)
	await shot("armory_ranks_bag")
	slots.delete(SLOT)
