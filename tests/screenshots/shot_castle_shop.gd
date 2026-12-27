extends "res://tests/support/screenshot.gd"
## The castle's shop, the Lost Property (docs/milestones/wizards-castle.md, CS8c), as a wizard stands in it with its
## wares out: `castle_shop`.


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Hud"]):
		return
	var flow: Node = root.get_node("Flow")
	SessionRules.machine().boss_intros = 0
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	seed(5)
	flow.set("run_id_to_play", &"wizards_castle_trial")
	if not flow.call("start_run", 0):
		fail("the castle did not start")
		return
	await settle(30)
	var biome := flow.get("biome") as BiomeWorld
	var shop: int = biome.map.room_templates.find(&"castle_shop")
	(flow.call("get_wizard", 0) as Actor).set_place(biome.room_rect(shop).get_center() + Vector2(0.0, 150.0))
	await settle(90)
	save(await grab(), "castle_shop")
