extends "res://tests/screenshots/shot_threads.gd"
## Live beams that change and that end early (gameplay/feel/beam_fades.gd; the owner, 2026-12-22): a
## boss's held beams take on fire, frost and storm as three staffs start to lend them, lose each as its
## staff is broken, and die out as its next phase clears the air. Saved as stills, and with `--clip` as
## numbered frames.
##
## godot --path . --fixed-fps 60 --script res://tests/screenshots/shot_beam_changes.gd [-- --clip]

## Ticks after the first frame: the lending starts, the staffs fall, the air clears; and the stills.
const LENDS: int = 40
const FALLS: Array[int] = [130, 190, 250]
const CLEARS: int = 320
const SHOTS: Dictionary[int, String] = {38: "beams_1_plain", 51: "beams_2_turning", 90: "beams_3_all_lent", 140: "beams_4_one_falls", 186: "beams_5_two_left", 318: "beams_6_plain_again", 326: "beams_7_dying_out", 332: "beams_8_nearly_gone"}
const ENDS: int = 350


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Combat"]):
		return
	var registry: Node = root.get_node("Registry")
	var flow: Node = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var data: EnemyBase = _burning_boss()
	registry.call("add", &"bosses", data)
	flow.set("run_id_to_play", PinnedRun.pin(registry, PINNED_ROOM, LAIR, RoomKind.FILL_BOSS))
	EventBus.of(root).play_requested.emit(0)
	var found: Array[Actor] = []
	await wait_for(func() -> bool:
		for enemy: Node in flow.get("_enemies"):
			if (enemy as Actor).data == data:
				found.append(enemy as Actor)
		return not found.is_empty())
	if found.is_empty():
		fail("the boss did not stand")
		return
	var boss: Actor = found[0]
	boss.set_place(MIDDLE)
	# It presses nothing itself: a second press would let its beams go.
	boss.controller = null
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	wizard.health.invincible = true
	wizard.set_place(MIDDLE + Vector2(60, 125))
	await settle(60)
	boss.caster.cast(0, true, true)
	await wait_for(func() -> bool: return boss.is_down() or CarrierBeam.of(boss.spells).in_hand(boss.id))
	await settle(20)
	var adds: Array = []
	for at in ENDS:
		if at == LENDS:
			boss.health.take(boss.health.max_health * 0.4)
		if at == LENDS + 4:
			adds = (flow.get("adds") as RoomAdds).adds.duplicate()
			for n in adds.size():
				(adds[n] as Actor).set_place(MIDDLE + SEATS[n % SEATS.size()])
		if FALLS.has(at):
			root.get_node("Combat").call("hit", -1, adds[FALLS.find(at)], 100000.0)
		if at == CLEARS:
			boss.health.take(boss.health.max_health * 0.4)
		await physics_frame
		var clip: bool = OS.get_cmdline_user_args().has("--clip") and at % 2 == 0
		if SHOTS.has(at) or clip:
			var image: Image = await grab()
			if SHOTS.has(at):
				save(image, SHOTS[at])
			if clip:
				save(image, "beams_frame_%03d" % (at / 2))


func _burning_boss() -> EnemyBase:
	var data: EnemyBase = _tied_boss(false)
	data.id = &"shot_beams_boss"
	data.staffs = [_staff([&"", &"", &"", &"mirror", &"slow", &"hold", &"orbit", &"beam"] as Array[StringName], 1.0)] as Array[StaffCards]
	var first: EnemyPhase = data.phases[0]
	first.health_below = 0.7
	first.clears_air = false
	var second: EnemyPhase = first.duplicate() as EnemyPhase
	second.health_below = 0.3
	second.adds = [] as Array[EnemyAdds]
	second.clears_air = true
	data.phases = [first, second] as Array[EnemyPhase]
	return data
