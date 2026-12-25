extends "res://tests/support/relic_rig.gd"
## The self and team wards (run loop RL7c, docs/milestones/run-loop.md, "Relics"): what a relic's holder
## casts passes through the holder (Hollow Mantle) or through every other seat's wizard (Kindred Braid),
## with no damage, status, push or hit, so their triggers never fire there. Who cast is kept for every
## kind of effect: a shot's and a blast's caster (the projectile manager's masks, `hits_of`), the
## ground's, a reaction's and a static charge's (Combat, `_passes`, `_static_by`). Each self-hitting
## cast is played twice: without the relic (it does hit its caster, so the test is not empty) and with
## it. The pass is DERIVED from the relics bag and comes back after a snapshot; homing and auto-aim
## never pick a body their spell would pass through. Real wizards, real cards (the relic rig).
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const SELF: StringName = &"hollow_mantle"
const TEAM: StringName = &"kindred_braid"

## Casts that hit their own caster (each checked to, below), by carrier and element: shots that come
## back, a blast round the caster, a chain, and an `on hit` trigger's payload.
const SELF_HITS: Array = [
	[&"return", &"bolt"],
	[&"fire", &"return", &"bolt"],
	[&"frost", &"return", &"bolt"],
	[&"lightning", &"return", &"bolt"],
	[&"water", &"return", &"bolt"],
	[&"oil", &"return", &"bolt"],
	[&"void", &"return", &"bolt"],
	[&"storm", &"return", &"bolt"],
	[&"fire", &"blast", &"pulse"],
	[&"frost", &"blast", &"pulse"],
	[&"lightning", &"blast", &"pulse"],
	[&"fire", &"blast", &"hammer"],
	[&"fire", &"blast", &"leap"],
	[&"fire", &"blast", &"point_blank", &"bolt"],
	[&"lightning", &"chain", &"return", &"bolt"],
	[&"frost", &"return", &"on_hit", &"bolt", &"fire", &"nova", &"bolt"],
]


func _fresh() -> void:
	_world.free_all()
	_world = Fixture.new(root)


func _as_cards(combo: Array) -> Array[StringName]:
	var cards: Array[StringName] = []
	cards.assign(combo)
	return cards


func test_the_self_ward_spares_its_holder_from_every_self_hitting_cast() -> void:
	for combo: Array in SELF_HITS:
		var bare: Actor = _wizard(_as_cards(combo))
		var hit: Dictionary = _watch(bare)
		_cast_out(bare)
		check(not _untouched(hit), "%s hits its caster without the mantle: %s" % [combo, _landed_on(hit)])
		_fresh()
		var body: Actor = _wizard(_as_cards(combo), SELF)
		var seen: Dictionary = _watch(body)
		var knocked: Array = [false]
		_world.bus.hit_landed.connect(func(_by: int, target: Node, _amount: int, _at: Vector2, _kind: StringName, _shot: int, _card: StringName) -> void:
			if target == body:
				knocked[0] = true)
		_cast_out(body)
		check_equal(_landed_on(seen), [0, 0, 0.0], "%s passes through its holder" % [combo])
		check(_world.combat._knock[_world.combat.actor_of(body)] == Vector2.ZERO, "%s pushes it nowhere" % [combo])
		_fresh()


func test_its_own_triggers_never_fire_on_its_holder() -> void:
	# The bolt comes back; on a hit it fires a nova. Through the holder there is no hit: no nova.
	var cards: Array[StringName] = [&"frost", &"return", &"on_hit", &"bolt", &"fire", &"nova", &"bolt"]
	var bare: Actor = _wizard(cards)
	var bare_shots: int = int(_shots_of_cast(bare)[0])
	_fresh()
	var body: Actor = _wizard(cards, SELF)
	var shots: int = int(_shots_of_cast(body)[0])
	check(bare_shots > 1, "without the mantle the bolt hits its caster and the nova fires (%d shots)" % bare_shots)
	check_equal(shots, 1, "with it the bolt alone: its `on hit` never fires on its holder")


func test_burning_ground_its_holder_lit_spares_them() -> void:
	for relic: StringName in [&"", SELF]:
		var body: Actor = _wizard([&"fire", &"pool"], relic)
		check(body.caster.cast(0), "it casts")
		_world.run(16, false)
		var pool: int = -1
		for slot in _world.projectiles._high:
			if _world.projectiles.is_alive(slot) and _world.projectiles.get_actor_of(slot) == body.id:
				pool = slot
		check(pool >= 0, "its pool lies")
		if pool < 0:
			return
		# It walks into its own burning pool.
		body.set_place(_world.projectiles._pos[pool])
		var seen: Dictionary = _watch(body)
		_world.run(32, false)
		if relic == &"":
			check(not _untouched(seen), "without the mantle its burning pool burns it: %s" % [_landed_on(seen)])
		else:
			check_equal(_landed_on(seen), [0, 0, 0.0], "with it its burning pool passes it by")
		_fresh()


func test_a_reaction_its_holder_sets_off_passes_through_them() -> void:
	for relic: StringName in [&"", SELF]:
		var body: Actor = _wizard([&"bolt"], relic)
		var foe: Node2D = _foe(body.global_position + body.body_offset + Vector2(0.0, 24.0))
		check(_world.combat.apply_status(-1, foe, &"burn", 4.0, 2.0), "the foe burns")
		var seen: Dictionary = _watch(body)
		var hurt_foe: Dictionary = _watch(foe)
		# Lightning on a burning foe: Overload, a burst round it, its holder inside it.
		_world.bus.floor_strike_requested.emit(body.id, foe, &"lightning", 5.0, 0)
		check(not _untouched(hurt_foe), "the foe is struck")
		if relic == &"":
			check(not _untouched(seen), "without the mantle the burst reaches its holder: %s" % [_landed_on(seen)])
		else:
			check_equal(_landed_on(seen), [0, 0, 0.0], "with it the burst passes it by")
		_fresh()


func test_a_charge_its_holder_put_on_discharges_past_them() -> void:
	for relic: StringName in [&"", SELF]:
		var body: Actor = _wizard([&"bolt"], relic)
		var foe: Node2D = _foe(body.global_position + body.body_offset + Vector2(0.0, 30.0))
		check(_world.combat.apply_status(body.id, foe, &"static", 4.0, 100.0), "its holder charges the foe")
		var seen: Dictionary = _watch(body)
		# Anyone's hit on the charged foe discharges it at one body near, whoever it is: its holder too.
		_world.bus.floor_strike_requested.emit(-1, foe, &"void", 10.0, 0)
		if relic == &"":
			check(not _untouched(seen), "without the mantle the discharge arcs into its holder: %s" % [_landed_on(seen)])
		else:
			check_equal(_landed_on(seen), [0, 0, 0.0], "with it the arc passes it by")
		_fresh()


func test_a_status_or_floor_strike_sent_as_its_holders_never_lands() -> void:
	var body: Actor = _wizard([&"bolt"], SELF)
	var seen: Dictionary = _watch(body)
	check(not _world.combat.apply_status(body.id, body, &"burn", 2.0, 4.0), "its own burn does not take")
	_world.bus.status_requested.emit(body.id, body, &"chill", 2.0, 30.0)
	_world.bus.floor_strike_requested.emit(body.id, body, &"fire", 5.0, 0)
	check_equal(_landed_on(seen), [0, 0, 0.0], "nothing of its own lands")
	_world.bus.floor_strike_requested.emit(-1, body, &"fire", 5.0, 0)
	check(not _untouched(seen), "another's still does")


## The 4-player room: seat 0 holds the team ward and casts a blast round itself, its allies close by.
func _room(relic: StringName) -> Array:
	var body: Actor = _wizard([&"fire", &"blast", &"pulse"], relic)
	var allies: Array[Actor] = []
	var spots: Array[Vector2] = [Vector2(-16.0, 0.0), Vector2(16.0, 0.0), Vector2(0.0, -14.0)]
	for seat in range(1, 4):
		allies.append(_wizard([&"fire", &"blast", &"pulse"], &"", seat, spots[seat - 1]))
	var foe: Node2D = _foe(body.global_position + body.body_offset + Vector2(0.0, 18.0))
	return [body, allies, foe]


func test_the_team_ward_in_a_four_player_room() -> void:
	# Without it: friendly fire stays on, every ally in the blast is hurt.
	var bare: Array = _room(&"")
	var bare_allies: Array[Dictionary] = []
	for ally: Actor in bare[1]:
		bare_allies.append(_watch(ally))
	_cast_out(bare[0] as Actor, 1.0)
	for n in bare_allies.size():
		check(not _untouched(bare_allies[n]), "without the braid ally %d is hurt: %s" % [n + 1, _landed_on(bare_allies[n])])
	_fresh()
	var room: Array = _room(TEAM)
	var body: Actor = room[0]
	var mine: Dictionary = _watch(body)
	var foe: Dictionary = _watch(room[2] as Node2D)
	var allies: Array[Dictionary] = []
	for ally: Actor in room[1]:
		allies.append(_watch(ally))
	_cast_out(body, 1.0)
	for n in allies.size():
		check_equal(_landed_on(allies[n]), [0, 0, 0.0], "with it the blast passes through ally %d" % (n + 1))
	check(not _untouched(mine), "its holder is still hit by its own blast: %s" % [_landed_on(mine)])
	check(not _untouched(foe), "and the foe: %s" % [_landed_on(foe)])


func test_an_allys_spells_still_hit_the_team_wards_holder() -> void:
	var room: Array = _room(TEAM)
	var body: Actor = room[0]
	var ally: Actor = (room[1] as Array)[0]
	var mine: Dictionary = _watch(body)
	_cast_out(ally, 1.0)
	check(not _untouched(mine), "the braid spares the team from its holder's spells, not its holder from theirs: %s" % [_landed_on(mine)])


func test_the_pass_is_derived_and_comes_back_after_a_snapshot() -> void:
	var body: Actor = _wizard([&"fire", &"return", &"bolt"])
	var hash_bare: int = SimHash.of(_world.projectiles)
	body.inventory.add(ItemStack.of(ItemKinds.RELIC, SELF, 1))
	body.inventory.add(ItemStack.of(ItemKinds.RELIC, TEAM, 1))
	check_equal(_world.projectiles.passed_by(body.id), ManagerScript.SEAT_LAYERS, "both: every seat's layer")
	check_equal(SimHash.of(_world.projectiles), hash_bare, "DERIVED: not in the manager's hash")
	var areas: Dictionary = {"caster": body.caster, "inventory": body.inventory, "spells": _world.spells, "projectiles": _world.projectiles, "combat": _world.combat}
	var snapshot: Snapshot = Snapshot.take(areas)
	# Forgotten as a fresh machine would have it, then restored: told again from the bag.
	_world.projectiles.set_pass_through(body.id, false, false)
	check_equal(_world.projectiles.passed_by(body.id), 0, "forgotten")
	var problems: PackedStringArray = snapshot.restore(areas)
	check(problems.is_empty(), "restored: %s" % [problems])
	check_equal(_world.projectiles.passed_by(body.id), ManagerScript.SEAT_LAYERS, "restored: told again from the bag")
	var seen: Dictionary = _watch(body)
	_cast_out(body)
	check_equal(_landed_on(seen), [0, 0, 0.0], "and its returning bolt passes through it")


func test_homing_and_auto_aim_never_pick_a_body_the_spell_passes_through() -> void:
	var body: Actor = _wizard([&"homing", &"bolt"])
	var other: Actor = _wizard([&"bolt"], &"", 1, Vector2(0.0, 60.0))
	# The ally turned against the party (a charm, a possession): the enemies' team, its seat's body still.
	_world.table.set_driver(other.id, ActorsScript.TEAM_ENEMIES, ActorsScript.NONE)
	_world.run(1, false)
	var from: Vector2 = body.global_position + body.body_offset
	var aimed: Vector2 = _world.projectiles.homing_point(body.id, from, Vector2.DOWN, PI, ManagerScript.ACTOR_LAYERS, 200.0, 0, 7)
	check(aimed.is_finite(), "with no ward homing picks the turned ally")
	check(_world.spells.pick_target(body.id, from, 200.0).is_finite(), "and so does auto-aim")
	body.inventory.add(ItemStack.of(ItemKinds.RELIC, TEAM, 1))
	aimed = _world.projectiles.homing_point(body.id, from, Vector2.DOWN, PI, ManagerScript.ACTOR_LAYERS, 200.0, 0, 7)
	check(not aimed.is_finite(), "with the braid homing passes it over")
	check(not _world.spells.pick_target(body.id, from, 200.0).is_finite(), "and so does auto-aim")


func test_a_beam_passes_through_an_ally_to_the_foe_behind() -> void:
	# A beam's rays (walked together where the kernel can, `ray_walks`; one by one for a caster that
	# passes through a body), cast through an ally at a foe behind it.
	for relic: StringName in [&"", TEAM]:
		var body: Actor = _wizard([&"lightning", &"beam"], relic)
		var ally: Actor = _wizard([&"bolt"], &"", 1, Vector2(0.0, 40.0))
		var foe: Node2D = _foe(Vector2(0.0, 90.0))
		var theirs: Dictionary = _watch(ally)
		var struck: Dictionary = _watch(foe)
		_cast_out(body, 1.0)
		if relic == &"":
			check(not _untouched(theirs), "without the braid the beam strikes the ally: %s" % [_landed_on(theirs)])
		else:
			check_equal(_landed_on(theirs), [0, 0, 0.0], "with it the beam passes through the ally")
			check(not _untouched(struck), "and strikes the foe behind: %s" % [_landed_on(struck)])
		_fresh()


func test_a_heal_passes_through_an_ally_too() -> void:
	# The full sense (the owner's design: "no damage, status, knockback or hit"): a mend bolt is a hit,
	# so a team ward's holder cannot mend its allies with it. Pinned here; an open question for the owner.
	for relic: StringName in [&"", TEAM]:
		var body: Actor = _wizard([&"mend", &"bolt"], relic)
		var ally: Actor = _wizard([&"bolt"], &"", 1, Vector2(0.0, 60.0))
		_world.hurt(ally, 20)
		var low: float = ally.health.health
		_cast_out(body, 1.0)
		if relic == &"":
			check(ally.health.health > low, "without the braid the mend bolt heals the ally")
		else:
			check_equal(ally.health.health, low, "with it the mend bolt passes through the ally")
		_fresh()
