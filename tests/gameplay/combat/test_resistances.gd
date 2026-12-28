extends "res://tests/support/suite.gd"
## What a body resists and is weak to (docs/milestones/resistances.md): one number each for fire, frost
## and lightning (`ActorStats.resist_fire` and its like, the body's own in `Stats.resist`). It shortens
## the element's status and lessens its damage, by half as much and never more than a quarter; below 0
## it is a weakness, longer and more by the whole of it. One place works it out (Combat's
## `_element_times`) for every kind of hit; a mixed hit feels only its element's part.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const STAFF: StaffBase = preload("res://content/wizard/staffs/dev/dev.tres")
const CombatScript := preload("res://gameplay/combat/combat.gd")

const FIRE: int = CombatScript.ST_BURN
const FROST: int = CombatScript.ST_CHILL
const LIGHTNING: int = CombatScript.ST_STATIC

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


func _target(at: Vector2 = Vector2(60.0, 0.0)) -> Actor:
	var body: Actor = _world.actor(at, [&"health", &"hurtbox", &"mover"], Fixture.Scripted.new())
	body.health.max_health = 1000.0
	body.health.reset(1000.0)
	body.downable = true
	return body


## A hit for 10 of `elements`, with no status of its own.
func _profile(elements: Array[StringName]) -> HitProfile:
	var profile := HitProfile.new()
	profile.damage = 10.0
	profile.element_ids = elements
	profile.element_id = elements[0] if not elements.is_empty() else &""
	return profile


## What a hit of `profile` takes from `body`.
func _lost(body: Actor, profile: HitProfile) -> float:
	var before: float = body.health.health
	_world.combat._apply_spell(-1, _world.combat._row_of(body), body.global_position, profile, &"shot")
	return before - body.health.health


func test_the_damage_rule() -> void:
	check_equal(ActorStats.damage_times(0.0), 1.0, "nothing resisted")
	check(is_equal_approx(ActorStats.damage_times(0.3), 0.85), "0.3 takes 15 % off")
	check(is_equal_approx(ActorStats.damage_times(0.5), 0.75), "0.5 a quarter")
	check(is_equal_approx(ActorStats.damage_times(1.0), 0.75), "and no resistance more than that")
	check(is_equal_approx(ActorStats.damage_times(-0.25), 1.25), "a weakness counts whole")


func test_each_element_has_its_own_number() -> void:
	var body: Actor = _target()
	body.stats.resist[FIRE] = 0.4
	body.stats.resist[FROST] = -0.25
	check(is_equal_approx(_lost(body, _profile([&"fire"])), 8.0), "fire is resisted")
	check(is_equal_approx(_lost(body, _profile([&"frost"])), 12.5), "frost is its weak spot")
	check(is_equal_approx(_lost(body, _profile([&"lightning"])), 10.0), "lightning as ever")
	check(is_equal_approx(_lost(body, _profile([&"storm"])), 10.0), "an element with no number too")
	check(is_equal_approx(_lost(body, _profile([])), 10.0), "and a plain hit")


func test_a_mixed_hit_feels_only_its_elements_part() -> void:
	var body: Actor = _target()
	body.stats.resist[FIRE] = 0.4
	check(is_equal_approx(_lost(body, _profile([&"fire", &"storm"])), 9.0), "half of it is fire")
	body.stats.resist[FROST] = -0.2
	check(is_equal_approx(_lost(body, _profile([&"fire", &"frost"])), 10.0), "a resistance and a weakness together")


func test_a_burn_is_shorter_and_its_ticks_smaller() -> void:
	var body: Actor = _target()
	var plain: Actor = _target(Vector2(0.0, 200.0))
	body.stats.resist[FIRE] = 0.5
	for one: Actor in [body, plain]:
		_world.combat.apply_status(-1, one, CombatScript.BURN, 4.0, 5.0)
	for i in 60 * 5:
		_world.combat.step(1.0 / 60.0)
	var whole: float = 1000.0 - plain.health.health
	check(whole >= 19.0, "a plain body burns for all of it (%.1f)" % whole)
	var burnt: float = 1000.0 - body.health.health
	check(absf(burnt - whole * 0.5 * 0.75) <= 1.0, "half as long, each tick three quarters (%.2f)" % burnt)


func test_a_weakness_lengthens_the_status() -> void:
	var body: Actor = _target()
	body.stats.resist[FROST] = -0.25
	_world.combat.apply_status(-1, body, CombatScript.CHILL, 4.0, 30.0)
	check(is_equal_approx(_world.combat.status_left(body, CombatScript.CHILL), 5.0), "a chill a quarter longer")
	for i in 2:
		_world.combat.apply_status(-1, body, CombatScript.CHILL, 4.0, 30.0)
	check(is_equal_approx(_world.combat.status_left(body, CombatScript.FREEZE), CombatScript.FREEZE_TIME * 1.25), "and a freeze")


func test_a_reaction_and_a_discharge_too() -> void:
	var body: Actor = _target()
	body.stats.resist[FIRE] = 0.4
	body.stats.resist[LIGHTNING] = -0.4
	var row: int = _world.combat._row_of(body)
	var overload := ReactionRow.new()
	overload.status_id = CombatScript.BURN
	overload.element_id = &"lightning"
	var bits: int = CombatScript._reaction_wards(overload)
	check(is_equal_approx(_world.combat._element_times(row, null, bits), 1.1), "fire and lightning: the mean of the two")
	check(is_equal_approx(_world.combat._element_times(row, null, CombatScript.DISCHARGE_WARDS), 1.4), "a discharge is lightning")
	check_equal(_world.combat._element_times(row, null, 0), 1.0, "a contact or a slam is no element's")


func test_its_number_is_told_as_resisted_or_weak() -> void:
	var body: Actor = _target()
	body.stats.resist[FIRE] = 0.4
	body.stats.resist[FROST] = -0.25
	var told: Array[float] = []
	var which: Array[StringName] = []
	var bits: Array[int] = []
	body.damaged.connect(func(_by: int, _amount: float, _element: StringName) -> void:
		told.append(body.stats.told_times)
		which.append(body.stats.told_element())
		bits.append(body.stats.told_elements))
	_lost(body, _profile([&"fire"]))
	_lost(body, _profile([&"lightning"]))
	_lost(body, _profile([&"fire", &"frost"]))
	_lost(body, _profile([&"storm", &"fire"]))
	check(is_equal_approx(told[0], 0.8), "a resisted hit says so")
	check_equal(told[1], 1.0, "a plain one says nothing")
	check_equal(which, [&"fire", &"", &"frost", &"fire"] as Array[StringName], "the element that made it so, the hit's first or not")
	check_equal(bits, [1, 0, 3, 1] as Array[int], "each of its elements it resists or is weak to, for the boss's bar")
	check_equal([body.stats.told_times, body.stats.told_elements], [1.0, 0], "and it is put back")


func test_merged_hits_never_think_a_resisting_body_dead() -> void:
	var body: Actor = _target()
	var room := HitRoom.new()
	_world.combat._on_hit_room_asked(body, room)
	check_equal(room.health, 1000.0, "with no resistance, its health")
	body.stats.resist[FROST] = -1.0
	room.clear()
	_world.combat._on_hit_room_asked(body, room)
	check_equal(room.health, 1000.0, "a weakness leaves it so")
	body.stats.resist[FIRE] = 0.5
	room.clear()
	_world.combat._on_hit_room_asked(body, room)
	check(is_equal_approx(room.health * 0.75, 1000.0), "room for the hits it takes least of")


func test_data_gives_it_and_a_body_with_none_has_none() -> void:
	var data := EnemyBase.new()
	data.id = &"test_cold"
	data.max_health = 10.0
	data.stats = ActorStats.new()
	data.stats.resist_fire = -0.25
	data.stats.resist_frost = 0.5
	data.stats.resist_lightning = 0.2
	check_equal(data.stats.problems(), PackedStringArray(), "a weakness is sound data")
	var body := Actor.new()
	body.data = data
	body.add_child(Health.new())
	_world.add(body, Vector2.ZERO)
	check_equal([body.stats.resist[FIRE], body.stats.resist[FROST], body.stats.resist[LIGHTNING]], [-0.25, 0.5, 0.2], "the body's own")
	check(body.stats.has_elements() and body.stats.at_rest(), "as its data made it")
	check(not _target().stats.has_elements(), "a body whose data names none")
	data.stats.resist_fire = -1.5
	check_equal(data.stats.problems().size(), 1, "beyond -1 is a mistake")


## A player has the three numbers, at 0: nothing sets them yet (the owner, 2026-12-28).
func test_a_wizard_has_them_at_nothing() -> void:
	var wizard := own((load("res://content/wizard/base/wizard.tscn") as PackedScene).instantiate()) as Actor
	_world.add(wizard, Vector2.ZERO)
	check(wizard.stats != null and not wizard.stats.has_elements(), "0, 0 and 0")
	wizard.stats.resist[FIRE] = 0.5
	check(is_equal_approx(wizard.stats.times_of(&"fire"), 0.75), "and it is ready to have them")


## A listener that hits the body again inside the hit being told leaves that one as it was for the rest.
func test_a_hit_inside_a_hit_leaves_the_outer_ones_word() -> void:
	var body: Actor = _target()
	body.stats.resist[FIRE] = 0.4
	var told: Array[float] = []
	var again: Array[bool] = [true]
	body.damaged.connect(func(_by: int, _amount: float, _element: StringName) -> void:
		if again[0]:
			again[0] = false
			_lost(body, _profile([&"storm"]))
			told.append(body.stats.told_times))
	_lost(body, _profile([&"fire"]))
	check(told.size() == 1 and is_equal_approx(told[0], 0.8), "still the resisted one's (%s)" % [told])


## A ward takes its element's part whole; what is left is resisted by its own elements only.
func test_a_ward_first_then_what_is_left_is_resisted() -> void:
	var body: Actor = _target()
	body.stats.resist[FIRE] = 0.4
	_world.combat._wards[body.id] = RelicBase.bit_of(&"frost")
	check(is_equal_approx(_lost(body, _profile([&"fire", &"frost"])), 4.0), "half warded, the fire half less by a fifth")
	check(is_equal_approx(_lost(body, _profile([&"frost"])), 0.0), "all of it warded")


## A blow that kills on a weak spot still says so, and by its elements.
func test_a_killing_blow_says_so_too() -> void:
	var body: Actor = _target()
	body.stats.resist[FROST] = -0.25
	body.health.reset(5.0)
	var bits: Array[int] = []
	body.damaged.connect(func(_by: int, _amount: float, _element: StringName) -> void: bits.append(body.stats.told_elements))
	_lost(body, _profile([&"frost"]))
	check_equal(bits, [2] as Array[int], "frost")


## A fence between two shots (the Fence card) strikes with its shots' elements, so a body resists it as any hit.
func test_a_fences_strike_is_resisted() -> void:
	var lost: Array[float] = []
	for share: float in [0.0, 0.5]:
		var world := Fixture.new(root)
		for x: float in [0.0, 80.0]:
			var caster: Actor = world.actor(Vector2(x, 0.0), [&"health", &"hurtbox", &"mover"], Fixture.Scripted.new())
			world.spells.install_staff(caster.id, 0, world.spells.compile_staff([&"fence", &"lightning", &"rune"] as Array[StringName], STAFF))
			check(world.spells.cast_staff(caster.id, 0, Vector2(x - 28.0, 200.0), Vector2.RIGHT, 100.0) >= 0, "a post is laid")
		var body: Actor = world.actor(Vector2(40.0, 200.0), [&"health", &"hurtbox", &"mover"], Fixture.Scripted.new())
		body.health.max_health = 1000.0
		body.health.reset(1000.0)
		body.stats.resist[LIGHTNING] = share
		# Its hurt circle, not its feet, stands in the line.
		body.set_local_place(body.position - body.body_offset)
		for step in 90:
			world.run(1)
			if body.health.health < 1000.0:
				break
		lost.append(1000.0 - body.health.health)
		world.free_all()
	check(lost[0] > 0.0 and is_equal_approx(lost[1], lost[0] * 0.75), "half resisted takes a quarter off (%s)" % [lost])
