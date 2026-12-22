extends "res://tests/screenshots/shot_adds.gd"
## The threads between a boss and its adds (gameplay/feel/threads.gd; the owner, 2026-12-22): three staffs
## lending fire, frost and storm while the boss's beams, which carry all three, burn beside them, then
## each broken in turn; and three that hold it, with frost beams on screen, the first of them broken.
## (with `--holds`). Saved as stills, and with `--clip` as numbered frames.
##
## godot --path . --fixed-fps 60 --script res://tests/screenshots/shot_threads.gd [-- --holds --clip]

const SEATS: Array[Vector2] = [Vector2(-215, -70), Vector2(215, -80), Vector2(-150, 105)]
const ELEMENTS: Array[StringName] = [&"fire", &"frost", &"storm"]
## Ticks after the phase starts: when each add falls, and the stills.
const LEND_FALLS: Array[int] = [330, 400, 470]
const HOLD_FALLS: Array[int] = [330]
const LEND_STILLS: Dictionary[int, String] = {20: "threads_1_growing", 320: "threads_2_all_lend", 338: "threads_3_one_snaps", 395: "threads_4_two_left", 520: "threads_5_none"}
const HOLD_STILLS: Dictionary[int, String] = {320: "threads_6_held", 338: "threads_7_a_line_snaps", 395: "threads_8_two_hold"}
const LAST: int = 530


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Combat"]):
		return
	var registry: Node = root.get_node("Registry")
	var flow: Node = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	# One boss a run: the lenders', or with `--holds` the holders'.
	var holds: bool = OS.get_cmdline_user_args().has("--holds")
	var data: EnemyBase = _tied_boss(holds)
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
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	wizard.health.invincible = true
	wizard.set_place(MIDDLE + Vector2(60, 125))
	await settle(60)
	boss.health.take(boss.health.max_health * 0.6)
	await wait_for(func() -> bool: return (flow.get("adds") as RoomAdds).adds.size() == ELEMENTS.size())
	var adds: Array = (flow.get("adds") as RoomAdds).adds.duplicate()
	for n in adds.size():
		(adds[n] as Actor).set_place(MIDDLE + SEATS[n % SEATS.size()])
	var falls: Array[int] = HOLD_FALLS if holds else LEND_FALLS
	var stills: Dictionary[int, String] = HOLD_STILLS if holds else LEND_STILLS
	for at in LAST:
		if falls.has(at):
			root.get_node("Combat").call("hit", -1, adds[falls.find(at)], 100000.0)
		await physics_frame
		var clip: bool = OS.get_cmdline_user_args().has("--clip") and at % EVERY == 0
		if stills.has(at) or clip:
			var image: Image = await grab()
			if stills.has(at):
				save(image, stills[at])
			if clip:
				save(image, "threads_%s_frame_%03d" % ["hold" if holds else "lend", at / EVERY])


func _tied_boss(holds: bool) -> EnemyBase:
	var data: EnemyBase = _boss()
	data.id = &"shot_holds_boss" if holds else &"shot_lends_boss"
	var beam: Array[StringName] = [&"", &"", &"", &"mirror", &"slow", &"slow", &"orbit", &"beam"]
	if holds:
		beam = [&"mirror", &"slow", &"slow", &"orbit", &"frost", &"beam"]
	data.staffs = [_staff(beam, 1.0)] as Array[StaffCards]
	var entries: Array[EnemyAdds] = []
	for n in ELEMENTS.size():
		var entry := EnemyAdds.new()
		entry.enemy = &"shooting_dummy"
		entry.count = 1
		entry.health = 5000.0
		entry.staffs = [_staff([&"slow", &"bolt"], 6.0)] as Array[StaffCards]
		entry.holds = holds
		entry.lends = &"" if holds else ELEMENTS[n]
		entries.append(entry)
	data.phases[0].adds = entries
	# The beams burning as the phase starts go, so the next ones carry what is lent.
	data.phases[0].clears_air = true
	return data
