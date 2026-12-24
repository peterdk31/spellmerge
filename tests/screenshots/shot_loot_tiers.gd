extends "res://tests/support/screenshot.gd"
## Screenshots of loot by tier (docs/milestones/run-loop.md, RL1), in the hub, told to the view as Items
## and Rewards tell them: a card of each tier lying on the floor, landed, with its outline, ring,
## pillar and label (loot_tiers, then a crop of each: loot_common ... loot_fabled); a fabled card's drop
## in three frames as it rises, hangs and lands (loot_drop_1..3); P1's chest closed (chest_closed, a
## very rare one) and bursting open in three frames (chest_open_1..3); and a fabled card lying far off
## to the east, out of view, with its edge marker at the view's edge (loot_edge_marker).

const DevHub := preload("res://tests/support/dev_hub.gd")

## A fabled card's drop, snapped this many frames apart: rising, at its hang, landed with its burst.
const DROP_WAITS: Array[int] = [10, 16, 46]


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry", "Spells"]):
		return
	var events: EventBus = EventBus.of(root)
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var spells: Node = root.get_node("Spells")
	input.call("add_virtual_device", 0)
	if not DevHub.start(flow, registry):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(10)
	var wizard: Node2D = flow.call("get_wizard", 0)
	var feet: Vector2 = wizard.global_position
	# A card of each tier in a row under P1, each landed and standing.
	var cards: Array[StringName] = _card_by_tier(spells, registry)
	if cards.has(&""):
		fail("no card of some tier (%s)" % [cards])
		return
	var places: Array[Vector2] = []
	for tier in cards.size():
		var id: StringName = cards[tier]
		var at: Vector2 = feet + Vector2(-176.0 + 88.0 * tier, 56.0)
		places.append(at)
		events.ground_item_changed.emit(900 + tier, at, _view(spells, registry, id))
	await settle(90)
	await shot("loot_tiers")
	for tier in cards.size():
		await snap(places[tier] + Vector2(0, -40), "loot_%s" % LootTier.TIERS[tier], Vector2i(40, 72), 3)
	for tier in cards.size():
		events.ground_item_changed.emit(900 + tier, Vector2.ZERO, {})
	await settle(10)
	# A fabled card's drop, three frames of it: rising, at its hang, landed with its burst.
	var drop_at: Vector2 = feet + Vector2(48, 40)
	events.ground_item_changed.emit(910, drop_at, _view(spells, registry, &"penta"))
	for at in DROP_WAITS.size():
		await settle(DROP_WAITS[at])
		await snap(drop_at + Vector2(0, -30), "loot_drop_%d" % (at + 1), Vector2i(48, 64), 3)
	events.ground_item_changed.emit(910, Vector2.ZERO, {})
	await settle(10)
	# P1's chest, very rare: closed, then bursting open.
	var chest_at: Vector2 = feet + Vector2(0, 80)
	events.reward_item_changed.emit(0, 920, chest_at, true, LootTier.VERY_RARE, &"")
	await settle(40)
	await snap(chest_at + Vector2(0, -24), "chest_closed", Vector2i(48, 56), 3)
	events.reward_item_changed.emit(0, 920, chest_at, false, LootTier.VERY_RARE, &"")
	for frame in 3:
		await settle(4)
		await snap(chest_at + Vector2(0, -24), "chest_open_%d" % (frame + 1), Vector2i(48, 56), 3)
	await settle(60)
	# A fabled card far to the east, out of view: its marker at the view's edge.
	events.ground_item_changed.emit(930, feet + Vector2(900, 0), _view(spells, registry, &"portal"))
	await settle(40)
	await shot("loot_edge_marker")
	events.ground_item_changed.emit(930, Vector2.ZERO, {})
	flow.call("stop_run")
	await create_timer(0.3).timeout


## The first card of each tier, by id (`&""`: none of that tier).
static func _card_by_tier(spells: Node, registry: Node) -> Array[StringName]:
	var found: Array[StringName] = [&"", &"", &"", &"", &""]
	var ids: Array = registry.call("get_ids", &"spells")
	ids.sort()
	for id: StringName in ids:
		var tier: int = LootTier.of_item(ItemKinds.CARD, id, registry, spells)
		if found[tier] == &"":
			found[tier] = id
	return found


## A card's view as Items tells it (`Items.view_of`): its name, icon and tier.
static func _view(spells: Node, registry: Node, id: StringName) -> Dictionary:
	return {"kind": ItemKinds.CARD, "id": id, "name": spells.call("component_name", id), "icon": spells.call("component_icon", id), "tier": LootTier.of_item(ItemKinds.CARD, id, registry, spells)}
