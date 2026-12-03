extends "res://tests/support/screenshot.gd"
## Screenshots of the wards (docs/milestones/run-loop.md, RL7b), in the hub: P1's builder tree with a
## returning fire bolt, its fire warning sign (wards_builder_sign), and struck through once Ember Ward is
## held (wards_builder_struck); the corner panel with the three ward icons (wards_panel, and a close crop
## wards_panel_crop); P1 taking a fire hit its ward blocks, the ward's sign rising in place of a number
## (wards_hit, wards_hit_crop); and a shop's staff, sigil and relic altar with a relic on it, P1 at it,
## its hint and price (wards_altar, wards_altar_crop).

const DevHub := preload("res://tests/support/dev_hub.gd")
const WARDS: Array[StringName] = [&"ember_ward", &"rime_ward", &"spark_ward"]
## The crypt shop's spots and sign from its middle (as shot_altars.gd).
const SPOTS: Array[Vector2] = [
	Vector2(-88, -48), Vector2(-56, -48), Vector2(56, -48), Vector2(88, -48),
	Vector2(-88, 48), Vector2(-56, 48), Vector2(-16, -8), Vector2(16, -8), Vector2(56, 48), Vector2(88, 48),
]
const SIGN: Vector2 = Vector2(0, 40)
## The shop's room, and the most rerolls of its relic altar tried until a relic lies on it.
const FIRST_ROOM: int = 900
const REROLLS: int = 40
## The tree's first row on the picture.
const TREE_ROW: Rect2i = Rect2i(240, 0, 400, 70)

var _hud: Node = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry", "Rewards"]):
		return
	var events: EventBus = EventBus.of(root)
	var input: Node = root.get_node("PlayerInput")
	_hud = root.get_node("Hud")
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	input.call("add_virtual_device", 0)
	if not DevHub.start(flow, registry):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(10)
	var wizard: Actor = flow.call("get_wizard", 0)
	var inventory: Inventory = wizard.inventory
	for id: StringName in [&"fire", &"return", &"bolt"]:
		inventory.add(ItemStack.card(id, 2, 1))
	var rb: int = inventory.hands()[0]
	if inventory.set_cards(rb, [&"fire", &"return", &"bolt"] as Array[StringName]) != Inventory.Refusal.NONE:
		fail("RB's staff was not built")
		return
	await settle(10)
	# The hub's gathering line sits where the tree's numbers and signs are: out of the way.
	for line: Node in _hud.find_children("*", "Control", true, false):
		if line.get_script() != null and (line.get_script() as Script).resource_path.ends_with("stone_line.gd"):
			(line as Control).modulate = Color.TRANSPARENT
	if not await _open_tree(rb):
		return
	await settle(20)
	await _tree_shot("wards_builder_sign")
	inventory.add(ItemStack.of(ItemKinds.RELIC, &"ember_ward", 1))
	await settle(20)
	await _tree_shot("wards_builder_struck")
	tap(0, &"back")
	await settle(12)
	for id: StringName in WARDS:
		if inventory.count_of(ItemKinds.bag_of(ItemKinds.RELIC), id) == 0:
			inventory.add(ItemStack.of(ItemKinds.RELIC, id, 1))
	await settle(20)
	var panels: Image = await grab()
	save(panels, "wards_panel")
	var icons: Control = _hud.call("get_panel", 0).call("ward_icons")
	save_crop(panels, icons.get_global_rect().get_center(), "wards_panel_crop", Vector2i(64, 24), 4)
	# A fire hit on P1, which its Ember Ward takes whole: the ward's sign rises in place of a number.
	events.floor_strike_requested.emit(-1, wizard, &"fire", 6.0, 0)
	await settle(8)
	var hit: Image = await grab()
	save(hit, "wards_hit")
	save_crop(hit, on_screen(wizard.place() + Vector2(0, -20)), "wards_hit_crop", Vector2i(48, 32), 4)
	await settle(40)
	# A shop whose staff, sigil and relic altar holds a relic: P1 at it.
	var rewards: Node = root.get_node("Rewards")
	var middle: Vector2 = wizard.place() + Vector2(0, -24)
	var spots := PackedVector2Array()
	for offset: Vector2 in SPOTS:
		spots.append((middle + offset).floor())
	events.special_room_opened.emit(FIRST_ROOM, RoomKind.FILL_SHOP, &"shelf", Rect2(), spots, (middle + SIGN).floor())
	await settle(2)
	var altar_number: int = -1
	var altar_spot: Vector2 = Vector2.INF
	for view: Dictionary in rewards.call("altars_view"):
		if String(view["title"]).contains("relic"):
			altar_number = int(view["number"])
			altar_spot = (view["spots"] as PackedVector2Array)[0]
	if altar_number < 0:
		fail("the shop has no relic altar")
		return
	# Rerolled (a reward reroll a time, P1 at the altar) until a relic lies on it.
	inventory.add(ItemStack.of(ItemKinds.REROLL, RerollBase.REWARD, REROLLS))
	Actor.set_place_of(wizard, altar_spot + Vector2(0, 2))
	await settle(4)
	var relic_at: Vector2 = Vector2.INF
	for attempt in REROLLS:
		for item: Dictionary in rewards.call("shelf"):
			if int(item["altar"]) == altar_number and (item["choice"] as Dictionary)["kind"] == ItemKinds.RELIC:
				relic_at = item["at"]
		if relic_at.is_finite():
			break
		events.altar_reroll_requested.emit(0, altar_number)
		await settle(3)
	if not relic_at.is_finite():
		fail("no relic came on the altar")
		return
	Actor.set_place_of(wizard, relic_at + Vector2(0, 2))
	await settle(30)
	var altar: Image = await grab()
	save(altar, "wards_altar")
	save_crop(altar, on_screen(relic_at + Vector2(0, -16)), "wards_altar_crop", Vector2i(96, 54), 3)
	flow.call("stop_run")
	await create_timer(0.3).timeout


## The whole screen as `shot_name` and a close crop of the tree's first row (`<shot_name>_crop`: the
## builder's tree sits at the top of P1's quarter, TREE_ROW on the 1280×720 picture).
func _tree_shot(shot_name: String) -> void:
	var image: Image = await grab()
	save(image, shot_name)
	var crop: Image = image.get_region(TREE_ROW)
	crop.resize(TREE_ROW.size.x * 3, TREE_ROW.size.y * 3, Image.INTERPOLATE_NEAREST)
	save(crop, shot_name + "_crop")


## Opens P1's builder on staff `number` with its tree shown.
func _open_tree(number: int) -> bool:
	tap(0, &"back")
	if not await wait_for(func() -> bool: return _hud.call("get_radial", 0).call("is_open")):
		fail("the builder did not open")
		return false
	var radial: Node = _hud.call("get_radial", 0)
	radial.call("_show_staff", number)
	tap(0, &"extra")
	if not await wait_for(func() -> bool: return radial.call("is_tree_open")):
		fail("the tree did not open")
		return false
	radial.call("mark_slot", 1)
	return true
