extends "res://tests/support/suite.gd"
## A body in the air casts nothing until it lands (the owner, 2026-12-01; docs/CARRIERS.md, "A body
## in the air casts nothing"): what it asks up there waits for the landing and is made then, in
## order, each once, nothing paid before. Its staffs' presses (`Caster.cast`), a cast it wound up
## before it jumped (`SpellCasts._release_winds`) and the payloads its own body would fire (a Timer
## on its Leap: `SpellFires._fire`); a shot already flying casts its own payload as ever. Real
## actors, a real Mover, Spells and Combat (the card rules' world), a Leap for the jump: its wind-up
## is 0.12 s and its jump 0.48 s, so at 60 steps a second it is in the air from step 7 to step 37.
const World := preload("res://tests/support/card_rules_world.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

## A step well inside the first jump, and one well after its landing.
const IN_AIR: int = 20
const LANDED: int = 60


## A world whose wizard holds `rows` (card ids by slot, a row a staff): [world, wizard].
func _world(rows: Array) -> Array:
	var registry: Node = own(RegistryScript.new()) as Node
	registry.call("scan")
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = registry
	var staff := StaffBase.new()
	staff.id = &"leaper"
	staff.slots = 16
	staff.cooldown = 0.0
	var world := World.new(root, shelf, staff)
	var first: Array[StringName] = []
	first.assign(rows[0])
	var wizard: Actor = world.add_wizard(first)
	wizard.caster.staff_count = rows.size()
	for at in range(1, rows.size()):
		var cards: Array[StringName] = []
		cards.assign(rows[at])
		wizard.caster.set_staff(at, cards)
		wizard.caster.set_mana(at, World.MANA)
	return [world, wizard]


## How many jumps carry `body` now.
static func _leaps(body: Actor) -> int:
	var count: int = 0
	for at in body.mover._count:
		if body.mover._modes[at] == &"leap":
			count += 1
	return count


## Presses staff `at` of the world's wizard after step `step`.
static func _press(world: World, step: int, at: int) -> void:
	world._later(step, func() -> void: world.brain.presses.append(at))


func test_presses_in_the_air_cast_nothing_and_fire_after_the_landing_in_order_once() -> void:
	var made: Array = _world([[&"leap"], [&"bolt"], [&"dash"], [&"leap"]])
	var world: World = made[0]
	var wizard: Actor = made[1]
	# [staff, in the air] of every cast made.
	var casts: Array = []
	wizard.caster.cast_done.connect(func(at: int, _origin: Vector2, _direction: Vector2) -> void:
		casts.append([at, wizard.is_airborne()]))
	var moves: Array[StringName] = []
	world.bus.caster_move_requested.connect(func(_actor: int, mode: StringName, _move: Vector2, _seconds: float, _tag: int) -> void:
		moves.append(mode))
	var most: Array[int] = [0]
	for step in 240:
		world._later(step, func() -> void: most[0] = maxi(most[0], _leaps(wizard)))
	_press(world, 0, 0)
	# In the air: a bolt, a dash, another staff's Leap, and the bolt once more.
	_press(world, IN_AIR - 4, 1)
	_press(world, IN_AIR - 2, 2)
	_press(world, IN_AIR, 3)
	_press(world, IN_AIR + 2, 1)
	world._later(IN_AIR + 6, func() -> void:
		check(wizard.is_airborne(), "it is in the air")
		check_equal(casts.size(), 1, "only its jump was cast")
		check_equal(world.projectiles.get_count(), 0, "no bolt left")
		check_equal(moves.size(), 1, "no dash and no second jump was asked")
		for at in [1, 2, 3]:
			check_equal(wizard.caster.mana_of(at), World.MANA, "staff %d paid nothing" % at)
			check(wizard.caster.is_waiting(at), "staff %d's cast waits" % at)
			check(not wizard.caster.cast_ready(0.0, at), "and the staff is not ready in the air")
		check_equal(world.spells.cast_index(wizard.id, 1), 0, "the bolt's staff stays on its card"))
	world.run(4.0, 4.0)
	var order: Array[int] = []
	for cast: Array in casts:
		order.append(cast[0])
		check(not cast[1], "staff %d cast from the floor" % cast[0])
	check_equal(order, [0, 1, 2, 3] as Array[int], "each fired after the landing, in the order asked, once")
	check_equal(moves, [&"leap", &"dash", &"leap"] as Array[StringName], "the dash and the next jump followed the landing")
	check_equal(most[0], 1, "never two jumps at once")
	for at in [1, 2, 3]:
		check(wizard.caster.mana_of(at) < World.MANA, "staff %d paid as it fired" % at)
		check(not wizard.caster.is_waiting(at), "and waits no more")
	world.free_all()


func test_a_held_button_chains_leaps_one_after_another() -> void:
	var made: Array = _world([[&"leap"]])
	var world: World = made[0]
	var wizard: Actor = made[1]
	world.press(true)
	# Whether another jump carried the body when each was asked (its Mover heard the request first).
	var asked_up: Array[bool] = []
	world.bus.caster_move_requested.connect(func(_actor: int, mode: StringName, _move: Vector2, _seconds: float, _tag: int) -> void:
		if mode == &"leap":
			asked_up.append(_leaps(wizard) > 1))
	var most: Array[int] = [0]
	for step in 300:
		world._later(step, func() -> void: most[0] = maxi(most[0], _leaps(wizard)))
	world.run(5.0, 5.0)
	check(asked_up.size() >= 4, "it jumped again and again (%d jumps)" % asked_up.size())
	check(not asked_up.has(true), "each from the floor")
	check_equal(most[0], 1, "never two jumps at once")
	world.free_all()


func test_a_timer_on_a_leap_fires_at_the_landing_after_its_strike() -> void:
	var made: Array = _world([[&"timer", &"leap", &"bolt"]])
	var world: World = made[0]
	var wizard: Actor = made[1]
	var foe: Node2D = world.add_enemy(&"E", Vector2(110.0, 0.0))
	world.press()
	var up_shots: Array[int] = [0]
	var waited: Array[int] = [0]
	for step in 120:
		world._later(step, func() -> void:
			if wizard.is_airborne():
				up_shots[0] = maxi(up_shots[0], world.projectiles.get_count())
				waited[0] = maxi(waited[0], world.spells._pending.size()))
	world.run(2.0, 2.0)
	check_equal(up_shots[0], 0, "no payload left while it was in the air")
	check_equal(waited[0], 1, "its tick's payload waited for the landing")
	# The trace's lines of the landing's strike (the Leap is node 0) and the bolt's hit (node 1).
	var strike: int = -1
	var bolt: int = -1
	for n in world.trace.size():
		var line: String = world.trace[n]
		if strike < 0 and line.contains(" hit wizard wizard/n0 E"):
			strike = n
		if bolt < 0 and line.contains(" hit wizard wizard/n1 E"):
			bolt = n
	check(strike >= 0, "the landing struck the enemy beside it")
	check(bolt > strike, "and the timer's bolt left after the landing's strike (%d, %d)" % [strike, bolt])
	check(world.combat.health_of(foe) < World.HEALTH, "the enemy was hit")
	world.free_all()


func test_a_shot_already_flying_casts_its_payload_while_its_caster_is_in_the_air() -> void:
	# The bolt's Timer ticks from the bolt (step 29): its payload is the shot's cast, not the body's.
	var made: Array = _world([[&"leap"], [&"slow", &"timer", &"bolt", &"bolt"]])
	var world: World = made[0]
	var wizard: Actor = made[1]
	_press(world, 0, 1)
	_press(world, 0, 0)
	var up_shots: Array[int] = [0]
	for step in 120:
		world._later(step, func() -> void:
			if wizard.is_airborne():
				up_shots[0] = maxi(up_shots[0], world.projectiles.get_count()))
	world.run(1.0, 1.0)
	check_equal(up_shots[0], 2, "the flying bolt cast its payload while its wizard was up")
	world.free_all()


func test_a_cast_wound_up_before_the_jump_leaves_at_the_landing() -> void:
	var made: Array = _world([[&"leap"], [&"bolt"]])
	var world: World = made[0]
	var wizard: Actor = made[1]
	# Its second staff winds up 0.3 s: pressed on the floor, over while its wizard is up.
	var slow := StaffBase.new()
	slow.slots = 4
	slow.wind_up = 0.3
	slow.cooldown = 0.0
	slow.max_mana = World.MANA
	slow.mana_regen = 0.0
	wizard.caster.staffs.resize(2)
	wizard.caster.staffs[1] = slow
	wizard.caster.set_staff(1, [&"bolt"] as Array[StringName])
	wizard.caster.set_mana(1, World.MANA)
	_press(world, 0, 0)
	_press(world, 1, 1)
	var wind: Array[float] = [0.0]
	world._later(3, func() -> void:
		check(wizard.caster.is_winding(1), "the bolt winds up on the floor")
		wind[0] = wizard.caster.wind_left(1))
	var left: Array[int] = [-1]
	var spent: Array[float] = []
	world.bus.mana_spend_requested.connect(func(caster: int, at: int, amount: float) -> void:
		if caster == wizard.id and at == 1:
			spent.append(amount))
	world.bus.cast_left.connect(func(caster: int, at: int) -> void:
		if caster == wizard.id and at == 1:
			left[0] = world._step
			check(not wizard.is_airborne(), "it leaves from the floor"))
	world._later(34, func() -> void:
		check(wind[0] > 0.0 and wind[0] < 0.4, "its wind-up ends while its wizard is up (%s s)" % wind[0])
		check(wizard.is_airborne(), "it is in the air")
		check(wizard.caster.is_winding(1), "the cast still waits, wound up")
		check_equal(wizard.caster.wind_left(1), 0.0, "with no wind-up left")
		check_equal(world.projectiles.get_count(), 0, "and has not left")
		check(spent.is_empty(), "nothing is paid"))
	world.run(2.0, 2.0)
	check(left[0] >= 37 and left[0] <= 39, "it left as its wizard landed (step %d)" % left[0])
	check_equal(spent.size(), 1, "paid once, as it left")
	check(not wizard.caster.is_winding(1), "the staff is free again")
	world.free_all()


func test_a_downed_body_s_waiting_casts_end_with_it() -> void:
	for dies: bool in [false, true]:
		var made: Array = _world([[&"timer", &"leap", &"bolt"], [&"bolt"]])
		var world: World = made[0]
		var wizard: Actor = made[1]
		var id: int = wizard.id
		_press(world, 0, 0)
		_press(world, IN_AIR, 1)
		var casts: Array[int] = []
		wizard.caster.cast_done.connect(func(at: int, _origin: Vector2, _direction: Vector2) -> void: casts.append(at))
		var shots: Array[int] = [0]
		for step in 120:
			world._later(step, func() -> void: shots[0] = maxi(shots[0], world.projectiles.get_count()))
		world._later(30, func() -> void:
			check(wizard.is_airborne() and wizard.caster.is_waiting(1), "a press waits in the air")
			check_equal(world.spells._pending.size(), 1, "and the timer's payload")
			if dies:
				# The tick frees a body that died at its end (`TreeLater`): by hand here.
				wizard.die(-1)
				wizard.free()
			else:
				wizard.set_down(true))
		world.run(2.0, 2.0)
		var what: String = "dying" if dies else "downed"
		check_equal(casts, [0] as Array[int], "%s: the waiting press was never made" % what)
		check_equal(shots[0], 0, "%s: no payload left" % what)
		check(world.spells._pending.is_empty(), "%s: nothing waits on" % what)
		check(not world.table.in_air(id), "%s: its row is in the air no more" % what)
		if is_instance_valid(wizard) and not dies:
			check(not wizard.caster.is_waiting(1), "%s: its caster keeps no cast" % what)
		world.free_all()


func test_a_new_driver_ends_the_old_one_s_waiting_presses() -> void:
	var made: Array = _world([[&"leap"], [&"bolt"]])
	var world: World = made[0]
	var wizard: Actor = made[1]
	_press(world, 0, 0)
	_press(world, IN_AIR, 1)
	world._later(IN_AIR + 4, func() -> void:
		check(wizard.caster.is_waiting(1), "a press waits in the air")
		wizard.caster.cancel_winds()
		check(not wizard.caster.is_waiting(1), "a change of driver ends it, as a wind-up"))
	world.run(2.0, 2.0)
	check_equal(wizard.caster.mana_of(1), World.MANA, "it was never made")
	world.free_all()


func test_the_body_table_says_who_is_in_the_air() -> void:
	var made: Array = _world([[&"leap"]])
	var world: World = made[0]
	var wizard: Actor = made[1]
	world.press()
	check(not world.table.in_air(wizard.id), "on the floor before")
	world._later(IN_AIR, func() -> void:
		check(world.table.in_air(wizard.id), "in the air in its jump")
		check(world.spells.body_in_air(wizard.id), "which Spells reads")
		check_equal(world.spells.cast_staff(wizard.id, 0, Vector2.ZERO, Vector2.RIGHT, World.MANA), SpellRuntime.REFUSED, "a cast is refused there")
		check_equal(world.spells.press_staff(wizard.id, 0, Vector2.ZERO, Vector2.RIGHT, World.MANA), SpellRuntime.REFUSED, "and a press"))
	world.run(1.5, 1.5)
	check(not world.table.in_air(wizard.id), "on the floor after")
	check(not world.table.in_air(ActorsScript.NONE), "no body, no air")
	world.free_all()


func test_a_press_in_the_air_sets_off_on_recast_once_and_its_cast_waits() -> void:
	# The press is the detonation, busy or not: the flying bolt's payload is the shot's cast, so it
	# leaves in the air. The press's own cast waits, and sets nothing off again when it is made.
	var made: Array = _world([[&"leap"], [&"slow", &"on_recast", &"bolt", &"bolt"]])
	var world: World = made[0]
	var wizard: Actor = made[1]
	_press(world, 0, 1)
	_press(world, 0, 0)
	_press(world, IN_AIR, 1)
	var casts: Array[int] = []
	wizard.caster.cast_done.connect(func(at: int, _origin: Vector2, _direction: Vector2) -> void: casts.append(at))
	world._later(IN_AIR - 1, func() -> void: check_equal(world.projectiles.get_count(), 1, "one bolt flies"))
	world._later(IN_AIR + 3, func() -> void:
		check(wizard.is_airborne(), "it is in the air")
		check_equal(world.projectiles.get_count(), 2, "the press set the flying bolt's payload off")
		check(wizard.caster.is_waiting(1), "and its own cast waits"))
	world.run(1.0, 1.0)
	check_equal(casts, [0, 1, 1] as Array[int], "the waiting cast was made after the landing")
	check_equal(world.spells.fires_made, 1, "and set nothing off again: one payload in all")
	world.free_all()


func test_a_downed_body_s_on_cast_payload_ends_with_it() -> void:
	# `on cast` fires as the Leap leaves, its body up already: a payload that winds up first (every
	# card's wind-up) waits for the landing as a timer's does, and ends with its body.
	for downed: bool in [false, true]:
		var made: Array = _world([[&"on_cast", &"leap", &"bolt"]])
		var world: World = made[0]
		var wizard: Actor = made[1]
		world.press()
		var shots: Array[int] = [0]
		var up_shots: Array[int] = [0]
		for step in 120:
			world._later(step, func() -> void:
				shots[0] = maxi(shots[0], world.projectiles.get_count())
				if is_instance_valid(wizard) and wizard.is_airborne():
					up_shots[0] = maxi(up_shots[0], world.projectiles.get_count()))
		world._later(30, func() -> void:
			check_equal(world.spells._pending.size(), 1, "its payload waits in the air")
			if downed:
				wizard.set_down(true))
		world.run(2.0, 2.0)
		check_equal(up_shots[0], 0, "nothing left while it was up")
		check_equal(shots[0], 0 if downed else 1, "downed: never made" if downed else "landed: it left")
		check(world.spells._pending.is_empty(), "nothing waits on")
		world.free_all()


func test_a_hold_let_go_in_the_air_asks_nothing_and_a_press_or_a_button_still_down_casts() -> void:
	# The owner, 2026-12-01: "Only if still held or newly pressed". Staff 1 is held from take-off and
	# let go in the air; staff 2 is pressed in the air and let go at once; staff 3 is held on.
	var made: Array = _world([[&"leap"], [&"bolt"], [&"bolt"], [&"bolt"]])
	var world: World = made[0]
	var wizard: Actor = made[1]
	_press(world, 0, 0)
	world._later(8, func() -> void: world.brain.held = [1, 3])
	_press(world, IN_AIR, 2)
	world._later(IN_AIR + 2, func() -> void:
		check(wizard.is_airborne(), "it is in the air")
		check(wizard.caster.is_waiting(1) and wizard.caster.is_waiting(2) and wizard.caster.is_waiting(3), "all three wait while they are asked")
		world.brain.held = [3])
	world._later(IN_AIR + 5, func() -> void:
		check(wizard.is_airborne(), "still in the air")
		check(not wizard.caster.is_waiting(1), "the hold let go waits no more")
		check(wizard.caster.is_waiting(2), "the press does, its button up")
		check(wizard.caster.is_waiting(3), "and the button still down"))
	var casts: Array[int] = []
	wizard.caster.cast_done.connect(func(at: int, _origin: Vector2, _direction: Vector2) -> void: casts.append(at))
	world.run(2.0, 2.0)
	check_equal(casts.count(1), 0, "held then let go in the air: nothing at the landing")
	check_equal(wizard.caster.mana_of(1), World.MANA, "and nothing paid")
	check_equal(casts.count(2), 1, "pressed in the air then let go: cast once")
	check(casts.count(3) >= 2, "still held at the landing: cast, and again as a held button (%d)" % casts.count(3))
	check(casts.find(3) < casts.find(2), "in the order asked: the hold from take-off before the later press")
	world.free_all()
