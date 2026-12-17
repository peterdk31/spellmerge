extends "res://tests/support/suite.gd"
## The Chakram card and its kit (content/spells/carriers/chakram/, core/spells/carriers/chakram.gd;
## the owner, 2026-12-17): a mana-free melee carrier. The staff's head becomes a ring blade for its
## wind-up, is thrown out along the aim to its reach, hangs there spinning, then cuts its way back to
## its caster's hand: it strikes what it passes on the way out and again on the way back. Its blast
## and `on expire` go off where it hangs; the caster's own body is spared, and a shield or a deflect
## works on the shots its ring passes. The staff shows without its head while the ring is out.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")


## A staff's cooldown long enough that it casts again only once a throw and its staff animation are
## over, so they play at the card's own pace (`StaffPoses.leave_rates`).
const SLOW: float = 2.0


func _card() -> CarrierCard:
	return load("res://content/spells/carriers/chakram/chakram.tres") as CarrierCard


func test_the_card_is_a_valid_carrier() -> void:
	var card: CarrierCard = _card()
	check(card != null, "chakram.tres loads as a CarrierCard")
	if card == null:
		return
	check_equal(card.id, &"chakram", "its id is its folder")
	check_equal(card.carrier, &"chakram", "it is a chakram")
	check_equal(card.staff_form, &"chakram", "its staff's head becomes a ring")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])
	var problems: Array[Dictionary] = SpellValidator._check_carrier(card)
	check(problems.is_empty(), "valid: %s" % [problems])
	check_equal(card.mana_cost, 0.0, "it costs no mana")
	check(card.wind_up > 0.0, "it winds up, so it can be seen coming")
	check(card.blueprint != null, "it is found by a blueprint")
	check(card.description.length() <= StoryValidator.MAX_LORE_CHARS, "its builder line fits")


func test_its_flight_goes_out_hangs_and_comes_back() -> void:
	var from := Vector2(14.0, 0.0)
	var far := Vector2(72.0, 0.0)
	var catch := Vector2(20.0, 10.0)
	check_equal(CarrierChakram.flight_at(0.0, from, far, catch), from, "on the staff as it leaves")
	var early: float = CarrierChakram.flight_at(0.1, from, far, catch).x - from.x
	var later: float = far.x - CarrierChakram.flight_at(CarrierChakram.OUT_SHARE - 0.1, from, far, catch).x
	check(early > later * 2.0, "fast as it leaves, slowing to a stop: %f, %f" % [early, later])
	check_equal(CarrierChakram.flight_at(CarrierChakram.OUT_SHARE + CarrierChakram.HANG_SHARE * 0.5, from, far, catch), far, "hanging at its reach")
	check(not CarrierChakram.coming_back(CarrierChakram.OUT_SHARE + CarrierChakram.HANG_SHARE * 0.5), "still on its way out while it hangs")
	check(CarrierChakram.coming_back(CarrierChakram.OUT_SHARE + CarrierChakram.HANG_SHARE + 0.01), "then on its way back")
	check_equal(CarrierChakram.flight_at(1.0, from, far, catch), catch, "caught where its caster's staff is now")


func test_it_cuts_its_way_out_and_back_and_no_further() -> void:
	var arena := ArenaScript.new(root)
	var hits: Array = []
	arena.bus.projectile_hit.connect(func(_caster: int, target: Node, _at: Vector2, _tag: int, _shot: int) -> void: hits.append(target))
	var near: Node2D = arena.add_imp(Vector2(34.0, 0.0))
	var far: Node2D = arena.add_imp(Vector2(64.0, 0.0))
	var beside: Node2D = arena.add_imp(Vector2(34.0, 40.0))
	var past: Node2D = arena.add_imp(Vector2(140.0, 0.0))
	arena.install_cards(0, 0, ["chakram"], SLOW)
	check(arena.spells.cast_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, 0.0) != SpellsScript.REFUSED, "no mana needed")
	arena.run(_card().wind_up - 0.05)
	check(hits.is_empty(), "nothing during the wind-up")
	arena.run(_card().lifetime + 0.4)
	check_equal(hits.count(near), 2, "the near imp is cut on the way out and on the way back")
	check(hits.count(far) >= 1, "the far one is cut too: %d" % hits.count(far))
	check_equal(arena.lost(beside), 0, "not one beside its way")
	check_equal(arena.lost(past), 0, "nor one past its reach")
	check_equal(CarrierChakram.of(arena.spells).throw_count(), 0, "it was caught")
	arena.free_all()


func test_it_comes_back_to_its_caster_where_it_walked() -> void:
	var arena := ArenaScript.new(root)
	var caught: Array[Vector2] = []
	arena.bus.carrier_ended.connect(func(_caster: int, card: StringName, at: Vector2, _dir: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if card == &"chakram":
			caught.append(at))
	arena.install_cards(0, 0, ["chakram"], SLOW)
	arena.cast(0, 0)
	arena.run(_card().wind_up + _card().lifetime * 0.5)
	arena.move_caster(0, Vector2(0.0, 60.0))
	arena.spells.set_aim(0, Vector2(0.0, 60.0), Vector2.RIGHT, Vector2(0.0, 60.0))
	arena.run(_card().lifetime)
	check_equal(caught.size(), 1, "its catch is told once")
	if caught.size() == 1:
		var hand := Vector2(0.0, 60.0)
		check(absf(caught[0].distance_to(hand) - CarrierChakram.HEAD_START) < 1.0, "caught on its caster's staff where it walked to: %s, %s" % [caught[0], hand])
	arena.free_all()


func test_a_wall_stops_its_throw_short() -> void:
	var arena := ArenaScript.new(root)
	arena.add_wall(Rect2(40.0, -40.0, 16.0, 80.0))
	arena.install_cards(0, 0, ["chakram"], SLOW)
	arena.cast(0, 0)
	arena.run(_card().wind_up + 0.05)
	var chakrams: CarrierChakram = CarrierChakram.of(arena.spells)
	var row: int = -1
	for at in 8:
		if chakrams.throw_on(at):
			row = at
	check(row >= 0, "a throw is out")
	if row >= 0:
		check(chakrams.throw_far(row).x <= 40.0 - _card().radius + 0.5, "it hangs short of the wall: %s" % chakrams.throw_far(row))
	arena.free_all()


func test_its_caster_is_skipped_and_a_teammate_is_hit() -> void:
	var arena := ArenaScript.new(root)
	var hits: Array = []
	arena.bus.projectile_hit.connect(func(_caster: int, target: Node, _at: Vector2, _tag: int, _shot: int) -> void: hits.append(target))
	var own: Node2D = arena.add_guard(0, Vector2(6.0, 0.0))
	var mate: Node2D = arena.add_mate(Vector2(40.0, 0.0), 1)
	arena.install_cards(0, 0, ["chakram"])
	arena.cast(0, 0)
	arena.run(1.6)
	check(not hits.has(own), "the caster's own body is not struck, not even as the ring is caught")
	check(hits.has(mate), "a teammate on its way is")
	arena.free_all()


func test_its_blast_and_payload_go_off_where_it_hangs() -> void:
	var arena := ArenaScript.new(root)
	var near: Node2D = arena.add_imp(Vector2(72.0, 34.0))
	arena.install_cards(0, 0, ["on_expire", "chakram", "frost", "nova", "bolt"], SLOW)
	arena.cast(0, 0)
	arena.run(_card().wind_up + _card().lifetime * (CarrierChakram.OUT_SHARE + CarrierChakram.HANG_SHARE) + 0.3)
	check(arena.was_given(near, &"chill"), "the payload nova went off where it hung, as it turned back")
	arena.free_all()


func test_a_shield_blocks_and_a_deflect_turns_the_shots_it_passes() -> void:
	var arena := ArenaScript.new(root)
	var enemy: int = ActorSeats.enemy(arena.projectiles.actors)
	var blocked: Array = []
	arena.bus.shot_blocked.connect(func(_actor: int, _at: Vector2, _tag: int, _shot: int) -> void: blocked.append(1))
	arena.install_cards(0, 0, ["shield", "chakram"], SLOW)
	arena.cast(0, 0)
	arena.run(_card().wind_up + 0.1)
	arena.projectiles.spawn(enemy, Vector2(60.0, 90.0), Vector2(0.0, -150.0), 3.0, 3.0, ManagerScript.LAYER_PLAYER)
	arena.run(0.9)
	check(blocked.size() >= 1, "the shield stops a shot its ring passes")
	arena.free_all()
	arena = ArenaScript.new(root)
	enemy = ActorSeats.enemy(arena.projectiles.actors)
	var deflected: Array = []
	arena.bus.shot_deflected.connect(func(actor: int, _at: Vector2, _tag: int, _shot: int) -> void: deflected.append(actor))
	arena.install_cards(0, 0, ["deflect", "chakram"], SLOW)
	arena.cast(0, 0)
	arena.run(_card().wind_up + 0.1)
	arena.projectiles.spawn(enemy, Vector2(60.0, 90.0), Vector2(0.0, -150.0), 3.0, 3.0, ManagerScript.LAYER_PLAYER)
	arena.run(0.9)
	check(deflected.has(0), "the deflect turns it as the caster's: %s" % [deflected])
	arena.free_all()


func test_four_players_throw_at_once() -> void:
	var arena := ArenaScript.new(root)
	var imps: Array[Node2D] = []
	for player in 4:
		var at := Vector2(0.0, 300.0 * player)
		arena.place_caster(player, at)
		imps.append(arena.add_imp(at + Vector2(40.0, 0.0)))
		arena.install_cards(player, 0, ["chakram"])
	for player in 4:
		check(arena.cast(player, 0), "player %d throws" % player)
	arena.run(1.6)
	for imp in imps:
		check(arena.lost(imp) > 0, "every imp on its player's throw was struck")
	arena.free_all()


func test_its_staff_head_becomes_a_ring_thrown_and_caught() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["chakram"], SLOW)
	var poses: StaffPoses = arena.spells.poses()
	check_equal(poses.staff_form(0), 0.0, "a staff before it throws")
	arena.cast(0, 0)
	arena.run(_card().wind_up * 0.5)
	check_equal(poses.staff_form_id(0), &"chakram", "its staff's head turns into a ring")
	check(poses.staff_form(0) > 0.0, "already turning in the wind-up: %f" % poses.staff_form(0))
	check(not poses.staff_land_point(0).is_finite(), "its ring on the staff while it winds up")
	arena.run(_card().wind_up * 0.5 + _card().lifetime * (CarrierChakram.OUT_SHARE + CarrierChakram.HANG_SHARE * 0.5))
	check(is_equal_approx(poses.staff_form(0), 1.0), "a whole ring while it is out")
	var ring: Vector2 = poses.staff_land_point(0)
	check(ring.is_finite() and absf(ring.x - _card().ray_length) < 0.5, "its look strikes where the ring hangs: %s" % ring)
	arena.run(_card().lifetime * 0.6)
	check(not poses.staff_land_point(0).is_finite(), "caught: the ring is back on the staff")
	arena.run(1.0)
	check_equal(poses.staff_form(0), 0.0, "a staff again once it settles")
	arena.free_all()


func test_the_form_cuts_the_staffs_head_as_its_ring_grows() -> void:
	var tip: float = 14.0
	check(not is_finite(StaffChakram.cut_of(tip, 0.0)), "a staff with no ring is drawn whole")
	var forming: float = StaffChakram.cut_of(tip, 0.3)
	var whole: float = StaffChakram.cut_of(tip, 1.0)
	check(forming > whole, "its head goes from the top down as the ring grows: %f, %f" % [forming, whole])
	check(is_equal_approx(whole * tip, tip - StaffChakram.HEAD_CUT), "all of its head gone once it is a ring: %f" % (whole * tip))
	check(StaffChakram.cut_of(tip, 0.01) * tip > tip, "nothing cut the moment it begins, so nothing jumps")
	check(StaffChakram.ring_at(Vector2(tip, 0.0), Vector2(1.0, 1.0), Vector2.INF).is_equal_approx(Vector2(tip, 0.0)), "on the tip while on the staff")
	check(StaffChakram.ring_at(Vector2(tip, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 50.0)).is_equal_approx(Vector2(0.0, 50.0)), "out where it was thrown")
	check(StaffChakram.contact(Vector2(tip, 0.0), Vector2(1.0, 1.0)).x > tip, "it strikes past the tip")


func test_clearing_the_runtime_ends_a_throw() -> void:
	var arena := ArenaScript.new(root)
	var near: Node2D = arena.add_imp(Vector2(40.0, 0.0))
	arena.install_cards(0, 0, ["on_expire", "chakram", "frost", "nova", "bolt"])
	arena.cast(0, 0)
	arena.run(0.05)
	arena.spells.clear()
	arena.run(1.6)
	check_equal(arena.lost(near), 0, "no strike after the clear")
	check_equal(CarrierChakram.of(arena.spells).throw_count(), 0, "nothing left")
	arena.free_all()


func test_its_moments_have_their_cues_and_sounds() -> void:
	for cue: StringName in [_card().cast_cue, _card().end_cue]:
		check(ResourceLoader.exists("res://content/cues/%s.tres" % cue), "cue %s exists" % cue)
	var caught: CueBase = load("res://content/cues/%s.tres" % _card().end_cue) as CueBase
	check(caught != null and caught.sound == &"chakram_catch", "it is caught with its ring of steel")
	for sound: String in ["chakram_throw", "chakram_hit", "chakram_catch"]:
		check(ResourceLoader.exists("res://content/spells/carriers/chakram/sounds/%s/%s.tres" % [sound, sound]), "sound %s exists" % sound)


## Thrown as fast as a staff allows (Faster Casting on a wand's 0.15 s cooldown), each throw goes out
## and comes all the way back before the next one winds up (#1406: an animation plays faster, never
## cut), and strikes the body on its way as many times.
func test_thrown_as_fast_as_it_can_each_throw_comes_back() -> void:
	var arena := ArenaScript.new(root)
	var imp: Node2D = arena.add_imp(Vector2(40.0, 0.0))
	arena.install_cards(0, 0, ["faster_casting", "chakram"], 0.15)
	var chakrams: CarrierChakram = CarrierChakram.of(arena.spells)
	var hits: Array = []
	arena.bus.projectile_hit.connect(func(_caster: int, target: Node, _at: Vector2, _tag: int, _shot: int) -> void: hits.append(target))
	var struck: Array[int] = []
	for n in 3:
		var before: int = hits.count(imp)
		check(arena.cast(0, 0), "throw %d is cast" % n)
		arena.run(1.0 / 60.0)
		while arena.spells.cooldown_left(0, 0) > 0.0 and arena.time < 30.0:
			arena.run(1.0 / 60.0)
		check_equal(chakrams.throw_count(), 0, "throw %d is caught before the next is cast" % n)
		struck.append(hits.count(imp) - before)
	check(struck[0] == 2 and struck[1] == 2 and struck[2] == 2, "each throw strikes the body on its way out and back: %s" % [struck])
	arena.free_all()


## It is thrown along an aim: the staff's spread scatters it, so Sniper works on it; Return does nothing
## (it comes back of itself).
func test_sniper_works_and_return_is_wasted() -> void:
	check(StaffCompiler.card_works(load("res://content/spells/modifiers/sniper/sniper.tres") as SpellComponent, &"chakram"), "Sniper steadies its throw")
	check(not StaffCompiler.card_works(load("res://content/spells/modifiers/return/return.tres") as SpellComponent, &"chakram"), "Return is wasted: it comes back already")


## On its way back it flies straight to its caster's staff from wherever the caster walked (the owner,
## 2026-12-17: "Catch from any side"), cutting a body on that way that its throw never passed.
func test_it_comes_back_straight_from_any_side() -> void:
	var arena := ArenaScript.new(root)
	var hits: Array = []
	arena.bus.projectile_hit.connect(func(_caster: int, target: Node, _at: Vector2, _tag: int, _shot: int) -> void: hits.append(target))
	# On the straight way back from where it hangs (72, 0) to the hand at (0, 60): off its throw's line.
	var aside: Node2D = arena.add_imp(Vector2(36.0, 30.0))
	arena.install_cards(0, 0, ["chakram"], SLOW)
	arena.cast(0, 0)
	arena.run(_card().wind_up + 0.05)
	arena.move_caster(0, Vector2(0.0, 60.0))
	arena.spells.set_aim(0, Vector2(0.0, 60.0), Vector2.RIGHT, Vector2(0.0, 60.0))
	arena.run(_card().lifetime + 0.3)
	check_equal(hits.count(aside), 1, "the body beside its caster is cut once, on the way back")
	arena.free_all()


## Faster makes the whole throw quicker, out, hanging and back (the owner, 2026-12-17: "Faster speeds
## the throw").
func test_faster_speeds_the_whole_throw() -> void:
	check(StaffCompiler.card_works(load("res://content/spells/modifiers/faster/faster.tres") as SpellComponent, &"chakram"), "Faster works on it")
	var plain: float = -1.0
	var faster: float = -1.0
	for cards: Array in [["chakram"], ["faster", "chakram"]]:
		var arena := ArenaScript.new(root)
		arena.install_cards(0, 0, cards, SLOW)
		arena.cast(0, 0)
		var flew: float = 0.0
		arena.run(_card().wind_up)
		while CarrierChakram.of(arena.spells).throw_count() > 0 and flew < 5.0:
			arena.run(1.0 / 60.0)
			flew += 1.0 / 60.0
		if cards.size() == 1:
			plain = flew
		else:
			faster = flew
		arena.free_all()
	check(plain > 0.0 and faster > 0.0 and faster < plain * 0.8, "a faster throw is caught sooner: %f, %f" % [plain, faster])
