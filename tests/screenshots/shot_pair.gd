extends "res://tests/support/screenshot.gd"
## The Door Staff (docs/milestones/boss-duo.md): the two together with a wizard between them for size,
## then, for each of the two, the scene as the other falls: what it leaves on the floor, in the air, and
## worn. They stand still where they are put (their AI is off).
##
##   godot --path . --fixed-fps 60 --script res://tests/screenshots/shot_door_staff.gd

const BotScript := preload("res://bench/bots/bot.gd")
const PAIR: Array[StringName] = [&"door_staff", &"weathervane"]


func take() -> void:
	if not need(["Registry", "Flow", "Events"]):
		return
	SessionRules.machine().boss_intros = 0
	var flow: Node = root.get_node("Flow")
	var bot := BotScript.new()
	if not bot.join(0, BotScript.Mode.IDLER, root.get_node("PlayerInput"), flow):
		fail("no player")
		return
	flow.call("start_run", 0)
	await settle(30)
	var wizard := flow.call("get_wizard", 0) as Actor
	if wizard == null:
		fail("no wizard")
		return
	wizard.health.protect(1000.0)
	wizard.set_place(wizard.place() + Vector2(140.0, -42.0))
	for left in 2:
		var pair: Array[Actor] = await _stand(flow, wizard)
		if pair.is_empty():
			fail("they did not come")
			return
		if left == 0:
			await shot("door_staff_together")
		root.get_node("Combat").call("hit", -1, pair[1 - left], 100000.0)
		for step: Array in [["falls", 24], ["lies", 28], ["flies", 58], ["joined", 50], ["stands", 90]]:
			await settle(step[1] as int)
			await shot("door_staff_%s_%s" % [PAIR[left], step[0]])
		root.get_node("Combat").call("hit", -1, pair[left], 100000.0)
		await settle(120)


## A fresh pair, still, at the wizard's sides, once whatever is left in the room is gone.
func _stand(flow: Node, wizard: Actor) -> Array[Actor]:
	var combat: Node = root.get_node("Combat")
	for look in 6:
		for enemy: Variant in (flow.get("_enemies") as Array).duplicate():
			if is_instance_valid(enemy):
				combat.call("hit", -1, enemy as Node, 100000.0)
		await settle(40)
	EventBus.of(root).dev_spawn_requested.emit(0, PAIR[0])
	await settle(5)
	var pair: Array[Actor] = [_find(flow, PAIR[0]), _find(flow, PAIR[1])]
	if pair[0] == null or pair[1] == null:
		return []
	for body in pair:
		var still := ActorController.new()
		root.add_child(still)
		body.drive(still)
	_place(wizard, pair)
	await settle(300)
	_place(wizard, pair)
	await settle(20)
	return pair


func _place(wizard: Actor, pair: Array[Actor]) -> void:
	pair[0].set_place(wizard.place() + Vector2(-64.0, 4.0))
	pair[1].set_place(wizard.place() + Vector2(56.0, 0.0))


func _find(flow: Node, id: StringName) -> Actor:
	for enemy: Variant in flow.get("_enemies"):
		var body: Actor = enemy as Actor if is_instance_valid(enemy) else null
		if body != null and body.data != null and body.data.id == id and not body.is_dying():
			return body
	return null
