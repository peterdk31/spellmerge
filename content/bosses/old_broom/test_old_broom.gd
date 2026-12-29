extends "res://tests/support/suite.gd"
## The Old Broom (docs/milestones/boss-old-broom-2.md): the first boss, as data. Its data is sound, the
## registry finds it under bosses, it fights in the crypt, its line of lore keeps the story's rules, and
## every staff of its three phases casts and wastes no card. Its one idea is sweeping: a charge no wider
## than its bristles, which its lane shows to the pixel; its shots are what it sweeps up; under 66% health
## the dust left standing wakes as mites, under 33% its bristles burn and set the dust off. Its body is
## layered (boss plan OB8), with a face of its own (OB9), and it has its own sounds (OB15)
## and intro (BI5). How it plays: test_old_broom_fight.gd.
##
## This test is the broom's own: deleting its folder deletes it (decision 28).
const SpellsScript := preload("res://core/spells/spells.gd")
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const BROOM: EnemyBase = preload("res://content/bosses/old_broom/old_broom.tres")
## The colours of the portrait's eyes in its rest pose (Bone light and shadow, the outline): where its
## eyes frame may light.
const EYE_COLOURS: Array[String] = ["f4f1ea", "d4d0e0", "a39fb8", "14121f"]
## Its staffs by their place, in every phase: the two it uses between its attacks, then the planned ones.
const SWAT: int = 0
const BIG: int = 1
const SWEEP: int = 2
## The dust flick's place in phase 1.
const FLICK: int = 3
## Its phases after the first.
const RUG: int = 0
const SPRING: int = 1


func _spells() -> SpellsScript:
	var spells: SpellsScript = own(SpellsScript.new()) as SpellsScript
	spells.registry = root.get_node("Registry")
	return spells


func _all_staffs() -> Array[StaffCards]:
	var entries: Array[StaffCards] = BROOM.staffs.duplicate()
	for phase: EnemyPhase in BROOM.phases:
		entries.append_array(phase.staffs)
	return entries


func test_it_is_sound() -> void:
	check_equal(BROOM.problems(), PackedStringArray(), "its data")
	check_equal(BROOM.id, &"old_broom", "its id is its folder's")
	check(BROOM.boss, "a boss")
	check_equal(BROOM.shown_name(), "The Old Broom", "its name")
	var registry: Node = root.get_node("Registry")
	check(registry.call("get_resource", &"bosses", &"old_broom") == BROOM, "the registry finds it under bosses")
	check(BROOM.fights_in(&"crypt", 0), "it fights in the crypt")


func test_its_lore_is_one_short_line() -> void:
	check(BROOM.lore != "", "it has its line of lore")
	check_equal(StoryValidator.check_lore(BROOM.resource_path, BROOM.lore, BROOM.boss).size(), 0, "within the story's rules")


func test_every_staff_casts_and_wastes_no_card() -> void:
	var spells: SpellsScript = _spells()
	var registry: Node = root.get_node("Registry")
	for entry: StaffCards in _all_staffs():
		var name: String = entry.staff.display_name
		check_equal(SpellValidator.check_staff(entry.staff).size(), 0, "%s: the staff is valid" % name)
		for id: StringName in entry.cards:
			check(registry.call("get_resource", &"spells", id) is SpellComponent, "%s: %s is a card" % [name, id])
		var view: Dictionary = spells.staff_view(entry.cards, entry.staff)
		check(not bool(view.get("empty", true)), "%s casts" % name)
		check_equal(view.get("wasted"), {}, "%s wastes no card (slot: wasted)" % name)
		var cycle: float = 0.0
		for cast: Dictionary in view.get("casts", []):
			cycle += float(cast.get("mana", 0.0))
		check(cycle <= entry.staff.max_mana, "%s: a full staff casts its whole cycle (%s of %s mana)" % [name, cycle, entry.staff.max_mana])


func test_every_sweep_is_a_telegraphed_charge() -> void:
	for staffs: Array[StaffCards] in _phases():
		for at: int in [BIG, SWEEP]:
			var sweep: StaffCards = staffs[at]
			var name: String = sweep.staff.display_name
			for card: StringName in [&"dash", &"lumber", &"plow", &"on_wall", &"pulse"]:
				check(sweep.cards.has(card), "%s: a heavy charge that carries what it meets and rings out at a wall (%s)" % [name, card])
			check(sweep.staff.wind_up >= 0.6, "%s: %s s of warning" % [name, sweep.staff.wind_up])
			check_equal(sweep.cards.has(&"fire"), staffs == BROOM.phases[SPRING].staffs, "%s: burning in the last phase only" % name)
	check_equal(BROOM.contact_damage, 0, "touching it hurts nobody: its only damage is its telegraphed staffs (the owner, 2026-12-14)")


## Every phase's staffs, the first's first.
func _phases() -> Array[Array]:
	var found: Array[Array] = [BROOM.staffs]
	for phase: EnemyPhase in BROOM.phases:
		found.append(phase.staffs)
	return found


## Every staff but those used between attacks belongs to an attack, and every attack warns.
func test_its_attacks() -> void:
	var profiles: Array[AIProfile] = [BROOM.profile, BROOM.phases[RUG].profile, BROOM.phases[SPRING].profile]
	var phases: Array[Array] = _phases()
	for n in profiles.size():
		var planned: Dictionary[int, bool] = {}
		for plan: AttackPlan in profiles[n].attack_plans:
			for at: int in plan.staffs:
				planned[at] = true
		check(not planned.has(SWAT), "phase %d: the Swat is for between its attacks" % (n + 1))
		# In the last phase the pauses are too short for its run-up: there it is an attack of its own.
		check_equal(planned.has(BIG), phases[n] == BROOM.phases[SPRING].staffs, "phase %d: the Big Sweep's turn" % (n + 1))
		for at in range(SWEEP, phases[n].size()):
			check(planned.has(at), "phase %d: %s is an attack's" % [n + 1, phases[n][at].staff.display_name])
		# Its first and its last open with the rows, and its Sweep right after them: test_old_broom_rows.gd.
		var first: AttackPlan = profiles[n].attack_plans.filter(func(plan: AttackPlan) -> bool: return plan.opens)[0]
		check(first.staffs[0] == SWEEP or (first.then == 0 and first.plants != null), "phase %d opens with its Sweep, or its rows and then that" % (n + 1))
		check_equal(profiles[n].attack_plans[0].staffs[0], SWEEP, "phase %d: its first is its Sweep" % (n + 1))
		for entry: StaffCards in phases[n]:
			check(entry.staff.wind_up >= 0.35, "phase %d: %s warns %s s" % [n + 1, entry.staff.display_name, entry.staff.wind_up])


## Each phase has a thin ring of dust from the hall's middle under its other attacks, so that nobody is long left with
## nothing to dodge, wherever they stand and whomever it goes for.
func test_dust_settles_under_its_other_attacks() -> void:
	var phases: Array[Array] = _phases()
	for n in phases.size():
		var profile: AIProfile = BROOM.profile if n == 0 else BROOM.phases[n - 1].profile
		var found: Array[AttackPlan] = profile.attack_plans.filter(func(plan: AttackPlan) -> bool: return plan.stays > 0.0)
		check_equal(found.size(), 1, "phase %d: one goes on under the others" % (n + 1))
		var haze: AttackPlan = found[0]
		check(haze.stands_once and not haze.opens and (not haze.urgent or haze.every >= 26.0), "once at a time, and never in the way of its opening")
		check_equal(haze.plants.marks, PackedVector3Array([Vector3(0.5, 0.5, 0.0)]), "from the hall's middle")
		var entry: StaffCards = phases[n][haze.staffs[0]]
		check(entry.staff.wind_up >= 1.0 and entry.staff.cooldown >= 4.0, "gentle: warned of for %s s, and %s s apart" % [entry.staff.wind_up, entry.staff.cooldown])
		check(entry.cards.has(&"slow") and entry.cards.has(&"nova") and not entry.cards.has(&"fire"), "a slow ring, that bursts no heap")


func test_the_big_sweep() -> void:
	# Boss plan OB14: about 610 px long, every 20 s or so.
	var big: StaffCards = BROOM.staffs[BIG]
	check(big.staff.cooldown >= 18.0 and big.staff.cooldown <= 25.0, "its long cooldown gives its pace (%s s)" % big.staff.cooldown)
	check(big.staff.first_wait > 0.0, "not its first move as it enters (%s s)" % big.staff.first_wait)
	check(big.staff.wind_up >= BROOM.staffs[SWEEP].staff.wind_up, "winding up no quicker than the Sweep")
	check(BROOM.phases[RUG].staffs.has(big), "it stays in phase 2")
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(200.0, 0.0))
	var body: Actor = fx.enemy(BROOM.scene, BROOM, Vector2.ZERO)
	var sense: CastSense = body.caster.next_cast_sense(BIG)
	check(sense != null and sense.moves_along and sense.harms(), "a move along its line that hurts: what the run-up is for")
	check(sense.move_reach > 560.0 and sense.move_reach < 660.0, "about 610 px long (%s)" % sense.move_reach)
	check(not body.caster.cast_ready(0.0, BIG), "it waits as the fight starts")
	fx.free_all()


func test_its_aim_locks_and_turns() -> void:
	# Decision 26: phase 1 locks at the wind-up's start, the later ones for its last 0.3 s.
	for entry: StaffCards in BROOM.staffs:
		check(BROOM.profile.aim_lock >= entry.staff.wind_up, "phase 1 goes where its lane first showed (%s)" % entry.staff.display_name)
	check(BROOM.profile.turns > 0.0, "its attacks go round the party")
	for phase: EnemyPhase in BROOM.phases:
		check(phase.profile.aim_lock >= 0.25 and phase.profile.aim_lock < 0.6, "it follows, then commits (%s s)" % phase.profile.aim_lock)
		check(phase.profile.turns > 0.0, "its attacks go round the party")


func test_the_dust_flick_goes_where_its_lane_shows() -> void:
	# Decision 34 (OB10): three bolts aimed at the player, a little spread, not scattered. Since the
	# owner's playtest of 2026-11-18 ("It can fire faster bullets more often"): plain bolts, not slow
	# ones, about every 1.2 s.
	var flick: StaffCards = BROOM.staffs[FLICK]
	check(flick.cards.has(&"triple") and flick.cards.count(&"bolt") == 3 and not flick.cards.has(&"slow"), "a Triple of bolts at their full speed")
	check(flick.staff.cooldown <= 1.2 and flick.staff.wind_up >= 0.5, "often, and still telegraphed (every %s s, a %s s wind-up)" % [flick.staff.cooldown, flick.staff.wind_up])
	check(BROOM.phases[RUG].staffs.has(flick), "phase 2 keeps the same flick")
	check(flick.staff.spread > 0.0 and flick.staff.spread <= 15.0, "a small spread between them (%s degrees)" % flick.staff.spread)
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(200.0, 0.0))
	var body: Actor = fx.enemy(BROOM.scene, BROOM, Vector2.ZERO)
	body.aim = Vector2.RIGHT
	check(body.caster.cast(FLICK), "it flicks")
	# Its shots of staff 1 once they leave (its wind-up first; its AI may cast its other staffs).
	var shots: Array[Vector2] = []
	for i in 60:
		fx.run(body, 1)
		shots.clear()
		for slot in fx.projectiles.get_cap():
			if fx.projectiles.is_alive(slot) and fx.projectiles.get_actor_of(slot) == body.id and SpellTag.staff_of(fx.projectiles.get_tag_of(slot)) == FLICK:
				shots.append(fx.projectiles.get_velocity_of(slot))
		if not shots.is_empty():
			break
	check_equal(shots.size(), 3, "three bolts")
	for shot: Vector2 in shots:
		var angle: float = rad_to_deg(absf(shot.angle()))
		check(angle <= flick.staff.spread + 0.01, "each along the aim, within its spread (%.1f degrees)" % angle)
	fx.free_all()


## The owner's playtest of 2026-11-18: the Sweep "scoops players up way outside its visual
## appearance". Every Sweep of every phase strikes no farther from its middle than its bristles reach
## (half its head's frame, in the world's pixels: the art is drawn at 2x, which this check once
## missed). (What a pass of that width strikes: tests/gameplay/actor/test_move_pass.gd.)
func test_a_sweep_is_no_wider_than_its_bristles() -> void:
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(200.0, 0.0))
	var body: Actor = fx.enemy(BROOM.scene, BROOM, Vector2.ZERO)
	# What the shader draws of them on the floor, not its texture's room.
	var bristles: float = (body.get_node("Sprite/Body/Bristles") as BrushBody).half_width
	var sweep := body.get_node("Sweep") as BodySweep
	for phase in range(-1, BROOM.phases.size()):
		if phase >= 0:
			_to_phase(fx, body, phase)
			# Its casts done, and its transition almost over: the last phase opens with the rows, whose staffs take the
			# Sweep's hand.
			fx.run(body, int(BROOM.phases[phase].transition / Fixture.STEP) - 2)
		for at: int in [BIG, SWEEP]:
			var name: String = "phase %d, %s" % [phase + 2, body.caster.staff_of(at).display_name]
			var tag: int = SpellTag.make(body.id, at, 0, int(fx.spells.get("_current")[body.id * SpellLimits.STAFFS + at]))
			var wide: float = float(fx.spells.call("carrier_pass", tag, body.id))
			check(wide > 26.0 and wide <= bristles, "%s strikes its body's width: %.1f px either side, its bristles %.1f" % [name, wide, bristles])
			check(sweep.half_width <= wide, "%s: its stroke on the floor (%.1f px either side) is no wider than it strikes (%.1f)" % [name, sweep.half_width, wide])
	fx.free_all()


## `body` brought into the phase `index` of its data by a hit, once the change before it is over.
func _to_phase(fx: Fixture, body: Actor, index: int) -> void:
	if index > 0:
		fx.run(body, int(BROOM.phases[index - 1].transition / Fixture.STEP) + 2)
	fx.combat.hit(-1, body, body.health.health - body.health.max_health * BROOM.phases[index].health_below + 1.0)
	fx.run(body, 1)
	check_equal(body.phases.current, index, "phase %d of its data" % index)


## Before, a Sweep had no lane at all (a dash reaches nowhere from its caster, so its lane had no
## length): only its ring and its scrape warned of it.
func test_the_sweeps_lane_is_as_wide_and_as_long_as_it_strikes() -> void:
	for at: int in [BIG, SWEEP]:
		_check_lane(at)


func _check_lane(at: int) -> void:
	var fx := Fixture.new(root)
	fx.with_feel()
	fx.players[0].set_local_place(Vector2(200.0, 0.0))
	var body: Actor = fx.enemy(BROOM.scene, BROOM, Vector2.ZERO)
	body.aim = Vector2.RIGHT
	var move: float = body.caster.next_cast_sense(at).move_reach
	fx.spells.call("ready_staff", body.id, at)
	check(body.caster.cast(at), "it winds up staff %d" % at)
	# Once its lane has opened (it opens over frames: gameplay/feel/lanes.gd, "Smooth").
	fx.run(body, 6)
	check(body.caster.is_winding(at), "staff %d: still winding up" % at)
	var lane: Sprite2D = fx.lanes().call("sprite_of", body.id) as Sprite2D
	check(lane != null and lane.visible, "staff %d: its lane shows" % at)
	if lane != null:
		var tag: int = SpellTag.make(body.id, at, 0, int(fx.spells.get("_current")[body.id * SpellLimits.STAFFS + at]))
		var wide: float = float(fx.spells.call("carrier_pass", tag, body.id))
		var material: ShaderMaterial = lane.material as ShaderMaterial
		var near: float = float(material.get_shader_parameter(&"telegraph_lane"))
		check(is_equal_approx(near, wide), "exactly as wide as it strikes either side, no margin (%.1f for %.1f)" % [near, wide])
		check_equal(material.get_shader_parameter(&"telegraph_lane_end"), material.get_shader_parameter(&"telegraph_lane"), "all along: no cone")
		check(lane.region_rect.size.y >= 2.0 * near, "its sprite tall enough for it (%s)" % lane.region_rect.size.y)
		var long: float = float(fx.lanes().call("reach_of", body.id))
		check(move > 200.0 and is_equal_approx(long, move + wide), "and it ends where its front does: its way of %.1f px and its body's width (%.1f)" % [move, long])
		check(lane.offset.x + lane.region_rect.size.x >= move, "drawn all along its way")
		# The owner, 2026-11-18: under the broom, as if painted on the ground.
		check(not lane.z_as_relative and lane.z_index < body.z_index, "on the floor, under its body (z %d)" % lane.z_index)
	fx.free_all()


## Regression (2026-12-23): in a fight it winds its first Sweep up in the very tick it stands, before it is a
## target, so the moment sent says the least pass there is, and its lane was drawn that wide: 8 px either
## side of a strike of 39.
func test_a_lane_sent_before_its_body_is_a_target_is_as_wide_as_it_strikes() -> void:
	var fx := Fixture.new(root)
	fx.with_feel()
	fx.players[0].set_local_place(Vector2(200.0, 0.0))
	var body: Actor = fx.enemy(BROOM.scene, BROOM, Vector2.ZERO)
	body.aim = Vector2.RIGHT
	fx.spells.call("ready_staff", body.id, SWEEP)
	check(body.caster.cast(SWEEP), "it winds up")
	fx.run(body, 1)
	var tag: int = SpellTag.make(body.id, SWEEP, 0, int(fx.spells.get("_current")[body.id * SpellLimits.STAFFS + SWEEP]))
	fx.lanes().call("play", body.id, tag, 0.8, Color.WHITE, 1.0, Vector3.ZERO, SpellLimits.PASS_REACH)
	fx.run(body, 8)
	var wide: float = float(fx.spells.call("carrier_pass", tag, body.id))
	var lane: Sprite2D = fx.lanes().call("sprite_of", body.id) as Sprite2D
	check(wide > 26.0, "it strikes its body's width (%.1f)" % wide)
	check(lane != null, "its lane shows")
	if lane != null:
		var near: float = float((lane.material as ShaderMaterial).get_shader_parameter(&"telegraph_lane"))
		check(is_equal_approx(near, wide), "its lane is as wide as it strikes (%.1f for %.1f)" % [near, wide])
		check(lane.region_rect.size.y >= 2.0 * near, "its sprite tall enough for it")
	fx.free_all()


func test_its_phases() -> void:
	check_equal(BROOM.phases.size(), 2, "tidying up, then two more")
	var rug: EnemyPhase = BROOM.phases[RUG]
	var spring: EnemyPhase = BROOM.phases[SPRING]
	check(is_equal_approx(rug.health_below, 0.66) and is_equal_approx(spring.health_below, 0.33), "a third of its health each")
	for phase: EnemyPhase in BROOM.phases:
		check(phase.transition > 0.0 and phase.clears_air, "a transition it stands through, the air cleared")
		check(phase.profile != null and phase.profile != BROOM.profile, "its own profile")
		check_equal(phase.look.motes.problems(false), PackedStringArray(), "what comes off it")
		check_equal(phase.look.motes_on, &"Bristles", "off its bristles")
	check(not rug.look.sets_alight, "dusty, not burning yet")
	check(spring.look.sets_alight, "then its bristles catch fire")
	# What sleeps under the rug: the heaps still whole, two mites at least.
	check_equal(rug.adds.size(), 1, "mites wake")
	check(spring.adds.is_empty(), "no more of them once it burns")
	var mites: EnemyAdds = rug.adds[0]
	check_equal(mites.enemy, &"crypt_mite", "crypt mites")
	check_equal([mites.burst_for(1), mites.burst_for(4)], [2, 5], "2 + 1 a player whatever is tidied")
	check_equal([mites.cap_for(1), mites.cap_for(4)], [5, 8], "at most 5 + 1 a player alive")
	check(mites.at == EnemyAdds.At.PROPS and mites.every_prop and mites.whole_only, "out of every heap left whole")
	check(mites.prop_roles.has((preload("res://content/props/dust_heap/dust_heap.tres") as PropBase).role), "which are its dust heaps")


func test_its_health_by_players() -> void:
	check(is_equal_approx(BROOM.health_per_player, 0.7), "0.7 of its health more for each player after the first")
	check(is_equal_approx(BROOM.health_for(4), BROOM.max_health * 3.1), "four players: 3.1 times")


func test_it_enters_play_and_changes_phase() -> void:
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(200.0, 0.0))
	var body: Actor = fx.enemy(BROOM.scene, BROOM, Vector2.ZERO)
	check_equal(body.staff_entries().size(), BROOM.staffs.size(), "it holds its staffs")
	check(body.caster.next_cast_sense(SWEEP).moves_caster, "the Sweep moves it")
	fx.run(body, 2)
	check_equal(body.phases.current, -1, "no phase at full health")
	for phase in BROOM.phases.size():
		_to_phase(fx, body, phase)
		check_equal(body.staff_entries().size(), BROOM.phases[phase].staffs.size(), "with that phase's staffs")
	fx.free_all()


func test_its_stats() -> void:
	# Boss plan OB7, "The broom's data": its numbers live in its own data, never in general code.
	var stats: ActorStats = BROOM.stats
	check(stats != null, "it has stats")
	check(is_equal_approx(stats.power, 2.0), "power 2 in phase 1")
	check(stats.mass > 1.0 and stats.spell_scale > 1.0, "heavier and bigger-spelled than a wizard")
	check(is_equal_approx(stats.resist_frost, 0.6) and is_equal_approx(stats.resist_fire, -0.25) and is_equal_approx(stats.resist_possess, 0.7), "its resists")
	check(BROOM.phases[SPRING].stats.power > stats.power, "harder hitting once it burns")
	var fx := Fixture.new(root)
	var body: Actor = fx.enemy(BROOM.scene, BROOM, Vector2.ZERO)
	check(is_equal_approx(body.stats.power, 2.0), "the body takes its stats")
	_to_phase(fx, body, RUG)
	_to_phase(fx, body, SPRING)
	check(is_equal_approx(body.stats.power, BROOM.phases[SPRING].stats.power), "and its last phase's")
	fx.free_all()


func test_its_layered_body() -> void:
	# Boss plan OB8: the broom's look is its own data (its scene and phase look), never general code.
	var fx := Fixture.new(root)
	var body: Actor = fx.enemy(BROOM.scene, BROOM, Vector2.ZERO)
	var look := body.get_node("CreatureLook") as CreatureLook
	var names: Array[StringName] = []
	for part in look.parts():
		names.append(StringName(part.name))
	check_equal(names, [&"Body", &"Handle", &"Bristles", &"Binding", &"FrayLeft", &"FrayRight"] as Array[StringName], "its parts")
	var bristles := body.get_node("Sprite/Body/Bristles") as BrushBody
	var binding := body.get_node("Sprite/Body/Binding") as BodyPart
	check(binding.carries_face, "the face rides the binding")
	var straw := own(bristles.depart()) as PartLeaving
	var handle := own((body.get_node("Sprite/Body/Handle") as BodyPart).depart()) as PartLeaving
	check(straw is BrushLeaving and handle is PartToppling, "dying, its straw comes apart and its handle topples")
	check(look.steady, "a hit never shakes it out of the pose its warning shows")
	fx.run(body, 2)
	_to_phase(fx, body, RUG)
	fx.run(body, 60)
	check_equal(bristles.alight(), 0.0, "phase 2 leaves its bristles whole")
	_to_phase(fx, body, SPRING)
	fx.run(body, roundi(BrushBody.CATCH_SECONDS * 0.5 / Fixture.STEP))
	var half: float = bristles.alight()
	check(half > 0.3 and half < 0.7, "in the last phase the fire takes them strand by strand (%.2f)" % half)
	fx.run(body, roundi(BrushBody.CATCH_SECONDS * 0.7 / Fixture.STEP))
	check_equal(bristles.alight(), 1.0, "until all of them burn")
	var lamp := body.get_node("Lamp") as BodyLamp
	check_equal(lamp.level, 1.0, "and light the hall")
	check_equal((body.get_node("Sweep") as BodySweep).heat, 1.0, "and scorch what it sweeps")
	var sparks: Node2D = look.phase_motes()
	check(sparks != null and sparks.get_parent() == bristles, "its sparks come off the straw")
	check(MoteSource.follows(sparks), "and follow it")
	fx.free_all()


func test_its_own_face() -> void:
	# Boss plan OB9, decision 14: its own face, not a stray's; the numbers are its scene's.
	var fx := Fixture.new(root)
	var body: Actor = fx.enemy(BROOM.scene, BROOM, Vector2.ZERO)
	var face := body.get_node("Face") as Face
	check(face.art != null and face.art.eyes != null and face.art.brows != null, "a face of its own")
	check(face.art.eyes.resource_path.begins_with("res://content/bosses/old_broom/"), "drawn in its folder")
	check_equal(face.art.eyes.get_width(), face.art.frame.x * 10, "ten looks a row (nine and the blink)")
	check_equal(face.art.brows.get_width(), face.art.frame.x * Face.Mood.size(), "a brow a mood")
	check_equal(face.art.eyes.get_height(), face.art.frame.y * 4, "its eyes sour, angry, wild and dazed")
	check_equal(face.art.brows.get_height(), face.art.frame.y * 4, "and its brows")
	check_equal(face.art.dazed_row, 3, "the last row is for its daze")
	check_equal(BROOM.phases[RUG].look.face_row, 1, "phase 2 shows the angrier row")
	check_equal(BROOM.phases[SPRING].look.face_row, 2, "the last phase the wild one")
	fx.free_all()


## The sound sheet (boss plan OB15, "Sound"): each moment's cue or data names its sound id. Silent
## until the audio pass adds the files.
func test_its_sounds() -> void:
	var registry: Node = root.get_node("Registry")
	var sweep: StaffBase = BROOM.staffs[SWEEP].staff
	var swat: StaffBase = BROOM.staffs[SWAT].staff
	var big: StaffBase = BROOM.staffs[BIG].staff
	var burning: StaffBase = BROOM.phases[SPRING].staffs[SWEEP].staff
	var cues: Dictionary = {}
	for id: StringName in [sweep.wind_cue, big.wind_cue, sweep.move_cue, sweep.wall_cue, swat.cast_cue, BROOM.death_cue, &"dust_ignite", BROOM.phases[SPRING].look.cue]:
		var cue: CueBase = registry.get_resource(&"cues", id) as CueBase
		check(cue != null, "its cue %s exists in content/cues" % id)
		if cue != null:
			check_equal(cue.problems(), PackedStringArray(), "%s is sound" % id)
			cues[id] = cue
	check_equal(_held_of(cues.get(sweep.wind_cue)), &"broom_scrape", "the Sweep winds up with a held scrape")
	check_equal(_held_of(cues.get(big.wind_cue)), &"broom_big_scrape", "the Big Sweep with its own, louder one")
	check(float(_part_of(cues.get(big.wind_cue), &"held").get("volume", 0.0)) > float(_part_of(cues.get(sweep.wind_cue), &"held").get("volume", 0.0)), "known without looking: louder")
	for id: StringName in [sweep.wind_cue, big.wind_cue]:
		check(not _part_of(cues.get(id), &"lane").is_empty(), "%s keeps the telegraph's lane" % id)
	for staff: StaffBase in [sweep, big, burning]:
		check_equal(staff.move_cue, sweep.move_cue, "%s swishes as it sweeps" % staff.display_name)
		check_equal(staff.wall_cue, sweep.wall_cue, "%s crunches into a wall" % staff.display_name)
	check_equal(burning.wind_cue, sweep.wind_cue, "the burning Sweep scrapes as the Sweep does")
	check_equal(_held_of(cues.get(sweep.move_cue)), &"broom_swish", "the swish is held while it moves")
	check_equal((cues.get(sweep.wall_cue) as CueBase).sound, &"broom_crunch", "the wall hit's crunch")
	check_equal((cues.get(swat.cast_cue) as CueBase).sound, &"broom_swat", "the swat")
	check_equal((cues.get(BROOM.phases[SPRING].look.cue) as CueBase).sound, &"broom_ignite", "the phase change's ignition")
	check_equal(BROOM.phases[SPRING].look.sound, &"broom_burning", "the bristles burn, held while they do")
	check_equal(BROOM.death_sound, &"broom_splinter", "it dies splintering, in place of the boss death's own")
	var layers: Array[StringName] = [&"boss_broom", &"boss_broom_fire"]
	check(BROOM.music != null and BROOM.music.layers == layers, "its music: its track and a fiercer layer")
	check_equal(BROOM.music.mixes, [PackedInt32Array([0]), PackedInt32Array([0]), PackedInt32Array([0, 1])] as Array[PackedInt32Array], "the second comes in as it catches fire")
	for prop: StringName in [&"crypt_pillar", &"dust_heap"]:
		check(registry.get_resource(&"props", prop) != null, "the arena's %s is there" % prop)


## Its intro (boss intro BI5): the owner's two lines (2026-11-16), the Spark ramp, a portrait of its
## own in its folder whose eyes frame lights only where its silhouette's eyes are, and its own cues,
## sound only (the world stands still under the overlay, so a flash or a mote would not move).
func test_its_intro() -> void:
	var intro: BossIntro = BROOM.boss_intro
	check(intro != null, "it has an intro")
	if intro == null:
		return
	var registry: Node = root.get_node("Registry")
	check_equal(intro.problems(String(BROOM.id), func(cue: StringName) -> bool: return registry.get_resource(&"cues", cue) != null), PackedStringArray(), "its intro")
	var lines: Array[String] = ["What an awful smell of The Wizard.", "I must clean it up."]
	check_equal(intro.lines, lines, "the owner's two lines")
	check_equal(intro.pages(), 2, "two pages")
	check_equal(intro.accent, &"spark", "the Spark ramp")
	check(intro.portrait != null and intro.portrait.resource_path.begins_with("res://content/bosses/old_broom/"), "its portrait is in its folder")
	for pair: Array in [[intro.dark_cue, &"broom_creak"], [intro.reveal_cue, &"broom_intro_reveal"]]:
		var id: StringName = pair[0]
		check(String(id).begins_with("broom_"), "%s is its own cue" % id)
		var cue: CueBase = registry.get_resource(&"cues", id) as CueBase
		check(cue != null, "its cue %s exists in content/cues" % id)
		if cue != null:
			check_equal(cue.problems(), PackedStringArray(), "%s is sound" % id)
			check_equal(cue.sound, pair[1], "%s plays its sound" % id)
			check(cue.parts.is_empty(), "%s is its sound only" % id)
	if intro.portrait == null:
		return
	var sheet: Image = intro.portrait.get_image()
	var lit: int = 0
	# A frame in the sheet's own pixels (twice as many at 2x detail: ArtDetail).
	var size: int = BossIntro.FRAME * ArtDetail.of(intro.portrait)
	for y: int in size:
		for x: int in size:
			if sheet.get_pixel(BossIntro.EYES * size + x, y).a > 0.0:
				lit += 1
				var under: Color = sheet.get_pixel(BossIntro.REST * size + x, y)
				check(under.a > 0.0, "an eye lit at (%d, %d) is on the silhouette" % [x, y])
				check(EYE_COLOURS.has(under.to_html(false)), "an eye lit at (%d, %d) is over the rest pose's eye, not its wood or straw (%s)" % [x, y, under.to_html(false)])
	check(lit > 0, "its eyes light up in the dark")
	check(_height(sheet, BossIntro.MEAN) > _height(sheet, BossIntro.REST), "it rears up for the reveal: the mean pose stands taller than the hunched rest")


## How many rows from the top of `frame` of `sheet` the art starts, from its bottom: its height.
static func _height(sheet: Image, frame: int) -> int:
	# A frame in the sheet's own pixels: its frames are square, as tall as the sheet.
	var size: int = sheet.get_height()
	for y: int in size:
		for x: int in size:
			if sheet.get_pixel(frame * size + x, y).a > 0.0:
				return size - y
	return 0


static func _part_of(cue: Variant, type: StringName) -> Dictionary:
	if cue is CueBase:
		for part: Dictionary in (cue as CueBase).parts:
			if StringName(part.get("part", "flash")) == type:
				return part
	return {}


static func _held_of(cue: Variant) -> StringName:
	return StringName(_part_of(cue, &"held").get("sound", ""))


## Regression (ART1's review): its parts drawn at 2x detail, the face riding the binding rests on it
## (its body_offset about nothing at rest), and the burning sparks rise from the lower bristles.
func test_its_2x_parts_carry_the_face_where_it_rests() -> void:
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(300.0, 0.0))
	var body: Actor = fx.enemy(BROOM.scene, BROOM, Vector2.ZERO)
	fx.run(body, 5)
	var face := body.get_node(^"Face") as Face
	# Its idle sway and taps move it a few pixels; measured from a rest taken before the head was
	# scaled it was (9, 17).
	check(face.body_offset.length() <= 4.0, "the face rests on the binding (%s)" % face.body_offset)
	var block := body.get_node(^"Sprite/Body/Binding") as Sprite2D
	check_equal(block.scale, ArtDetail.draw_scale(block.texture), "the block at half its art")
	fx.free_all()


## In the ground it is cut at the floor's line, its face with it and its eyes shut; out, it wears its
## body's own material again (its parts share their parent's, which once hid the cut) and wakes.
func test_it_sleeps_cut_at_the_floor() -> void:
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(300.0, 0.0))
	var body: Actor = fx.enemy(BROOM.scene, BROOM, Vector2.ZERO)
	body.wait_to_enter(BROOM.entrance)
	fx.run(body, 3)
	var binding := body.get_node(^"Sprite/Body/Binding") as BodyPart
	var face := body.get_node(^"Face") as Face
	check(binding.ground_cut() != null and binding.material == binding.ground_cut() and not binding.use_parent_material, "cut at the floor's line")
	check(face.is_shut(), "its eyes shut")
	body.spawn_waits = false
	fx.run(body, roundi(BROOM.entrance.seconds / Fixture.STEP) + 40)
	check(binding.ground_cut() == null and binding.material == null and binding.use_parent_material, "out, it wears its body's own again")
	var woke: bool = false
	for i in 60:
		fx.run(body, 1)
		woke = woke or not face.is_shut()
	check(woke, "and its eyes open")
	fx.free_all()
