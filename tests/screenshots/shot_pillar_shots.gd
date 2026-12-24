extends "res://tests/support/screenshot.gd"
## Who a pillar covers (`PropBase.hurt_rect`; the owner, 2026-12-24: "Bullets should go through the top,
## like a player can walk through"): in the crypt's first arena a wizard casts bolts to the right at one
## of its pillars, standing level with its foot, behind its shaft and before it, over five moments
## (pillar_shots_<level|behind|before>_<0-4>): the first's end at the foot, the others' go by.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const NAMES: Array[String] = ["level", "behind", "before"]
## How far under the pillar's feet the wizard stands for each.
const LEVELS: Array[float] = [-4.0, -30.0, 24.0]
const OUT: float = -56.0


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel"]):
		return
	var flow: Node = root.get_node("Flow")
	var spells: Node = root.get_node("Spells")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	if not flow.call("start_run", 0):
		fail("the arena did not start")
		return
	await settle(60)
	var wizard := flow.call("get_wizard", 0) as Actor
	wizard.health.invincible = true
	for foe: Variant in (flow.get("_enemies") as Array).duplicate():
		if is_instance_valid(foe):
			(foe as Node).queue_free()
	var pillar: Actor = null
	for body: Node in wizard.get_parent().get_children():
		var prop := body as Actor
		if prop != null and prop.prop != null and prop.prop.id == &"crypt_pillar" and pillar == null:
			pillar = prop
	if pillar == null:
		fail("no pillar in the arena")
		return
	spells.call("install_staff", wizard.id, 1, spells.call("compile_staff", [&"bolt"] as Array[StringName], STAFF))
	(root.get_node("Hud") as CanvasLayer).visible = false
	for n in LEVELS.size():
		var feet: Vector2 = pillar.place()
		wizard.set_place(feet + Vector2(OUT, LEVELS[n]))
		await settle(60)
		spells.call("cast_staff", wizard.id, 1, wizard.place() + Vector2(10.0, -12.0), Vector2.RIGHT, 100.0)
		for step in 5:
			await settle(2)
			await snap(feet + Vector2(0.0, -24.0), "pillar_shots_%s_%d" % [NAMES[n], step], Vector2i(80, 44), 1)
