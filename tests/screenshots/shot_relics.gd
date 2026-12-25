extends "res://tests/support/screenshot.gd"
## Screenshots of the build-enabling relics (docs/milestones/run-loop.md, RL7a), in the hub: the
## builder's tree with Splitting Seed held, its `on expire` grafted on the bolt's and the payload's
## atom's rows with the seed's small icon (relics_builder_seed), and with Echoing Bell too, the bell's
## `echo` on the payload's row (relics_builder_both); then in play, a frame of a bolt's split shots as it
## ends (relics_split, and a close crop relics_split_crop) and a frame of a payload's bolt and its echo
## (relics_echo, relics_echo_crop).

const DevHub := preload("res://tests/support/dev_hub.gd")
const RELICS: StringName = &"relics"
## Frames from the first frame two shots fly to the shot.
const SPREAD_FRAMES: int = 6

var _input: Node = null
var _hud: Node = null
var _projectiles: Node = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry", "Projectiles"]):
		return
	_input = root.get_node("PlayerInput")
	_hud = root.get_node("Hud")
	_projectiles = root.get_node("Projectiles")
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
	for id: StringName in [&"on_hit", &"on_expire", &"bolt", &"atom"]:
		inventory.add(ItemStack.card(id, 2, 1))
	var rb: int = inventory.hands()[0]
	if inventory.set_cards(rb, [&"on_hit", &"bolt", &"atom"] as Array[StringName]) != Inventory.Refusal.NONE:
		fail("RB's staff was not built")
		return
	inventory.add(ItemStack.of(ItemKinds.RELIC, &"splitting_seed", 1))
	await settle(10)
	# The builder's tree: the seed's grafts, opened whole.
	if not await _open_tree(rb):
		return
	await settle(20)
	await shot("relics_builder_seed")
	inventory.add(ItemStack.of(ItemKinds.RELIC, &"echoing_bell", 1))
	await settle(20)
	await shot("relics_builder_both")
	# B goes from the tree to the ring, and from the ring out.
	tap(0, &"back")
	await settle(12)
	tap(0, &"back")
	if not await wait_for(func() -> bool: return not _hud.call("get_radial", 0).call("is_open")):
		fail("the builder did not close")
		return
	await settle(12)
	# In play: a bolt that splits as it ends, cast along +x.
	inventory.take(RELICS, &"echoing_bell", 1)
	if inventory.set_cards(rb, [&"bolt", &"", &""] as Array[StringName]) != Inventory.Refusal.NONE:
		fail("RB's staff was not built again")
		return
	await settle(6)
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	await settle(4)
	tap(0, &"staff_1")
	if not await wait_for(func() -> bool: return _shots_of(wizard) >= 2, 240):
		fail("no split shots")
		return
	# A few frames on, the two have fanned apart.
	await settle(SPREAD_FRAMES)
	var split_at: Vector2 = _middle_of(wizard)
	var split: Image = await grab()
	save(split, "relics_split")
	save_crop(split, on_screen(split_at), "relics_split_crop", Vector2i(96, 54), 3)
	if not await wait_for(func() -> bool: return _shots_of(wizard) == 0, 240):
		fail("the split shots did not end")
		return
	# A bolt whose payload's bolt is echoed by the bell.
	inventory.take(RELICS, &"splitting_seed", 1)
	inventory.add(ItemStack.of(ItemKinds.RELIC, &"echoing_bell", 1))
	if inventory.set_cards(rb, [&"on_expire", &"bolt", &"bolt"] as Array[StringName]) != Inventory.Refusal.NONE:
		fail("RB's staff was not built for the echo")
		return
	await settle(6)
	tap(0, &"staff_1")
	if not await wait_for(func() -> bool: return _shots_of(wizard) >= 2, 240):
		fail("no echo")
		return
	# The payload's bolt and, a moment behind it, its echo.
	await settle(SPREAD_FRAMES)
	var echo_at: Vector2 = _middle_of(wizard)
	var echo: Image = await grab()
	save(echo, "relics_echo")
	save_crop(echo, on_screen(echo_at), "relics_echo_crop", Vector2i(96, 54), 3)
	flow.call("stop_run")
	await create_timer(0.3).timeout


## Opens P1's builder on staff `number` with its tree shown, every graft opened whole.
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


## How many of `wizard`'s shots fly now.
func _shots_of(wizard: Actor) -> int:
	var count: int = 0
	for slot in int(_projectiles.get("_high")):
		if _projectiles.call("is_alive", slot) and int(_projectiles.call("get_actor_of", slot)) == wizard.id:
			count += 1
	return count


## The middle of `wizard`'s shots now (its place when it has none).
func _middle_of(wizard: Actor) -> Vector2:
	var sum := Vector2.ZERO
	var count: int = 0
	for slot in int(_projectiles.get("_high")):
		if _projectiles.call("is_alive", slot) and int(_projectiles.call("get_actor_of", slot)) == wizard.id:
			sum += _projectiles.call("get_position_of", slot)
			count += 1
	return sum / count if count > 0 else wizard.place()
