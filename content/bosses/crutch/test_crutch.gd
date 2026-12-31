extends "res://tests/support/suite.gd"
## The Crutch and the Cane (docs/milestones/boss-duo.md): the Crutch, heavy and up close, and the Cane, quick
## and from range, who fight as one; when one falls the other takes it up and joins their spells. Their data
## is sound and found by the registry; every staff casts, wastes no card, winds up long enough to read, has its
## gesture and never hurts its own caster in the open; they press in turn, leave nobody out of reach and make two
## attacks together; on the real autoloads each of the two, left alone, comes to its last form, holds
## its last staffs and wears what it took, brought to it from where the other fell; as it falls too, they go
## down together, and only then is the boss downed.
##
## This test is the two's own: deleting its folder deletes it.
const SpellsScript := preload("res://core/spells/spells.gd")
const TickScript := preload("res://core/sim/tick.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const Spawning := preload("res://tests/support/spawning.gd")
const StepAway := preload("res://tests/support/step_away.gd")
const CardWorld := preload("res://tests/support/card_rules_world.gd")
const CRUTCH: EnemyBase = preload("res://content/bosses/crutch/crutch.tres")
const CANE: EnemyBase = preload("res://content/bosses/crutch/cane/cane.tres")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const COPY_ID: StringName = &"test_crutch_copy"
const CRUTCH_OPENS: StringName = &"crutch_stamp"
const LAIR: StringName = &"test_crutch_lair"


func _both() -> Array[EnemyBase]:
	return [CRUTCH, CANE] as Array[EnemyBase]


func _all_staffs() -> Array[StaffCards]:
	var entries: Array[StaffCards] = []
	for data: EnemyBase in _both():
		entries.append_array(data.staffs)
		for phase: EnemyPhase in data.phases:
			entries.append_array(phase.staffs)
	return entries


func test_it_is_sound() -> void:
	var registry: Node = root.get_node("Registry")
	for data: EnemyBase in _both():
		check_equal(data.problems(), PackedStringArray(), "%s's data" % data.id)
		check(registry.call("get_resource", &"bosses", data.id) == data, "%s is found in its folder" % data.id)
		check(data.biomes.is_empty(), "%s stands in no run yet: from the developer menu only" % data.id)
		check(registry.call("get_sound", data.death_sound) != null, "%s: its death sound is made" % data.id)
		check(data.lore != "", "%s has its line of lore" % data.id)
		check_equal(StoryValidator.check_lore(data.resource_path, data.lore, data.boss).size(), 0, "%s: within the story's rules" % data.id)
	check(CRUTCH.boss and CRUTCH.partners == ([CANE.id] as Array[StringName]), "the Crutch leads, the Cane is its partner")
	check(not CANE.boss and CANE.partners.is_empty() and CANE.shows_bar, "the partner is no boss of its own, and shows a bar")
	var intro: BossIntro = CRUTCH.boss_intro
	check(intro != null and intro.title_or(CRUTCH.shown_name()) == "Crutch and Cane", "one intro, for the two of them")
	check(CANE.boss_intro == null, "and none of the Cane's own")
	check_equal(CANE.coins, 0, "the fight's coins are the Crutch's, paid as the last falls")


func test_every_staff_casts_is_telegraphed_and_wastes_no_card() -> void:
	var spells: SpellsScript = own(SpellsScript.new()) as SpellsScript
	var registry: Node = root.get_node("Registry")
	spells.registry = registry
	for entry: StaffCards in _all_staffs():
		var name: String = entry.staff.display_name
		check_equal(SpellValidator.check_staff(entry.staff).size(), 0, "%s: the staff is valid" % name)
		var view: Dictionary = spells.staff_view(entry.cards, entry.staff)
		check(not bool(view.get("empty", true)), "%s casts" % name)
		check_equal(view.get("wasted"), {}, "%s wastes no card" % name)
		if entry.uses.has(&"evade"):
			continue
		check(entry.staff.wind_up >= 0.45, "%s winds up long enough to read (%s s)" % [name, entry.staff.wind_up])
		check(registry.call("get_resource", &"cues", entry.staff.wind_cue) is CueBase, "%s: its wind-up cue" % name)
		if entry.staff.cast_cue != &"":
			check(registry.call("get_resource", &"cues", entry.staff.cast_cue) is CueBase, "%s: its cast cue" % name)


## As the Bound Three's (the owner, 2026-12-12: "has an attack that hits itself").
func test_no_spell_hurts_its_caster() -> void:
	var shelf := own(CardWorld.Shelf.new()) as CardWorld.Shelf
	shelf.base = root.get_node("Registry")
	for entry: StaffCards in _all_staffs():
		if entry.uses.has(&"evade"):
			continue
		var reached: bool = false
		for distance: float in [24.0, 60.0, 120.0, 200.0] as Array[float]:
			var staff: StaffBase = entry.staff.duplicate() as StaffBase
			staff.first_wait = 0.0
			var world := CardWorld.new(root, shelf, staff)
			world.add_wizard([&"bolt"] as Array[StringName])
			world.add_enemy(&"caster", Vector2(distance, 0.0), CardWorld.HEALTH, entry.cards, Vector2.LEFT)
			world.run(6.0, 4.0)
			var hurts: PackedStringArray = PackedStringArray()
			for line: String in world.trace:
				if line.contains(" hurt caster ") or line.contains("-> caster "):
					hurts.append(line)
				reached = reached or line.contains(" hurt wizard ")
			check_equal(hurts, PackedStringArray(), "%s, a foe %d px away: it never hurts its caster" % [entry.staff.display_name, int(distance)])
			world.free_all()
		check(reached, "%s reaches its foe at one of the distances" % entry.staff.display_name)


func test_each_wind_up_is_told_by_how_the_body_moves() -> void:
	for data: EnemyBase in _both():
		var body: Node = own(data.scene.instantiate())
		var look := body.get_node(^"CreatureLook") as CreatureLook
		check(look.manner != null, "%s moves as the living staffs do" % data.id)
		var cues: Array = look.gestures.map(func(one: BodyGesture) -> StringName: return one.cue)
		for entry: StaffCards in data.staffs + data.phases[0].staffs:
			check(entry.uses.has(&"evade") or cues.has(entry.staff.wind_cue), "%s: a gesture for %s" % [data.id, entry.staff.display_name])
		check_equal(data.death_cue, &"crutch_rests", "whichever falls last lies down in the same dust")
		var parts: Array[BodyPart] = []
		BodyPart.parts_of(body.get_node(^"Sprite"), parts)
		var moving: Array[BodyPart] = parts.filter(func(part: BodyPart) -> bool: return part.texture != null or part is RibbonPart)
		check(parts.size() <= 12, "%s: and few that come later (%d)" % [data.id, parts.size()])
		check(moving.size() <= 6, "%s: few moving parts (%d)" % [data.id, moving.size()])
		for part in parts:
			# Hung from a part that topples, by nothing that stays.
			var up := part
			while up != null and up.topples < 0.0 and up.goes_along:
				up = up.get_parent() as BodyPart
			check(up != null and up.topples >= 0.0, "%s: %s falls with the rest of it" % [data.id, part.name])


## What they do beside their casts is there to be shown: each cue is the registry's, with its sound, and holds
## nobody still (a look shows it, not the game); the parts its last form brings are its own.
func test_what_they_do_of_their_own_accord_is_whole() -> void:
	var registry: Node = root.get_node("Registry")
	for data: EnemyBase in _both():
		var body: Node = own(data.scene.instantiate())
		var look := body.get_node(^"CreatureLook") as CreatureLook
		check(look.acts.opening != null and look.acts.beside_hit != null and look.acts.passing != null and look.acts.idle.size() >= 3, "%s: it opens, minds the other and idles" % data.id)
		check(look.acts.opening.seconds + look.acts.opening.follows < data.profile.attack_first, "%s: it opens before its first attack" % data.id)
		check(look.hurt_from != null, "%s: a hit has a part to fly from" % data.id)
		var cues: Array[StringName] = [look.hurt_cue]
		for one: BodyGesture in look.gestures + look.acts.idle + ([look.acts.opening, look.acts.beside_hit, look.acts.passing] as Array[BodyGesture]):
			cues.append(one.strike_cue)
		for id: StringName in cues:
			var cue := registry.call("get_resource", &"cues", id) as CueBase if id != &"" else null
			check(id == &"" or cue != null, "%s: the cue '%s' is there" % [data.id, id])
			check(cue == null or (cue.hold == 0.0 and cue.hold_target == 0.0 and cue.stop_game == 0.0), "'%s' holds nobody" % id)
			check(cue == null or cue.sound == &"" or registry.call("get_sound", cue.sound) != null, "'%s' sounds" % id)
		for part: StringName in data.phases[0].look.parts:
			check(body.get_node_or_null("Sprite/%s/%s" % ["Frame" if data == CRUTCH else "Shaft", part]) is PhasedPart, "%s: %s is a part of it" % [data.id, part])


## What a blow no staff holds is swung by (a merged spell's): the whole body, without the one it carries.
func test_its_copy_is_all_of_it() -> void:
	for data: EnemyBase in _both():
		var body: Node = own(data.scene.instantiate())
		var sprite := body.get_node(^"Sprite") as Sprite2D
		var taken := sprite.find_child("Taken") as BodyPart
		taken.take_rest()
		taken.wear(data.phases[0].look.parts[&"Taken"] as Texture2D)
		var picture: Image = PartsPicture.of(sprite).get_image()
		var used: Rect2i = picture.get_used_rect()
		check(Rect2i(Vector2i.ZERO, picture.get_size()).grow(-1).encloses(used), "%s: nothing of it is cut off (%s of %s)" % [data.id, used, picture.get_size()])
		check(used.size.x < used.size.y, "%s: nor lies its partner across it (%s)" % [data.id, used.size])


func _shown(data: EnemyBase, plan: AttackPlan, staffs: Array[StaffCards]) -> String:
	return "%s: %s" % [data.id, staffs[plan.staffs[0]].staff.display_name]


## They press in turn, each big attack with its opening, and one of them always has something for whoever stays far off.
func test_they_press_in_turn_and_leave_nobody_out_of_reach() -> void:
	for data: EnemyBase in _both():
		var big: int = 0
		var far: int = 0
		for plan: AttackPlan in data.profile.attack_plans:
			big += int(plan.takes_turn)
			far += int(not plan.called and plan.within == 0.0)
			check(not plan.takes_turn or plan.pause >= 0.35, "%s: an opening of %s s" % [_shown(data, plan, data.staffs), plan.pause])
		check(big >= (3 if data == CRUTCH else 1), "%s: %d big ones" % [data.id, big])
		check(data == CRUTCH or far >= 2, "%s: %d for whoever keeps away" % [data.id, far])
		check(data.profile.parts_targets, "%s goes for another player than its partner" % data.id)
	var covers: Array[AttackPlan] = CANE.profile.attack_plans.filter(func(plan: AttackPlan) -> bool: return plan.covers)
	check_equal(covers.size(), 1, "the Cane covers the Crutch")
	var fits: int = CRUTCH.profile.attack_plans.filter(func(plan: AttackPlan) -> bool: return plan.takes_turn and covers[0].seconds + 0.05 < plan.pause * CRUTCH.profile.attack_pause_least).size()
	check(fits >= 2, "within the opening of %d of its big ones, badly hurt as well" % fits)


## Alone it lets nobody breathe for long, wherever they stand.
func test_the_one_left_alone_presses_harder() -> void:
	for data: EnemyBase in _both():
		var before: float = 0.0
		var after: float = 0.0
		var far: int = 0
		for plan: AttackPlan in data.profile.attack_plans:
			before += plan.pause / float(data.profile.attack_plans.size())
		var last: EnemyPhase = data.phases[0]
		for plan: AttackPlan in last.profile.attack_plans:
			after += plan.pause / float(last.profile.attack_plans.size())
			far += int(plan.within == 0.0)
		check(after <= before * 0.65, "%s: a pause of %.2f s, of %.2f s" % [data.id, after, before])
		check(far >= 1, "%s: something for whoever keeps away" % data.id)


## Each attack they make together names the other's part, and each part is one its partner calls.
func test_what_they_do_together_is_made_by_both() -> void:
	for data: EnemyBase in _both():
		var other: EnemyBase = CANE if data == CRUTCH else CRUTCH
		var called: int = 0
		for plan: AttackPlan in data.profile.attack_plans:
			if plan.calls < 0:
				continue
			called += 1
			check(plan.calls < other.profile.attack_plans.size() and other.profile.attack_plans[plan.calls].called, "%s: %s has a part to it" % [_shown(data, plan, data.staffs), other.id])
		check_equal(called, 1, "%s calls the other to one of them" % data.id)
		check_equal(other.profile.attack_plans.filter(func(plan: AttackPlan) -> bool: return plan.called).size(), 1, "which is the %s's one part" % other.id)
		check(not data.phases[0].profile.attack_plans.any(func(plan: AttackPlan) -> bool: return plan.called or plan.calls >= 0), "%s: and alone it calls nobody" % data.id)


## Nothing limits what a shot turned back takes (the owner, 2026-12-29), so neither turns any: it would down the other.
func test_neither_turns_shots_back() -> void:
	for entry in _all_staffs():
		check(not entry.cards.has(&"deflect"), "%s turns none" % entry.staff.display_name)


## Nothing limits what one cast takes (the owner, 2026-12-29: "Attacks should hurt"), so there is a way out of the ring
## born where the charge ends: a step aside as it is warned of (who runs on along its line is caught up with). And who
## walks away from Fetch is struck by less than half of its three hooks' blows out and back.
func test_who_walks_from_the_warning_pays_little() -> void:
	var phase: EnemyPhase = CRUTCH.phases[0]
	var harm: float = (load("res://content/runs/chambers.tres") as RunDefinition).scaling.per_place[4].bosses
	var away := StepAway.new(root)
	var met: int = 0
	for plan: AttackPlan in phase.profile.attack_plans:
		var entry: StaffCards = phase.staffs[plan.staffs[0]]
		if entry.staff.display_name == "Fetch":
			met += 1
			var stands: float = away.costs(CRUTCH, entry, plan, harm, Vector2(30.0, 0.0), Vector2.ZERO)
			var walks: float = away.costs(CRUTCH, entry, plan, harm, Vector2(30.0, 0.0), Vector2.RIGHT)
			check(stands >= 100.0 and walks >= 0.0 and walks <= 45.0, "Fetch: who stands loses %.0f, who walks %.0f" % [stands, walks])
		if entry.staff.display_name != "Slip and Slide":
			continue
		met += 1
		for far: float in [20.0, 50.0, 80.0]:
			var cost: float = away.costs(CRUTCH, entry, plan, harm, Vector2(far, 0.0), Vector2.DOWN)
			check(cost >= 0.0 and cost <= 45.0, "from %s px it takes %.0f" % [far, cost])
	check_equal(met, 2, "both were met")


func test_the_last_form_has_both_their_ways() -> void:
	for data: EnemyBase in _both():
		check_equal(data.phases.size(), 1, "%s: one phase" % data.id)
		var phase: EnemyPhase = data.phases[0]
		check(phase.partner_falls and phase.heals_to >= 0.7, "%s: as the other falls, healed" % data.id)
		check(phase.transition >= 2.0 and phase.done_cue != &"" and phase.look.cue != &"", "%s: a scene" % data.id)
		check(phase.look.parts.has(phase.look.brought), "%s: what it takes is brought to it" % data.id)
		var joined: int = 0
		for entry: StaffCards in phase.staffs:
			var blow: bool = [&"scythe", &"hammer", &"dash", &"leap"].any(func(id: StringName) -> bool: return entry.cards.has(id))
			joined += int(blow and entry.cards.has(&"bolt"))
		check(joined >= 3, "%s: %d of its staffs strike and shoot at once" % [data.id, joined])


func test_each_left_alone_takes_up_the_others_staff() -> void:
	for lead_falls: bool in [false, true]:
		var flow := root.get_node("Flow") as FlowScript
		var input: Node = root.get_node("PlayerInput")
		var events: EventBus = EventBus.of(root)
		var combat: Node = root.get_node("Combat")
		var registry: Node = root.get_node("Registry")
		if registry.call("get_resource", &"bosses", COPY_ID) == null:
			var copy: EnemyBase = CRUTCH.duplicate() as EnemyBase
			copy.id = COPY_ID
			copy.biomes = [LAIR] as Array[StringName]
			registry.call("add", &"bosses", copy)
		var was_run: StringName = flow.run_id_to_play
		flow.world_parent = own(Node.new()) as Node
		root.add_child(flow.world_parent)
		flow.run_id_to_play = PinnedRun.pin(registry, ARENA, LAIR, RoomKind.FILL_BOSS)
		input.add_virtual_device(0)
		events.emit_signal("play_requested", 0)
		Spawning.land(flow)
		check_equal(flow.enemies_left(), 2, "both stand")
		var falls: Actor = null
		var left: Actor = null
		for enemy: Node in flow._enemies:
			var body := enemy as Actor
			if (body.data.id == COPY_ID) == lead_falls:
				falls = body
			else:
				left = body
		# What they do of their own accord is shown in the game: the opening's stamp, and what a hit throws.
		var shown: Array[StringName] = []
		var hear := func(_id: int, cue: StringName, _at: Vector2, _aim: Vector2, _size: float, _colour: Color, _more: int) -> void: shown.append(cue)
		events.cue_shown.connect(hear)
		# (Kept by their names once played: forgotten here, then read frame by frame.)
		var strikes: Array[StringName] = []
		LookCues.clear()
		LookCues._cues.clear()
		for i in 90:
			await physics_frame
			for cue: StringName in LookCues._cues:
				if cue != &"" and not strikes.has(cue):
					strikes.append(cue)
		check(strikes.has(CRUTCH_OPENS), "they open: %s" % [strikes])
		await process_frame
		check_equal(LookCues.waiting(), 0, "and Feel plays what their looks ask for")
		combat.call("hit", -1, left, 1.0)
		for i in 5:
			await physics_frame
		events.cue_shown.disconnect(hear)
		check(shown.has(&"crutch_stuffing" if left.data.id != CANE.id else &"cane_chips"), "a hit throws its own: %s" % [shown])
		var fell: Vector2 = falls.global_position
		combat.call("hit", -1, falls, 100000.0)
		left.phases.step(0.01)
		check_equal(left.phases.current, 0, "%s comes to its last form" % left.data.id)
		check_equal(left.staff_entries()[1].staff.display_name, left.data.phases[0].staffs[1].staff.display_name, "with its last staffs")
		var taken := left.find_child("Taken", true, false) as BodyPart
		await physics_frame
		await physics_frame
		check(taken.is_brought() and taken.texture != null, "it takes the other's staff")
		# It is taken from where it is drawn, and a body that stands sways a few pixels to either side of its place.
		check(absf(taken.global_position.x - fell.x) < 6.0 and taken.global_position.y < fell.y, "from where it stood: %s, %s" % [taken.global_position, fell])
		for i in 60 * 4:
			await physics_frame
		check(not taken.is_brought(), "and wears it")
		check(taken.global_position.distance_to(left.global_position) < 100.0, "%s: on its body: %s, %s" % [left.data.id, taken.global_position, left.global_position])
		check(is_equal_approx(taken.self_modulate.a, 1.0), "drawn whole")
		var facts: RunFacts = root.get_node("Progression").get("facts")
		check_equal(facts.value(RunFacts.BOSSES_DOWN), 0, "no boss is downed while one of them stands")
		combat.call("hit", -1, left, 100000.0)
		check_equal(facts.value(RunFacts.BOSSES_DOWN, COPY_ID), 1, "it is, once, as the last of them falls")
		flow.stop_run()
		flow.world_parent = null
		flow.run_id_to_play = was_run
		input.leave(0)
		await commands_applied()


## Regression: the last of the lone Cane's three rows had not wound up as its attack ended, so it never flew.
func test_each_planted_staff_has_wound_up_before_its_attack_ends() -> void:
	for data: EnemyBase in [CRUTCH, CANE]:
		_check_planted(data.staffs, data.profile)
		for phase: EnemyPhase in data.phases:
			_check_planted(phase.staffs, phase.profile)


func _check_planted(entries: Array[StaffCards], profile: AIProfile) -> void:
	for plan: AttackPlan in profile.attack_plans:
		if plan.plants == null:
			continue
		for n in plan.staffs.size():
			var staff: StaffBase = entries[plan.staffs[n]].staff
			check(plan.gap * n + staff.wind_up < plan.seconds, "%s is up in time, number %d" % [staff.display_name, n])
		# Regression: two plants of one id, and the lone Cane's third row stood on the first in place of coming from the north.
		if plan.staffs.size() > 1:
			check_equal(plan.plants.marks.size(), plan.staffs.size(), "a mark of its own for each staff of \"%s\"" % entries[plan.staffs[0]].staff.display_name)


## The Cane has one attack for a party, both beside the Crutch and alone: a throw of its own for each, and never for one player.
func test_the_cane_has_something_for_each_of_a_party() -> void:
	for held: Array in [[CANE.profile, CANE.staffs], [CANE.phases[-1].profile, CANE.phases[-1].staffs]]:
		var profile: AIProfile = held[0]
		var staffs: Array[StaffCards] = held[1]
		var shared: Array = profile.attack_plans.filter(func(plan: AttackPlan) -> bool: return plan.players_least > 1)
		check_equal(shared.size(), 1, "one for a party")
		check(shared[0].each_another and shared[0].players_least == 2, "a throw for each of two or more")
		for at: int in shared[0].staffs:
			check(staffs[at].cards.has(&"chakram"), "hooks")
	for phase: Array in [[CRUTCH.profile], [CRUTCH.phases[-1].profile]]:
		check((phase[0] as AIProfile).attack_plans.all(func(plan: AttackPlan) -> bool: return plan.players_least == 1), "the Crutch has none")


## Regression: played, only two of its three throws left before the attack was over (the next winds up only once the last
## has left), and each has to go at somebody else. With both standing, and the Cane alone.
func test_it_really_throws_at_each_of_a_party() -> void:
	var flow := root.get_node("Flow") as FlowScript
	var tick := root.get_node("Tick") as TickScript
	var input: Node = root.get_node("PlayerInput")
	var events: EventBus = EventBus.of(root)
	var registry: Node = root.get_node("Registry")
	if registry.call("get_resource", &"bosses", COPY_ID) == null:
		var copy: EnemyBase = CRUTCH.duplicate() as EnemyBase
		copy.id = COPY_ID
		copy.biomes = [LAIR] as Array[StringName]
		registry.call("add", &"bosses", copy)
	var was_run: StringName = flow.run_id_to_play
	for alone: bool in [false, true]:
		flow.world_parent = own(Node.new()) as Node
		root.add_child(flow.world_parent)
		flow.run_id_to_play = PinnedRun.pin(registry, ARENA, LAIR, RoomKind.FILL_BOSS)
		for seat in 4:
			input.call("add_virtual_device", seat)
		events.play_requested.emit(0)
		Spawning.land(flow)
		var both: Array = flow._enemies.duplicate()
		var cane: Actor = both.filter(func(body: Actor) -> bool: return body.data.id == CANE.id)[0]
		var crutch: Actor = both.filter(func(body: Actor) -> bool: return body.data.id == COPY_ID)[0]
		for seat in 4:
			var wizard := flow.get_wizard(seat) as Actor
			wizard.health.invincible = true
			wizard.set_place(cane.place() + Vector2(80.0 - 50.0 * seat, 90.0))
		if alone:
			root.get_node("Combat").call("hit", -1, crutch, 100000.0)
		var brain: AIBrain = (cane.controller as AIController).brain
		# At whom each throw goes as it leaves its hand.
		var thrown: Array[int] = []
		var hear := func(caster: int, hand: int) -> void:
			if caster == cane.id and cane.caster.staff_of(hand).display_name == "One Each, Dears":
				thrown.append(brain._target_id)
		events.cast_left.connect(hear)
		var over: bool = false
		for i in 60 * 40:
			tick.run(1.0 / 60.0)
			cane.health.health = cane.health.max_health * (0.4 if alone else 1.0)
			if not thrown.is_empty() and (brain.state != AIBrain.State.ATTACK or not AIAttackPlans.current(brain).each_another):
				over = true
				break
		events.cast_left.disconnect(hear)
		check(over, "alone %s: it throws, and is done" % alone)
		check_equal(thrown.size(), 3, "alone %s: all three left: %s" % [alone, thrown])
		var each: Dictionary[int, bool] = {}
		for key in thrown:
			each[key] = true
		check_equal(each.size(), thrown.size(), "alone %s: nobody twice: %s" % [alone, thrown])
		flow.stop_run()
		flow.world_parent = null
		flow.run_id_to_play = was_run
		for seat in 4:
			input.call("leave", seat)
		await commands_applied()


## Regression: a blade at a shot's or a run's end struck all round it with nothing on the floor before (`StrikeRings`).
func test_both_mark_where_what_they_set_off_will_strike() -> void:
	for data: EnemyBase in [CRUTCH, CANE]:
		var body: Node = own(data.scene.instantiate())
		check(body.get_node_or_null(^"StrikeRings") is StrikeRings, "%s has its rings" % data.id)
