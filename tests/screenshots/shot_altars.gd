extends "res://tests/support/screenshot.gd"
## Screenshots of a shop's altars (docs/milestones/run-loop.md, RL4), in the hub: the Rewards area
## stocks a shop of the crypt's ten spots from content/rewards/shelf.tres (as Flow's
## `special_room_opened` asks), so its altars, items and prices are the real ones. P1 at the carrier
## altar, its hint "Buy (price)" over the item's card, X's compare and Y's next icon beside it
## (altar_hint, on an Xbox pad); Y stepped to a sale, "Sell ... +coins" (altar_sell); the sale made, the coins in P1's
## corner (altar_sold); and the altar after a reward reroll, its items new (altar_rerolled).

const DevHub := preload("res://tests/support/dev_hub.gd")
const GlyphsScript := preload("res://core/input/input_glyphs.gd")
## The crypt shop's spots and sign from its middle (content/rooms/crypt/crypt_shop/crypt_shop.tscn).
const SPOTS: Array[Vector2] = [
	Vector2(-88, -48), Vector2(-56, -48), Vector2(56, -48), Vector2(88, -48),
	Vector2(-88, 48), Vector2(-56, 48), Vector2(-16, -8), Vector2(16, -8), Vector2(56, 48), Vector2(88, 48),
]
const SIGN: Vector2 = Vector2(0, 40)
const ROOM: int = 900


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Rewards"]):
		return
	var events: EventBus = EventBus.of(root)
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var rewards: Node = root.get_node("Rewards")
	input.call("add_virtual_device", 0)
	var kinds: Array[int] = input.get("_pad_kind")
	kinds[0] = GlyphsScript.Kind.XBOX
	if not DevHub.start(flow, root.get_node("Registry")):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(10)
	var wizard: Actor = flow.call("get_wizard", 0)
	var middle: Vector2 = wizard.place() + Vector2(0, -24)
	var spots := PackedVector2Array()
	for offset: Vector2 in SPOTS:
		spots.append((middle + offset).floor())
	events.special_room_opened.emit(ROOM, RoomKind.FILL_SHOP, &"shelf", Rect2(), spots, (middle + SIGN).floor())
	wizard.inventory.add(ItemStack.of(ItemKinds.REROLL, RerollBase.REWARD, 1))
	# The hub's wizard holds every card: its bag down to one card to sell.
	for stack: ItemStack in wizard.inventory.stacks_in(ItemKinds.bag_of(ItemKinds.CARD)):
		wizard.inventory.take(ItemKinds.bag_of(ItemKinds.CARD), stack.id, stack.count)
	wizard.inventory.add(ItemStack.card(&"fire"))
	Actor.set_place_of(wizard, spots[0] + Vector2(0, 2))
	await settle(30)
	await shot("altar_hint")
	var hints: Node = root.get_node("Hud").call("get_item_hints")
	var hint: Control = hints.call("hint_of", 0)
	for step in 40:
		if String(hint.call("title")).begins_with("Sell"):
			break
		await _tap(input, &"extra")
	await settle(10)
	await shot("altar_sell")
	await _tap(input, &"take")
	await settle(30)
	await shot("altar_sold")
	for step in 120:
		if String(hint.call("title")).begins_with("Reroll"):
			break
		await _tap(input, &"extra")
	var before: Array = rewards.call("shelf")
	await _tap(input, &"take")
	await settle(30)
	if (rewards.call("shelf") as Array) == before:
		fail("the altar was not rerolled")
	await shot("altar_rerolled")
	flow.call("stop_run")
	await create_timer(0.3).timeout


func _tap(input: Node, action: StringName) -> void:
	input.call("send_virtual", 0, action, 1.0)
	await settle(2)
	input.call("send_virtual", 0, action, 0.0)
	await settle(4)
