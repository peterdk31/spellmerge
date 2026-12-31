extends "res://tests/support/suite.gd"
## The way through each of the Lightning Rod's patterns (docs/milestones/boss-lightning-rod.md): each attack by itself, cast
## again and again from one spot, leaves a wizard who only walks a way through, all round it at 90 and 130 px; and a row of its
## squall is lines side by side, each stone on its own. (Its feather, the squall and the fences together, on the roof
## itself: test_lightning_rod.gd.)
##
## This test is the boss's own: deleting its folder deletes it.
# unit-test-heavy

const StaffKit := preload("res://tests/support/staff_kit.gd")
const AIFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const WayThrough := preload("res://tests/support/way_through.gd")
const StepAway := preload("res://tests/support/step_away.gd")
const ROD: EnemyBase = preload("res://content/bosses/lightning_rod/lightning_rod.tres")
## Half of its roof's floor, but for its corners (content/rooms/castle).
const FLOOR := Vector2(240.0, 208.0)
const DT: float = 1.0 / 60.0
const CALL: String = "The Call"


func test_every_pattern_of_the_first_phase_leaves_a_way_through() -> void:
	_ways(ROD.profile, ROD.staffs)


func test_every_pattern_of_the_second_phase_leaves_a_way_through() -> void:
	_ways(ROD.phases[0].profile, ROD.phases[0].staffs)


func test_every_pattern_of_the_last_phase_leaves_a_way_through() -> void:
	_ways(ROD.phases[1].profile, ROD.phases[1].staffs)


## Regression: its aim was on whoever walked at every spark, and the sparks bent after them, so circling it cost as much
## as standing still (105 of 100 health). Played as it is made, aimed anew all through: from the first tick of its
## warning a walk round it gets out, but for the moment it crosses the stream near the hand, and so does one away from it.
func test_who_keeps_walking_is_out_of_the_crackle() -> void:
	var harm: float = (load("res://content/runs/chambers.tres") as RunDefinition).scaling.per_place[4].bosses
	var away := StepAway.new(root)
	var met: int = 0
	for at in range(-1, ROD.phases.size()):
		var data := ROD.duplicate() as EnemyBase
		data.profile = ROD.profile if at < 0 else ROD.phases[at].profile
		var staffs: Array[StaffCards] = ROD.staffs if at < 0 else ROD.phases[at].staffs
		for plan: AttackPlan in data.profile.attack_plans:
			var entry: StaffCards = staffs[plan.staffs[0]]
			if entry.staff.display_name != "Crackle":
				continue
			met += 1
			for side in 4:
				# (Each phase from other sides.)
				var off: Vector2 = Vector2.from_angle(TAU * (side / 4.0 + (at + 1) / 12.0))
				for told: Array in [[70.0, 30.0], [120.0, 20.0]]:
					for turn: float in [1.0, -1.0]:
						check(away.costs_on(data, entry, plan, harm, off * told[0], StepAway.round_it(turn)) >= 0.0, "it is cast")
						check(away.whole <= told[1], "phase %d: round it at %.0f px (%.0f), from %s it takes %.0f" % [at + 2, told[0], turn, off, away.whole])
			for far: float in [29.0, 70.0]:
				away.costs_on(data, entry, plan, harm, Vector2(far, 0.0), func(_from_body: Vector2) -> Vector2: return Vector2.ZERO)
				check(away.whole >= 85.0, "phase %d: who stands still at %.0f px pays (%.0f)" % [at + 2, far, away.whole])
			# (Straight below it a walk away is a walk down the stream's own line: who does that pays.)
			for degrees: float in [0.0, 45.0, 135.0, 180.0, 225.0, 270.0, 315.0]:
				var way: Vector2 = Vector2.from_angle(deg_to_rad(degrees))
				away.costs_on(data, entry, plan, harm, way * 29.0, func(_from_body: Vector2) -> Vector2: return way)
				check(away.whole <= 20.0, "phase %d: straight away along %s it takes %.0f" % [at + 2, way, away.whole])
	check_equal(met, 3, "the phases it is met in")


## `entry` as he casts it, ready at once.
func _compiled(fx: AIFixture, entry: StaffCards) -> CompiledStaff:
	var staff := entry.staff.duplicate() as StaffBase
	staff.first_wait = 0.0
	return StaffKit.foes_staff(fx.spells, entry.cards, staff, ROD.stats.spell_scale)


func _ways(profile: AIProfile, staffs: Array[StaffCards]) -> void:
	for plan: AttackPlan in profile.attack_plans:
		var fx := AIFixture.new(root, 0)
		var way := WayThrough.new(fx.spells, fx.projectiles, FLOOR)
		way.room = Rect2(-FLOOR, FLOOR * 2.0).grow(WayThrough.BODY)
		var compiled: Array[CompiledStaff] = []
		var waits := PackedFloat32Array()
		var words := PackedStringArray()
		for at: int in plan.staffs:
			var entry: StaffCards = staffs[at]
			compiled.append(_compiled(fx, entry))
			waits.append(entry.staff.cooldown if entry.staff.pours else entry.staff.wind_up + entry.staff.cooldown)
			words.append(entry.staff.display_name)
		way.play(compiled, waits, plan.seconds + 3.0, plan.gap)
		# (The call falls out of the sky on the Rod's own place, which this floor does not mark.)
		check(way.struck or words == PackedStringArray([CALL]), "%s: it strikes" % " and ".join(words))
		check(way.lost().is_empty(), "%s: no way out from %s" % [" and ".join(words), way.lost()])
		fx.free_all()


## (A row wider than the room has its last shots pushed onto the lane by the wall: many hits in one place.)
func test_the_squalls_hail_each_keep_their_own_line() -> void:
	for entry: StaffCards in (ROD.staffs + ROD.phases[0].staffs).filter(func(one: StaffCards) -> bool: return one.staff.rains):
		var fx := AIFixture.new(root, 0)
		fx.projectiles.set_bounds(Rect2(-FLOOR, FLOOR * 2.0))
		fx.projectiles.set_anchor(0, Vector2.ZERO)
		fx.spells.install_staff(0, 0, _compiled(fx, entry))
		fx.spells.cast_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, 10000.0)
		for i in roundi(2.0 / DT):
			fx.projectiles.step(DT)
			fx.spells.step(DT)
		var lines := PackedFloat32Array()
		for slot in int(fx.projectiles.get(&"_high")):
			if fx.projectiles.is_alive(slot):
				lines.append(fx.projectiles.get_position_of(slot).y)
		lines.sort()
		check(lines.size() >= 5, "%s: %d of them" % [entry.staff.display_name, lines.size()])
		for i in range(1, lines.size()):
			check(lines[i] - lines[i - 1] >= 40.0, "%s: %.0f px between two lines" % [entry.staff.display_name, lines[i] - lines[i - 1]])
		fx.free_all()


## (A thunderbolt has no warning of its own.) Two rows, as it throws them.
func test_each_strike_its_bolts_call_lies_shown_before() -> void:
	var body: Node = ROD.scene.instantiate()
	check(body.has_node(^"StrikeRings"), "it lays rings where its shots call a strike")
	body.free()
	for staffs: Array[StaffCards] in [ROD.staffs, ROD.phases[0].staffs, ROD.phases[1].staffs]:
		var thrown: Array[StaffCards] = staffs.filter(func(one: StaffCards) -> bool: return one.cards.has(&"timer"))
		check_equal(thrown.size(), 1, "it throws them")
		_shown(thrown[0])


func _shown(entry: StaffCards) -> void:
	var fx := AIFixture.new(root, 1)
	fx.projectiles.set_bounds(Rect2(Vector2.ZERO, FLOOR * 2.0))
	fx.projectiles.set_walls([Rect2(-32.0, 0.0, 32.0, FLOOR.y * 2.0)] as Array[Rect2])
	fx.players[0].set_local_place(Vector2(8.0, 8.0))
	var data: EnemyBase = AIFixture.staffed([])
	data.staffs.append(entry)
	data.contact_damage = 0
	var caster: Actor = fx.imp(Vector2(FLOOR.x * 1.6, FLOOR.y), data)
	caster.mover.speed = 0.0
	var rings := StrikeRings.new()
	caster.add_child(rings)
	# (Thrown at once and as told, not as its body aims.)
	var staff := entry.staff.duplicate() as StaffBase
	staff.first_wait = 0.0
	staff.wind_up = 0.0
	fx.spells.install_staff(caster.id, 0, StaffKit.foes_staff(fx.spells, entry.cards, staff, ROD.stats.spell_scale))
	var struck: Array[Vector2] = []
	fx.bus.carrier_ended.connect(func(_actor: int, card: StringName, at: Vector2, _way: Vector2, _wide: float, _tint: Color, _look: int) -> void:
		if card == &"thunderbolt":
			struck.append(at))
	# By the place a ring lay whole: how long (s).
	var lay: Dictionary[Vector2, float] = {}
	for i in roundi(7.0 / AIFixture.STEP):
		if i == 0 or i == roundi(1.8 / AIFixture.STEP):
			check(fx.spells.cast_staff(caster.id, 0, caster.place(), Vector2.LEFT, 10000.0) >= 0.0, "a row is thrown")
			# (Its wind-up, which it has none of here, sets them looking.)
			rings._watch = StrikeRings.WATCHES
		fx.projectiles.step(AIFixture.STEP)
		fx.spells.step(AIFixture.STEP)
		for frame in 4:
			rings._process(AIFixture.STEP / 4.0)
		for row in StrikeRings.MOST:
			if rings._of[row] != StrikeRings.Of.NONE and rings._shown[row] >= 1.0:
				lay[rings._goal[row]] = lay.get(rings._goal[row], 0.0) + AIFixture.STEP
	check(struck.size() >= 20, "%d strikes" % struck.size())
	for at in struck:
		var told: float = 0.0
		for place: Vector2 in lay:
			# (Its timer ticks up to one of the fixture's long steps late.)
			if place.distance_to(at) < 16.0:
				told += lay[place]
		check(told >= 0.25, "%s: a ring lay whole at %s for %.2f s" % [entry.staff.display_name, at, told])
	fx.free_all()
