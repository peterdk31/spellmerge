extends "res://tests/support/sigil_rig.gd"
## Left Behind (content/sigils/left_behind/): as its holder's own dash, teleport, leap or burrow begins, its
## staff casts its next spell once from where the holder stood, along the aim then, whatever the holder does
## after; never for what moves the holder otherwise, never a spell that would move them, and at the staff's
## own cooldown and mana.
const ID: StringName = &"left_behind"
const MOVES: Array[StringName] = [&"dash", &"teleport", &"leap", &"burrow", &"swap"]
const FAR: Vector2 = Vector2(300.0, 0.0)

var _from: PackedVector2Array = PackedVector2Array()
var _moves: int = 0


func before_each() -> void:
	super()
	_from.clear()
	_moves = 0
	_world.bus.cast_left.connect(func(_caster: int, _at: int) -> void:
		_casts += 1
		_from.append(_world.spells.leaving_origin()))


## A wizard with `cards` on RB's staff and the sigil on it.
func _holder(cards: Array[StringName]) -> Actor:
	var body: Actor = _wizard(ID)
	body.caster.set_staff(0, cards)
	_world.bus.caster_move_requested.connect(func(caster: int, _mode: StringName, _move: Vector2, _seconds: float, _tag: int) -> void:
		if caster == body.caster.number:
			_moves += 1)
	_run(0.5)
	_casts = 0
	return body


## A wizard with `first` on RB and `behind` on RT, the sigil on RT's staff.
func _two_staffs(first: Array[StringName], behind: Array[StringName]) -> void:
	var second: StaffBase = _staff.duplicate() as StaffBase
	second.id = &"second"
	var hands: Array[StaffBase] = [_staff, second, null, null]
	var body: Actor = _world.wizard(0, Vector2.ZERO, [first, behind, [], []], null, false, hands)
	_world.add(body)
	body.caster.set_sigils(1, [_world.registry.get_resource(&"sigils", ID) as SigilBase] as Array[SigilBase])
	_world.bus.caster_move_requested.connect(func(caster: int, _mode: StringName, _move: Vector2, _seconds: float, _tag: int) -> void:
		if caster == body.caster.number:
			_moves += 1)
	_run(0.5)


## The holder's own move begins, told as Spells tells it, and its body is then `FAR` away.
func _moved(body: Actor, mode: StringName = &"dash") -> void:
	_world.bus.caster_move_requested.emit(body.caster.number, mode, FAR, 0.1, 0)
	_moves = 0
	body.set_place(body.place() + FAR)


func test_it_is_valid_content() -> void:
	var sigil: SigilBase = _check_sigil(ID, SigilBase.LEAVES)
	check_equal(sigil.tier, 2, "rare")


func test_it_casts_once_from_where_the_dash_began() -> void:
	var body: Actor = _holder([&"bolt"])
	check_equal(_casts_in(1.0), 0, "no move: it waits for a press")
	var tip: Vector2 = body.muzzle_position()
	_moved(body)
	check_equal(_casts_in(1.0), 1, "once")
	check(_from[0].distance_to(tip) < 1.0, "from where the staff's tip was (%s, %s)" % [_from[0], tip])


## The cards themselves, the body moved by its own Mover: a teleport has it away at once, a burrow under.
func test_it_casts_where_each_real_move_began() -> void:
	for card: StringName in SigilBase.LEAVING_MOVES:
		_two_staffs([card], [&"bolt"])
		var body: Actor = _world.wizards[0]
		var tip: Vector2 = body.muzzle_position()
		body.caster.cast(0)
		# A leap winds up first.
		for n in 60:
			if _moves > 0:
				break
			_world.run(1)
		check_equal(_moves, 1, "%s moves" % card)
		_casts = 0
		_from.clear()
		_world.run(3)
		check_equal(_casts, 1, "%s: cast" % card)
		check(not _from.is_empty() and _from[0].distance_to(tip) < 1.0, "%s: from where it began (%s, %s)" % [card, _from, tip])
		_world.run(60)
		# (A burrow goes where its holder walks.)
		check(card == &"burrow" or body.place().distance_to(Vector2.ZERO) > 20.0, "%s: the holder is away" % card)
		after_each()
		before_each()


## A dash along the aim runs through what the ghost swings or beams there. (A shot is as any of its
## caster's: it hurts them once it has left them.)
func test_it_spares_its_holder() -> void:
	for cards: Array in [[&"beam"], [&"hammer"], [&"scythe"], [&"katana"]]:
		var row: Array[StringName] = []
		row.assign(cards)
		_two_staffs([&"dash"], row)
		var body: Actor = _world.wizards[0]
		body.health.invincible = false
		var hits: Array[int] = [0]
		body.damaged.connect(func(_by: int, _amount: float, _element: StringName) -> void: hits[0] += 1)
		body.caster.cast(0)
		_world.run(60)
		check(_casts >= 2, "%s: cast" % [cards])
		check_equal(hits[0], 0, "%s hurts its holder" % [cards])
		after_each()
		before_each()


func test_only_its_holder_s_own_moves_count() -> void:
	var body: Actor = _holder([&"bolt"])
	_world.bus.caster_move_requested.emit(body.caster.number + 1, &"dash", FAR, 0.1, 0)
	check_equal(_casts_in(0.5), 0, "another's")
	for mode: StringName in [&"pull", &"swap", &"recoil"]:
		_world.bus.caster_move_requested.emit(body.caster.number, mode, FAR, 0.1, 0)
		check_equal(_casts_in(0.5), 0, "a %s moves the holder" % mode)
	for mode: StringName in SigilBase.LEAVING_MOVES:
		_world.bus.caster_move_requested.emit(body.caster.number, mode, FAR, 0.1, 0)
		check_equal(_casts_in(0.5), 1, "a %s is the holder's own" % mode)


func test_it_pays_and_waits_as_any_cast_and_saves_nothing_up() -> void:
	_staff.mana_regen = 0.0
	var body: Actor = _holder([&"bolt"])
	var before: float = body.caster.mana_of(0)
	_moved(body)
	_run(0.05)
	check_equal(_casts, 1, "cast")
	check(body.caster.mana_of(0) < before, "its mana is paid")
	check(_world.spells.cooldown_left(body.caster.number, 0) > 0.0, "its staff is busy")
	_moved(body)
	check_equal(_casts_in(1.0), 0, "a dash while it is busy is not made up for")
	body.caster.set_mana(0, 0.0)
	_moved(body)
	check_equal(_casts_in(0.5), 0, "nor one without the mana")


func test_a_spell_that_would_move_the_holder_is_not_cast() -> void:
	for cards: Array in [[&"dash"], [&"teleport"], [&"leap"], [&"burrow"], [&"swap"], [&"pull", &"bolt"], [&"on_hit", &"bolt", &"teleport"]]:
		var row: Array[StringName] = []
		row.assign(cards)
		var body: Actor = _holder(row)
		var mana: float = body.caster.mana_of(0)
		_moved(body)
		check_equal(_casts_in(0.5), 0, "%s" % [cards])
		check_equal(_moves, 0, "%s moves nobody" % [cards])
		check_equal(body.caster.mana_of(0), mana, "%s costs nothing" % [cards])
		after_each()
		before_each()


## Every card that wields something, and every kind of carrier, leaves from the spot, the holder gone.
func test_any_carrier_casts_there() -> void:
	for card: StringName in _world.registry.get_ids(&"spells"):
		if MOVES.has(card) or _world.spells.component_kind(card) != &"carrier":
			continue
		var body: Actor = _holder([card])
		var hand: Vector2 = body.aim_pivot()
		_moved(body)
		check_equal(_casts_in(1.0), 1, "%s" % card)
		check(_from.is_empty() or _from[-1].distance_to(hand) < 40.0, "%s from the spot" % card)
		check_equal(_moves, 0, "%s moves nobody" % card)
		after_each()
		before_each()


## Its staff is not in any hand there: a stand-in swings it, where the holder's hand was.
func test_a_swing_is_a_stand_in_s_at_the_spot() -> void:
	for card: StringName in [&"katana", &"claws", &"hammer", &"javelin", &"whip", &"scythe", &"flail"]:
		var body: Actor = _holder([card])
		var hand: Vector2 = body.aim_pivot()
		_moved(body)
		_run(0.1)
		var seen: StandInView = _world.spells.view.stand_ins()
		check(seen.count > 0 and seen.hand[0].distance_to(hand) < 2.0, "%s: %d, at %s, not %s" % [card, seen.count, seen.hand[0] if seen.count > 0 else Vector2.INF, hand])
		after_each()
		before_each()


func test_a_wound_up_cast_stays_where_the_dash_began() -> void:
	_staff.wind_up = 0.4
	var body: Actor = _holder([&"bolt"])
	var tip: Vector2 = body.muzzle_position()
	_moved(body)
	_run(0.2)
	check_equal(_world.projectiles.get_count(), 0, "still winding up")
	_run(0.25)
	check_equal(_world.projectiles.get_count(), 1, "out")
	var at: Vector2 = Vector2.INF
	for slot in _world.projectiles.get_cap():
		if _world.projectiles.is_alive(slot):
			at = _world.projectiles.get_position_of(slot)
	check(at.distance_to(tip) < 60.0, "near the spot (%s)" % at)


func test_a_sustained_card_lives_once_and_is_not_held() -> void:
	var body: Actor = _holder([&"hold", &"beam"])
	_moved(body)
	_run(0.1)
	check_equal(_casts, 1, "cast")
	check(_world.spells.view.beams().on.has(1), "its beam is on")
	check(not body.caster.is_holding(0), "nothing is held")
	_run(8.0)
	check(not _world.spells.view.beams().on.has(1), "and it has ended")


func test_it_casts_while_a_leap_has_the_holder_in_the_air() -> void:
	var body: Actor = _holder([&"bolt"])
	_moved(body, &"leap")
	check_equal(_casts_in(0.1), 1, "at once, not on the landing")


func test_with_staff_souls_it_casts_nothing() -> void:
	var body: Actor = _holder([&"bolt"])
	body.inventory.add(ItemStack.of(ItemKinds.SIGIL, &"staff_souls", 1))
	body.inventory.put_sigil(0, &"staff_souls")
	_moved(body)
	_run(0.1)
	check_equal(_casts, 0, "its souls cast that staff, never its holder")


func test_where_it_began_is_state() -> void:
	var body: Actor = _holder([&"bolt"])
	_moved(body)
	_check_through_snapshot(body, 1.0)
