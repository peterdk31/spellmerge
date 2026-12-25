extends "res://tests/support/screenshot.gd"
## A screenshot of the radial builder showing a staff's damage factor (`StaffBase.damage_mult`, the
## owner, 2026-12-07): in the hub (the dev staffs, tests/support/dev_hub.gd), P1's RB holds the
## Marksman's Long staff (75% damage, cooldown 0.35) with its first slot empty, so the card info panel
## shows the staff's numbers, "Damage 75%" among them (`StaffNumbers.lines`).

const DevHub := preload("res://tests/support/dev_hub.gd")
const MARKSMAN: StarterBuild = preload("res://content/starter_builds/marksman/marksman.tres")

var _input: Node = null
var _hud: Node = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow"]):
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
	_hud.call("_on_builder_options_changed", 0, true)
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	var long: StaffBase = MARKSMAN.staffs[1].staff
	var head: StaffBase = root.get_node("Registry").call("get_resource", &"wizard", long.id) as StaffBase
	var numbers: StaffNumbers = StaffNumbers.of_base(long)
	numbers.name = long.display_name
	var stack := ItemStack.of_rolled(head, numbers, [] as Array[StringName])
	wizard.inventory.set_hand(wizard.inventory.hands()[0], Inventory.NO_HAND)
	if not wizard.inventory.put_on_hand(stack, 0):
		fail("the Long staff did not go on RB")
		return
	tap(0, &"back")
	await settle(12)
	var radial: Node = _hud.call("get_radial", 0)
	# The radial opens on the next staff held after the one it viewed (the Cog staff now in the bag):
	# show the Long staff, on RB.
	radial.call("_show_staff", wizard.inventory.hands()[0])
	await settle(12)
	if radial == null or not (radial.call("card_info").get("stats", PackedStringArray()) as PackedStringArray).has("Damage 75%"):
		fail("the builder does not show the staff's damage: %s" % [radial.call("card_info") if radial != null else null])
		return
	await shot("staff_damage")
	tap(0, &"back")
	await settle(12)
	flow.call("stop_run")
	await create_timer(0.3).timeout
