extends "res://tests/support/screenshot.gd"
## A screenshot of the radial builder showing a staff's damage factor (`StaffBase.damage_mult`, the
## owner, 2026-12-07): in the hub (the dev staffs, tests/support/dev_hub.gd), P1's RB holds the
## Stormcaller's Storm staff, which deals less than its cards say, with its first slot empty, so the
## card info panel shows the staff's numbers, its damage among them (`StaffNumbers.lines`). How much
## it is is read from the staff, so its numbers may change; at 1.0 no damage is shown, and another
## staff must stand in for it here.

const DevHub := preload("res://tests/support/dev_hub.gd")
const STORMCALLER: StarterBuild = preload("res://content/starter_builds/stormcaller/stormcaller.tres")

var _input: Node = null
var _hud: Node = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow"]):
		return
	var storm: StaffBase = STORMCALLER.staffs[1].staff
	if is_equal_approx(storm.damage_mult, 1.0):
		fail("the Stormcaller's %s has no damage factor any more: take a staff whose damage_mult is not 1.0" % storm.display_name)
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
	var head: StaffBase = root.get_node("Registry").call("get_resource", &"wizard", storm.id) as StaffBase
	var numbers: StaffNumbers = StaffNumbers.of_base(storm)
	numbers.name = storm.display_name
	var stack := ItemStack.of_rolled(head, numbers, [] as Array[StringName])
	wizard.inventory.set_hand(wizard.inventory.hands()[0], Inventory.NO_HAND)
	if not wizard.inventory.put_on_hand(stack, 0):
		fail("the Storm staff did not go on RB")
		return
	tap(0, &"back")
	await settle(12)
	var radial: Node = _hud.call("get_radial", 0)
	# The radial opens on the next staff held after the one it viewed (the Cog staff now in the bag):
	# show the Storm staff, on RB.
	radial.call("_show_staff", wizard.inventory.hands()[0])
	await settle(12)
	var line: String = numbers.words_of(&"damage_mult")
	if radial == null or not (radial.call("card_info").get("stats", PackedStringArray()) as PackedStringArray).has(line):
		fail("the builder does not show the staff's \"%s\": %s" % [line, radial.call("card_info") if radial != null else null])
		return
	await shot("staff_damage")
	tap(0, &"back")
	await settle(12)
	flow.call("stop_run")
	await create_timer(0.3).timeout
