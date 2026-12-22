extends "res://tests/support/screenshot.gd"
## A test boss that calls its adds in every way an entry can (graveyard GY11, `EnemyAdds`,
## content/bosses/README.md, "Adds"), made here from the crypt's staffs: its adds wake the crates and
## jars standing about, one after another; the jars' lend it fire where they stand, the crates' circle it
## and lend it frost; the ones that fall leave their prop lying, and as the ring is broken its element goes
## back to fire, then to none. Saved as stills at each moment and, for a clip, as numbered frames
## (`adds_frame_<n>`, every EVERY ticks) when the user argument `--clip` is given.
##
## godot --path . --fixed-fps 60 --script res://tests/screenshots/shot_adds.gd [-- --clip]

const CRATE: PropBase = preload("res://content/props/crate/crate.tres")
const JAR: PropBase = preload("res://content/props/burial_jar/burial_jar.tres")
const CASTER: EnemyBase = preload("res://content/enemies/shooting_dummy/shooting_dummy.tres")
const BODY: EnemyBase = preload("res://content/enemies/tomb_cudgel/tomb_cudgel.tres")
const LAIR: StringName = &"shot_adds_lair"
const MIDDLE: Vector2 = Vector2(320.0, 184.0)
## Where the jars and the crates stand, from the middle.
const JARS: Array[Vector2] = [Vector2(-190, -60), Vector2(190, -60)]
const CRATES: Array[Vector2] = [Vector2(-120, 70), Vector2(120, 70), Vector2(-60, -100), Vector2(60, -100), Vector2(-150, 10), Vector2(150, 10)]
## The stills: ticks after its phase starts.
const STILLS: Dictionary[int, String] = {2: "adds_1_waking", 70: "adds_2_one_after_another", 330: "adds_3_circling_frost", 580: "adds_4_ring_broken_fire", 735: "adds_5_none_left_plain"}
const LENGTH: int = 760
const EVERY: int = 8
## The ring's adds fall from this tick, one every FALL_EVERY; then the jars'.
const FALL_AT: int = 350
const FALL_EVERY: int = 14
const JARS_FALL_AT: int = 600


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["Registry", "Flow", "PlayerInput", "Combat"]):
		return
	var registry: Node = root.get_node("Registry")
	var flow: Node = root.get_node("Flow")
	var data: EnemyBase = _boss()
	registry.call("add", &"bosses", data)
	root.get_node("PlayerInput").call("add_virtual_device", 0)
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
	wizard.set_place(MIDDLE + Vector2(0, 130))
	for at in JARS:
		_stand(flow, JAR, &"shot_jars", at)
	for at in CRATES:
		_stand(flow, CRATE, &"shot_crates", at)
	await settle(90)
	boss.health.take(boss.health.max_health * 0.6)
	var clip: bool = OS.get_cmdline_user_args().has("--clip")
	for at in LENGTH:
		if at >= FALL_AT and (at - FALL_AT) % FALL_EVERY == 0:
			_fell(flow, &"shot_crates", 1)
		if at == JARS_FALL_AT:
			_fell(flow, &"shot_jars", 2)
		await physics_frame
		if STILLS.has(at) or (clip and at % EVERY == 0):
			var image: Image = await grab()
			if STILLS.has(at):
				save(image, STILLS[at])
			if clip and at % EVERY == 0:
				save(image, "adds_frame_%03d" % (at / EVERY))


func _stand(flow: Node, prop: PropBase, role: StringName, off: Vector2) -> void:
	var data: PropBase = prop.duplicate() as PropBase
	data.role = role
	(flow.get("contents") as RoomContents).stand_prop(flow.get("world") as Node2D, data, MIDDLE + off)


## The next `many` adds of the entry that wakes `role` fall.
func _fell(flow: Node, role: StringName, many: int) -> void:
	for add: Node in (flow.get("adds") as RoomAdds).adds.duplicate():
		if many > 0 and (add as Actor).called_as.prop_roles.has(role):
			root.get_node("Combat").call("hit", -1, add, 100000.0)
			many -= 1


func _staff(cards: Array[StringName], cooldown: float) -> StaffCards:
	var staff: StaffBase = CASTER.staffs[0].staff.duplicate() as StaffBase
	staff.slots = cards.size()
	staff.cooldown = cooldown
	staff.wind_up = 0.4
	staff.max_mana = 1000.0
	staff.mana_regen = 1000.0
	return StaffCards.make(staff, cards)


func _boss() -> EnemyBase:
	var data: EnemyBase = CASTER.duplicate() as EnemyBase
	data.scene = BODY.scene
	data.id = &"shot_adds_boss"
	data.set(&"display_name", "Test boss")
	data.boss = true
	data.size = 1.6
	data.biomes = [LAIR] as Array[StringName]
	data.staffs = [_staff([&"", &"nova", &"slow", &"bolt"], 1.2)] as Array[StaffCards]
	var jars := EnemyAdds.new()
	jars.enemy = &"rime_crook"
	jars.count = 2
	jars.at = EnemyAdds.At.PROPS
	jars.prop_roles = [&"shot_jars"] as Array[StringName]
	jars.gap = 0.6
	jars.health = 60.0
	jars.staffs = [_staff([&"slow", &"bolt"], 2.0)] as Array[StaffCards]
	jars.lends = &"fire"
	jars.leaves_prop = true
	jars.leaves_state = &"shattered"
	var ring := EnemyAdds.new()
	ring.enemy = &"storm_fork"
	ring.count = 6
	ring.at = EnemyAdds.At.PROPS
	ring.prop_roles = [&"shot_crates"] as Array[StringName]
	ring.gap = 0.35
	ring.health = 30.0
	ring.staffs = [_staff([&"slow", &"bolt"], 3.0)] as Array[StaffCards]
	ring.lends = &"frost"
	ring.leaves_prop = true
	ring.leaves_state = &"broken"
	ring.circle_radius = 70.0
	ring.circle_speed = 40.0
	var phase := EnemyPhase.new()
	phase.health_below = 0.5
	phase.transition = 0.0
	phase.adds = [jars, ring] as Array[EnemyAdds]
	data.phases = [phase] as Array[EnemyPhase]
	return data
