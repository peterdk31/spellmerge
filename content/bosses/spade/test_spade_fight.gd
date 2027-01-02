extends "res://tests/support/suite.gd"
## The Spade's fight as the game plays it (docs/milestones/mini-bosses.md): in its own room, against wizards
## nothing hurts who stand still, on the real autoloads. It digs its graves where they can be walked round, as many
## as may be; goes down one and comes up out of another; a heap shot down fills its grave; with none left it is
## stuck; and as it falls every one is filled in.
##
## This test is the Spade's own: deleting its folder deletes it (decision 28).

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const FadeLookScript := preload("res://gameplay/feel/fade_look.gd")
const LAIR: StringName = &"test_spade_lair"
const STEP: float = 1.0 / 60.0
## The fights' seed: a run rolls its own, and which attack comes next is by it.
const RUN_SEED: int = 28122026
## The machine's chance as a fight begins, which deals its run's seed (`SimSeed.fresh`): every run of this file plays the
## same fights.
const CHANCE: int = 0x5bade
## The moments of its fight that are heard.
const CUES: Array[StringName] = [
	&"spade_dig", &"spade_filled", &"spade_shakes", &"spade_under", &"spade_up", &"spade_stuck", &"spade_smack",
	&"spade_heave", &"spade_flings", &"spade_heaves", &"clod_breaks", &"spade_wakes",
]

var flow: FlowScript
var tick: TickScript
var input: Node
var spade: EnemyBase
var kept: Array[StringName] = []
var depth: int = 0
var boss: Actor


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	SessionRules.machine().boss_intros = 0
	var registry: Node = root.get_node("Registry")
	spade = registry.call("get_resource", &"bosses", &"spade") as EnemyBase
	kept = spade.biomes
	spade.biomes = [LAIR] as Array[StringName]
	# A run of one room is at the first depth.
	depth = spade.min_depth
	spade.min_depth = 0
	flow.run_id_to_play = PinnedRun.pin(registry, registry.call("get_resource", &"rooms", &"grave_dug") as RoomBase, LAIR, RoomKind.FILL_MINI_BOSS)


func after_each() -> void:
	spade.biomes = kept
	spade.min_depth = depth
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	for seat in 4:
		input.call("leave", seat)
	await commands_applied()


## The fight begun with `count` wizards nothing hurts, each `off` the boss.
func _begin(count: int, off: Vector2 = Vector2(0.0, 150.0)) -> void:
	for seat in count:
		input.call("add_virtual_device", seat)
	seed(CHANCE)
	EventBus.of(root).play_requested.emit(0)
	tick.sim.run_seed = RUN_SEED
	boss = flow.entrances.bodies[0] as Actor
	for seat in count:
		var wizard := flow.get_wizard(seat) as Actor
		wizard.health.invincible = true
		wizard.set_place(boss.place() + off + Vector2(24.0 * seat, 0.0))
	check(_until(func() -> bool: return not boss.is_spawning(), 10.0) >= 0.0, "it comes in")


## Seconds until `there` holds, or -1 after `most`.
func _until(there: Callable, most: float) -> float:
	for i in roundi(most / STEP):
		if there.call():
			return i * STEP
		tick.run(STEP)
	return -1.0


## The hand the staff called `called` is on now, or -1: with more staffs than hands they change hands.
func _hand(called: String) -> int:
	for hand in boss.caster.staff_count:
		if boss.caster.staff_of(hand).display_name == called:
			return hand
	return -1


func _winds(called: String) -> bool:
	var hand: int = _hand(called)
	return hand >= 0 and boss.caster.is_winding(hand)


## The graves it dug that are in one of `states`.
func _graves(states: Array[StringName]) -> Array[Actor]:
	var found: Array[Actor] = []
	for id: int in boss.digs.ids:
		var grave := boss.actors.node_of(id) as Actor
		if grave != null and states.has(grave.state_triggers.state_id()):
			found.append(grave)
	return found


func _open() -> Array[Actor]:
	return _graves([&"open"] as Array[StringName])


func _shut(grave: Actor) -> void:
	EventBus.of(root).prop_state_requested.emit(grave.id, &"filling")


func test_its_data_is_sound() -> void:
	check_equal(spade.problems(), PackedStringArray(), "no problems")
	var grave: PropBase = root.get_node("Registry").call("get_resource", &"props", &"dug_grave") as PropBase
	for profile: AIProfile in spade.profiles():
		for plan: AttackPlan in profile.attack_plans:
			if plan.digs != null:
				check_equal(plan.digs.prop_problems(grave), PackedStringArray(), "its graves")


## Every sound of its fight and its music is its own: none is another boss's, and each is there to be played.
## From half its health the light of its graves seeps from its blade (its motes named a kind there is not, and a line of
## no length, so nothing ever did).
func test_the_light_of_its_graves_seeps_from_its_blade() -> void:
	var motes: MoteSource = spade.phases[0].look.motes
	check(root.get_node("Registry").call("get_resource", &"motes", motes.kind) != null, "'%s' is a mote" % motes.kind)
	check(motes.from == MoteSource.From.AREA and motes.size.x > 0.0, "from all along its blade")


func test_its_sounds_are_its_own() -> void:
	var registry: Node = root.get_node("Registry")
	var ids: Array[StringName] = [spade.death_sound]
	for cue_id in CUES:
		var cue := registry.call("get_resource", &"cues", cue_id) as CueBase
		check(cue != null, "there is a cue %s" % cue_id)
		if cue == null:
			continue
		if cue.sound != &"":
			ids.append(cue.sound)
		for part in cue.parts:
			if part.get("part", &"") == &"held":
				ids.append(part["sound"])
	check_equal(ids.size(), CUES.size() + 1, "each moment has one sound")
	for id in ids:
		var stream := registry.call("get_sound", id) as AudioStream
		check(stream != null and stream.resource_path.begins_with("res://content/bosses/spade/sounds/"), "%s is the Spade's own" % id)
	var staged := func(stage: Resource) -> StringName: return stage.get("cue")
	check_equal(spade.entrance.stages.map(staged), [&"spade_shakes", &"spade_up"], "its entrance shakes the ground and bursts out of it")
	check_equal(spade.burial.stages.map(staged), [&"spade_under", &"spade_filled"], "its burial takes it down and shuts the grave")
	for layer in spade.music.layers:
		check(str(layer).begins_with("boss_spade") and registry.call("get_sound", layer) != null, "the music %s is its own" % layer)


## Going under and coming up are heard, and coming up stuck is one sound: the clang, not the burst too.
func test_going_under_and_coming_up_are_heard() -> void:
	_begin(1)
	var shown: Array[StringName] = []
	var hear := func(_a: int, cue: StringName, _at: Vector2, _d: Vector2, _s: float, _t: Color, _l: int) -> void: shown.append(cue)
	flow.events.cue_shown.connect(hear)
	_until(func() -> bool: return boss.fade.is_gone(), 60.0)
	check(shown.has(spade.vanish_cue), "it is heard going under")
	_until(func() -> bool: return not boss.fade.is_gone(), 10.0)
	check_equal(shown.count(spade.appear_cue), 1, "and coming up, once")
	_until(func() -> bool: return boss.fade.is_gone(), 60.0)
	shown.clear()
	for grave in _open():
		_shut(grave)
	_until(func() -> bool: return boss.combat.dazed_left(boss.id) > 0.0, 2.0)
	flow.events.cue_shown.disconnect(hear)
	check_equal(shown.count(&"spade_stuck"), 1, "stuck, it clangs")
	check(not shown.has(spade.appear_cue), "and does not burst up as well")


func test_its_lore_is_one_short_line() -> void:
	check(spade.lore != "", "it has its line")
	check_equal(StoryValidator.check_lore(spade.resource_path, spade.lore, true).size(), 0, "within the story's rules")


func test_its_staffs_waste_no_card_and_warn() -> void:
	var registry: Node = root.get_node("Registry")
	var spells := own(SpellsScript.new()) as SpellsScript
	spells.registry = registry
	for entry: StaffCards in spade.staffs:
		var called: String = entry.staff.display_name
		check_equal(SpellValidator.check_staff(entry.staff).size(), 0, "%s is a sound staff" % called)
		var view: Dictionary = spells.staff_view(entry.cards, entry.staff)
		check(not bool(view.get("empty", true)), "%s casts" % called)
		check_equal(view.get("wasted"), {}, "%s wastes no card" % called)
	for profile: AIProfile in spade.profiles():
		for plan: AttackPlan in profile.attack_plans:
			if plan.burrows != null:
				for cue: StringName in [plan.burrows.warn_cue, plan.burrows.stuck_cue]:
					check(registry.call("get_resource", &"cues", cue) is CueBase, "the cue '%s'" % cue)


func test_the_earth_heaves_where_it_comes_up() -> void:
	_begin(1)
	var look := own(FadeLookScript.new()) as FadeLookScript
	root.add_child(look)
	var highest: float = 0.0
	var seen: int = 0
	for i in roundi(20.0 / STEP):
		tick.run(STEP)
		look.step(boss.actors, null, STEP)
		var earth: BrokenEarth = look.burrows.earth_of(boss)
		if boss.fade.is_gone() and boss.fade.stirs() > 0.0:
			check(earth != null, "there is earth where it comes up")
			if earth == null:
				return
			check(earth.broken >= highest - 0.001, "it only rises")
			highest = earth.broken
			seen += 1
		elif seen > 0:
			break
		else:
			check(earth == null, "and none before")
	check(seen >= roundi(0.85 / STEP), "all through its warning (%d steps)" % seen)
	check(highest > 0.7, "high as it breaks out (%.2f)" % highest)
	check_equal(look.drawn(), 0, "and it leaves no glimmers")


func test_it_opens_with_a_grave_and_comes_up_out_of_another() -> void:
	_begin(1)
	check(_until(func() -> bool: return _graves([&"digging"] as Array[StringName]).size() == 1, 5.0) >= 0.0, "it digs, as soon as its sods fly")
	check(_until(func() -> bool: return _open().size() == 2, 20.0) >= 0.0, "two graves stand open")
	check(_until(func() -> bool: return boss.fade.is_gone(), 20.0) >= 0.0, "it goes under")
	var from: Vector2 = boss.place()
	var by: int = boss.fade.went_by
	check(_until(func() -> bool: return boss.fade.door != Digs.ActorsScript.NONE, 3.0) >= 0.0, "a door is drawn")
	check(boss.fade.door != by, "another than it went down by")
	var warned: float = _until(func() -> bool: return not boss.fade.is_gone(), 3.0)
	check(warned >= 0.85, "it shakes there first: %.2f s" % warned)
	check(boss.place().distance_to(from) > 20.0, "it comes up elsewhere")
	check(_until(func() -> bool: return _winds("Up"), 2.0) >= 0.0, "and its ring winds up")


## The one it is after falls as it sinks into its grave: with nobody to aim at it keeps the way it had.
func test_it_goes_on_down_with_nobody_left_to_aim_at() -> void:
	_begin(1)
	check(_until(func() -> bool: return boss.fade.is_fading(), 40.0) >= 0.0, "it goes under")
	var brain: AIBrain = (boss.controller as AIController).brain
	check(brain.target != null, "after its wizard")
	var way: Vector2 = brain._locked_aim
	(flow.get_wizard(0) as Actor).set_down(true)
	tick.run(STEP)
	check(boss.fade.is_fading() and brain.target == null, "still on its way down, its wizard gone")
	check_equal(brain._locked_aim, way, "its aim stays as it was")
	check(_until(func() -> bool: return not boss.fade.is_fading(), 10.0) >= 0.0, "and it comes up again")
	check_equal(brain._locked_aim, way, "its aim the same all the while")


## Whoever keeps away from it is come to: of the graves it may come up by, the nearest to them.
func test_it_comes_up_by_whoever_is_far_away() -> void:
	_begin(1)
	boss.health.health = boss.health.max_health * 0.45
	var wizard := flow.get_wizard(0) as Actor
	var move: BurrowMove = null
	for plan: AttackPlan in spade.profile.attack_plans:
		if plan.burrows != null:
			move = plan.burrows
	check(_until(func() -> bool: return _open().size() >= 3 and not boss.fade.is_fading(), 40.0) >= 0.0, "three graves stand open")
	for grave in _open():
		# (Of the others: it never comes up where it went down.)
		var but: int = _open()[0].id if grave != _open()[0] else _open()[1].id
		wizard.set_place(grave.place() + Vector2(0.0, 30.0))
		check_equal(boss.digs.draw(move, but), grave.id, "it comes up by them")


## What it digs up flies: nobody has a dig to themselves.
func test_clods_fly_as_it_digs() -> void:
	_begin(1)
	check(_until(func() -> bool: return _winds("Spoil"), 6.0) >= 0.0, "it winds up its dig")
	check(_graves([&"digging"] as Array[StringName]).size() == 1, "at a grave of its own")
	# (Its rows fly straight across the lawn; what it digs up flies at them, down it.)
	var down: int = 0
	for i in 60:
		tick.run(STEP)
		for slot in boss.projectiles.shot_view.slot_high():
			down += int(boss.projectiles.is_alive(slot) and boss.projectiles.get_velocity_of(slot).y > 50.0)
	check(down > 0, "and flings it")


## Its rows fit its lawn: with no room for all their shots the last would share a lane, and hit as one for as many times
## the harm, with nothing to show it.
func test_no_two_of_its_shots_fly_as_one() -> void:
	_begin(1)
	var stacked: Dictionary[Vector2i, bool] = {}
	var seen: int = 0
	for i in 60 * 24:
		boss.health.health = boss.health.max_health * (0.9 if i < 60 * 12 else 0.4)
		tick.run(STEP)
		if i % 12 != 0:
			continue
		var here: Dictionary[Vector2i, Vector2] = {}
		for slot in boss.projectiles.shot_view.slot_high():
			if not boss.projectiles.is_alive(slot):
				continue
			seen += 1
			var at := Vector2i((boss.projectiles.get_position_of(slot) * 4.0).round())
			if here.has(at) and here[at].distance_to(boss.projectiles.get_velocity_of(slot)) < 1.0:
				stacked[at / 4] = true
			here[at] = boss.projectiles.get_velocity_of(slot)
	check(seen > 500, "it fills the lawn: %d" % seen)
	check(stacked.is_empty(), "shots on top of each other at %s" % [stacked.keys().slice(0, 6)])


func test_never_more_graves_than_may_be() -> void:
	_begin(2)
	var most: int = 0
	for i in 60 * 25:
		tick.run(STEP)
		most = maxi(most, _graves([&"digging", &"open"] as Array[StringName]).size())
	check_equal(most, 3, "three in its first half with two players")
	boss.health.health = boss.health.max_health * 0.45
	most = 0
	for i in 60 * 40:
		tick.run(STEP)
		boss.health.health = maxf(boss.health.health, boss.health.max_health * 0.3)
		most = maxi(most, _graves([&"digging", &"open"] as Array[StringName]).size())
	check_equal(most, 4, "four in its second half with two players")


func test_a_door_shut_under_it_is_changed_for_another_warned_of_as_long() -> void:
	_begin(1)
	_until(func() -> bool: return boss.fade.is_gone() and boss.fade.door != Digs.ActorsScript.NONE, 60.0)
	var first: int = boss.fade.door
	_shut(boss.actors.node_of(first) as Actor)
	tick.run(STEP)
	tick.run(STEP)
	check(boss.fade.door != first, "it takes another door")
	var warned: float = _until(func() -> bool: return not boss.fade.is_gone(), 3.0)
	check(warned >= 0.85, "warned of as long: %.2f s" % warned)


func test_with_every_grave_shut_it_is_stuck() -> void:
	_begin(1)
	_until(func() -> bool: return boss.fade.is_gone(), 60.0)
	for grave in _open():
		_shut(grave)
	check(_until(func() -> bool: return boss.combat.dazed_left(boss.id) > 0.0, 2.0) >= 0.0, "it lies dazed")
	check(not boss.fade.is_gone(), "and is out of the ground")


func test_a_heap_is_cover_that_can_be_shot_down() -> void:
	_begin(1)
	_until(func() -> bool: return not _open().is_empty(), 20.0)
	var grave: Actor = _open()[0]
	var wizard := flow.get_wizard(0) as Actor
	wizard.caster.set_staff(0, [&"bolt"] as Array[StringName])
	var heap: Vector2 = grave.place() + Vector2(42.0, 0.0)
	wizard.set_place(heap + Vector2(70.0, 0.0))
	var before: float = grave.health.health
	input.call("send_virtual", 0, &"staff_1", 1.0)
	var fell: float = -1.0
	for i in 60 * 12:
		input.call("send_virtual_aim", 0, (heap + Vector2(0.0, -8.0) - wizard.aim_pivot()).normalized())
		wizard.set_place(heap + Vector2(70.0, 0.0))
		await physics_frame
		if grave.state_triggers.state_id() == &"filling":
			fell = i * STEP
			break
	input.call("send_virtual", 0, &"staff_1", 0.0)
	check(fell > 0.0, "the heap falls to bolts (%.1f of %.1f health left)" % [grave.health.health, before])
	print("heap fell after %.2f s" % fell)


func test_it_shuts_nothing_and_nobody_in() -> void:
	_begin(4)
	boss.health.health = boss.health.max_health * 0.45
	var grid: RoomGrid = boss.projectiles.grid()
	var seen: int = 0
	for i in 60 * 40:
		tick.run(STEP)
		boss.health.health = maxf(boss.health.health, boss.health.max_health * 0.3)
		var graves: Array[Actor] = _open()
		if graves.size() <= seen:
			continue
		seen = graves.size()
		for grave in graves:
			var ground: Rect2 = grave.prop.ground_rect()
			var middle: Vector2 = grave.place() + ground.get_center()
			for step in 32:
				# All round the heap a way as wide as a wizard (the grid's cells are 8 px).
				var way: Vector2 = Vector2.from_angle(TAU * step / 32.0)
				var at: Vector2 = middle + way * minf((ground.size.x * 0.5 + 18.0) / maxf(absf(way.x), 0.001), (ground.size.y * 0.5 + 18.0) / maxf(absf(way.y), 0.001))
				check(not grid.circle_blocked(at, 9.0, true), "grave at %s: %s is free" % [grave.place(), at])
	check(seen >= 4, "%d graves looked at" % seen)


func test_as_it_falls_every_grave_is_filled_in() -> void:
	_begin(1)
	_until(func() -> bool: return _open().size() == 2, 30.0)
	var graves: Array[Actor] = _open()
	boss.combat.hit(-1, boss, 10000.0)
	for i in 6:
		tick.run(STEP)
	for grave in graves:
		check_equal(grave.state_triggers.state_id(), &"filling", "filled in")
		check(not grave.state_triggers.current().blocks, "and in nobody's way")
	for grave in graves:
		check(grave.health.spared_by != boss.id, "and no longer spared its shots")


func test_another_diggers_grave_is_kept_clear_of() -> void:
	_begin(1)
	_until(func() -> bool: return not _open().is_empty(), 20.0)
	var first: Actor = _open()[0]
	var dig: PropDig = null
	for plan in spade.profile_or_fallback().attack_plans:
		if plan.digs != null:
			dig = plan.digs
	# As if somebody else had dug it.
	boss.digs.ids.clear()
	boss.digs.keys.clear()
	boss.digs.fills.clear()
	# Where its heap would lie on the other's mouth.
	EventBus.of(root).prop_dig_requested.emit(boss.id, dig, first.place() - first.prop.ground_rect().get_center())
	check_equal(boss.digs.ids.size(), 1, "it digs one of its own")
	if boss.digs.ids.is_empty():
		return
	var second := boss.actors.node_of(boss.digs.ids[0]) as Actor
	var claim: Rect2 = Diggings.claim(first.prop, dig)
	check(not Rect2(first.place() + claim.position, claim.size).grow(dig.ring).intersects(Rect2(second.place() + claim.position, claim.size)), "a way between them and the other's (%s and %s)" % [first.place(), second.place()])


func test_killed_half_in_the_ground_it_goes_on_down() -> void:
	var pose := BodyPose.new()
	pose.under = 0.6
	var last: float = 1.0 - pose.under
	for i in roundi(spade.burial.seconds / STEP):
		pose.settle(spade.burial, i * STEP, 0.0, STEP)
		check(pose.came(&"rise") <= last + 0.001, "it never stands up again, %.2f s in" % (i * STEP))
		last = pose.came(&"rise")
	check(last < 0.05, "and is all gone at the end (%.2f)" % last)


## Its smack answers standing close: wound up, it comes down on the spot before it, once.
func test_standing_close_it_smacks() -> void:
	_begin(1, Vector2(70.0, 30.0))
	var struck: Array[Vector2] = []
	var hear := func(_actor: int, card: StringName, at: Vector2, _dir: Vector2, _size: float, _tint: Color, _look: Variant) -> void:
		if card == &"hammer":
			struck.append(at)
	EventBus.of(root).carrier_shown.connect(hear)
	check(_until(func() -> bool: return _winds("Smack"), 25.0) >= 0.0, "it winds up its smack")
	for i in 90:
		tick.run(STEP)
	check(struck.size() == 1, "it strikes once, not %d times" % struck.size())
	EventBus.of(root).carrier_shown.disconnect(hear)


## What its smack along +x takes from a wizard it aimed at `off` px ahead, who has stepped `aside` since.
func _smacked(off: float, aside: float = 0.0) -> float:
	_begin(1, Vector2(0.0, 200.0))
	var wizard := flow.get_wizard(0) as Actor
	wizard.health.invincible = false
	var from: Vector2 = boss.place()
	wizard.set_place(from + Vector2(off, 0.0))
	# (Nothing it would do of its own takes the hand away.)
	boss.drive(null)
	tick.run(STEP)
	boss.aim = Vector2.RIGHT
	check(boss.spells.cast_staff(boss.id, 3, from, Vector2.RIGHT, 1000.0) >= 0.0, "it winds up")
	for i in 100:
		boss.set_place(from)
		wizard.set_place(from + Vector2(off, 0.0 if i < 2 else aside))
		tick.run(STEP)
	return wizard.health.max_health - wizard.health.health


## The whole of it strikes, shaft and blade: wherever on its lane someone stands (review finding: its blade alone did,
## and who stood right by it was missed). Off the lane they are safe.
func test_its_smack_hits_who_stands_right_by_it() -> void:
	check(_smacked(30.0) > 0.0, "the shaft strikes at 30 px")


func test_its_smack_hits_half_way_out() -> void:
	check(_smacked(55.0) > 0.0, "the shaft strikes at 55 px")


func test_its_smack_hits_under_the_blade() -> void:
	check(_smacked(80.0) > 0.0, "the blade strikes at 80 px")


## What its own smack takes from a wizard who stands `off` it until it winds up, and then steps off the lane it warns
## of. Its aim is held from that moment on.
func _stepped_aside(off: Vector2) -> float:
	_begin(1, off)
	var wizard := flow.get_wizard(0) as Actor
	var stands: Callable = func() -> bool:
		if _winds("Smack"):
			return true
		wizard.set_place(boss.place() + off)
		return false
	check(_until(stands, 25.0) >= 0.0, "it winds up its smack")
	var took: Array[float] = [0.0]
	# (Its smack alone: what flies across the room meanwhile is another attack's.)
	var hear := func(caster: int, target: Node, amount: float, _at: Vector2, _kind: StringName, shot: int, _card: StringName) -> void:
		if caster == boss.id and target == wizard and shot < 0:
			took[0] += amount
	boss.events.hit_landed.connect(hear)
	wizard.health.invincible = false
	# Off the lane, which is not always the way from its feet to theirs: it aims from its blade.
	var lane: Vector2 = boss.aim
	var to: Vector2 = wizard.place() + lane.orthogonal() * 45.0
	for i in 100:
		if i > 20:
			wizard.set_place(to)
		if _winds("Smack"):
			check(boss.aim.is_equal_approx(lane), "its lane stays where it was warned of")
		tick.run(STEP)
	boss.events.hit_landed.disconnect(hear)
	return took[0]


func test_its_smack_misses_who_steps_off_its_lane() -> void:
	check_equal(_stepped_aside(Vector2(50.0, 20.0)), 0.0, "a step aside is enough")


## It came up right where they stand: its lane may point any way, and a step off it is still enough.
func test_its_smack_misses_who_steps_off_it_from_under_it() -> void:
	check_equal(_stepped_aside(Vector2(1.0, 0.0)), 0.0, "a step aside is enough")


## Its throws take nothing from its own heap; its smack does, and the grave is shut with it.
func test_only_its_smack_breaks_its_own_heap() -> void:
	_begin(1, Vector2(0.0, 200.0))
	check(_until(func() -> bool: return not _open().is_empty(), 20.0) >= 0.0, "a grave stands open")
	var heap: Actor = _open()[0]
	var at: Vector2 = heap.place() + heap.hurtbox.offset
	var whole: float = heap.health.health
	var wizard := flow.get_wizard(0) as Actor
	# (Nobody drives it, and its first four staffs are in its hands.)
	boss.drive(null)
	for hand in 4:
		boss.inventory.take_up(spade.staffs[hand], hand)
	for staff: int in [0, 3]:
		# It aims at the wizard, who hides behind the heap; the blade lands 76 px ahead of it (its staff's
		# `cast_cue_ahead`).
		boss.set_place(at + Vector2(-76.0, 0.0))
		wizard.set_place(at + Vector2(40.0, 0.0))
		tick.run(STEP)
		# (Its last one may still cool down.)
		var cast := func() -> bool: return boss.spells.cast_staff(boss.id, staff, boss.place(), Vector2.RIGHT, 1000.0) >= 0.0
		check(_until(cast, 6.0) >= 0.0, "it casts staff %d" % staff)
		for i in 90:
			boss.set_place(at + Vector2(-76.0, 0.0))
			boss.aim = Vector2.RIGHT
			wizard.set_place(at + Vector2(40.0, 0.0))
			tick.run(STEP)
		var left: float = heap.health.health if is_instance_valid(heap) and heap.health != null else 0.0
		if staff == 0:
			check_equal(left, whole, "a throw takes nothing from it")
		else:
			check(left < whole, "a smack does (%.0f of %.0f left)" % [left, whole])


# --- What its graves give back ------------------------------------------------------------------

func _gives(called: String) -> Vector2:
	var hand: int = _hand(called)
	return boss.spells.cast_origin_of(boss.id, hand) if hand >= 0 and boss.caster.is_winding(hand) else Vector2.INF


## Its open graves throw in turn, in the order they were dug, each from its own middle; and one that is filled in throws
## no more.
func test_its_graves_give_back_in_the_order_they_were_dug() -> void:
	_begin(1, Vector2(-190.0, 60.0))
	check(_until(func() -> bool: return _open().size() >= 2, 60.0) >= 0.0, "two are open")
	var graves: Array[Actor] = _open()
	var from := PackedVector2Array()
	_until(func() -> bool:
		if _open().size() != 2 or _open()[0] != graves[0] or _open()[1] != graves[1]:
			return true
		var at: Vector2 = _gives("Given back")
		if at.is_finite() and (from.is_empty() or from[-1] != at):
			from.append(at)
		return from.size() >= 3, 12.0)
	check(from.size() >= 2, "it throws from more than one: %s" % from)
	var first: int = 0 if from[0].distance_to(graves[0].place()) < 1.0 else 1
	for n in from.size():
		check(from[n].distance_to(graves[(first + n) % 2].place()) < 1.0, "from each grave's middle in its turn: %s" % from)
	for grave: Actor in _open():
		_shut(grave)
	tick.run(STEP)
	tick.run(STEP)
	for i in 60:
		if not _open().is_empty():
			break
		check(not _gives("Given back").is_finite() and not _gives("Grave lights").is_finite(), "with every grave shut nothing comes")
		tick.run(STEP)


## With the only grave shut as the attack that plants them begins, they cast nothing at all: not from the Spade itself
## (review finding).
func test_with_its_grave_gone_it_does_not_cast_from_itself() -> void:
	_begin(1, Vector2(-190.0, 60.0))
	check(_until(func() -> bool: return _gives("Given back").is_finite(), 20.0) >= 0.0, "it throws")
	var brain: AIBrain = (boss.controller as AIController).brain
	check(AIAttackPlans.current(brain).plants != null, "as its attack is under way")
	for grave: Actor in _open():
		_shut(grave)
	tick.run(STEP)
	tick.run(STEP)
	for i in 60:
		tick.run(STEP)
		check(not _gives("Given back").is_finite() and not _gives("Grave lights").is_finite(), "nothing winds up")
