extends "res://tests/support/screenshot.gd"
## The name of loot (docs/milestones/run-loop.md, RL1; the owner, 2026-12-03): seven fabled cards
## lying close in a rack in the hub, none in reach (loot_labels_none: no names), then P1's
## wizard has the middle one in reach (loot_labels_near: its name once, in the pickup hint, tier-coloured).

const DevHub := preload("res://tests/support/dev_hub.gd")
const Tiers := preload("res://tests/screenshots/shot_loot_tiers.gd")


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry", "Spells"]):
		return
	var events: EventBus = EventBus.of(root)
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var spells: Node = root.get_node("Spells")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	if not DevHub.start(flow, registry):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(10)
	var feet: Vector2 = (flow.call("get_wizard", 0) as Node2D).global_position
	var fabled: Array[StringName] = []
	var ids: Array = registry.call("get_ids", &"spells")
	ids.sort()
	for id: StringName in ids:
		if LootTier.of_item(ItemKinds.CARD, id, registry, spells) == LootTier.FABLED and fabled.size() < 7:
			fabled.append(id)
	for at in fabled.size():
		events.ground_item_changed.emit(900 + at, feet + Vector2(-48.0 + 16.0 * at, 40.0), Tiers._view(spells, registry, fabled[at]))
	await settle(90)
	await shot("loot_labels_none")
	var mid: int = fabled.size() / 2
	events.item_near_changed.emit(0, 900 + mid, feet + Vector2(-48.0 + 16.0 * mid, 40.0), Tiers._view(spells, registry, fabled[mid]))
	await settle(30)
	await shot("loot_labels_near")
	for at in fabled.size():
		events.ground_item_changed.emit(900 + at, Vector2.ZERO, {})
	flow.call("stop_run")
	await create_timer(0.3).timeout
