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

## Drives a wizard as a player whose sticks say this.
class Hands:
	extends ActorController
	var unaimed: bool = true

	func think(actor: Actor, _delta: float) -> void:
		actor.intent.clear()
		actor.intent.unaimed = unaimed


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


func _hands(unaimed: bool) -> void:
	var hands := own(Hands.new()) as Hands
	hands.unaimed = unaimed
	ringer.drive(hands)


func _ids(cards: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(cards)
	return out


func _bell_at() -> Vector2:
	var bells: CarrierBell = CarrierBell.of(fx.spells)
	return bells.bell_at(0) if bells.bell_count() > 0 else Vector2.INF


## `cards` cast by a wizard that stands, unaimed: where the first bell stands a second later.
func _unaimed_cast(cards: Array, unaimed: bool = true) -> Vector2:
	after_each()
	before_each()
	ringer.caster.set_staff(0, _ids(cards))
	_hands(unaimed)
	_run(0.05)
	check(ringer.caster.cast(0), "%s is cast" % [cards])
	_run(1.0)
	return _bell_at()


## The owner, 2026-12-24: "With no aim, it lands on you as a quick shield."
func test_unaimed_it_lands_on_its_caster() -> void:
	check(_unaimed_cast([&"bell"]).distance_to(RINGER) < 1.0, "on the wizard's feet")
	check(CarrierBell.of(fx.spells).bell_stands(0), "and stands")
	check(ringer.place().distance_to(RINGER) < 1.0, "who is not moved")
	check(_unaimed_cast([&"bell"], false).distance_to(RINGER) > 40.0, "aimed it falls ahead")
	check(_unaimed_cast([&"plus_two", &"bell"]).distance_to(RINGER) < 1.0, "the first of three on the wizard")
	var bells: CarrierBell = CarrierBell.of(fx.spells)
	check_equal(bells.bell_count(), 3, "all three fell")
	check(bells.bell_at(1).distance_to(RINGER) > RADIUS and bells.bell_at(2).distance_to(RINGER) > RADIUS, "the others beside them")
	check(_unaimed_cast([&"nova", &"bell"]).distance_to(RINGER) > RADIUS, "a Nova's all round, as ever")


func test_a_mirrors_second_falls_behind() -> void:
	check(_unaimed_cast([&"mirror", &"bell"]).distance_to(RINGER) < 1.0, "the first on the wizard")
	var bells: CarrierBell = CarrierBell.of(fx.spells)
	check(bells.bell_count() == 2 and bells.bell_at(1).distance_to(RINGER) > RADIUS, "the other not")


func test_it_goes_along_with_a_wizard_who_walks_until_it_lands() -> void:
	_hands(true)
	_run(0.05)
	check(ringer.caster.cast(0), "cast as it walks")
	for i in 60:
		ringer.set_place(ringer.place() + (Vector2(2.0, 0.0) if not CarrierBell.of(fx.spells).bell_stands(0) else Vector2.ZERO))
		_run(STEP)
	check(ringer.place().x > RINGER.x + 50.0, "the wizard went %.0f px" % (ringer.place().x - RINGER.x))
	check(_bell_at().distance_to(ringer.place()) < 6.0, "and is under it: %.1f px off" % _bell_at().distance_to(ringer.place()))


## From another carrier, and for one nobody ever told of an aim (a foe, a bot), it falls as ever.
func test_a_payloads_bell_and_a_foes_fall_as_ever() -> void:
	for cards: Array in [[&"bolt", &"on_expire", &"bell"], [&"dash", &"on_expire", &"bell"], [&"bolt", &"on_cast", &"bell"], [&"penta", &"bell"], [&"totem", &"bell"]]:
		var at: Vector2 = _unaimed_cast(cards)
		var spoke: Vector2 = _unaimed_cast(cards, false)
		check_equal(at, spoke, "%s: the same aimed or not" % [cards])
	after_each()
	before_each()
	var foe: Actor = fx.staffed_enemy([["bell"]], Vector2(400.0, 240.0))
	check(foe.caster.cast(0), "a foe casts")
	for i in 60:
		fx.combat.step(STEP)
		fx.projectiles.step(STEP)
		fx.spells.step(STEP)
	check(_bell_at().distance_to(foe.place()) > 30.0, "ahead of it")


func test_the_ring_round_the_wizard_says_so() -> void:
	ringer.intent.unaimed = true
	check_equal(ringer.seen.drop_ring, RADIUS, "unaimed: as wide as the bell")
	ringer.intent.unaimed = false
	check_equal(ringer.seen.drop_ring, 0.0, "aimed: none")
	ringer.intent.unaimed = true
	for cards: Array in [[&"penta", &"bell"], [&"totem", &"bell"], [&"nova", &"bell"], [&"homing", &"bell"], [&"skyfall", &"bell"], [&"bolt", &"on_cast", &"bell"]]:
		ringer.caster.set_staff(0, _ids(cards))
		check_equal(ringer.seen.drop_ring, 0.0, "%s falls elsewhere: none" % [cards])
	ringer.caster.set_staff(0, _ids([&"bolt"]))
	check_equal(ringer.seen.drop_ring, 0.0, "no bell on any staff: none")


## It comes to its full width, for a wider bell too, and is gone again with the aim: never left between.
func test_that_ring_runs_to_its_end() -> void:
	var look := ringer.find_children("*", "StaffLook", true, false)[0] as StaffLook
	ringer.intent.unaimed = true
	for cards: Array in [[&"bell"], [&"bigger", &"bell"]]:
		ringer.caster.set_staff(0, _ids(cards))
		for i in 40:
			look.step(STEP)
		check(look._is_drop_settled() and look._drop_wide == ringer.seen.drop_ring and look._drop_shown == 1.0, "%s: %.1f px of %.1f" % [cards, look._drop_wide, ringer.seen.drop_ring])
	ringer.intent.unaimed = false
	for i in 40:
		look.step(STEP)
	check_equal(look._drop_shown, 0.0, "aimed: gone")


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
