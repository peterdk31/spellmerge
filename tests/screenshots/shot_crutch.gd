extends "res://tests/support/screenshot.gd"
## The Crutch and the Cane (docs/milestones/boss-duo.md): each alone and the two together with a player for
## size, then, for each of the two, the scene as the other falls (on the floor, in the air,
## worn), a merged spell, and the end. They stand where they are put and cast only what is asked of them (their
## AI is off). Their wind-ups are `moments.tres`'s, filmed by shot_body_moments.gd.
##
##   godot --path . --fixed-fps 60 --script res://tests/screenshots/shot_crutch.gd

const BossIntroScript := preload("res://hud/panels/boss/boss_intro.gd")
const BotScript := preload("res://bench/bots/bot.gd")
## The lines they say.
const LINES: int = 3
const TWO: Array[StringName] = [&"crutch", &"cane"]
## The staff of each's last form that is shown casting, and the ticks from its press to the picture.
const MERGED: Array[Array] = [[1, 100], [3, 114]]


func take() -> void:
	if not need(["Registry", "Flow", "Events", "Combat"]):
		return
	var flow: Node = root.get_node("Flow")
	var bot := BotScript.new()
	if not bot.join(0, BotScript.Mode.IDLER, root.get_node("PlayerInput"), flow):
		fail("no player")
		return
	# The script reads the intro, not the bot, which turns its pages before a story is told out.
	ViewLater.unhear(EventBus.of(root).boss_intro_opened, bot._on_intro_opened)
	if not await _film_intro(flow):
		return
	SessionRules.machine().boss_intros = 0
	flow.call("start_run", 0)
	await settle(30)
	var wizard := flow.call("get_wizard", 0) as Actor
	if wizard == null:
		fail("no wizard")
		return
	wizard.health.protect(1000.0)
	wizard.set_place(wizard.place() + Vector2(140.0, -42.0))
	for left in 2:
		var two: Array[Actor] = await _stand(flow, wizard)
		if two.is_empty():
			fail("they did not come")
			return
		if left == 0:
			await shot("two_together")
			for one in 2:
				two[1 - one].visible = false
				await shot("%s_alone" % TWO[one])
				two[1 - one].visible = true
		root.get_node("Combat").call("hit", -1, two[1 - left], 100000.0)
		for step: Array in [["falls", 24], ["lies", 40], ["flies", 40], ["joined", 60], ["last", 90]]:
			await settle(step[1] as int)
			await shot("%s_%s" % [TWO[left], step[0]])
		_cast(two[left], MERGED[left][0] as int)
		await settle(MERGED[left][1] as int)
		await shot("%s_merged_spell" % TWO[left])
		_cast(two[left], -1)
		await settle(240)
		root.get_node("Combat").call("hit", -1, two[left], 100000.0)
		for step: Array in [["end_falls", 40], ["end_lies", 45]]:
			await settle(step[1] as int)
			await shot("%s_%s" % [TWO[left], step[0]])
		await settle(120)


## Their intro, as it opens when they are spawned from the developer menu: in the dark, named, and the last line.
func _film_intro(flow: Node) -> bool:
	SessionRules.machine().boss_intros = 1
	flow.call("start_run", 0)
	await settle(200)
	var events: EventBus = EventBus.of(root)
	events.dev_spawn_requested.emit(0, TWO[0])
	var intro := root.get_node("Hud").call("get_boss_intro") as BossIntroScript
	if not await wait_for(intro.is_open, 300):
		fail("the intro did not open")
		return false
	for moment: Array in [["dark", BossIntro.DARK_AT - 0.1], ["named", intro.name_done_at() + 2.2]]:
		if not await wait_for(func() -> bool: return intro.time() >= (moment[1] as float), 600):
			fail("the intro stands still")
			return false
		save(await grab(), "crutch_intro_%s" % moment[0])
	for page in LINES:
		if not await wait_for(func() -> bool: return intro.shown_page() == page and intro.is_line_written(), 900):
			fail("line %d was not written out" % page)
			return false
		if page < LINES - 1:
			events.boss_intro_next_requested.emit(0, page)
	save(await grab(), "crutch_intro_line")
	events.boss_intro_next_requested.emit(0, LINES - 1)
	flow.call("stop_run")
	await settle(4)
	return true


## `body` presses its staff `at` towards its right (-1: none).
func _cast(body: Actor, at: int) -> void:
	body.intent.aim = Vector2.RIGHT
	body.intent.pressed_bits = 0 if at < 0 else 1 << at
	body.intent.held_bits = body.intent.pressed_bits


## The two afresh, still, at the wizard's sides, once whatever is left in the room is gone.
func _stand(flow: Node, wizard: Actor) -> Array[Actor]:
	var combat: Node = root.get_node("Combat")
	for look in 6:
		for enemy: Variant in (flow.get("_enemies") as Array).duplicate():
			if is_instance_valid(enemy):
				combat.call("hit", -1, enemy as Node, 100000.0)
		await settle(40)
	# (Nothing they dropped lies about.)
	root.get_node("Items").call("clear")
	EventBus.of(root).dev_spawn_requested.emit(0, TWO[0])
	await settle(5)
	var two: Array[Actor] = [_find(flow, TWO[0]), _find(flow, TWO[1])]
	if two[0] == null or two[1] == null:
		return []
	for body in two:
		var still := ActorController.new()
		root.add_child(still)
		body.drive(still)
	_place(wizard, two)
	await settle(300)
	_place(wizard, two)
	await settle(20)
	return two


func _place(wizard: Actor, two: Array[Actor]) -> void:
	two[0].set_place(wizard.place() + Vector2(-64.0, 4.0))
	two[1].set_place(wizard.place() + Vector2(56.0, 0.0))


func _find(flow: Node, id: StringName) -> Actor:
	for enemy: Variant in flow.get("_enemies"):
		var body: Actor = enemy as Actor if is_instance_valid(enemy) else null
		if body != null and body.data != null and body.data.id == id and not body.is_dying():
			return body
	return null
