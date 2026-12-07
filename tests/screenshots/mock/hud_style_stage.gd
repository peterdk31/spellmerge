extends RefCounted
## THROWAWAY (shots/hud-style-mockups only): the staging the HUD style shots share, today's
## (shot_hud_style_today.gd) and the mockups' (shot_hud_style_mockups.gd): four players in the first
## boss's room past its intro, and the hub with the dev staffs and a staff on the ground.

const DevHub := preload("res://tests/support/dev_hub.gd")
const GlyphsScript := preload("res://core/input/input_glyphs.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const CRYSTAL_PATH: String = "res://content/wizard/staffs/crystal/crystal.tres"
const GROUND_ID: int = 9100

var shot: SceneTree = null
var boss: Actor = null
var ground: Vector2 = Vector2.ZERO


func _init(script_tree: SceneTree) -> void:
	shot = script_tree


func _node(name: String) -> Node:
	return shot.root.get_node(name)


func _devices() -> void:
	var input: Node = _node("PlayerInput")
	for index in 4:
		input.call("add_virtual_device", index)
	var kinds: Array[int] = input.get("_pad_kind")
	for index in mini(4, kinds.size()):
		kinds[index] = GlyphsScript.Kind.XBOX


## Four players in the first boss's room, the intro gone and the boss hurt; false (after `fail`) if not.
func boss_fight() -> bool:
	var registry: Node = _node("Registry")
	var flow: Node = _node("Flow")
	_devices()
	var ids: Array[StringName] = registry.call("get_ids", &"bosses")
	if ids.is_empty():
		shot.call("fail", "no boss in the registry")
		return false
	var data: EnemyBase = registry.call("get_resource", &"bosses", ids[0]) as EnemyBase
	var room: RoomBase = _boss_room(registry, data)
	if room == null:
		shot.call("fail", "no room hosts the boss")
		return false
	flow.set("run_id_to_play", PinnedRun.pin(registry, room, room.biome, RoomKind.FILL_BOSS))
	flow.call("start_run", 0)
	for i in 60 * 6:
		await shot.physics_frame
		boss = _boss_of(data)
		if boss != null and flow.call("get_wizard", 3) != null:
			break
	if boss == null or flow.call("get_wizard", 3) == null:
		shot.call("fail", "the boss or the four wizards did not show")
		return false
	for seat in 4:
		Downed.of(flow.call("get_wizard", seat)).protect(3600.0)
	var banner: Control = _node("Hud").call("get_boss_banner") as Control
	await shot.call("wait_for", func() -> bool: return banner.modulate.a >= 1.0, 120)
	for press in 3:
		shot.call("tap", 0, &"accept")
		await shot.call("settle", 10)
	_node("Combat").call("hit", -1, boss, boss.health.max_health * 0.38)
	if not await shot.call("wait_for", func() -> bool: return not banner.visible, 60 * 8):
		shot.call("fail", "the banner did not go")
		return false
	await shot.call("settle", 40)
	return true


## The hub with the dev staffs and four wizards; false (after `fail`) if not.
func hub() -> bool:
	var flow: Node = _node("Flow")
	flow.call("stop_run")
	await shot.call("settle", 20)
	if flow.call("get_wizard", 0) == null:
		_devices()
	if not DevHub.start(flow, _node("Registry")):
		shot.call("fail", "the hub did not start")
		return false
	if not await shot.call("wait_for", func() -> bool: return flow.call("get_wizard", 3) != null, 240):
		shot.call("fail", "the hub did not start with four wizards")
		return false
	await shot.call("settle", 30)
	return true


## A Keen Crystal staff on the ground beside P1 (P1 near it when `near`); its place.
func ground_staff(near: bool) -> Vector2:
	var events: EventBus = EventBus.of(shot.root)
	var wizard: Actor = _node("Flow").call("get_wizard", 0)
	ground = (wizard.place() + Vector2(40.0, 26.0)).floor()
	var staff: Dictionary = staff_view()
	events.ground_item_changed.emit(GROUND_ID, ground, staff)
	if near:
		events.item_near_changed.emit(0, GROUND_ID, ground, staff)
	return ground


func clear_ground() -> void:
	var events: EventBus = EventBus.of(shot.root)
	events.item_near_changed.emit(0, -1, Vector2.ZERO, {})
	events.ground_item_changed.emit(GROUND_ID, ground, {})


static func staff_view() -> Dictionary:
	var crystal: StaffBase = load(CRYSTAL_PATH) as StaffBase
	return {"kind": &"staff", "id": &"crystal", "name": "Keen Crystal staff", "icon": null, "tier": 1, "head": crystal.head, "count": 1,
		"slots": crystal.slots, "cooldown": crystal.cooldown, "max_mana": crystal.max_mana, "mana_regen": crystal.mana_regen, "damage_mult": 1.2,
		"cards": [&"fire", &"bolt", &"bolt", &"plus_two"] as Array[StringName], "description": ""}


func _boss_room(registry: Node, data: EnemyBase) -> RoomBase:
	var kinds: Array[StringName] = []
	for kind: Resource in registry.call("get_all", &"room_kinds"):
		if kind is RoomKind and (kind as RoomKind).fill == RoomKind.FILL_BOSS:
			kinds.append((kind as RoomKind).id)
	for room: Resource in registry.call("get_all", &"rooms"):
		var template := room as RoomBase
		if template == null or not data.biomes.has(template.biome) or String(template.id).begins_with(PinnedRun.PREFIX):
			continue
		for kind: StringName in kinds:
			if template.hosts(kind):
				return template
	return null


func _boss_of(data: EnemyBase) -> Actor:
	var world: Node = _node("Flow").get("world")
	return _find(world, data) if world != null else null


func _find(node: Node, data: EnemyBase) -> Actor:
	for child in node.get_children():
		var actor := child as Actor
		if actor != null and actor.data != null and actor.data.id == data.id and not actor.is_leaving():
			return actor
		var deeper: Actor = _find(child, data)
		if deeper != null:
			return deeper
	return null
