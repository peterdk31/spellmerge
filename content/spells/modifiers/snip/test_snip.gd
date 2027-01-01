extends "res://tests/support/suite.gd"
## The Snip card (content/spells/modifiers/snip): a hit that leaves a body with a tenth of its health or less
## takes the rest in the same hit (`HitProfile.snips`, `Combat._snipped`), a boss's too, whose phases begin as ever.

const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const CARD: ModifierBase = preload("res://content/spells/modifiers/snip/snip.tres")
const BOSSES: StringName = &"bosses"

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root)


func after_each() -> void:
	fx.free_all()


func _registry() -> Node:
	return root.get_node("Registry")


## One hit of `amount` with a Snip of `share` on `body`.
func _hit(body: Actor, amount: float, share: float = 0.1) -> void:
	var profile := HitProfile.new()
	profile.damage = amount
	profile.snips = share
	fx.combat.call("_hit", fx.players[0].id, fx.combat.actor_of(body), amount, Vector2.RIGHT, 0.0, &"shot", profile, false)


func _foe(most: float = 100.0) -> Actor:
	var data: EnemyBase = Fixture.ImpData.duplicate() as EnemyBase
	data.max_health = most
	return fx.imp(Vector2(40.0, 0.0), data)


func test_the_card_and_its_levels() -> void:
	check(CARD.range_problems().is_empty(), "inside every range: %s" % [CARD.range_problems()])
	check_equal(CARD.behaviour, ModifierBase.Behaviour.SNIP, "its behaviour")
	for level: Array in [[1, 0.1], [2, 0.15], [3, 0.19]]:
		check(is_equal_approx((CardLevels.leveled(CARD, int(level[0])) as ModifierBase).behaviour_strength, float(level[1])), "level %d: %s of its health" % level)


func test_two_are_as_one_of_level_three_and_never_all_of_it() -> void:
	var spells: Node = root.get_node("Spells")
	for many: int in [1, 2, 6]:
		var row: Array[StringName] = []
		for n in many:
			row.append(&"snip")
		row.append(&"bolt")
		var staff := StaffBase.new()
		staff.slots = 10
		var made: CompiledStaff = spells.call(&"compile_staff", row, staff) as CompiledStaff
		check(is_equal_approx(made.casts[0].group.spells[0].hit.snips, 1.0 - pow(0.9, many)), "%d together: %s" % [many, made.casts[0].group.spells[0].hit.snips])


func test_a_hit_that_leaves_a_tenth_or_less_takes_it_all() -> void:
	var dealt: Array[float] = []
	fx.bus.damage_dealt.connect(func(_by: int, _whom: Node, amount: float, _at: Vector2) -> void: dealt.append(amount))
	var kills: Array[int] = [0]
	fx.bus.enemy_died.connect(func(_by: int, _whom: Node, _at: Vector2, _shot: int) -> void: kills[0] += 1)
	var foe: Actor = _foe()
	_hit(foe, 80.0)
	check_equal(foe.health.health, 20.0, "a fifth left is left")
	_hit(foe, 10.0)
	check_equal(dealt, [80.0, 20.0] as Array[float], "a tenth left goes with the hit, and is told as its damage")
	check_equal(kills[0], 1, "one death")


func test_without_the_card_nothing_is_finished() -> void:
	var foe: Actor = _foe()
	_hit(foe, 95.0, 0.0)
	check_equal(foe.health.health, 5.0, "5 left")


func test_what_hurts_nothing_finishes_nothing() -> void:
	var foe: Actor = _foe()
	fx.combat.hit(fx.players[0].id, foe, 95.0)
	foe.health.hold(true)
	_hit(foe, 1.0)
	check_equal(foe.health.health, 5.0, "a body held unhurt stays so")
	foe.health.hold(false)
	foe.health.per_hit = 1.0
	_hit(foe, 1.0)
	check_equal(foe.health.health, 4.0, "one that counts hits loses one")


func test_a_boss_falls_at_a_tenth_as_by_any_last_hit() -> void:
	var data: EnemyBase = Fixture.ImpData.duplicate() as EnemyBase
	data.boss = true
	data.max_health = 100.0
	var half := EnemyPhase.new()
	half.health_below = 0.5
	half.transition = 0.5
	data.phases = [half] as Array[EnemyPhase]
	var boss: Actor = fx.imp(Vector2(40.0, 0.0), data)
	var died: Array[int] = [0]
	boss.died.connect(func(_by: int) -> void: died[0] += 1)
	fx.run(boss, 2)
	_hit(boss, 92.0)
	check_equal(boss.health.health, 8.0, "its phase has not begun: what the hit took, no more")
	fx.run(boss, 2)
	check_equal(boss.phases.current, 0, "and it begins")
	_hit(boss, 1.0)
	check_equal(boss.health.health, 8.0, "unhurt while it changes")
	fx.run(boss, 60)
	_hit(boss, 1.0)
	check_equal(died[0], 1, "then the next hit is its last")


## Every boss there is: hit by hit with the strongest Snip, each of its health's phases still begins, and it falls.
func test_no_boss_skips_a_phase() -> void:
	for id: StringName in _registry().call("get_ids", BOSSES):
		var data := _registry().call("get_resource", BOSSES, id) as EnemyBase
		var body := own(Actor.new()) as Actor
		body.data = data
		var phases := Phases.new()
		phases.list = data.phases
		own(phases)
		var last: int = -1
		for index in data.phases.size():
			if data.phases[index].health_below > 0.0:
				last = index
		for now in range(-1, data.phases.size()):
			phases.current = now
			check_equal(phases.health_to_come(), now < last, "%s in phase %d: %s" % [id, now, "left alone until the next has begun" if now < last else "may be finished"])


## A half of a body is hit for its whole's health: its whole's tenth counts.
func test_a_half_is_finished_by_its_wholes_health() -> void:
	var whole: Actor = _foe()
	var half: Actor = _foe(1.0)
	half.half_of = whole
	_hit(half, 80.0)
	check_equal(whole.health.health, 20.0, "a fifth of the whole's left")
	_hit(half, 10.0)
	check(whole.health.is_depleted(), "a tenth of the whole's goes with the hit")


func test_the_mark_its_health_waits_at_holds() -> void:
	var foe: Actor = _foe()
	fx.combat.hit(fx.players[0].id, foe, 88.0)
	foe.health.wait_at(0.08, true)
	_hit(foe, 3.0)
	check_equal(foe.health.health, 8.0, "down to the mark, not past it")
	_hit(foe, 3.0)
	check_equal(foe.health.health, 8.0, "and there it stays")
	foe.health.wait_at(0.0, false)
	_hit(foe, 3.0)
	check(foe.health.is_depleted(), "until the wait is over")


func test_its_combos_hurt_what_they_promise() -> void:
	for cards: Array in [["snip", "spray"], ["snip", "plus_two", "bolt"]]:
		var arena := ArenaScript.new(root)
		var imp: Node2D = arena.add_imp(Vector2(60.0, 0.0))
		arena.install_cards(0, 0, cards)
		arena.cast(0, 0)
		arena.run(1.0)
		check(arena.lost(imp) > 0, "%s hits" % [cards])
		arena.free_all()
