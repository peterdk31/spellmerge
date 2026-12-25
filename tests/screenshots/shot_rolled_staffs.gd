extends "res://tests/support/screenshot.gd"
## Screenshots of rolled staffs (docs/milestones/run-loop.md, RL5a), in the hub: every premade staff
## (content/items/staffs: the cheat code's since hub awakening HA-C, the hub has no rack) laid in a
## row as its staff rates (rolled_premades: the dev-staff builds fabled), then cleared; a rolled staff of each
## rarity tier lying on the floor in a row, laid by Items as any dropped staff is, each with its tier's
## look and its rolled name (rolled_staffs, then a crop of each: rolled_common ... rolled_fabled); then
## one of them on P1's RT with the radial builder open on it, the slot marker on an empty slot, so the
## info panel shows the staff's rolled name and numbers (rolled_builder, and its info panel cropped:
## rolled_builder_info).

const DevHub := preload("res://tests/support/dev_hub.gd")

## The roll tier each lying staff is rolled from, by its rarity tier (each searched for a roll of it).
const RULES: Array[StringName] = [&"common", &"common", &"rare", &"very_rare", &"fabled"]


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry", "Items", "Spells"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var items: Node = root.get_node("Items")
	var hud: Node = root.get_node("Hud")
	input.call("add_virtual_device", 0)
	if not DevHub.start(flow, registry):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(90)
	# Every premade staff in a row: the normal builds uncommon by their staff's numbers, the dev-staff
	# builds fabled (the owner, 2026-12-03).
	var wizard: Actor = flow.call("get_wizard", 0)
	var feet: Vector2 = wizard.global_position
	var premades: Array[ItemStack] = Inventory.dev_staffs(registry)
	for at in premades.size():
		items.call("lay", premades[at], feet + Vector2(-320.0 + 64.0 * at, 96.0))
	await settle(90)
	await shot("rolled_premades")
	items.call("clear")
	var staffs: Array[ItemStack] = []
	for tier in RULES.size():
		var stack: ItemStack = _rolled_of_tier(registry, RULES[tier], tier)
		if stack == null:
			fail("no %s roll came out %s" % [RULES[tier], LootTier.name_of(tier)])
			return
		staffs.append(stack)
	var places: Array[Vector2] = []
	for tier in staffs.size():
		var at: Vector2 = feet + Vector2(-208.0 + 104.0 * tier, -110.0 + 64.0 * (tier % 2))
		places.append(at)
		items.call("lay", staffs[tier].copy(), at)
	await settle(90)
	await shot("rolled_staffs")
	for tier in staffs.size():
		await snap(places[tier] + Vector2(0, -36), "rolled_%s" % LootTier.TIERS[tier], Vector2i(56, 72), 3)
	# The rare one on P1's RT (its dev staff into the bag), the builder open on it.
	var inventory: Inventory = wizard.inventory
	var rt: int = inventory.hands()[1]
	if inventory.set_hand(rt, Inventory.NO_HAND) != Inventory.Refusal.NONE or not inventory.put_on_hand(staffs[LootTier.RARE].copy(), 1):
		fail("the rolled staff did not go on RT")
		return
	await settle(10)
	hud.call("_on_builder_options_changed", 0, true)
	tap(0, &"back")
	if not await wait_for(func() -> bool: return hud.call("get_radial", 0).call("is_open")):
		fail("the radial builder did not open")
		return
	var radial: Node = hud.call("get_radial", 0)
	radial.call("_show_staff", inventory.hands()[1])
	await settle(8)
	radial.call("mark_slot", staffs[LootTier.RARE].slots() - 1)
	await settle(12)
	var image: Image = await grab()
	save(image, "rolled_builder")
	# The info panel is laid out on the screen (the HUD's canvas), so it is cut from the picture as is.
	var on_screen: Rect2 = (radial as CanvasItem).get_global_transform_with_canvas() * (radial.call("layout_parts")["info"] as Rect2)
	var info: Rect2i = Rect2i(on_screen).grow(4).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var panel: Image = image.get_region(info)
	panel.resize(info.size.x * 2, info.size.y * 2, Image.INTERPOLATE_NEAREST)
	save(panel, "rolled_builder_info")
	tap(0, &"back")
	await settle(8)
	flow.call("stop_run")
	await create_timer(0.3).timeout


## A staff rolled by the rules `rules_id` whose rarity tier is `tier`: the first of a fixed run of
## dice that gives one (null when none of them does).
static func _rolled_of_tier(registry: Node, rules_id: StringName, tier: int) -> ItemStack:
	var rules: StaffRollRules = registry.call("get_resource", StaffRoll.FOLDER, rules_id) as StaffRollRules
	if rules == null:
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = 21 + tier
	for attempt in 4000:
		var dice := PackedFloat64Array()
		for die in StaffRoll.DICE:
			dice.append(rng.randf())
		var stack: ItemStack = StaffRoll.roll(rules, dice)
		# No sigil on the lying ones: a staff on the ground holds none (Inventory.drop_staff).
		stack.sigils.clear()
		if StaffRoll.tier_of(stack.numbers()) == tier and stack.cards.has(&"") and not stack.cards.all(func(id: StringName) -> bool: return id == &""):
			return stack
	return null
