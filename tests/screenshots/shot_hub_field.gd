extends "res://tests/support/screenshot.gd"
## The hub's magic field, lit (hub awakening HA-R, docs/milestones/hub-awakening.md, "The magic field:
## motes and the places' runes", "Spells light them too"): the real hub woken by three bolts' hits on
## the Runekeeper, its field drawn by `magic_field.gdshader`, then a staff walking, fire bolts' trails and
## a blast's ripple, and the low-effects path.
##
## Shots (the whole screen, and a crop four times over round what it shows): `hub_field_1_ring` (ring
## 3 mid-pass through the field, the dark lifting behind it); `hub_field_2_rest` (the island at rest:
## the shimmer and the places' runes); `hub_field_3_walk` (a staff walking: its wake of stirred motes);
## `hub_field_4_trail` (a fire bolt's trail); `hub_field_5_ripple` (a fire blast's ripple); `hub_field_6_low`
## (the low-effects path: walking's lit and flare only); and `hub_field_walk_00` on, every WALK_EVERY
## frames of walking and casting.

const HubDarkScript := preload("res://gameplay/feel/hub_dark.gd")
const RING_OUT: Array[int] = [16, 22]
const BETWEEN: Array[int] = [40, 52]
## Frames into ring 3 for its shot, and after it for the rest.
const RING_3_AT: int = 18
const TO_REST: int = 256
const WALK_FRAMES: int = 24
const WALK_SHOTS: int = 16
const WALK_EVERY: int = 3
## Frames after a blast for its ripple's shot: the front near its reach, the blast's own flash gone.
const RIPPLE_AT: int = 14

var _flow: Node = null
var _input: Node = null


func take() -> void:
	if not need(["PlayerInput", "Flow", "Events", "Combat", "Feel"]):
		return
	_input = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	var events: EventBus = EventBus.of(root)
	(root.get_node("Feel").call(&"hub_dark") as Object).set(&"enabled", true)
	_input.call("add_virtual_device", 0)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(60)
	var keeper: Actor = _keeper()
	if keeper == null:
		fail("no Runekeeper in the hub")
		return
	var combat: Node = root.get_node("Combat")
	for hit in 2:
		combat.call("hit", -1, keeper, 1.0)
		await settle(RING_OUT[hit] + BETWEEN[hit])
	combat.call("hit", -1, keeper, 1.0)
	await settle(RING_3_AT)
	var image: Image = await grab()
	save(image, "hub_field_1_ring")
	save_crop(image, on_screen(keeper.global_position + Vector2(0.0, 40.0)), "hub_field_1_ring_crop", Vector2i(80, 48), 3)
	await settle(TO_REST)
	var wizard: Actor = _flow.call("get_wizard", 0)
	image = await grab()
	save(image, "hub_field_2_rest")
	save_crop(image, on_screen(Vector2(690.0, 440.0)), "hub_field_2_rest_crop", Vector2i(80, 48), 3)
	# A staff walking, then casting as it walks (its frames), then its bolt's trail.
	_input.call("send_virtual", 0, &"move_right", 1.0)
	await settle(WALK_FRAMES)
	image = await grab()
	save(image, "hub_field_3_walk")
	save_crop(image, on_screen(wizard.global_position), "hub_field_3_walk_crop", Vector2i(48, 32), 4)
	for i in WALK_SHOTS:
		if i % 4 == 0:
			# A fire bolt off the staff (the hub's staffs carry no spell until one is taken at the
			# Armory, so it is flown by the shots' own manager).
			var pm: Node = root.get_node("Feel").get(&"projectiles")
			var slot: int = pm.call("spawn", wizard.id, wizard.global_position + Vector2(10.0, 14.0), Vector2(260.0, 60.0), 0.6, 4.0, 0)
			pm.call("set_core", slot, Palette.shades_of(&"fire")[1])
		await settle(WALK_EVERY - 1)
		image = await grab()
		save_crop(image, on_screen(wizard.global_position + Vector2(24.0, 0.0)), "hub_field_walk_%02d" % i, Vector2i(64, 36), 3)
		if i == 9:
			save(image, "hub_field_4_trail")
			save_crop(image, on_screen(wizard.global_position + Vector2(40.0, 4.0)), "hub_field_4_trail_crop", Vector2i(64, 32), 4)
	_input.call("send_virtual", 0, &"move_right", 0.0)
	await settle(40)
	# A fire blast's ripple, shown as a blast carrier's end is (`cue_shown`).
	var at: Vector2 = Vector2(960.0, 470.0)
	events.cue_shown.emit(-1, &"blast", at, Vector2.RIGHT, 40.0, Palette.shades_of(&"fire")[1], 0)
	await settle(RIPPLE_AT)
	image = await grab()
	save(image, "hub_field_5_ripple")
	save_crop(image, on_screen(at), "hub_field_5_ripple_crop", Vector2i(64, 40), 4)
	await settle(60)
	# The low-effects path: walking's lit and flare motes and runes only.
	events.effects_changed.emit(EffectsSetting.LOW)
	_input.call("send_virtual", 0, &"move_left", 1.0)
	await settle(WALK_FRAMES)
	image = await grab()
	save(image, "hub_field_6_low")
	save_crop(image, on_screen(wizard.global_position), "hub_field_6_low_crop", Vector2i(48, 32), 4)
	_input.call("send_virtual", 0, &"move_left", 0.0)
	events.effects_changed.emit(EffectsSetting.HIGH)
	_flow.call("stop_run")
	await settle(3)


func _keeper() -> Actor:
	for node: Node in _flow.call("room_props"):
		var prop := node as Actor
		if prop != null and prop.prop != null and prop.prop.id == &"runekeeper":
			return prop
	return null
