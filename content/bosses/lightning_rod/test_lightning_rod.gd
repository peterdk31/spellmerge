extends "res://tests/support/suite.gd"
## The Lightning Rod's fight (docs/milestones/boss-lightning-rod.md, LR1): its data is sound and found by the
## registry; every staff casts, wastes no card, winds up long enough to read and has its cue; on the real
## autoloads, on its roof: it calls the storm by its clock, each strike that lands on it is a charge and costs
## it no health, at three it lets it all go; a rod that lies there takes the strike and it is dazed; and its
## last phase begins with two charges. In both later phases it leaves a feather standing in the roof that casts on.
##
## This test is the boss's own: deleting its folder deletes it. Its body: test_vane_body.gd.
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const ROD: EnemyBase = preload("res://content/bosses/lightning_rod/lightning_rod.tres")
const TRIAL: StringName = &"roof_trial"
const DT: float = 1.0 / 60.0
## The fights' seed: a run rolls its own, and which attack comes next is by it.
const RUN_SEED: int = 29122026
## Its call's wind-up (seconds): the crow, seen and heard long before the strike.
const CROW: float = 2.0
## The staff it calls with.
const CALL: int = 2
## The staff of its ball lightning in its later phases, and that ball's least radius (px): the feather's sparks are smaller.
const BALL: int = 4
const BALL_WIDE: float = 9.0
## Its feather in the roof: the attack's place in its later profiles.
const VANE: int = 5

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
	var ring: Vector3 = boss.spells.carrier_landing(boss.spells._job_casts.winding_tag(boss.id * SpellLimits.STAFFS + AIAttackPlans.hand_of(_mind(boss), CALL)), boss.id)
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
		var ball: StaffCards = ROD.phases[at].staffs[BALL]
		# (Not by its cue: the squall and St Elmo's Fire wind up with the same one.)
		var hand: Array[int] = [-1]
		check(await _until(func() -> bool:
			hand[0] = AIAttackPlans.hand_of(_mind(boss), BALL)
			return hand[0] >= 0 and boss.caster.is_winding(hand[0]), 30.0), "phase %d: a ball" % at)
		check_equal(ball.cards.has(&"fence"), at == 1, "phase %d: joined" % at)
		# Drawn as large as it hits, from its first moment to its last: it never grows (`OrbLooks`).
		check(not ball.cards.has(&"growth"), "phase %d: it keeps its size" % at)
		var looks: OrbLooks = own(OrbLooks.new()) as OrbLooks
		var many: int = 3 if at == 1 else 1
		check(await _until(func() -> bool:
			looks.step(boss.projectiles.shot_view, 0.016, 1.0)
			return _balls(looks, boss, hand[0]).size() == many, 3.0), "phase %d: %d drawn as balls" % [at, many])
		if many > 1:
			await _until(func() -> bool: return false, 1.5)
			looks.step(boss.projectiles.shot_view, 0.016, 1.0)
			var balls: PackedVector2Array = _balls(looks, boss, hand[0])
			check(balls.size() < 2 or balls[0].distance_to(balls[1]) > BALL_WIDE * 2.0, "with room between them")


## Where its balls are drawn, by `looks`: large ones out of `hand`, which cast them.
func _balls(looks: OrbLooks, boss: Actor, hand: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var view: ShotView = boss.projectiles.shot_view
	for n in looks._slots.size():
		var tag: int = view.get_tag_of(looks._slots[n])
		if looks._rows[n * OrbLooks.STRIDE + 12] >= BALL_WIDE and SpellTag.staff_of(tag) == hand:
			out.append(view.get_position_of(looks._slots[n]))
	return out


## From its second phase on it leaves a feather standing in the roof: that costs it a charge, casts on under its next
## attacks, and spares the rods and itself.
func test_its_feather_casts_on_under_its_next_attacks() -> void:
	var boss: Actor = await _on_the_roof()
	if boss == null:
		return
	check(ROD.staffs.all(func(entry: StaffCards) -> bool: return entry.staff.wind_cue != &"rod_plants"), "none in its first phase")
	boss.phases.begin(0)
	check_equal(boss.sky_call.charges, 1, "its second begins with a charge")
	check(await _until(func() -> bool: return _winds(boss, &"rod_plants"), 6.0), "so it plants one first")
	check_equal(boss.sky_call.charges, 0, "which takes the charge")
	# (Its other attacks may cost it some: everything hurts everything.)
	var spent: Array[float] = [0.0]
	var id: int = boss.id
	var hurt := func(actor: int, amount: float, _at: Vector2, tag: int, _kind: StringName) -> void:
		if (actor == id or _rods().any(func(rod: Actor) -> bool: return rod.id == actor)) and SpellTag.caster_of(tag) == id and SpellTag.staff_of(tag) in [_vane_hand(boss), AIAttackPlans.hand_of(_mind(boss), VANE + 1)]:
			spent[0] += amount
	EventBus.of(root).actor_hurt.connect(hurt)
	var ways := PackedVector2Array()
	var others: Array[int] = [0]
	var stood: Array[int] = [0]
	var warned: Array[int] = [0]
	# What is drawn: its cross where the sparks come from, and the feather that flies there and turns, never in one jump.
	var shed: ShedFeather = boss.get_node("ShedFeather")
	var drawn: Array[Vector2] = [Vector2.INF]
	var leap: Array[float] = [0.0, 0.0]
	await _until(func() -> bool:
		_stand_up()
		if shed._turns.visible:
			var tip: Vector2 = shed._feather.global_transform * (shed._feather.get_rect().get_center())
			leap[0] = maxf(leap[0], tip.distance_to(drawn[0]) if drawn[0].is_finite() else 0.0)
			leap[1] = maxf(leap[1], shed._stand.global_position.distance_to(shed._cross.global_position) if shed._does == ShedFeather.Does.STANDS else 0.0)
			drawn[0] = tip
		if _vane_left(boss) > 0.0:
			stood[0] += 1
			ways.append(boss.spells.cast_way_of(boss.id, _vane_hand(boss)))
			if _mind(boss).state == AIBrain.State.ATTACK and _mind(boss).attack_next != VANE:
				others[0] += 1
			for rod in boss.rod_fences.from:
				warned[0] += int((boss.actors.node_of(rod) as Actor).caster.is_winding(0))
		return stood[0] > 0 and not _vane_left(boss) > 0.0, 14.0)
	check(stood[0] * DT > ROD.phases[0].profile.attack_plans[VANE].stays - 0.2, "it stands for %.1f s" % (stood[0] * DT))
	check(others[0] * DT > 2.0, "the Rod attacks on meanwhile, %.1f s of them" % (others[0] * DT))
	check(warned[0] <= 1, "no fence is warned of meanwhile")
	EventBus.of(root).actor_hurt.disconnect(hurt)
	check_equal(spent[0], 0.0, "and its sparks cost neither it nor the rods anything")
	var most: float = 0.0
	for way in ways:
		most = maxf(most, absf(ways[0].angle_to(way)))
	check(drawn[0].is_finite() and leap[0] < 24.0, "its feather is drawn and never jumps: %.1f px in a frame" % leap[0])
	check_equal(leap[1], 0.0, "it stands on its cross")
	check(await _until(func() -> bool: return shed._does == ShedFeather.Does.NOTHING, 1.5), "and is gone after, all four arms at once")
	check(shed._feathers.all(func(part: VanePart) -> bool: return part.shed == 0.0), "its tail whole again")
	check(most > 0.6 and most < 1.6, "its arms turn, a part of the way round: %.2f" % most)


## The squall is weather and none of its own lightning (`StaffBase.rains`): it blows through every phase, sheds no feather,
## holds no fence back, and no fallen rod ends it.
func test_its_squall_is_weather() -> void:
	var boss: Actor = await _on_the_roof()
	if boss == null:
		return
	var blows: Callable = func() -> bool: return _squall_hand(boss) >= 0 and _mind(boss).stand_left[_squall_hand(boss)] > 0.0
	check(await _until(blows, 6.0), "it blows from the first")
	var shed: ShedFeather = boss.get_node("ShedFeather")
	var fences: RodFences = boss.rod_fences
	var seen: Array[int] = [0, 0]
	await _until(func() -> bool:
		_stand_up()
		seen[0] += int(shed._does != ShedFeather.Does.NOTHING)
		seen[1] += fences.from.size()
		return false, 12.0)
	check_equal(seen[0], 0, "no feather for it")
	check(seen[1] > 0, "and fences meanwhile")
	var rod: Actor = _rods()[0]
	var from: Vector2 = _mind(boss).stand_at[_squall_hand(boss)]
	rod.set_place(from + Vector2(40.0, 0.0))
	rod.state_triggers.enter(&"fallen")
	await _until(func() -> bool: return false, 0.3)
	check(boss.sky_call.runs_off(_mind(boss).stand_at[_squall_hand(boss)]), "a rod lies where a feather would be put out")
	check(blows.call(), "and does not end it")
	boss.phases.begin(0)
	check(await _until(func() -> bool:
		_stand_up()
		return bool(blows.call()) and not fences.from.is_empty(), 25.0), "and fences burn under it")


## Regression: a chimney the storm had struck held a charge, and the next shot at it threw 32 of 100 health at whoever
## stood near. Brick holds none.
func test_a_chimney_holds_no_charge() -> void:
	var boss: Actor = await _on_the_roof()
	if boss == null:
		return
	var chimneys: Array = flow.contents.bodies.filter(func(body: Node) -> bool: return body is Actor and (body as Actor).prop != null and (body as Actor).prop.id == &"roof_chimney")
	check(not chimneys.is_empty(), "the roof has chimneys")
	for chimney: Actor in chimneys:
		check_equal(chimney.prop.stats.resist_lightning, 1.0, "it takes no lightning")


## A small rod that lies by the feather is the lightning's easier way down: it ends at once. None is planted there either.
func test_a_fallen_rod_ends_its_feather() -> void:
	var boss: Actor = await _on_the_roof()
	if boss == null:
		return
	boss.phases.begin(1)
	check(await _until(func() -> bool:
		_stand_up()
		return _vane_left(boss) > 0.0 and _vane_left(boss) < INF, 8.0), "its feather stands")
	await _until(func() -> bool: return false, 1.0)
	var arcs: Array[int] = [0]
	var id: int = boss.id
	var heard := func(by: int, _from: Vector2, _to: Vector2) -> void: arcs[0] += int(by == id)
	EventBus.of(root).discharge_arc.connect(heard)
	var at: Vector2 = boss.spells.cast_origin_of(boss.id, _vane_hand(boss))
	var rods: Array[Actor] = _rods()
	rods.sort_custom(func(one: Actor, other: Actor) -> bool: return one.place().distance_squared_to(at) < other.place().distance_squared_to(at))
	check(rods[1].place().distance_to(at) < boss.sky_call.drains and rods[2].place().distance_to(at) > boss.sky_call.drains, "the two nearest take it: %s" % [rods.map(func(rod: Actor) -> float: return rod.place().distance_to(at))])
	rods[3].state_triggers.enter(&"fallen")
	await _until(func() -> bool: return false, 0.2)
	check(_vane_left(boss) > 0.0, "one that falls farther off does not")
	rods[1].state_triggers.enter(&"fallen")
	check(await _until(func() -> bool: return not _vane_left(boss) > 0.0, 0.1), "a rod that falls takes it")
	EventBus.of(root).discharge_arc.disconnect(heard)
	check_equal(arcs[0], 1, "with one arc")
	var shed: ShedFeather = boss.get_node("ShedFeather")
	check(await _until(func() -> bool: return shed._bolt.visible, 0.2) and shed._went == rods[1].place(), "drawn as a bolt out of the feather into that rod")
	check(await _until(func() -> bool: return shed._burnt >= 1.0, 1.0) and shed._turns.visible, "which goes dark where it stands")
	check(await _until(func() -> bool: return shed._does == ShedFeather.Does.NOTHING, 1.5) and signf(shed._turns.rotation) == signf(rods[1].place().x - at.x), "and falls that way")
	boss.sky_call.charges = 2
	var plan: AttackPlan = _mind(boss).profile.attack_plans[VANE]
	check(not AIStands.serves(_mind(boss), plan), "none is planted where one lies")
	_stand_up()
	check(AIStands.serves(_mind(boss), plan), "but as they stand")


## A body that rests as its feather stands (a far room of a run) wakes with its tail whole and the feather where it stood, and
## what puts it out is still seen.
func test_its_feather_stands_there_as_it_wakes() -> void:
	var boss: Actor = await _on_the_roof()
	if boss == null:
		return
	boss.phases.begin(1)
	var shed: ShedFeather = boss.get_node("ShedFeather")
	check(await _until(func() -> bool:
		_stand_up()
		return shed._does == ShedFeather.Does.STANDS, 8.0), "its feather stands")
	var part: VanePart = shed._part
	check(part != null and part.shed > 0.9, "out of its tail")
	var shaken: Array[float] = [0.0]
	await _until(func() -> bool:
		_stand_up()
		shaken[0] = maxf(shaken[0], absf(shed._shaken))
		return false, 0.6)
	check(shaken[0] > 0.02, "it shivers as it casts: %.3f" % shaken[0])
	check(await _until(func() -> bool:
		_stand_up()
		return shed._age > ShedFeather.REGROWS.y, 2.0) and shed._does == ShedFeather.Does.STANDS and part.shed == 0.0, "its tail has grown another meanwhile")
	part.shed = 0.5
	boss.actors.set_dormant(boss.id, true)
	boss.rest()
	check_equal(part.shed, 0.0, "resting, its tail is whole")
	await physics_frame
	boss.actors.set_dormant(boss.id, false)
	boss.unrest()
	var flew: Array[bool] = [false]
	var least: Array[float] = [1.0]
	check(await _until(func() -> bool:
		_stand_up()
		flew[0] = flew[0] or shed._does == ShedFeather.Does.WAITS or shed._does == ShedFeather.Does.FLIES
		if shed._does == ShedFeather.Does.STANDS:
			least[0] = minf(least[0], shed._turns.modulate.a)
		return shed._does == ShedFeather.Does.STANDS and shed._turns.modulate.a >= 1.0, 1.5), "awake, it stands there again")
	check(not flew[0] and least[0] < 0.2, "seen little by little, and it does not fly out once more")
	check_equal(part.shed, 0.0, "its tail still whole")
	var at: Vector2 = boss.spells.cast_origin_of(boss.id, _vane_hand(boss))
	var rods: Array[Actor] = _rods()
	rods.sort_custom(func(one: Actor, other: Actor) -> bool: return one.place().distance_squared_to(at) < other.place().distance_squared_to(at))
	rods[0].state_triggers.enter(&"fallen")
	check(await _until(func() -> bool: return shed._bolt.visible, 0.3), "and the bolt is seen as it is put out")


## A new phase ends its planting as the feather flies: it lands where it was going and falls over, never in one jump.
func test_a_new_phase_ends_its_flight_without_a_jump() -> void:
	var boss: Actor = await _on_the_roof()
	if boss == null:
		return
	boss.phases.begin(0)
	var shed: ShedFeather = boss.get_node("ShedFeather")
	check(await _until(func() -> bool: return shed._does == ShedFeather.Does.FLIES and shed._age > 0.2, 8.0), "its feather flies")
	boss.phases.begin(1)
	var last: Array = [shed._feather.global_position, shed._shade.global_position, shed._shade.modulate.a]
	var leap: Array[float] = [0.0, 0.0, 0.0]
	check(await _until(func() -> bool:
		if not shed._turns.visible:
			return true
		var now: Array = [shed._feather.global_position, shed._shade.global_position, shed._shade.modulate.a]
		leap[0] = maxf(leap[0], (now[0] as Vector2).distance_to(last[0] as Vector2))
		leap[1] = maxf(leap[1], (now[1] as Vector2).distance_to(last[1] as Vector2))
		leap[2] = maxf(leap[2], absf(float(now[2]) - float(last[2])))
		last.assign(now)
		return false, 2.5), "and is gone")
	check(leap[0] < 24.0 and leap[1] < 24.0 and leap[2] < 0.15, "it, its shadow and how dark that is go smoothly: %s" % [leap])
	check(shed._foot.distance_to(last[0] as Vector2) < 24.0, "it fell over where it landed")


## Nobody is ever shut in between its arms, the squall and a fence: from every place of the roof as its first spark leaves there is a
## walk at a wizard's pace over open roof, till its last one is gone, that neither touches. (Its fences are driven as hard
## as they come.)
func test_every_place_has_a_way_through_its_arms() -> void:
	var boss: Actor = await _on_the_roof()
	if boss == null:
		return
	var wizard := flow.get_wizard(0) as Actor
	var fences: RodFences = boss.rod_fences
	fences.every = PackedFloat32Array([0.1])
	var burnt: Array[int] = [0]
	for feather in 4:
		if feather % 2 == 0:
			@warning_ignore("integer_division")
			boss.phases.begin(feather / 2)
		# (A fence burns as it is planted, if ever one can.)
		check(await _until(func() -> bool:
			_stand_up()
			boss.sky_call.charges = 1
			return _vane_left(boss) > 0.0 and not _sparks(boss).is_empty(), 40.0), "its feather casts")
		var grid: RoomGrid = boss.projectiles.grid()
		var walk := Walk.new(grid, grid.place_rect(grid.place_at(boss.place())), wizard)
		if feather == 0:
			# (It does tell a cage: four walls of fence that close in.)
			var cage := Walk.new(grid, walk._room, wizard)
			var mid: Vector2 = boss.spells.cast_origin_of(boss.id, _vane_hand(boss))
			for near: float in [80.0, 40.0, 0.0]:
				var ends := PackedVector2Array([Vector2(-near, -near), Vector2(near, -near), Vector2(near, near), Vector2(-near, near)])
				var around: Array[PackedVector2Array] = []
				for n in 4:
					around.append(PackedVector2Array([mid + ends[n], mid + ends[(n + 1) % 4]]))
				cage.look([] as Array[Vector3], around, 20.0)
			check(cage.places() > 1000 and cage.shut_in() > 0, "a cage shuts %d of %d in" % [cage.shut_in(), cage.places()])
		var ticks: Array[int] = [0]
		await _until(func() -> bool:
			_stand_up()
			var sparks: Array[Vector3] = _sparks(boss)
			if ticks[0] % walk.every == 0:
				var lines: Array[PackedVector2Array] = _burning(boss)
				burnt[0] += int(not lines.is_empty())
				walk.look(sparks + _gusts(boss), lines, wizard.hurtbox.size.length() * 0.5)
			ticks[0] += 1
			return sparks.is_empty() and not _vane_left(boss) > 0.0, 20.0)
		check(walk.looks.size() * walk.every * DT > 5.0, "its sparks are followed for %.1f s" % (walk.looks.size() * walk.every * DT))
		check_equal(walk.shut_in(), 0, "places with no way out, of %d" % walk.places())
	check(burnt[0] > 0, "fences burnt meanwhile")


## The sparks of its feather in the air: where, and how wide they hit.
func _sparks(boss: Actor) -> Array[Vector3]:
	return _shots(boss, [_vane_hand(boss), AIAttackPlans.hand_of(_mind(boss), VANE + 1)])


## The squall's gusts in the air.
func _gusts(boss: Actor) -> Array[Vector3]:
	return _shots(boss, range(boss.caster.staff_count).filter(func(hand: int) -> bool: return boss.caster.staff_of(hand) != null and boss.caster.staff_of(hand).rains))


## The shots the hands `hands` have in the air: where, and how wide they hit.
func _shots(boss: Actor, hands: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var view: ShotView = boss.projectiles.shot_view
	for slot in view.slot_high():
		var tag: int = view.get_tag_of(slot)
		if view.is_alive(slot) and SpellTag.caster_of(tag) == boss.id and SpellTag.staff_of(tag) in hands:
			var at: Vector2 = view.get_position_of(slot)
			out.append(Vector3(at.x, at.y, view.get_radius_of(slot)))
	return out


## The fences that burn now, end to end.
func _burning(boss: Actor) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for n in boss.rod_fences.from.size():
		var one := boss.actors.node_of(boss.rod_fences.from[n]) as Actor
		if one.caster.is_holding(0) and not one.caster.is_winding(0):
			out.append(PackedVector2Array([one.place(), (boss.actors.node_of(boss.rod_fences.to[n]) as Actor).place()]))
	return out


## The places of a room, look by look, at which nothing hits; and from how many of the first there is no walk through all.
class Walk:
	const CELL: float = 8.0
	## Half a fence's width (px).
	const FENCE: float = 8.0
	var every: int = 1
	var looks: Array[PackedByteArray] = []
	var _room: Rect2
	var _wide: int
	var _high: int
	## 1 where a wizard may be hit and stand under it: no wall, no prop's ground, no pit.
	var _open := PackedByteArray()

	func _init(grid: RoomGrid, room: Rect2, wizard: Actor) -> void:
		_room = room
		_wide = floori(room.size.x / CELL)
		_high = floori(room.size.y / CELL)
		# (Slanting it walks a cell across and one down: so slowly that this too is within its pace.)
		every = ceili(CELL * sqrt(2.0) / wizard.mover.speed * 60.0)
		for y in _high:
			for x in _wide:
				_open.append(int(not grid.circle_blocked(_room.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL - wizard.hurtbox.offset, wizard.footprint.radius, true)))

	func places() -> int:
		return _open.count(1)

	func look(sparks: Array[Vector3], fences: Array[PackedVector2Array], own: float) -> void:
		var free: PackedByteArray = _open.duplicate()
		for spark in sparks:
			_shut(free, Vector2(spark.x, spark.y), Vector2(spark.x, spark.y), spark.z + own)
		for fence in fences:
			_shut(free, fence[0], fence[1], FENCE + own)
		looks.append(free)

	func _shut(free: PackedByteArray, from: Vector2, to: Vector2, far: float) -> void:
		var box: Rect2 = Rect2(from, Vector2.ZERO).expand(to).grow(far)
		var least := Vector2i(((box.position - _room.position) / CELL).floor()).max(Vector2i.ZERO)
		var most := Vector2i(((box.end - _room.position) / CELL).ceil()).min(Vector2i(_wide, _high))
		for y in range(least.y, most.y):
			for x in range(least.x, most.x):
				var at: Vector2 = _room.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL
				if Geometry2D.get_closest_point_to_segment(at, from, to).distance_to(at) < far:
					free[y * _wide + x] = 0

	## Told backwards: a place is good at a look if it is free then and it or one beside it is good at the next.
	func shut_in() -> int:
		if looks.is_empty():
			return places()
		var good: PackedByteArray = looks[-1]
		for n in range(looks.size() - 2, -1, -1):
			var now: PackedByteArray = looks[n].duplicate()
			for at in now.size():
				if now[at] != 0 and good[at] == 0 and not _beside(good, at):
					now[at] = 0
			good = now
		var lost: int = 0
		for at in good.size():
			lost += int(looks[0][at] != 0 and good[at] == 0)
		return lost

	func _beside(good: PackedByteArray, at: int) -> bool:
		var x: int = at % _wide
		@warning_ignore("integer_division")
		var y: int = at / _wide
		for down in range(maxi(y - 1, 0), mini(y + 2, _high)):
			for across in range(maxi(x - 1, 0), mini(x + 2, _wide)):
				if good[down * _wide + across] != 0:
					return true
		return false


func _mind(boss: Actor) -> AIBrain:
	return (boss.controller as AIController).brain


## The hand its squall blows from, or -1.
func _squall_hand(boss: Actor) -> int:
	for hand in boss.caster.staff_count:
		if boss.caster.staff_of(hand) != null and boss.caster.staff_of(hand).rains:
			return hand
	return -1


## The hand its feather is cast by, and the seconds that still stands (0: none does).
func _vane_hand(boss: Actor) -> int:
	return AIAttackPlans.hand_of(_mind(boss), VANE)


func _vane_left(boss: Actor) -> float:
	var hand: int = _vane_hand(boss)
	return _mind(boss).stand_left[hand] if hand >= 0 else 0.0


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
	(root.get_node("Tick") as TickScript).sim.run_seed = RUN_SEED
	var boss: Actor = _boss()
	check(boss != null and _rods().size() == 4, "the roof, the Rod and its four small rods")
	if boss != null:
		(flow.get_wizard(0) as Actor).health.invincible = true
	return boss


func _on_hurt(actor: int, amount: float, _at: Vector2, tag: int, _kind: StringName) -> void:
	var boss: Actor = _boss()
	if boss != null and actor == boss.id and SpellTag.caster_of(tag) == boss.id and SpellTag.staff_of(tag) == AIAttackPlans.hand_of(_mind(boss), CALL):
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
	for cue: StringName in [&"rod_ball", &"rod_burst", &"rod_call", &"rod_clap", &"rod_fence", &"rod_fork", &"rod_plants", &"rod_feather_lands", &"rod_feather_drains", SkyStrikes.STRUCK_CUE, ROD.boss_intro.dark_cue, ROD.boss_intro.reveal_cue]:
		ids.append((registry.get_resource(&"cues", cue) as CueBase).sound)
	for id: StringName in ids:
		check(id != &"" and registry.get_sound(id) != null, "%s is there" % id)
