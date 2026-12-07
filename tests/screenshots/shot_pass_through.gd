extends "res://tests/support/screenshot.gd"
## Screenshots of the self and team wards (docs/milestones/run-loop.md, RL7c), in the hub with four
## players: P1 holding Hollow Mantle, its returning fire bolt passing back through it with no hit
## (pass_self, and a close crop pass_self_crop); P1 holding Kindred Braid, a fire blast round it that
## burns P1 and passes through the three allies standing in it (pass_team, pass_team_crop); and the
## corner panel with the three element wards and the two new shields (pass_panel, pass_panel_crop).

const DevHub := preload("res://tests/support/dev_hub.gd")
const WARDS: Array[StringName] = [&"ember_ward", &"rime_ward", &"spark_ward", &"hollow_mantle", &"kindred_braid"]
## Where P2 to P4 stand round P1 for the blast (inside its circle).
const ALLIES: Array[Vector2] = [Vector2(-18, 2), Vector2(18, 2), Vector2(0, -16)]
## The most frames a returning bolt is watched for, before it is called lost.
const WATCH: int = 120

var _hud: Node = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry", "Projectiles"]):
		return
	var input: Node = root.get_node("PlayerInput")
	_hud = root.get_node("Hud")
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var projectiles: Node = root.get_node("Projectiles")
	for seat in 4:
		input.call("add_virtual_device", seat)
	if not DevHub.start(flow, registry):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 3) != null):
		fail("the hub did not start with four wizards")
		return
	await settle(10)
	var wizards: Array[Actor] = []
	for seat in 4:
		wizards.append(flow.call("get_wizard", seat) as Actor)
	var p1: Actor = wizards[0]
	var home: Vector2 = p1.place()
	# The allies out of the bolt's way first.
	for n in ALLIES.size():
		Actor.set_place_of(wizards[n + 1], home + Vector2(-60.0 + 30.0 * n, -70.0))
	# --- The self ward: a returning fire bolt passes back through its caster. ---
	p1.inventory.add(ItemStack.of(ItemKinds.RELIC, &"hollow_mantle", 1))
	p1.caster.set_staff(0, [&"fire", &"return", &"bolt"] as Array[StringName])
	p1.aim = Vector2.RIGHT
	await settle(10)
	p1.caster.cast(0)
	var through: bool = false
	var gone_out: bool = false
	for frame in WATCH:
		await physics_frame
		var nearest: float = INF
		for slot in int(projectiles.get("_high")):
			if projectiles.call("is_alive", slot) and int(projectiles.call("get_actor_of", slot)) == p1.id:
				nearest = minf(nearest, (projectiles.call("get_position_of", slot) as Vector2).distance_to(p1.place() + p1.body_offset))
		if nearest > 40.0 and nearest < INF:
			gone_out = true
		if gone_out and nearest < 6.0:
			through = true
			break
	if not through:
		fail("the bolt did not come back through P1")
		return
	var self_image: Image = await grab()
	save(self_image, "pass_self")
	save_crop(self_image, on_screen(p1.place() + Vector2(0, -12)), "pass_self_crop", Vector2i(64, 36), 4)
	await settle(40)
	# --- The team ward: a blast round P1 passes through its three allies. ---
	p1.inventory.take(ItemKinds.bag_of(ItemKinds.RELIC), &"hollow_mantle")
	p1.inventory.add(ItemStack.of(ItemKinds.RELIC, &"kindred_braid", 1))
	for n in ALLIES.size():
		Actor.set_place_of(wizards[n + 1], home + ALLIES[n])
		wizards[n + 1].aim = (ALLIES[n]).normalized()
	p1.caster.set_staff(0, [&"fire", &"blast", &"pulse"] as Array[StringName])
	p1.aim = Vector2.DOWN
	await settle(20)
	p1.caster.cast(0)
	await settle(10)
	var team_image: Image = await grab()
	save(team_image, "pass_team")
	save_crop(team_image, on_screen(home + Vector2(0, -10)), "pass_team_crop", Vector2i(64, 40), 4)
	await settle(60)
	# --- The corner panel: every ward held. ---
	for n in ALLIES.size():
		Actor.set_place_of(wizards[n + 1], home + Vector2(-60.0 + 30.0 * n, -70.0))
	# A slot for each, so all of them are worn (only a worn relic does anything).
	p1.inventory.set_relic_slots(SessionRules.MOST_RELIC_SLOTS)
	for id: StringName in WARDS:
		if p1.inventory.count_of(ItemKinds.bag_of(ItemKinds.RELIC), id) == 0:
			p1.inventory.add(ItemStack.of(ItemKinds.RELIC, id, 1))
	await settle(30)
	var panels: Image = await grab()
	save(panels, "pass_panel")
	var icons: Control = _hud.call("get_panel", 0).call("ward_icons")
	save_crop(panels, icons.get_global_rect().get_center(), "pass_panel_crop", Vector2i(80, 24), 4)
	flow.call("stop_run")
	await create_timer(0.3).timeout
