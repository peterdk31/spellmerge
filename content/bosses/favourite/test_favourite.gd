extends "res://tests/support/suite.gd"
## The Favourite's fight (docs/milestones/boss-favourite.md): its data is sound and found by the registry; every
## staff casts, wastes no card, winds up long enough to read and has its cue; it hardly pauses, leaves itself open after
## its showpieces, and each phase fills the air more than the one before; on the real autoloads, in its room: it introduces
## itself, casts the spell of whoever stands nearest in its second phase with its cards pinned to its cloak, never one a foe may not copy, and in its last copies nothing,
## its curl undone.
##
## This test is the boss's own: deleting its folder deletes it.
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const KING: EnemyBase = preload("res://content/bosses/favourite/favourite.tres")
const TRIAL: StringName = &"king_trial"
const DT: float = 1.0 / 60.0
## The fights' seed: a run rolls its own, and which attack comes next is by it.
const RUN_SEED: int = 29122026
## The hand it copies with in its second phase.
const COPIES: int = 0
## Seconds each phase is watched for what it puts in the air: seven attacks or so.
const WATCHED: float = 20.0
## Seconds of its second phase in which every attack of its own comes round (the wizard casts nothing: no copy).
const COPYING: float = 40.0

var flow: FlowScript
var _in_run: bool = false
var _intros: int = 0


func after_each() -> void:
	if not _in_run:
		return
	_in_run = false
	SessionRules.machine().boss_intros = _intros
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	root.get_node("PlayerInput").call("leave", 0)
	await commands_applied()
	(root.get_node("Tick") as TickScript).begin_run()


func test_it_is_sound() -> void:
	var registry: Node = root.get_node("Registry")
	check_equal(KING.problems(), PackedStringArray(), "its data")
	check(registry.call("get_resource", &"bosses", KING.id) == KING, "found in its folder")
	check(KING.boss and KING.biomes.is_empty(), "a boss, in no run yet: its trial run only")
	check_equal(StoryValidator.check_lore(KING.resource_path, KING.lore, true).size(), 0, "its line is within the story's rules")
	for entry: StaffCards in _staffs():
		var name: String = entry.staff.display_name
		check_equal(SpellValidator.check_staff(entry.staff).size(), 0, "%s: the staff is valid" % name)
		check(entry.staff.wind_up >= 0.45, "%s winds up long enough to read" % name)
		check(registry.call("get_resource", &"cues", entry.staff.wind_cue) is CueBase, "%s: its wind-up cue" % name)
		check(entry.staff.cast_cue == &"" or registry.call("get_resource", &"cues", entry.staff.cast_cue) is CueBase, "%s: its cast's cue" % name)
		var view: Dictionary = root.get_node("Spells").call("staff_view", entry.cards, entry.staff)
		check(not bool(view.get("empty", true)), "%s casts" % name)
		check_equal(view.get("wasted"), {}, "%s wastes no card" % name)


## The owner, 2026-12-29: too much of a delay between attacks. It rests only after its showpieces.
func test_it_hardly_pauses_and_rests_only_after_its_showpieces() -> void:
	for profile: AIProfile in [KING.profile, KING.phases[0].profile, KING.phases[1].profile] as Array[AIProfile]:
		var rests: int = 0
		for plan: AttackPlan in profile.attack_plans:
			check(plan.pause <= 0.5, "%s: %.1f s between two attacks" % [profile.name, plan.pause])
			if plan.opening != null:
				rests += 1
				check(plan.opening.seconds >= 0.8 and plan.opening.takes > 1.0, "%s: an opening worth waiting for" % profile.name)
		check(rests >= 2 and rests < profile.attack_plans.size(), "%s: %d of its attacks leave it open" % [profile.name, rests])


func test_it_introduces_itself() -> void:
	var boss: Actor = await _in_the_room(1)
	check(boss != null and flow.boss_intro.opened, "a boss of a run's only room has its intro")


func test_it_copies_and_comes_undone() -> void:
	var boss: Actor = await _in_the_room(0)
	if boss == null:
		return
	check(not flow.boss_intro.opened, "no intro where the run has none")
	check(await _until(func() -> bool: return boss.seen.opens_by() == &"king_admire", 20.0), "it admires itself after an attack")
	check((root.get_node("Combat").call("open_left", boss.id) as float) > 0.0, "and is open meanwhile")
	boss.health.health = boss.health.max_health * KING.phases[0].health_below - 1.0
	check(await _until(func() -> bool: return boss.phases.current == 0, 8.0), "its second phase")
	check_equal(boss.caster.sigils_of(COPIES), [&"copycat"] as Array[StringName], "a phase's staff holds its sigil")
	var wizard: Actor = flow.get_wizard(0) as Actor
	for turn in 40:
		wizard.caster.cast(1)
		await _until(func() -> bool: return not boss.caster.shown_copy.is_empty(), 0.25)
		if not boss.caster.shown_copy.is_empty():
			break
	check(not boss.caster.shown_copy.is_empty(), "it holds the wizard's spell")
	for id: StringName in boss.caster.shown_copy:
		check(int(boss.spells.component_foes_copy(id)) == SpellComponent.FOES_COPY_YES, "%s may be copied" % id)
	var pinned := boss.find_child("Pinned", true, false) as PinnedCards
	check(await _until(func() -> bool: return pinned.shown() > 0, 1.0), "and its cards are pinned to its cloak")
	check(not pinned._icons.has(null), "each with its icon")
	boss.health.health = boss.health.max_health * KING.phases[1].health_below - 1.0
	check(await _until(func() -> bool: return boss.phases.current == 1, 8.0), "its last phase")
	check(boss.caster.shown_copy.is_empty(), "it copies nothing any more")
	var curl := boss.find_child("Curl", true, false) as CoilPart
	check(await _until(func() -> bool: return curl.undone_by() > 0.8, 3.0), "and its curl comes undone")


## The owner, 2026-12-27: "Harder towards the end".
func test_each_phase_fills_the_air_more_than_the_one_before() -> void:
	var boss: Actor = await _in_the_room(0)
	if boss == null:
		return
	boss.health.invincible = true
	var late := PackedStringArray()
	var hears: Callable = func(actor: int, staff: int) -> void:
		if actor == boss.id and not boss.spells.is_standing(boss.id, staff) and float(root.get_node("Combat").call("open_left", boss.id)) > 0.0:
			late.append("%s in phase %d" % [boss.caster.staff_of(staff).display_name, boss.phases.current + 2])
	boss.events.cast_left.connect(hears)
	var before: float = await _air_filled(boss)
	for at in KING.phases.size():
		boss.phases.begin(at)
		await _until(func() -> bool: return not boss.health.is_protected(), 8.0)
		var now: float = await _air_filled(boss)
		check(now > before * (1.2 if at == 0 else 1.3), "phase %d: %.1f shots in the air, %.1f in the one before" % [at + 2, now, before])
		before = now
	boss.events.cast_left.disconnect(hears)
	check_equal(late, PackedStringArray(), "and it throws nothing while it is open, but what it left standing in the room")


## Its phase has more staffs than it has hands: the one that copies stays on a hand all the same, or it forgets the
## spell it holds and neither casts it nor turns it down.
func test_the_staff_that_copies_stays_on_its_hand() -> void:
	var boss: Actor = await _in_the_room(0)
	if boss == null:
		return
	boss.health.invincible = true
	boss.phases.begin(0)
	await _until(func() -> bool: return not boss.health.is_protected(), 8.0)
	var lost: bool = await _until(func() -> bool: return not boss.caster.copies(COPIES), COPYING)
	check(not lost, "it holds the staff that copies through %.0f s of its second phase" % COPYING)


## The mean of the shots in the air over the next WATCHED seconds of the fight of `boss`.
func _air_filled(boss: Actor) -> float:
	var sum: int = 0
	for i in roundi(WATCHED / DT):
		await physics_frame
		sum += boss.projectiles.get_count_for(boss.id)
	return sum * DT / WATCHED


func _staffs() -> Array[StaffCards]:
	var all: Array[StaffCards] = KING.staffs.duplicate()
	for phase: EnemyPhase in KING.phases:
		all.append_array(phase.staffs)
	return all


func _in_the_room(intros: int) -> Actor:
	flow = root.get_node("Flow") as FlowScript
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	_in_run = true
	_intros = SessionRules.machine().boss_intros
	SessionRules.machine().boss_intros = intros
	EventBus.of(root).hub_requested.emit(0)
	flow.step(DT)
	EventBus.of(root).apply_command(&"dev_run_requested", [0, TRIAL])
	await _until(func() -> bool: return flow.mode == FlowScript.MODE_RUN and flow.state == FlowScript.State.RUNNING and _boss() != null, 15.0)
	(root.get_node("Tick") as TickScript).sim.run_seed = RUN_SEED
	var boss: Actor = _boss()
	await _until(func() -> bool: return boss == null or not boss.is_spawning(), 4.0)
	await physics_frame
	check(boss != null, "the room and the King")
	if boss != null:
		(flow.get_wizard(0) as Actor).health.invincible = true
	return boss


func _until(holds: Callable, seconds: float) -> bool:
	for i in ceili(seconds / DT):
		if holds.call():
			return true
		await physics_frame
	return bool(holds.call())


func _boss() -> Actor:
	for body: Node in flow.get(&"_enemies") as Array:
		if is_instance_valid(body) and body is Actor and (body as Actor).data == KING:
			return body as Actor
	return null
