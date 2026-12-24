extends "res://tests/support/screenshot.gd"
## Shots at tall props (`PropBase.hurt_rect`, `PropTops`; the owner, 2026-12-24: "Bullets should go through
## the top, like a player can walk through", "The shots should go behind the top of the pillar"): in the
## crypt's first arena, over five moments each (pillar_shots_<row>_<0-4>), a wizard casts bolts to the right
## level with a pillar's foot (it ends there), behind its shaft (hidden by it) and before it (over it), then a
## beam and a lob behind it, a foe a bolt behind it, a bolt behind a dead tree
## (seen between the branches), and a wizard before the pillar, over its shaft and its shot too.

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const TREE := preload("res://content/props/bare_tree/bare_tree.tres")


## A row's shots: its name, the card, where its caster stands from the prop's feet (level with it, behind or
## before it; to its left, a foe to its right), and the ticks to its first moment and between its moments.
func _rows() -> Array[Array]:
	return [
		["level", &"bolt", Vector2(-56.0, -4.0), 2, 2], ["behind", &"bolt", Vector2(-56.0, -30.0), 2, 2], ["before", &"bolt", Vector2(-56.0, 24.0), 2, 2],
		["beam", &"beam", Vector2(-56.0, -30.0), 3, 3], ["lob", &"lob", Vector2(-130.0, -30.0), 31, 2], ["foe", &"bolt", Vector2(56.0, -30.0), 2, 2],
		["tree", &"bolt", Vector2(-56.0, -44.0), 2, 2], ["front", &"bolt", Vector2(-6.0, 8.0), 2, 2],
	]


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
	root.get_node("PlayerInput").call("send_virtual_aim", 0, Vector2.RIGHT)
	var foe: Actor = null
	for each: Variant in (flow.get("_enemies") as Array).duplicate():
		if not is_instance_valid(each):
			continue
		if foe == null:
			foe = each as Actor
			foe.controller = null
		else:
			(each as Node).queue_free()
	var pillar: Actor = null
	for body: Node in wizard.get_parent().get_children():
		var prop := body as Actor
		if prop != null and prop.prop != null and prop.prop.id == &"crypt_pillar" and pillar == null:
			pillar = prop
	if pillar == null or foe == null:
		fail("no pillar or no foe in the arena")
		return
	(root.get_node("Hud") as CanvasLayer).visible = false
	var tree: Actor = PropBody.make(TREE)
	tree.set_local_place(pillar.place() + Vector2(0.0, 110.0))
	wizard.get_parent().add_child(tree)
	for row in _rows():
		var stands: Actor = tree if row[0] == "tree" else pillar
		var caster: Actor = foe if row[0] == "foe" else wizard
		var way: float = -1.0 if row[0] == "foe" else 1.0
		var feet: Vector2 = stands.place()
		wizard.set_place(feet + (Vector2(-56.0, 40.0) if caster == foe else row[2] as Vector2))
		foe.set_place(feet + (row[2] as Vector2 if caster == foe else Vector2(300.0, 60.0)))
		spells.call("install_staff", caster.id, 1, spells.call("compile_staff", [row[1]] as Array[StringName], STAFF))
		await settle(60)
		spells.call("cast_staff", caster.id, 1, caster.place() + Vector2(10.0 * way, -12.0), Vector2(way, 0.0), 100.0)
		for step in 5:
			await settle(int(row[3] if step == 0 else row[4]))
			await snap(feet + Vector2(0.0, -24.0), "pillar_shots_%s_%d" % [row[0], step], Vector2i(80, 44), 1)
