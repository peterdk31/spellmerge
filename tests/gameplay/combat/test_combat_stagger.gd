extends "res://tests/support/suite.gd"
## The stagger meter (the owner's decision of 2026-12-07, gameplay/combat/README.md, "Stagger";
## `CombatStagger`): hits below the mark never break a wind-up; enough during one breaks it (its mana
## paid, no cooldown, the staff free at once, the interrupt part emptied); a shove and a freeze fill
## it more; it drains; a body that dazes dazes on a full meter, acts no more, and wakes with an empty
## meter; a body that does not daze never does; a wizard's long wind-up breaks too; the meter is
## state, restored by a snapshot.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const EventsScript := preload("res://core/events/events.gd")
const StaffKit := preload("res://tests/support/staff_kit.gd")
const RULES: StaggerRules = preload("res://gameplay/combat/stagger_rules.tres")

var _world: Fixture


func after_each() -> void:
	if _world != null:
		_world.free_all()
	_world = null


## A staff that winds up `seconds` before its bolt leaves, with a pool that does not refill.
static func _slow_staff(seconds: float) -> StaffBase:
	var staff: StaffBase = StaffKit.plain_staff(2)
	staff.wind_up = seconds
	staff.max_mana = 50.0
	staff.mana_regen = 0.0
	return staff


## A body of the enemies' side with health, a hurt shape and a staff that winds up `seconds`; `data`
## names its kind of meter (null: a body with no data, a `soul`).
func _caster(seconds: float, data: EnemyBase = null) -> Actor:
	var body := Actor.new()
	body.name = "Staggered"
	body.data = data
	var health := Health.new()
	health.max_health = 1000
	body.add_child(health)
	body.add_child(Hurtbox.new())
	var caster := Caster.new()
	caster.staff_count = 1
	caster.start_cards = [[&"fire", &"bolt"]]
	caster.staff = _slow_staff(seconds)
	body.add_child(caster)
	body.add_child(Fixture.Scripted.new())
	return _world.add(body, Vector2(200.0, 200.0))


func _kind(id: StringName) -> StaggerKind:
	return RULES.kind_of(id)


func _press(body: Actor) -> void:
	(body.controller as Fixture.Scripted).presses.append(0)


## A boss's data (its kind of meter `boss`) holding the one slow staff `_caster` gives a body.
func _boss_data() -> EnemyBase:
	var data := EnemyBase.new()
	data.id = &"test_boss"
	data.stagger = &"boss"
	data.max_health = 5000.0
	var entry := StaffCards.new()
	entry.staff = _slow_staff(2.0)
	entry.cards = [&"fire", &"bolt"] as Array[StringName]
	data.staffs = [entry] as Array[StaffCards]
	return data


func test_the_rules_have_every_kind_and_no_problems() -> void:
	check_equal(RULES.problems(), PackedStringArray(), "the rules file is sound")
	for id: StringName in [&"enemy", &"elite", &"soul", &"wizard", &"boss", &"mini_boss"]:
		check(RULES.has_kind(id), "a row for %s" % id)
	check(_kind(&"boss").dazes and _kind(&"mini_boss").dazes, "bosses and mini bosses daze")
	check(not _kind(&"enemy").dazes and not _kind(&"elite").dazes and not _kind(&"wizard").dazes, "the others do not")
	# The owner, 2026-12-07: shares of the body's most health.
	check_equal(_kind(&"enemy").mark_share, 0.25, "an enemy's mark is a quarter of its health")
	check_equal(_kind(&"elite").mark_share, 0.35, "an elite's 35%")
	check_equal(_kind(&"boss").mark_share, 0.1, "a boss's 10%")
	check_equal(_kind(&"wizard").mark_share, 0.25, "a wizard's as an enemy's")
	check_equal(_kind(&"soul").mark_share, 0.25, "a soul's as an enemy's")
	check_equal(RULES.daze_scale, 2.5, "a dazing body's whole meter is 2.5 marks")


func test_plinks_below_the_mark_never_break_a_wind_up() -> void:
	_world = Fixture.new(root)
	var imp: Actor = _caster(2.0)
	var mark: float = _world.combat.stagger.mark_of(imp.id)
	_press(imp)
	_world.run(1)
	check(imp.caster.is_winding(0), "it winds up")
	for i in 6:
		_world.combat.hit(EventsScript.NO_PLAYER, imp, mark * 0.1)
		_world.run(1)
	check(imp.caster.is_winding(0), "six hits of a tenth of its mark do not break it")
	check_equal(_world.combat.stagger.broke_of(imp.id), 0, "nothing broke")


func test_enough_damage_breaks_a_wind_up_and_the_staff_may_cast_again_at_once() -> void:
	_world = Fixture.new(root)
	var imp: Actor = _caster(2.0)
	var mark: float = _world.combat.stagger.mark_of(imp.id)
	var cost: float = imp.caster.next_cast_mana()
	check(cost > 0.0, "its cast costs mana")
	var interrupted: Array = []
	_world.bus.cast_interrupted.connect(func(caster: int, staff: int, tag: int) -> void: interrupted.append([caster, staff, tag]))
	_press(imp)
	_world.run(1)
	check(imp.caster.is_winding(0), "it winds up")
	_world.combat.hit(EventsScript.NO_PLAYER, imp, mark * 0.6)
	check(imp.caster.is_winding(0), "a hit under the mark leaves it")
	_world.combat.hit(EventsScript.NO_PLAYER, imp, mark * 0.6)
	check(not imp.caster.is_winding(0), "the hit that passes the mark breaks it")
	check_equal(interrupted.size(), 1, "it fizzled once (cast_interrupted)")
	check_equal(interrupted[0][0] if not interrupted.is_empty() else -1, imp.caster_number(), "for its caster")
	var poses: StaffPoses = _world.spells.poses()
	check(poses.staff_pose_dir(imp.caster_number()) != Vector2.ZERO, "its staff eases back to rest (StaffPoses.settle)")
	_world.run(1)
	check(is_equal_approx(imp.caster.mana_of(0), 50.0 - cost), "its mana is lost: %s" % imp.caster.mana_of(0))
	check_equal(_world.spells.cooldown_left(imp.caster_number(), 0), 0.0, "no cooldown starts")
	check_equal(_world.combat.stagger.toward_of(imp.id), 0.0, "the interrupt part emptied")
	check(_world.combat.stagger.fill_of(imp.id) > 0.0, "though the whole keeps what it had")
	check_equal(_world.combat.stagger.broke_of(imp.id), 1, "one cast broke")
	_world.run(ceili(StaffPoses.SETTLE_SECONDS * 60.0))
	check_equal(poses.staff_pose_dir(imp.caster_number()), Vector2.ZERO, "and is at rest well before the wind-up would have left")
	_press(imp)
	_world.run(1)
	check(imp.caster.is_winding(0), "it may wind up again at once")
	_world.combat.hit(EventsScript.NO_PLAYER, imp, mark * 0.6)
	check(imp.caster.is_winding(0), "and the next wind-up needs the whole mark again")


func test_a_part_at_its_mark_as_a_wind_up_begins_breaks_it_at_the_next_hit() -> void:
	_world = Fixture.new(root)
	var imp: Actor = _caster(2.0)
	var mark: float = _world.combat.stagger.mark_of(imp.id)
	check_equal(mark, 250.0, "a soul of 1000 health has a mark of 250")
	_world.combat.hit(EventsScript.NO_PLAYER, imp, mark * 2.0)
	check_equal(_world.combat.stagger.toward_of(imp.id), mark, "a hit out of a wind-up fills to the mark and breaks nothing")
	_press(imp)
	_world.run(1)
	check(imp.caster.is_winding(0), "it winds up")
	# What drained in the step it took to press is less than this small hit.
	_world.combat.hit(EventsScript.NO_PLAYER, imp, mark * 0.05)
	check(not imp.caster.is_winding(0), "the next small hit breaks it")


func test_a_shove_and_a_freeze_count_extra() -> void:
	_world = Fixture.new(root)
	var imp: Actor = _caster(2.0)
	var mark: float = _world.combat.stagger.mark_of(imp.id)
	_world.combat.hit(EventsScript.NO_PLAYER, imp, 1.0)
	var plain: float = _world.combat.stagger.fill_of(imp.id)
	check(is_equal_approx(plain, 1.0), "a hit of 1 fills 1: %s" % plain)
	_world.combat.stagger.empty(imp.id)
	_world.combat.hit(EventsScript.NO_PLAYER, imp, 1.0, Vector2.RIGHT, 200.0)
	var shoved: float = _world.combat.stagger.fill_of(imp.id)
	check(is_equal_approx(shoved, minf(1.0 + 200.0 * RULES.shove_share, mark)), "a shove of 200 adds its share: %s" % shoved)
	_world.combat.stagger.empty(imp.id)
	for i in Combat.CHILL_STACKS_TO_FREEZE:
		_world.combat.apply_status(EventsScript.NO_PLAYER, imp, Combat.CHILL, 2.0, 30.0)
	check(_world.combat.has_status(imp, Combat.FREEZE), "three chills froze it")
	check(is_equal_approx(_world.combat.stagger.fill_of(imp.id), mark * RULES.freeze_share), "a freeze adds its share of the mark: %s" % _world.combat.stagger.fill_of(imp.id))


func test_the_meter_drains() -> void:
	_world = Fixture.new(root)
	var imp: Actor = _caster(2.0)
	var drain: float = _world.combat.stagger.mark_of(imp.id) * _kind(&"soul").drain_share
	_world.combat.hit(EventsScript.NO_PLAYER, imp, 200.0)
	_world.run(8)
	check(is_equal_approx(_world.combat.stagger.fill_of(imp.id), 200.0 - drain * 8.0 * Fixture.STEP), "it drains its rate a second: %s" % _world.combat.stagger.fill_of(imp.id))
	_world.run(64)
	check_equal(_world.combat.stagger.fill_of(imp.id), 0.0, "and empties")
	check_equal(_world.combat.stagger.toward_of(imp.id), 0.0, "its interrupt part too")


func test_a_boss_dazes_on_a_full_meter_and_wakes_with_it_empty() -> void:
	_world = Fixture.new(root)
	var boss: Actor = _caster(2.0, _boss_data())
	check_equal(_world.combat.stagger.mark_of(boss.id), 5000.0 * _kind(&"boss").mark_share, "its mark is a boss's share of its health")
	check_equal(_world.combat.stagger.whole_of(boss.id), _world.combat.stagger.mark_of(boss.id) * RULES.daze_scale, "its whole meter 2.5 marks")
	var dazed: Array = []
	_world.bus.actor_dazed.connect(func(actor: int, seconds: float) -> void: dazed.append([actor, seconds]))
	_press(boss)
	_world.run(1)
	check(boss.caster.is_winding(0), "it winds up")
	_world.combat.hit(EventsScript.NO_PLAYER, boss, _world.combat.stagger.whole_of(boss.id))
	check(_world.combat.stagger.is_dazed(boss.id), "a full meter dazes it")
	check_equal(dazed, [[boss.id, RULES.daze_seconds]], "actor_dazed is told")
	check(not boss.caster.is_winding(0), "its wind-up broke")
	check_equal(_world.combat.pace(boss), 0.0, "its pace is 0")
	_press(boss)
	_world.run(1)
	check(not boss.caster.is_winding(0), "a dazed body casts nothing")
	_world.combat.hit(EventsScript.NO_PLAYER, boss, 5.0)
	check_equal(_world.combat.stagger.share_of(boss.id), 1.0, "its meter is held full")
	_world.run(ceili(RULES.daze_seconds / Fixture.STEP) + 1)
	check(not _world.combat.stagger.is_dazed(boss.id), "the daze ends")
	check_equal(_world.combat.stagger.fill_of(boss.id), 0.0, "and its meter emptied")
	check_equal(_world.combat.pace(boss), 1.0, "its pace is back")
	_press(boss)
	_world.run(1)
	check(boss.caster.is_winding(0), "it casts again")


func test_a_body_that_does_not_daze_never_dazes() -> void:
	_world = Fixture.new(root)
	var imp: Actor = _caster(2.0)
	for i in 20:
		_world.combat.hit(EventsScript.NO_PLAYER, imp, 40.0)
	check(not _world.combat.stagger.is_dazed(imp.id), "no daze")
	check_equal(_world.combat.stagger.dazes_of(imp.id), 0, "ever")
	check_equal(_world.combat.stagger.whole_of(imp.id), _world.combat.stagger.mark_of(imp.id), "its whole is its mark")


func test_a_wizards_long_wind_up_breaks() -> void:
	_world = Fixture.new(root)
	var controller := Fixture.Scripted.new()
	controller.team = ActorsScript.TEAM_WIZARDS
	controller.seat = 0
	var wizard: Actor = _world.actor(Vector2(100.0, 100.0), [&"health", &"hurtbox", &"caster"], controller, [[&"charge", &"bolt"]], _slow_staff(0.0))
	check_equal(_world.combat.stagger.mark_of(wizard.id), 50.0 * _kind(&"wizard").mark_share, "a wizard's mark is its share of its health")
	var told: Array = []
	_world.bus.stagger_changed.connect(func(actor: int, share: float, _mark: float, _dazed: bool) -> void: told.append([actor, share]))
	_press(wizard)
	_world.run(1)
	check(wizard.caster.is_winding(0), "its charge winds up")
	_world.combat.hit(EventsScript.NO_PLAYER, wizard, _world.combat.stagger.mark_of(wizard.id))
	check(not wizard.caster.is_winding(0), "a hit of its mark breaks it")
	check(not told.is_empty() and told[0][0] == wizard.id, "a wizard's meter is told for its panel")


func test_a_prop_has_no_meter() -> void:
	_world = Fixture.new(root)
	var prop: Actor = _world.prop(Vector2(50.0, 50.0))
	_world.combat.hit(EventsScript.NO_PLAYER, prop, 10.0)
	check_equal(_world.combat.stagger.mark_of(prop.id), 0.0, "a prop has no mark")
	check_equal(_world.combat.stagger.fill_of(prop.id), 0.0, "and nothing fills")


func test_the_meter_and_a_daze_are_restored_by_a_snapshot() -> void:
	_world = Fixture.new(root)
	var boss: Actor = _caster(2.0, _boss_data())
	_world.combat.hit(EventsScript.NO_PLAYER, boss, 12.0)
	var filled := Snapshot.take({"combat": _world.combat})
	_world.combat.hit(EventsScript.NO_PLAYER, boss, _world.combat.stagger.whole_of(boss.id))
	check(_world.combat.stagger.is_dazed(boss.id), "dazed after the first snapshot")
	var dazed := Snapshot.take({"combat": _world.combat})
	_world.run(4)
	check(_world.combat.stagger.dazed_left(boss.id) < RULES.daze_seconds, "its daze counts down")
	check_equal(dazed.restore({"combat": _world.combat}), PackedStringArray(), "restored dazed")
	check(is_equal_approx(_world.combat.stagger.dazed_left(boss.id), RULES.daze_seconds), "a daze's seconds are restored: %s" % _world.combat.stagger.dazed_left(boss.id))
	check_equal(_world.combat.stagger.share_of(boss.id), 1.0, "its meter full")
	check_equal(filled.restore({"combat": _world.combat}), PackedStringArray(), "restored filled")
	check(not _world.combat.stagger.is_dazed(boss.id), "the daze is gone again")
	check(is_equal_approx(_world.combat.stagger.fill_of(boss.id), 12.0), "the meter is as it was: %s" % _world.combat.stagger.fill_of(boss.id))


## The owner, 2026-12-07: "Early on, enemies should be easy to interrupt. For example with the melee
## build." One swing of the Brawler's maul (its shove bonus with it) breaks a first-room Ember Imp's
## (10 health) wind-up.
func test_one_brawler_swing_breaks_a_first_room_imp_s_wind_up() -> void:
	_world = Fixture.new(root)
	var data: EnemyBase = (load("res://content/enemies/ember_imp/ember_imp.tres") as EnemyBase).duplicate() as EnemyBase
	check_equal(data.max_health, 10.0, "a first-room imp has 10 health")
	var entry := StaffCards.new()
	entry.staff = _slow_staff(2.0)
	entry.cards = [&"fire", &"bolt"] as Array[StringName]
	data.staffs = [entry] as Array[StaffCards]
	var imp: Actor = _caster(2.0, data)
	check_equal(_world.combat.stagger.mark_of(imp.id), 2.5, "its mark is a quarter of its health")
	var build: StarterBuild = load("res://content/starter_builds/brawler/brawler.tres") as StarterBuild
	var maul: StaffItem = build.staffs[1]
	check_equal(maul.cards[0], &"katana", "the maul's first card is its swing")
	var controller := Fixture.Scripted.new()
	controller.team = ActorsScript.TEAM_WIZARDS
	controller.seat = 0
	controller.aim = Vector2.RIGHT
	var wizard: Actor = _world.actor(imp.global_position - Vector2(18.0, 0.0), [&"health", &"hurtbox", &"caster"], controller, [[maul.cards[0]]], maul.staff)
	(imp.controller as Fixture.Scripted).aim = Vector2.LEFT
	_press(imp)
	_world.run(1)
	check(imp.caster.is_winding(0), "the imp winds up")
	var hits: Array = []
	_world.bus.hit_landed.connect(func(by: int, target: Node, amount: float, _at: Vector2, kind: StringName, _slot: int, _card: StringName) -> void:
		if by == wizard.id and target == imp:
			hits.append([amount, kind]))
	(wizard.controller as Fixture.Scripted).presses.append(0)
	var guard: int = 0
	while hits.is_empty() and guard < 30:
		_world.run(1)
		guard += 1
	check_equal(hits.size(), 1, "one swing landed")
	check(is_instance_valid(imp) and imp.is_inside_tree(), "the imp lived through it")
	check(is_instance_valid(imp) and not imp.caster.is_winding(0), "and its wind-up broke")
	check(is_instance_valid(imp) and _world.combat.stagger.broke_of(imp.id) == 1, "by its meter")


## A burn's tick is no hit and the killing hit frees the row: neither fills; a body registered again
## and a wizard gone down start empty.
func test_ticks_and_kills_fill_nothing_and_a_new_or_downed_body_starts_empty() -> void:
	_world = Fixture.new(root)
	var imp: Actor = _caster(2.0)
	_world.combat.hit(EventsScript.NO_PLAYER, imp, 10.0, Vector2.ZERO, 0.0, Combat.KIND_STATUS)
	check_equal(_world.combat.stagger.fill_of(imp.id), 0.0, "a burn's tick fills nothing")
	_world.combat.hit(EventsScript.NO_PLAYER, imp, 30.0)
	check(_world.combat.stagger.fill_of(imp.id) > 0.0, "a hit fills")
	_world.combat.register_actor(imp, 1000.0, 8.0)
	check_equal(_world.combat.stagger.fill_of(imp.id), 0.0, "registered again, it starts empty")
	check_equal(_world.combat.stagger.toward_of(imp.id), 0.0, "its interrupt part too")
	var weak: Actor = _world.actor(Vector2(300.0, 300.0), [&"health", &"hurtbox"], Fixture.Scripted.new())
	var row: int = weak.id
	_world.combat.hit(EventsScript.NO_PLAYER, weak, 1000.0)
	check_equal(_world.combat.stagger.fill_of(row), 0.0, "the killing hit fills nothing")
	check_equal(_world.combat.stagger.mark_of(row), 0.0, "and its row has no meter left")


## A told meter (a wizard's) is told as it fills, in steps as it drains, and once more as it empties.
func test_a_told_meter_is_told_in_steps() -> void:
	_world = Fixture.new(root)
	var controller := Fixture.Scripted.new()
	controller.team = ActorsScript.TEAM_WIZARDS
	controller.seat = 0
	var wizard: Actor = _world.actor(Vector2(100.0, 100.0), [&"health", &"hurtbox"], controller)
	var told: Array[float] = []
	_world.bus.stagger_changed.connect(func(actor: int, share: float, _mark: float, _dazed: bool) -> void:
		if actor == wizard.id:
			told.append(share))
	_world.combat.hit(EventsScript.NO_PLAYER, wizard, _world.combat.stagger.mark_of(wizard.id) * 0.5)
	check_equal(told, [0.5] as Array[float], "the hit is told")
	_world.run(80)
	check_equal(told[told.size() - 1], 0.0, "the empty meter is told")
	check(told.size() <= 2 + ceili(0.5 / CombatStagger.TOLD_STEP), "drained in steps, not every tick (%d)" % told.size())
	for i in range(1, told.size()):
		check(told[i] < told[i - 1], "each told share lower than the last")
