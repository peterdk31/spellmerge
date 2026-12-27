extends "res://tests/support/suite.gd"
## The Lightning Rod's fight (docs/milestones/boss-lightning-rod.md, LR1): its data is sound and found by the
## registry; every staff casts, wastes no card, winds up long enough to read and has its cue; on the real
## autoloads, on its roof: it calls the storm by its clock, each strike that lands on it is a charge and costs
## it no health, at three it lets it all go; a rod that lies there takes the strike and it is dazed; and its
## last phase begins with two charges.
##
## This test is the boss's own: deleting its folder deletes it. Its body: test_vane_body.gd.
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const ROD: EnemyBase = preload("res://content/bosses/lightning_rod/lightning_rod.tres")
const TRIAL: StringName = &"roof_trial"
const DT: float = 1.0 / 60.0
## Its call's wind-up (seconds): the crow, seen and heard long before the strike.
const CROW: float = 2.0
## The staff it calls with.
const CALL: int = 2

var flow: FlowScript
var _in_run: bool = false
## What its own call has cost the Rod. (Its curling burst may come home to it: everything hurts everything.)
var _wounds: float = 0.0


func after_each() -> void:
	if not _in_run:
		return
	_in_run = false
	if EventBus.of(root).actor_hurt.is_connected(_on_hurt):
		EventBus.of(root).actor_hurt.disconnect(_on_hurt)
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	root.get_node("PlayerInput").call("leave", 0)
	await commands_applied()
	(root.get_node("Tick") as TickScript).begin_run()


func test_it_is_sound() -> void:
	var registry: Node = root.get_node("Registry")
	check_equal(ROD.problems(), PackedStringArray(), "its data")
	check(registry.call("get_resource", &"bosses", ROD.id) == ROD, "found in its folder")
	check(ROD.boss and ROD.biomes.is_empty(), "a boss, in no run yet: its trial run only")
	check_equal(StoryValidator.check_lore(ROD.resource_path, ROD.lore, true).size(), 0, "its line is within the story's rules")
	var entries: Array[StaffCards] = ROD.staffs.duplicate()
	for phase: EnemyPhase in ROD.phases:
		entries.append_array(phase.staffs)
	for entry: StaffCards in entries:
		var name: String = entry.staff.display_name
		check_equal(SpellValidator.check_staff(entry.staff).size(), 0, "%s: the staff is valid" % name)
		var view: Dictionary = root.get_node("Spells").call("staff_view", entry.cards, entry.staff)
		check(not bool(view.get("empty", true)), "%s casts" % name)
		check_equal(view.get("wasted"), {}, "%s wastes no card" % name)
		check(entry.staff.wind_up >= 0.45, "%s winds up long enough to read" % name)
		check(registry.call("get_resource", &"cues", entry.staff.wind_cue) is CueBase, "%s: its wind-up cue" % name)
	var call: StaffBase = ROD.staffs[2].staff
	check(call.wind_cue == &"rod_call" and call.wind_up >= CROW, "the crow comes %s s before the strike" % call.wind_up)
	check(registry.call("get_sound", &"rod_crow") != null, "and is heard")


func test_the_storm_charges_it_and_a_fallen_rod_dazes_it() -> void:
	var boss: Actor = await _on_the_roof()
	if boss == null:
		return
	_wounds = 0.0
	EventBus.of(root).actor_hurt.connect(_on_hurt)
	check(await _until(func() -> bool: return boss.sky_call.calling, 40.0), "it calls the storm")
	var ring: Vector3 = boss.spells.carrier_landing(boss.spells._job_casts.winding_tag(boss.id * SpellLimits.STAFFS + 2), boss.id)
	check(ring.z > 0.0 and Vector2(ring.x, ring.y).distance_to(boss.place()) < 1.0, "the ring lies round its foot, not up its shaft (%s, it stands at %s)" % [ring, boss.place()])
	for charge: int in [1, 2, 3] as Array[int]:
		check(await _until(func() -> bool:
			_stand_up()
			return boss.sky_call.charges == charge, 40.0), "the storm charges it: %d" % charge)
	check_equal(_wounds, 0.0, "and has cost it no health")
	check(await _until(func() -> bool: return boss.sky_call.charges == 0, 12.0), "at three it lets it all go")
	check(await _until(func() -> bool:
		_stand_up()
		return boss.sky_call.calling and not boss.sky_call.locked, 40.0), "it calls again")
	var rod: Actor = _rods()[0]
	rod.state_triggers.enter(&"fallen")
	check(await _until(func() -> bool: return rod.state_triggers.state_id() == &"burnt", 4.0), "the rod that lies there takes the strike")
	check((root.get_node("Combat").call("dazed_left", boss.id) as float) > 2.0, "and the Rod is dazed")
	check_equal(boss.sky_call.charges, 0, "with no charge")
	check_equal(_wounds, 0.0, "the strike itself has cost it nothing")


## Regression (review): the upper rods stood 129.6 px from where it calls, with a reach of 130, so one that fell
## was at times left out: it stops some px off that place, or `BESIDE` it where a pool lies there.
func test_every_rod_lies_within_its_call_where_it_may_stop() -> void:
	var boss: Actor = await _on_the_roof()
	if boss == null:
		return
	check(await _until(func() -> bool: return boss.sky_call.calling, 40.0), "it calls the storm")
	for rod in _rods():
		var far: float = rod.place().distance_to(boss.place()) + AIStation.THERE + AIStation.BESIDE
		check(far < boss.sky_call.reach, "a rod %.1f px off is within its reach of %.0f" % [far, boss.sky_call.reach])


func test_its_last_phase_begins_charged() -> void:
	var boss: Actor = await _on_the_roof()
	if boss == null:
		return
	boss.combat.daze(boss, 3.0, 2.0)
	boss.health.health = boss.health.max_health * 0.2
	check(await _until(func() -> bool: return boss.phases.current == 1, 4.0), "its last phase")
	check_equal(boss.combat.dazed_left(boss), 0.0, "throws off its daze")
	check(boss.sky_call.charges >= 2, "begins with two charges")


## Its ball lightning comes with its second phase, and in its last as three, joined by lightning.
func test_each_later_phase_has_its_ball() -> void:
	var boss: Actor = await _on_the_roof()
	if boss == null:
		return
	for at in ROD.phases.size():
		boss.phases.begin(at)
		check(await _until(func() -> bool: return _winds(boss, &"rod_ball"), 30.0), "phase %d: a ball" % at)
		check_equal(boss.phases.list[at].staffs.back().cards.has(&"fence"), at == 1, "phase %d: joined" % at)
		# Drawn as large as it hits, from its first moment to its last: it never grows (`OrbLooks`).
		check(not boss.phases.list[at].staffs.back().cards.has(&"growth"), "phase %d: it keeps its size" % at)
		var looks: OrbLooks = own(OrbLooks.new()) as OrbLooks
		var many: int = 3 if at == 1 else 1
		check(await _until(func() -> bool:
			looks.step(boss.projectiles.shot_view, 0.016, 1.0)
			return looks.shown() == many, 3.0), "phase %d: %d drawn as balls" % [at, many])
		if many > 1:
			await _until(func() -> bool: return false, 1.5)
			looks.step(boss.projectiles.shot_view, 0.016, 1.0)
			check(looks.shown() < 2 or boss.projectiles.shot_view.get_position_of(looks._slots[0]).distance_to(boss.projectiles.shot_view.get_position_of(looks._slots[1])) > looks._rows[12] * 2.0, "with room between them")


func _winds(boss: Actor, cue: StringName) -> bool:
	for at in boss.caster.staff_count:
		if boss.caster.is_winding(at) and boss.caster.staff_of(at).wind_cue == cue:
			return true
	return false


func test_its_fences_come_and_go_and_end_with_their_rod() -> void:
	var boss: Actor = await _on_the_roof()
	if boss == null:
		return
	var fences: RodFences = boss.rod_fences
	check(await _until(func() -> bool: return fences.from.size() == 1, 20.0), "a fence")
	var rod: Actor = boss.actors.node_of(fences.from[0]) as Actor
	var other: Actor = boss.actors.node_of(fences.to[0]) as Actor
	check(rod.caster.is_winding(0), "it is warned of first")
	check(await _until(func() -> bool: return not rod.caster.is_winding(0), 1.5), "then it is there")
	var beams: CarrierBeam = CarrierBeam.of(boss.spells)
	check_equal(beams.beam_count(), 1, "one beam")
	check(beams._bm_dir[beams._bm_on.find(1)].dot(rod.place().direction_to(other.place())) > 0.999, "that points at the other rod")
	var short: float = rod.place().distance_to(other.place()) - beams._bm_length[beams._bm_on.find(1)]
	check(short > 0.0 and short < 30.0, "that ends just before the other rod (%.1f)" % short)
	var other_state: StringName = other.state_triggers.state_id()
	check(await _until(func() -> bool: return fences.from.is_empty(), 2.5), "it goes by itself")
	await _until(func() -> bool: return beams.beam_count() == 0, 1.0)
	check_equal(beams.beam_count(), 0, "its beam with it")
	check_equal(other.state_triggers.state_id(), other_state, "a fence never shakes the rod it ends at")
	check(await _until(func() -> bool: return fences.from.size() == 1, 20.0), "another comes")
	rod = boss.actors.node_of(fences.to[0]) as Actor
	rod.state_triggers.enter(&"fallen")
	var caster: Actor = boss.actors.node_of(fences.from[0]) as Actor
	check(await _until(func() -> bool: return fences.from.is_empty(), 0.1), "a rod that falls ends it at once")
	check_equal(boss.spells._ray_most[caster.id], INF, "its rod's beams reach as far as any again")
	check(boss.projectiles.spared_by(caster.id) < 0, "and pass through nobody")


## Regression (review): a light hit on the rod that casts it broke a warned fence, which was still counted.
func test_a_light_hit_leaves_a_warned_fence_be_and_a_possessed_rod_has_none() -> void:
	var boss: Actor = await _on_the_roof()
	if boss == null:
		return
	var fences: RodFences = boss.rod_fences
	check(await _until(func() -> bool: return fences.from.size() == 1, 20.0), "a fence")
	var rod: Actor = boss.actors.node_of(fences.from[0]) as Actor
	rod.state_triggers.enter(&"loose")
	check(rod.caster.is_winding(0), "shaken, it still winds up")
	check(await _until(func() -> bool: return CarrierBeam.of(boss.spells).beam_count() == 1, 1.5), "and its fence comes")
	check(Possession.begin(flow.get_wizard(0) as Actor, rod, 3.0) != null, "a player takes the rod over")
	check(await _until(func() -> bool: return fences.from.is_empty(), 0.1), "it is theirs now: no fence")
	check_equal(CarrierBeam.of(boss.spells).beam_count(), 0, "nor a beam left burning")
	check(not rod.caster.is_holding(0), "and it holds nothing")


## Regression (review): one taken over while its fence was only warned of went on to hold the beam for good.
func test_a_rod_taken_over_as_it_warns_never_burns() -> void:
	var boss: Actor = await _on_the_roof()
	if boss == null:
		return
	var fences: RodFences = boss.rod_fences
	check(await _until(func() -> bool: return fences.from.size() == 1, 20.0), "a fence is warned of")
	var rod: Actor = boss.actors.node_of(fences.from[0]) as Actor
	check(Possession.begin(flow.get_wizard(0) as Actor, rod, 3.0) != null, "a player takes the rod over")
	check(await _until(func() -> bool: return not rod.caster.is_winding(0), 0.1), "it winds up no more")
	await _until(func() -> bool: return false, 1.5)
	check(not rod.caster.is_holding(0), "and holds no beam")


func test_no_fence_while_it_calls_and_all_end_as_it_is_dazed() -> void:
	var boss: Actor = await _on_the_roof()
	if boss == null:
		return
	var fences: RodFences = boss.rod_fences
	var muddled: Array[int] = [0]
	for call in 2:
		check(await _until(func() -> bool: return boss.sky_call.calling, 40.0), "it calls")
		await _until(func() -> bool:
			for id in fences.from:
				if (boss.actors.node_of(id) as Actor).caster.is_winding(0):
					muddled[0] += 1
			return not boss.sky_call.calling, 4.0)
	# The tick its call begins in the fences are stepped after it.
	check_equal(muddled[0], 0, "no fence is warned of while it calls")
	check(await _until(func() -> bool: return fences.from.size() == 1, 20.0), "and they come again after")
	boss.combat.daze(boss, 2.0)
	check(await _until(func() -> bool: return fences.from.is_empty(), 0.1), "they end with it")


## Regression (its first filmed fight): a hit's squash is a share of a body's height, so each took the head of a bird
## this tall 30 px down, out from under its eyes.
func test_a_hit_leaves_its_head_under_its_eyes() -> void:
	var boss: Actor = await _on_the_roof()
	if boss == null:
		return
	var hits: FeelHits = (root.get_node("Feel") as Node).get("_job_hits")
	var sprite: Sprite2D = boss.get_node("Sprite")
	hits._react(boss, Vector2.ZERO)
	hits._step_reactions(0.0)
	var down: float = (1.0 - sprite.scale.y) * float(sprite.get_meta(FeelHits.DRAWN_TALL))
	check(float(sprite.get_meta(FeelHits.DRAWN_TALL)) > 130.0, "it is measured (%s px)" % sprite.get_meta(FeelHits.DRAWN_TALL))
	check(down > 0.0 and down < 9.0, "its head goes %.1f px down" % down)


## Its state is all there is of a fence: taken in the middle of one's warning and restored, the fight goes on as it did.
func test_a_snapshot_in_the_middle_of_a_fence() -> void:
	var boss: Actor = await _on_the_roof()
	if boss == null:
		return
	check(await _until(func() -> bool: return _boss().rod_fences.from.size() == 1, 20.0), "a fence")
	var areas: Dictionary = root.get_node("Tick").call(&"state_areas")
	var taken := Snapshot.take(areas, root)
	check_equal(taken.problems, PackedStringArray(), "taken")
	await _until(func() -> bool: return false, 1.5)
	var went: Dictionary = SimHash.areas(areas, StateWalk.new())
	check_equal(taken.restore(areas, root), PackedStringArray(), "restored")
	check_equal(_boss().rod_fences.from.size(), 1, "its fence with it")
	await _until(func() -> bool: return false, 1.5)
	check_equal(SimHash.areas(areas, StateWalk.new()), went, "the same again")


## The Rod on its roof, a player who cannot die beside it; null when the trial run did not start.
func _on_the_roof() -> Actor:
	flow = root.get_node("Flow") as FlowScript
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	_in_run = true
	EventBus.of(root).hub_requested.emit(0)
	flow.step(DT)
	EventBus.of(root).apply_command(&"dev_run_requested", [0, TRIAL])
	await _until(func() -> bool: return flow.mode == FlowScript.MODE_RUN and flow.state == FlowScript.State.RUNNING and _boss() != null, 15.0)
	var boss: Actor = _boss()
	check(boss != null and _rods().size() == 4, "the roof, the Rod and its four small rods")
	if boss != null:
		(flow.get_wizard(0) as Actor).health.invincible = true
	return boss


func _on_hurt(actor: int, amount: float, _at: Vector2, tag: int, _kind: StringName) -> void:
	var boss: Actor = _boss()
	if boss != null and actor == boss.id and SpellTag.caster_of(tag) == boss.id and SpellTag.staff_of(tag) == CALL:
		_wounds += amount


## Every rod stands: nothing but the test lays one down.
func _stand_up() -> void:
	for rod in _rods():
		if rod.state_triggers.state_id() != &"standing":
			rod.state_triggers.enter(&"standing")


func _until(holds: Callable, seconds: float) -> bool:
	for i in ceili(seconds / DT):
		if holds.call():
			return true
		flow.step(DT)
		await physics_frame
	return bool(holds.call())


func _boss() -> Actor:
	for body: Node in flow.get(&"_enemies") as Array:
		if is_instance_valid(body) and body is Actor and (body as Actor).sky_call != null:
			return body as Actor
	return null


func _rods() -> Array[Actor]:
	var found: Array[Actor] = []
	for body: Node in flow.contents.bodies:
		if body is Actor and (body as Actor).prop != null and (body as Actor).prop.id == &"copper_rod":
			found.append(body as Actor)
	return found


## Its intro: its three lines, its portrait's eyes on its silhouette, and a cue that is a sound only (the world
## stands still under the overlay).
func test_its_intro() -> void:
	var intro: BossIntro = ROD.boss_intro
	check(intro != null, "it has an intro")
	if intro == null:
		return
	var registry: Node = root.get_node("Registry")
	check_equal(intro.problems(String(ROD.id), func(cue: StringName) -> bool: return registry.get_resource(&"cues", cue) != null), PackedStringArray(), "its intro")
	check_equal(intro.pages(), 3, "three lines")
	var reveal := registry.get_resource(&"cues", intro.reveal_cue) as CueBase
	check(reveal != null and reveal.parts.is_empty(), "its reveal is a sound only")
	var sheet: Image = intro.portrait.get_image()
	var size: int = BossIntro.FRAME * ArtDetail.of(intro.portrait)
	var lit: int = 0
	for y: int in size:
		for x: int in size:
			if sheet.get_pixel(BossIntro.EYES * size + x, y).a > 0.0:
				lit += 1
				if sheet.get_pixel(BossIntro.REST * size + x, y).a == 0.0:
					check(false, "an eye lit at (%d, %d) is off the silhouette" % [x, y])
	check(lit > 0, "its eyes light in the dark")


## Its room places it, so it stands on the game's first tick and its intro opens on that same tick: the HUD
## never takes it for a boss whose intro does not come (`BossIntroWait`), and it is told once.
func test_its_intro_opens_as_it_is_shown() -> void:
	var events := EventBus.of(root)
	var told: Array[Array] = []
	var shown := func(_actor: int, _name: String, _lore: String, _marks: PackedFloat32Array, _has_intro: bool) -> void: told.append([&"shown", Sim.found(flow).tick])
	var opened := func(_actor: int, _name: String, _lore: String, _intro: BossIntro, _page: int, _fresh: bool) -> void: told.append([&"opened", Sim.found(flow).tick])
	events.boss_shown.connect(shown)
	events.boss_intro_opened.connect(opened)
	SessionRules.machine().boss_intros = 1
	var boss: Actor = await _on_the_roof()
	await _until(func() -> bool: return flow.boss_intro.opened, 2.0)
	SessionRules.machine().boss_intros = 0
	events.boss_shown.disconnect(shown)
	events.boss_intro_opened.disconnect(opened)
	check(boss != null and flow.boss_intro.boss == boss, "its intro is open")
	check_equal(told.map(func(one: Array) -> StringName: return one[0]), [&"shown", &"opened"], "shown, then its intro, once each")
	if told.size() == 2:
		check_equal(told[0][1], told[1][1], "on one tick")


## Its sounds: a layer of its music for each phase, and every one it names has a file.
func test_its_sounds_are_made() -> void:
	check_equal(ROD.music.intensities(), ROD.phases.size() + 1, "a layer of music a phase")
	var ids: Array[StringName] = ROD.music.layers.duplicate()
	ids.append(ROD.death_sound)
	var registry: Node = root.get_node("Registry")
	for cue: StringName in [&"rod_ball", &"rod_burst", &"rod_call", &"rod_clap", &"rod_fence", &"rod_fork", SkyStrikes.STRUCK_CUE, ROD.boss_intro.dark_cue, ROD.boss_intro.reveal_cue]:
		ids.append((registry.get_resource(&"cues", cue) as CueBase).sound)
	for id: StringName in ids:
		check(id != &"" and registry.get_sound(id) != null, "%s is there" % id)
