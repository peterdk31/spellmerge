extends "res://tests/support/screenshot.gd"
## The Magician's card trick, from the drum roll to the end (docs/milestones/magician.md): two players at his hat,
## the menu with its board, a card given, what comes out of the hat, and the rabbit. The seats' counts are set so
## that the first gets a rarer card and the second the rabbit.

const TrickRoomsScript := preload("res://gameplay/flow/trick_rooms.gd")
const CARD: StringName = &"bolt"


func _init() -> void:
	pin_room = false


func _tricks() -> TrickRoomsScript:
	return root.get_node("Flow").get("tricks") as TrickRoomsScript


func _until(phase: int, seconds: float) -> bool:
	return await wait_for(func() -> bool: return _tricks().phases[0] == phase and _tricks().seconds[0] >= seconds, 2400)


func _wizard(seat: int) -> Actor:
	return root.get_node("Flow").call("get_wizard", seat) as Actor


func _put(seat: int, at: Vector2) -> void:
	Actor.set_place_of(_wizard(seat), _tricks().middle_of(0) + at)


func _tap(seat: int, action: StringName) -> void:
	root.get_node("PlayerInput").call("send_virtual", seat, action, 1.0)
	await settle(3)
	root.get_node("PlayerInput").call("send_virtual", seat, action, 0.0)
	await settle(3)


## The hat's count of cards given at which seat `seat`'s next gives `way`.
func _set_way(seat: int, way: int) -> void:
	var rewards: Node = root.get_node("Rewards")
	var hat := rewards.get("card_hat") as CardHat
	for at in 400:
		hat.given = at
		if hat.roll(seat, Sim.found(root)) == way:
			return


func take() -> void:
	var flow: Node = root.get_node("Flow")
	for seat in 2:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	flow.set("run_id_to_play", &"card_trial")
	if not flow.call("start_run", 0) or not await wait_for(func() -> bool: return flow.call("get_wizard", 1) != null and _tricks().tricks() == 1, 600):
		fail("the card's trial did not start")
		return
	for seat in 2:
		for card: StringName in [CARD, &"leap", &"nova", &"split"]:
			_wizard(seat).inventory.add(ItemStack.card(card, 1, 2 if card == &"leap" else 1))
	_put(0, Vector2(0.0, 74.0))
	_put(1, Vector2(100.0, 110.0))
	await _until(TrickLook.Phase.ROLL, 3.4)
	save(await grab(), "card_1_roll")
	await _until(TrickLook.Phase.CARD, 1.6)
	save(await grab(), "card_2_waits")
	_put(0, TrickLook.HAT_AREA.get_center() + Vector2(-14.0, 6.0))
	_put(1, TrickLook.HAT_AREA.get_center() + Vector2(20.0, 6.0))
	await settle(20)
	save(await grab(), "card_3_at_the_hat")
	await _tap(0, &"take")
	await settle(24)
	save(await grab(), "card_4_menu")
	await _tap(0, &"accept")
	await settle(10)
	save(await grab(), "card_5_asks")
	await _tap(1, &"take")
	await settle(24)
	save(await grab(), "card_6_two_menus")
	_set_way(0, TrickLook.Way.RARER)
	await _tap(0, &"accept")
	await _tap(1, &"back")
	var frames: int = 0
	for moment: Array in [[14, "flies"], [50, "light"], [98, "lands"], [120, "out"], [148, "home"]]:
		await settle(int(moment[0]) - frames)
		frames = int(moment[0])
		save(await grab(), "card_7_%s" % moment[1])
	await _tap(1, &"take")
	await _tap(1, &"accept")
	_set_way(1, TrickLook.Way.RABBIT)
	await _tap(1, &"accept")
	await settle(118)
	save(await grab(), "card_8_rabbit")
	await _until(TrickLook.Phase.FINALE, 1.0)
	save(await grab(), "card_9_end")
