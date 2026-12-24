extends "res://tests/support/screenshot.gd"
## An imp's wind-up with the "Enemy attack warnings" setting off (its default; the owner, 2026-12-07) and
## on: `telegraph_enemy_off` (the imp winds up in the hub with no lane, its pose and the staff as
## ever) and `telegraph_enemy_on` (the same wind-up with the lane).

const ROD := preload("res://content/enemies/ember_imp/ember_imp.tres")
const EAST_STEP: Vector2 = Vector2(96.0, 0.0)
## The frames waited into the wind-up before the picture, and the half size of the crop.
const INTO: int = 14
const HALF: Vector2i = Vector2i(120, 48)


func take() -> void:
	if not need(["PlayerInput", "Flow", "Events", "Feel"]):
		return
	var flow: Node = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	EventBus.of(root).emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	Actor.set_place_of(wizard, wizard.global_position + EAST_STEP)
	await settle(10)
	await _wind_up(wizard, false, "telegraph_enemy_off")
	await _wind_up(wizard, true, "telegraph_enemy_on")
	EventBus.of(root).emit_signal("enemy_telegraphs_changed", false)


func _wind_up(wizard: Actor, shown: bool, shot_name: String) -> void:
	EventBus.of(root).emit_signal("enemy_telegraphs_changed", shown)
	var body := ROD.scene.instantiate() as Actor
	body.data = ROD
	(body.get_node(^"AIController") as AIController).profile = ROD.profile
	root.add_child(body)
	body.set_place(wizard.global_position - Vector2(90.0, 0.0))
	if not await wait_for(func() -> bool: return body.caster.is_winding(0)):
		fail("%s: it did not wind up" % shot_name)
		return
	for i in INTO:
		await grab()
	var lanes: Node = root.get_node("Feel").call("lanes") as Node
	var has_lane: bool = lanes.call("sprite_of", body.id) != null
	if has_lane != shown:
		fail("%s: a lane was %s, expected %s" % [shot_name, has_lane, shown])
	var middle: Vector2 = on_screen((body.global_position + wizard.global_position) * 0.5)
	save(crop_round(await grab(), middle, HALF), shot_name)
	body.queue_free()
	await settle(40)
