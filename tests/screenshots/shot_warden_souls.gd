extends "res://tests/support/screenshot.gd"
## Screenshots of the Warden (content/starter_builds/warden) in a fight: its Haunt staff's souls (the
## Staff Souls sigil, gameplay/ai/README.md, "Souls"): the first one coming into view by the wizard
## (`warden_soul_appearing`, 4x) and whole, a blue-white ghost with its glow (`warden_soul_ghost`, 4x),
## then all four keeping by it, bolting the arena's foes
## (`warden_souls_fight`, the whole screen, and `warden_souls_4x`, a crop), and a moment later
## (`warden_souls_later`).


func take() -> void:
	if not need(["PlayerInput", "Flow", "Entities", "Registry"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var entities: Node = root.get_node("Entities")
	var registry: Node = root.get_node("Registry")
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	input.call("add_virtual_device", 0)
	var warden: StarterBuild = registry.call("get_resource", StarterBuild.FOLDER, &"warden") as StarterBuild
	var party := PartyLoadout.new()
	party.put(0, warden.loadout(registry))
	flow.call("start_run", 0, party)
	await settle()
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	if wizard == null:
		fail("no wizard in the run")
		return
	# Staged: the wizard stands still with nobody at its controls, so it is kept from harm while they
	# gather, and so is each soul as it is counted: a soul has 1 health (the owner, 2026-12-04), so in
	# the arena's fight one hit pops it and four would seldom stand together for the shot.
	wizard.health.invincible = true
	var souls: Callable = func() -> int:
		var standing: Array = entities.call("souls_of", wizard.id) as Array
		for soul: Actor in standing:
			soul.health.invincible = true
		return standing.size()
	if not await wait_for(func() -> bool: return souls.call() >= 1, 600):
		fail("no soul came")
		return
	for i in 6:
		await physics_frame
	var first: Actor = (entities.call("souls_of", wizard.id) as Array)[0] as Actor
	await snap(first.global_position + Vector2(0.0, -16.0), "warden_soul_appearing", Vector2i(40, 30), 4)
	for i in 30:
		await physics_frame
	if is_instance_valid(first) and first.is_inside_tree():
		await snap(first.global_position + Vector2(0.0, -16.0), "warden_soul_ghost", Vector2i(40, 30), 4)
	# The souls fight the arena's foes as they come: the shot is taken once four stand together (or
	# after a while, with as many as stand then).
	await wait_for(func() -> bool: return souls.call() >= 4, 1200)
	if souls.call() < 2:
		fail("only %d souls stand" % souls.call())
		return
	for i in 40:
		await physics_frame
	await shot("warden_souls_fight")
	await snap(wizard.global_position + Vector2(0.0, -8.0), "warden_souls_4x", Vector2i(64, 40), 4)
	for i in 30:
		await physics_frame
	await shot("warden_souls_later")
	flow.call("stop_run")
	await create_timer(0.3).timeout
