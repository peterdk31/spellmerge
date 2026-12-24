extends "res://tests/support/suite.gd"
## The Bell card beside what moves a body about or acts through walls: Burrow and Leap (never up or down in
## its rim), Reel (nobody is dragged through its wall), Electric Fence (no arc through it) and Copycat (it
## casts one). Real actors (tests/gameplay/ai/ai_fixture.gd).
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const COPYCAT: SigilBase = preload("res://content/sigils/copycat/copycat.tres")
const STEP: float = 1.0 / 60.0
const RINGER := Vector2(100.0, 240.0)
const RADIUS: float = 26.0

var fx: Fixture
var ringer: Actor
## Where each move's card was told its body came up or down.
var _told: PackedVector2Array = PackedVector2Array()


func before_each() -> void:
	fx = Fixture.new(root, 0)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 480.0))
	ringer = _wizard(0, RINGER)
	ringer.aim = Vector2.RIGHT
	_told.clear()
	fx.bus.caster_move_finished.connect(func(_c: int, _mode: StringName, at: Vector2, _tag: int, _w: bool) -> void: _told.append(at))


func after_each() -> void:
	fx.free_all()


## A wizard with Bell on its first staff.
func _wizard(seat: int, at: Vector2) -> Actor:
	var staff := StaffBase.new()
	staff.id = &"ringer"
	staff.slots = 3
	staff.max_mana = 1000.0
	var body: Actor = fx.wizard(seat, at, null, staff, [[&"bell"], [], [], []])
	fx.players.append(body)
	return body


func _foe(at: Vector2, boss: bool = false) -> Actor:
	var data: EnemyBase = Fixture.staffed([])
	data.contact_damage = 0
	data.move_speed = 0.0
	data.max_health = 1000.0
	data.boss = boss
	return fx.imp(at, data)


func _run(seconds: float) -> void:
	for i in roundi(seconds / STEP):
		for body: Actor in fx.enemies + fx.players:
			body.tick_step(STEP)
		fx.combat.step(STEP)
		fx.projectiles.step(STEP)
		fx.spells.step(STEP)


## The ringer's bell cast, and where it falls.
func _cast_bell() -> Vector2:
	check(ringer.caster.cast(0), "the bell is cast")
	_run(0.2)
	var bells: CarrierBell = CarrierBell.of(fx.spells)
	check_equal(bells.bell_count(), 1, "and falls")
	return bells.bell_at(0) if bells.bell_count() > 0 else Vector2.INF


## What its card was told is clear of the wall too, and on the side `inside` says.
func _check_told(inside: bool, spot: Vector2, words: String) -> void:
	check_equal(_told.size(), 1, "%s: its card is told once" % words)
	for at in _told:
		check(not fx.projectiles.circle_blocked(at, 6.0), "%s: told a clear place, %.1f px off" % [words, at.distance_to(spot)])
		check_equal(at.distance_to(spot) < RADIUS, inside, "%s: on the side it was" % words)


## `body` stands clear of the wall of a bell on `spot`.
func _check_clear(body: Actor, spot: Vector2, words: String) -> void:
	check(not fx.projectiles.circle_blocked(body.place(), body.wall_radius() - 0.5), "%s: %.1f px from its middle" % [words, body.place().distance_to(spot)])


func test_whoever_is_under_the_ground_never_comes_up_in_its_rim() -> void:
	# Where a bell's middle will be, told by a first one.
	var spot: Vector2 = _cast_bell()
	for off: float in [0.0, 14.0, 20.0, 25.0, 27.0, 34.0, 44.0]:
		after_each()
		before_each()
		var foe: Actor = _wizard(1, spot + Vector2(0.0, off))
		_run(0.1)
		foe.vanisher().go_under(0.0, 1.6, SpellTag.make(foe.caster_number(), 0, 0, 0))
		_run(0.3)
		_cast_bell()
		_run(0.6)
		check(foe.is_gone(), "%.0f px: under there as it lands" % off)
		var under: float = foe.place().distance_to(spot)
		_run(1.2)
		check(not foe.is_gone(), "%.0f px: up again" % off)
		check(CarrierBell.of(fx.spells).bell_stands(0), "%.0f px: the bell stands" % off)
		_check_clear(foe, spot, "%.0f px" % off)
		check_equal(foe.place().distance_to(spot) < RADIUS, under < RADIUS, "%.0f px: on the side it was" % off)
		_check_told(under < RADIUS, spot, "%.0f px" % off)


func test_a_leaper_never_lands_in_its_rim() -> void:
	var spot: Vector2 = _cast_bell()
	for off: float in [15.0, 24.0, 30.0]:
		after_each()
		before_each()
		var leaper: Actor = _wizard(1, spot + Vector2(0.0, off - 100.0))
		_run(0.05)
		check(ringer.caster.cast(0), "a bell on its way")
		_run(0.3)
		fx.bus.caster_move_requested.emit(leaper.caster_number(), &"leap", Vector2(0.0, 100.0), 0.7, SpellTag.make(leaper.caster_number(), 0, 0, 0))
		_run(0.4)
		check(leaper.is_airborne() and CarrierBell.of(fx.spells).bell_stands(0), "%.0f px: in the air as it lands" % off)
		_run(0.6)
		check(not leaper.is_airborne(), "%.0f px: down again" % off)
		_check_clear(leaper, spot, "%.0f px" % off)
		# Its wall stops a leap still on its way, so it comes down on the side it had reached.
		_check_told(leaper.place().distance_to(spot) < RADIUS, spot, "%.0f px" % off)


func test_a_boss_that_comes_up_in_it_lifts_it_off() -> void:
	var spot: Vector2 = _cast_bell()
	after_each()
	before_each()
	var boss: Actor = _foe(spot, true)
	# Its own mind would come up at the wizard it is under.
	boss.drive(own(ActorController.new()) as ActorController)
	_run(0.1)
	boss.vanisher().go_under(0.0, 1.6, SpellTag.make(boss.caster_number(), 0, 0, 0))
	_run(0.3)
	_cast_bell()
	_run(0.6)
	check(CarrierBell.of(fx.spells).bell_stands(0), "over a boss under the ground it stands")
	_run(1.2)
	check(not boss.is_gone(), "the boss is up")
	check(CarrierBell.of(fx.spells).bell_count() == 0 or not CarrierBell.of(fx.spells).bell_stands(0), "and the bell is off it")


## Downed in its leap, lying there as it lands, and spawning in under it: none is left in its wall.
func test_nobody_downed_or_spawning_in_is_left_in_its_rim() -> void:
	var spot: Vector2 = _cast_bell()
	for how: String in ["downed", "downed in the air", "spawning"]:
		after_each()
		before_each()
		var there: Vector2 = spot + Vector2(0.0, 24.0)
		var body: Actor = _wizard(1, there) if how != "spawning" else _foe(there)
		_run(0.05)
		match how:
			"downed":
				body._down = true
				body.write_row()
			"spawning":
				body.spawn(1.2, &"")
			"downed in the air":
				fx.bus.caster_move_requested.emit(body.caster_number(), &"leap", Vector2(0.0, 0.1), 1.2, SpellTag.make(body.caster_number(), 0, 0, 0))
		_run(0.05)
		check(ringer.caster.cast(0), "a bell")
		_run(0.75)
		check(CarrierBell.of(fx.spells).bell_stands(0), "%s: it stands" % how)
		if how == "downed in the air":
			check(body.is_airborne(), "in the air as it lands")
			body._down = true
		_run(0.8)
		_check_clear(body, spot, how)


func test_who_is_put_clear_of_a_rim_is_put_in_no_other_wall() -> void:
	var spot: Vector2 = _cast_bell()
	_run(0.6)
	# As if a second bell's rim, 40 px off, crossed the first one's: each place about it is cleared of both.
	var second: Vector2 = spot + Vector2(40.0, 0.0)
	for turn in 16:
		for size: float in [6.0, 20.0]:
			var from: Vector2 = second + Vector2.from_angle(TAU * float(turn) / 16.0) * RADIUS
			var to: Vector2 = fx.projectiles.clear_of_rim(second, RADIUS, SpellLimits.BELL_RIM, from, size)
			check(not fx.projectiles.circle_blocked(to, size), "%d, %.0f px: clear at %s" % [turn, size, to])


func test_who_returns_from_a_fall_is_not_put_in_its_rim() -> void:
	var spot: Vector2 = _cast_bell()
	_run(0.6)
	var body: Actor = _wizard(1, spot + Vector2(0.0, 90.0))
	body.ground = spot + Vector2(0.0, 24.0)
	body.has_ground = true
	var told: Array[Vector2] = []
	fx.bus.body_returned.connect(func(_id: int, at: Vector2) -> void: told.append(at))
	body._land()
	_check_clear(body, spot, "back from its fall")
	check_equal(told, [body.place()] as Array[Vector2], "and told where it is")


func _ids(cards: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(cards)
	return out


## `cards` cast by the ringer, who goes `walk` pixels a step until a bell stands (`foe` with it, going
## `run` a step, INF for none): the bells then.
func _cast_going(cards: Array, walk: Vector2 = Vector2.ZERO, foe: Actor = null, run: Vector2 = Vector2.ZERO) -> CarrierBell:
	ringer.caster.set_staff(0, _ids(cards))
	_run(0.05)
	check(ringer.caster.cast(0), "%s is cast" % [cards])
	var bells: CarrierBell = CarrierBell.of(fx.spells)
	for i in 90:
		if not bells.bell_stands(0):
			ringer.set_place(ringer.place() + walk)
			if foe != null:
				foe.set_place(foe.place() + run)
		_run(STEP)
	return bells


func test_it_goes_along_with_whom_it_falls_on_until_it_lands() -> void:
	var bells: CarrierBell = _cast_going([&"bell"], Vector2(2.0, 0.0))
	check(ringer.place().x > RINGER.x + 50.0, "the wizard went %.0f px" % (ringer.place().x - RINGER.x))
	check(bells.bell_at(0).distance_to(ringer.place()) < 6.0, "and is under it: %.1f px off" % bells.bell_at(0).distance_to(ringer.place()))
	after_each()
	before_each()
	var foe: Actor = _foe(RINGER + Vector2(70.0, 0.0))
	bells = _cast_going([&"homing", &"bell"], Vector2(-1.0, 0.0), foe, Vector2(0.0, 1.5))
	check(foe.place().y > RINGER.y + 40.0, "the foe went %.0f px" % (foe.place().y - RINGER.y))
	check(bells.bell_at(0).distance_to(foe.place()) < 6.0, "a homing one goes along with its foe: %.1f px off" % bells.bell_at(0).distance_to(foe.place()))


## A foe that dies under it, or a caster downed, is not followed on: it falls where it was.
func test_it_falls_where_it_was_once_they_are_out_of_play() -> void:
	ringer.caster.set_staff(0, _ids([&"bell"]))
	_run(0.05)
	check(ringer.caster.cast(0), "cast")
	_run(0.2)
	ringer._down = true
	ringer.write_row()
	ringer.set_place(RINGER + Vector2(60.0, 0.0))
	_run(0.6)
	var bells: CarrierBell = CarrierBell.of(fx.spells)
	check(bells.bell_stands(0) and bells.bell_at(0).distance_to(RINGER) < 2.0, "it lands where the wizard fell")


## A foe's falls on itself, too; from a trigger, a Penta's points or a totem, where that cast it.
func test_it_falls_on_whoever_casts_it() -> void:
	var foe: Actor = fx.staffed_enemy([["bell"]], Vector2(400.0, 240.0))
	check(foe.caster.cast(0), "a foe casts")
	for i in 60:
		fx.combat.step(STEP)
		fx.projectiles.step(STEP)
		fx.spells.step(STEP)
	check(CarrierBell.of(fx.spells).bell_at(0).distance_to(foe.place()) < 1.0, "on itself")
	for cards: Array in [[&"on_cast", &"bolt", &"bell"], [&"penta", &"bell"], [&"on_expire", &"bolt", &"bell"], [&"skyfall", &"bell"]]:
		after_each()
		before_each()
		ringer.caster.set_staff(0, _ids(cards))
		_run(0.05)
		check(ringer.caster.cast(0), "%s is cast" % [cards])
		var bells: CarrierBell = CarrierBell.of(fx.spells)
		for i in 300:
			if bells.bell_count() > 0:
				break
			_run(STEP)
		_run(0.05)
		var off: float = bells.bell_at(0).distance_to(ringer.place()) if bells.bell_count() > 0 else -1.0
		match cards[0]:
			&"on_cast":
				check(off >= 0.0 and off < 1.0, "%s: on the wizard who cast it, %.0f px off" % [cards, off])
			&"on_expire":
				check(off > RADIUS, "%s: where the bolt ended, %.0f px off" % [cards, off])
			&"penta":
				check_equal(bells.bell_count(), 5, "one at each point")
				check(off > RADIUS, "and none on the wizard (%.0f px)" % off)
			_:
				check(off >= 0.0, "%s falls: %.0f px off" % [cards, off])


func test_reel_drags_nobody_through_its_wall() -> void:
	var spot: Vector2 = _cast_bell()
	_run(0.6)
	var shut_in: Actor = _foe(spot)
	fx.bus.reel_requested.emit(ringer.id, shut_in, 4.0, Color.WHITE, 0)
	_run(1.0)
	check(shut_in.place().distance_to(spot) < RADIUS, "not out of it (%.1f px)" % shut_in.place().distance_to(spot))
	_check_clear(shut_in, spot, "held up at its wall")
	# The other way: the caster in it, whom it draws outside.
	var outside: Actor = _foe(spot + Vector2(90.0, 0.0))
	ringer.set_place(spot)
	fx.bus.reel_requested.emit(ringer.id, outside, 4.0, Color.WHITE, 0)
	_run(1.0)
	check(outside.place().distance_to(spot) > RADIUS, "nor into it (%.1f px)" % outside.place().distance_to(spot))
	_check_clear(outside, spot, "held up outside it")


func test_no_fence_arc_goes_through_it() -> void:
	for shut: bool in [false, true]:
		var arena := ArenaScript.new(root)
		arena.projectiles.set_bounds(Rect2(-320.0, -320.0, 640.0, 640.0))
		# Two fenced runes, 80 px apart, a bell between them (or none).
		if shut:
			arena.install_cards(2, 0, ["bell"])
			arena.place_caster(2, Vector2(12.0 - 44.0, 0.0))
			check(arena.cast(2, 0), "a bell between")
		for seat in 2:
			arena.place_caster(seat, Vector2(-56.0 + 80.0 * float(seat), 0.0))
			arena.install_cards(seat, 0, ["fence", "rune"])
		arena.run(0.7)
		for seat in 2:
			check(arena.cast(seat, 0), "rune %d" % seat)
		arena.run(1.0)
		check_equal(arena.spells._fences.arc_count(), 0 if shut else 1, "a bell between two posts parts them" if shut else "with none they join")
		if shut:
			check_equal(CarrierBell.of(arena.spells).bell_strength(0), SpellLimits.BELL_STRENGTH, "and they do not strike it")
		arena.free_all()


func test_copycat_casts_a_bell() -> void:
	var foe: Actor = fx.staffed_enemy([["bell"]], RINGER + Vector2(150.0, 0.0))
	ringer.inventory.registry = fx.registry
	ringer.inventory.add(ItemStack.of(ItemKinds.SIGIL, COPYCAT.id, 1))
	check_equal(ringer.inventory.put_sigil(0, COPYCAT.id), Inventory.Refusal.NONE, "Copycat on its staff")
	check(foe.caster.cast(0), "an enemy casts a bell")
	for i in 60:
		ringer.step(STEP)
		fx.combat.step(STEP)
		fx.projectiles.step(STEP)
		fx.spells.step(STEP)
	check(ringer.caster.cast(0), "the copy is cast")
	var bells: CarrierBell = CarrierBell.of(fx.spells)
	_run(0.3)
	var its: int = 0
	for i in bells.bell_count():
		its += 1 if bells._bl_actor[i] == ringer.id else 0
	check_equal(its, 1, "a bell of the wizard's own falls")


## Whatever is cast by who stands in one rings it, though its wall cuts that short of its rim.
func test_every_weapon_rings_it_from_inside() -> void:
	for weapon: StringName in [&"hammer", &"whip", &"javelin", &"chakram", &"spray", &"flail", &"claws", &"katana", &"pulse"]:
		for sized: bool in [false, true]:
			after_each()
			before_each()
			var bells: CarrierBell = _cast_going([&"bigger", &"bell"] if sized else [&"bell"])
			ringer.caster.set_staff(0, _ids([weapon]))
			_run(0.05)
			check(ringer.caster.cast(0), "%s is cast" % weapon)
			_run(1.2)
			check(bells.bell_count() == 0 or bells.bell_strength(0) < SpellLimits.BELL_STRENGTH, "%s rings %s from inside" % [weapon, "a bigger one" if sized else "it"])
