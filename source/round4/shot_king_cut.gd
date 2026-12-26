extends "res://tests/screenshots/shot_boss_patterns.gd"
## Sketch: the Favourite as it is after its fight, cut out on a flat ground.
func _keep(node: Node, keep: Array) -> void:
	for kid in node.get_children():
		var part: bool = false
		for k: Node in keep:
			if kid == k or kid.is_ancestor_of(k): part = true
		if keep.has(kid): continue
		if part: _keep(kid, keep)
		elif kid is CanvasItem: (kid as CanvasItem).visible = false
		elif kid is CanvasLayer: (kid as CanvasLayer).visible = false
		elif kid is Window: continue
		else: _keep(kid, keep)

func take() -> void:
	_flow = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	SessionRules.machine().boss_intros = 0
	var bot := BotScript.new()
	bot.join(0, BotScript.Mode.IDLER, root.get_node("PlayerInput"), _flow)
	var data := registry.call("get_resource", &"bosses", &"favourite") as EnemyBase
	var look: PhaseLook = data.phases[data.phases.size() - 1].look
	data.biomes = [ALONE] as Array[StringName]
	data.phases = [] as Array[EnemyPhase]
	var room := (registry.call("get_resource", &"rooms", &"wizards_room") as RoomBase).duplicate() as RoomBase
	room.id = ALONE; room.regrowth = null
	_flow.set("run_id_to_play", PinnedRun.pin(registry, room, ALONE, RoomKind.FILL_BOSS))
	_flow.call("start_run", 0)
	if not await wait_for(_find.bind(&"favourite"), 900): fail("no boss"); return
	_wizard = _flow.call("get_wizard", 0) as Actor
	_walker.team = ActorController.ActorsScript.TEAM_WIZARDS; _walker.seat = 0
	root.add_child(_boss_mind); root.add_child(_walker); _wizard.drive(_walker)
	for n in 1800:
		await physics_frame
		if not _boss.is_spawning(): break
	_boss.drive(_boss_mind)
	_boss_mind.goal = Vector2(432, 330); _boss_mind.fixed = Vector2(-100, -10)
	_walker.goal = Vector2(432, 215)
	for part in _boss.find_children("*", "", true, false):
		if part.has_method("take_phase"): part.call("take_phase", look, true)
	await _wait(260)
	RenderingServer.set_default_clear_color(Color(0, 1, 0))
	var keep: Array = [_boss.get_node("Sprite"), _boss.get_node("Face")]
	for canvas in root.get_children(): pass
	_keep(root, keep)
	for i in 6:
		_boss_mind.fixed = Vector2.from_angle(PI + 0.2) * 100.0 if i < 4 else Vector2(100, 0)
		await _wait(17)
		_keep(root, keep)
		await settle(2)
		save(await grab(), "king_%d" % i)
	_flow.call("stop_run"); bot.leave()
