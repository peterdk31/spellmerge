extends "res://tests/support/suite.gd"
## The Claws card and its kit (content/spells/carriers/claws/, core/spells/carriers/claws.gd; the
## owner, 2026-12-17): a mana-free melee carrier. The staff splits into three talons for its wind-up,
## then rakes three times in a row, each a narrow arc, the other way from the last and a little
## further out; each rake is its own hit, so a body in reach of all three is struck three times. Its
## blast and `on expire` happen where its last rake ends; the caster's own body is spared, and a shield
## or a deflect guards each rake's arc.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")

## A staff's cooldown long enough that it casts again only once the rakes and the staff animation
## are over, so they play at the card's own pace (`StaffPoses.leave_rates`).
const SLOW: float = 2.0
const STEP: float = 1.0 / 60.0


func _card() -> CarrierCard:
	return load("res://content/spells/carriers/claws/claws.tres") as CarrierCard


func test_the_card_is_a_valid_carrier() -> void:
	var card: CarrierCard = _card()
	check(card != null, "claws.tres loads as a CarrierCard")
	if card == null:
		return
	check_equal(card.id, &"claws", "its id is its folder")
	check_equal(card.carrier, &"claws", "it is claws")
	check_equal(card.staff_form, &"claws", "its staff splits into talons")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])
	var problems: Array[Dictionary] = SpellValidator._check_carrier(card)
	check(problems.is_empty(), "valid: %s" % [problems])
	check_equal(card.mana_cost, 0.0, "it costs no mana")
	check(card.wind_up > 0.0 and card.wind_up < 0.12, "it winds up, quicker than a swing")
	check(card.arc < 120.0, "each rake narrower than a swing's sweep")
	check(card.blueprint != null, "it is found by a blueprint")
	check(card.description.length() <= StoryValidator.MAX_DESCRIPTION_CHARS, "its builder line fits")


## Each rake reaches further than the last and turns the other way.
func test_its_rakes_reach_further_and_turn_by_turns() -> void:
	check_equal(CarrierClaws.rake_reach(30.0, 0), 30.0, "the first at its reach")
	check(CarrierClaws.rake_reach(30.0, 1) > 30.0, "the second further")
	check(CarrierClaws.rake_reach(30.0, 2) > CarrierClaws.rake_reach(30.0, 1), "the third further still")
	check_equal(CarrierClaws.rake_side(1, 0), 1, "the first its own way")
	check_equal(CarrierClaws.rake_side(1, 1), -1, "the second back")
	check_equal(CarrierClaws.rake_side(1, 2), 1, "the third its way again")
	check_equal(Carriers.of(&"claws").hits_per_target(_card().lifetime), CarrierClaws.RAKES, "three hits a target, for the builder's numbers")


## Its staff's strike keys rake as its rakes do (`CarrierClaws._rake_to`: from half its arc and
## RAKE_LEAN back to as far past, then back, then on again), at a rake's own ease, each a third of
## its strike, so the drawn talons stay on their rakes.
func test_its_staff_rakes_along_its_arcs() -> void:
	var card: CarrierCard = _card()
	var lean: float = card.arc * 0.5 + CarrierClaws.RAKE_LEAN
	var last_wind: Dictionary = {}
	var strikes: Array[Dictionary] = []
	for key: Dictionary in card.staff_pose:
		if key.get("phase") == "wind":
			last_wind = key
		elif key.get("phase") == "strike":
			strikes.append(key)
	check(is_equal_approx(float(last_wind.get("turn", 0.0)), -lean), "wound up to half its arc and its lean back (%s of %s)" % [last_wind.get("turn"), -lean])
	check_equal(strikes.size(), CarrierClaws.RAKES, "a strike key a rake")
	for n in strikes.size():
		var want: float = lean * float(CarrierClaws.rake_side(1, n))
		check(is_equal_approx(float(strikes[n].get("turn", 0.0)), want), "rake %d strikes to %s (%s)" % [n, want, strikes[n].get("turn")])
		check(absf(float(strikes[n].get("at", 0.0)) - float(n + 1) / float(CarrierClaws.RAKES)) < 0.001, "rake %d ends a third further through" % n)
		check_equal(String(strikes[n].get("ease", "inout")), "inout", "at a rake's own ease (`CarrierSwing.swing_ease`)")
		if n > 0:
			check(float(strikes[n].get("push", 0.0)) > float(strikes[n - 1].get("push", 0.0)), "rake %d reaches further out" % n)


func test_one_body_in_reach_is_struck_by_each_rake() -> void:
	var arena := ArenaScript.new(root)
	var hits: Array = []
	arena.bus.projectile_hit.connect(func(_caster: int, target: Node, _at: Vector2, _tag: int, _shot: int) -> void: hits.append(target))
	var imp: Node2D = arena.add_imp(Vector2(26.0, 0.0))
	arena.install_cards(0, 0, ["claws"], SLOW)
	check(arena.spells.cast_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, 0.0) != SpellsScript.REFUSED, "no mana needed")
	arena.run(_card().wind_up + _card().lifetime + 0.2)
	check_equal(hits.count(imp), CarrierClaws.RAKES, "struck once a rake")
	check_equal(CarrierClaws.of(arena.spells).rake_count(), 0, "the rakes are over")
	arena.free_all()


func test_nothing_is_hit_in_the_wind_up_and_the_later_rakes_reach_further() -> void:
	var arena := ArenaScript.new(root)
	var reach: float = _card().ray_length * _card().wizard_reach
	var hits: Array = []
	arena.bus.projectile_hit.connect(func(_caster: int, target: Node, _at: Vector2, _tag: int, _shot: int) -> void: hits.append(target))
	var near: Node2D = arena.add_imp(Vector2(26.0, 0.0))
	# Past the first rake's reach (with its body's radius), inside the last's.
	var mid: Node2D = arena.add_imp(Vector2(reach + 12.0, 0.0))
	var past: Node2D = arena.add_imp(Vector2(CarrierClaws.rake_reach(reach, CarrierClaws.RAKES - 1) + 30.0, 0.0))
	var behind: Node2D = arena.add_imp(Vector2(-26.0, 0.0))
	arena.install_cards(0, 0, ["claws"], SLOW)
	arena.cast(0, 0)
	arena.run(_card().wind_up - 0.03)
	check(hits.is_empty(), "nothing during the wind-up")
	var claws: CarrierClaws = CarrierClaws.of(arena.spells)
	# Through the first rake.
	var first_done: bool = false
	for _n in 60:
		arena.run(STEP)
		if _rake_now(claws) >= 1:
			first_done = true
			break
	check(first_done, "on to its second rake")
	check(hits.has(near), "the first rake strikes the near imp")
	check(not hits.has(mid), "not the one past its reach")
	arena.run(_card().lifetime + 0.2)
	check(hits.has(mid), "a later rake reaches it")
	check(not hits.has(past), "none reaches past the last rake")
	check(not hits.has(behind), "and none goes round behind")
	arena.free_all()


## The rake the one live cast is on (-1 for none live).
func _rake_now(claws: CarrierClaws) -> int:
	for at in claws.rake_slots():
		if claws.rake_on(at):
			return claws.rake_of(at)
	return -1


func test_its_caster_is_skipped_and_a_teammate_is_hit() -> void:
	var arena := ArenaScript.new(root)
	var hits: Array = []
	arena.bus.projectile_hit.connect(func(_caster: int, target: Node, _at: Vector2, _tag: int, _shot: int) -> void: hits.append(target))
	var own: Node2D = arena.add_guard(0, Vector2(6.0, 0.0))
	var mate: Node2D = arena.add_mate(Vector2(28.0, 0.0), 1)
	arena.install_cards(0, 0, ["claws"])
	arena.cast(0, 0)
	arena.run(1.0)
	check(not hits.has(own), "the caster's own body is not struck")
	check(hits.has(mate), "a teammate in reach is")
	arena.free_all()


func test_each_rake_shows_itself_and_its_payload_goes_off_at_the_end() -> void:
	var arena := ArenaScript.new(root)
	var shown: Array[float] = []
	arena.bus.carrier_shown.connect(func(_caster: int, card: StringName, _at: Vector2, _dir: Vector2, length: float, _tint: Color, _look: int) -> void:
		if card == &"claws":
			shown.append(length))
	var near: Node2D = arena.add_imp(Vector2(60.0, 30.0))
	arena.install_cards(0, 0, ["on_expire", "claws", "frost", "nova", "bolt"], SLOW)
	arena.cast(0, 0)
	arena.run(_card().wind_up + _card().lifetime + 0.6)
	check_equal(shown.size(), CarrierClaws.RAKES, "each rake shows itself")
	if shown.size() == CarrierClaws.RAKES:
		check(shown[0] < shown[1] and shown[1] < shown[2], "each further out: %s" % [shown])
	check(arena.was_given(near, &"chill"), "the payload nova went off where its last rake ended")
	arena.free_all()


func test_a_shield_blocks_and_a_deflect_turns_a_shot_coming_in() -> void:
	var arena := ArenaScript.new(root)
	var enemy: int = ActorSeats.enemy(arena.projectiles.actors)
	var blocked: Array = []
	arena.bus.shot_blocked.connect(func(_actor: int, _at: Vector2, _tag: int, _shot: int) -> void: blocked.append(1))
	arena.install_cards(0, 0, ["shield", "claws"], SLOW)
	arena.projectiles.spawn(enemy, Vector2(90.0, 0.0), Vector2(-240.0, 0.0), 3.0, 3.0, ManagerScript.LAYER_PLAYER)
	arena.cast(0, 0)
	arena.run(_card().wind_up + _card().lifetime)
	check(blocked.size() >= 1, "the shield stops a shot its rakes meet")
	arena.free_all()
	arena = ArenaScript.new(root)
	enemy = ActorSeats.enemy(arena.projectiles.actors)
	var deflected: Array = []
	arena.bus.shot_deflected.connect(func(actor: int, _at: Vector2, _tag: int, _shot: int) -> void: deflected.append(actor))
	arena.install_cards(0, 0, ["deflect", "claws"], SLOW)
	arena.projectiles.spawn(enemy, Vector2(90.0, 0.0), Vector2(-240.0, 0.0), 3.0, 3.0, ManagerScript.LAYER_PLAYER)
	arena.cast(0, 0)
	arena.run(_card().wind_up + _card().lifetime)
	check(deflected.has(0), "the deflect turns it as the caster's: %s" % [deflected])
	arena.free_all()


func test_four_players_rake_at_once() -> void:
	var arena := ArenaScript.new(root)
	var imps: Array[Node2D] = []
	for player in 4:
		var at := Vector2(0.0, 300.0 * player)
		arena.place_caster(player, at)
		imps.append(arena.add_imp(at + Vector2(26.0, 0.0)))
		arena.install_cards(player, 0, ["claws"])
	for player in 4:
		check(arena.cast(player, 0), "player %d rakes" % player)
	arena.run(1.0)
	for imp in imps:
		check(arena.lost(imp) > 0, "every imp in reach of its player was struck")
	arena.free_all()


func test_its_staff_splits_into_talons_and_goes_back() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["claws"], SLOW)
	var poses: StaffPoses = arena.spells.poses()
	check_equal(poses.staff_form(0), 0.0, "a staff before it rakes")
	arena.cast(0, 0)
	arena.run(_card().wind_up * 0.7)
	check_equal(poses.staff_form_id(0), &"claws", "its staff splits into talons")
	check(poses.staff_form(0) > 0.0, "already splitting in the wind-up: %f" % poses.staff_form(0))
	arena.run(_card().wind_up * 0.3 + _card().lifetime * 0.5)
	check(is_equal_approx(poses.staff_form(0), 1.0), "whole talons as it rakes")
	arena.run(1.0)
	check_equal(poses.staff_form(0), 0.0, "a staff again once it settles")
	arena.free_all()


## A Plus Two's three casts rake together; its staff plays one, the other two are echoes.
func test_a_plus_two_rakes_thrice_over_with_two_echoes() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["plus_two", "claws"])
	arena.cast(0, 0)
	var view := StandInView.new()
	var seen: int = 0
	for _n in 30:
		arena.run(STEP)
		if CarrierClaws.of(arena.spells).rake_count() == 3:
			arena.spells.read_stand_ins(view)
			seen = view.count
			break
	check_equal(CarrierClaws.of(arena.spells).rake_count(), 3, "three casts of claws")
	check_equal(seen, 2, "two echoes beside the staff's own")
	arena.free_all()


func test_clearing_the_runtime_ends_its_rakes() -> void:
	var arena := ArenaScript.new(root)
	var near: Node2D = arena.add_imp(Vector2(26.0, 0.0))
	arena.install_cards(0, 0, ["claws"])
	arena.cast(0, 0)
	arena.run(0.02)
	arena.spells.clear()
	arena.run(1.0)
	check_equal(arena.lost(near), 0, "no strike after the clear")
	check_equal(CarrierClaws.of(arena.spells).rake_count(), 0, "nothing left")
	arena.free_all()


func test_its_moments_have_their_cues_and_sounds() -> void:
	for cue: StringName in [_card().cast_cue, _card().shown_cue]:
		check(ResourceLoader.exists("res://content/cues/%s.tres" % cue), "cue %s exists" % cue)
	for sound: String in ["claws_cast", "claws_hit"]:
		check(ResourceLoader.exists("res://content/spells/carriers/claws/sounds/%s/%s.tres" % [sound, sound]), "sound %s exists" % sound)


func test_the_claws_form_grows_three_talons_out_of_the_tip() -> void:
	var tip := Vector2(16.0, 0.0)
	check_equal(StaffClaws.contact(tip, Vector2(0.0, 1.0)), tip, "no talons: the tip")
	var half: Vector2 = StaffClaws.contact(tip, Vector2(0.4, 1.0))
	var whole: Vector2 = StaffClaws.contact(tip, Vector2(1.0, 1.0))
	check(half.x > tip.x and whole.x > half.x, "they grow out of the tip: %s, %s" % [half, whole])
	check(is_equal_approx(whole.x - tip.x, StaffClaws.TALON_LONG), "the middle one straight out, its whole length: %s" % whole)
	var points := PackedVector2Array()
	points.resize(StaffClaws.SEGMENTS + 1)
	var top: Vector2 = StaffClaws.talon_points(points, tip, 1.0, 1.0, 0)
	var bottom: Vector2 = StaffClaws.talon_points(points, tip, 1.0, 1.0, StaffClaws.TALONS - 1)
	check(top.y < -1.0 and bottom.y > 1.0, "the outer two splay either side: %s, %s" % [top, bottom])
	check(is_equal_approx(top.y, -bottom.y), "evenly")


## Its casts take turns as a swing's do (the owner, 2026-12-17: "Alternate sides like Swing"): each
## starts from the side the last ended on, so its first rake turns the other way from the last cast's
## last rake, whatever its aim; the staff's animation turns with it.
func test_each_cast_starts_from_the_side_the_last_ended_on() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["claws"])
	var claws: CarrierClaws = CarrierClaws.of(arena.spells)
	var sides: Array[int] = []
	for n in 3:
		check(arena.cast(0, 0), "cast %d" % n)
		for _f in 60:
			arena.run(STEP)
			if claws.rake_count() > 0:
				break
		for at in claws.rake_slots():
			if claws.rake_on(at):
				sides.append(claws.cast_side(at))
		arena.run(1.5)
	check_equal(sides.size(), 3, "three casts seen")
	check_equal(sides[0], StaffPoses.up_side(Vector2.RIGHT), "the first from its aim's side")
	for n in range(1, sides.size()):
		check_equal(sides[n], -CarrierClaws.rake_side(sides[n - 1], CarrierClaws.RAKES - 1), "cast %d starts where cast %d ended" % [n, n - 1])
	check(sides[1] != sides[0], "so, with three rakes, the casts turn by turns")
	arena.free_all()


## Each rake is a claw-mark trail of its own (`read_view`, Feel's swing trails): at its rake's reach,
## its way, its share of the cast's time; a cast winding up has none.
func test_each_rake_is_a_trail_of_its_own() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["claws"], SLOW)
	var claws: CarrierClaws = CarrierClaws.of(arena.spells)
	var view := SwingView.new()
	view.hold_own()
	arena.cast(0, 0)
	arena.run(0.01)
	claws.read_view(view)
	check_equal(view.rows, 0, "no mark while it winds up")
	var seen: Dictionary = {}
	for _f in 60:
		arena.run(STEP)
		claws.read_view(view)
		if view.rows == 0:
			continue
		check_equal(view.rows, 1, "a row: the rake it is on")
		var rake: int = _rake_now(claws)
		seen[view.born[0]] = rake
		check(is_equal_approx(view.reach(0), CarrierClaws.rake_reach((_card().ray_length * _card().wizard_reach), rake)), "rake %d at its own reach" % rake)
		var at: int = 0
		for row in claws.rake_slots():
			if claws.rake_on(row):
				at = row
		check_equal(view.side[0], CarrierClaws.rake_side(claws.cast_side(at), rake), "turning its rake's way")
		check(view.age[0] >= view.wind[0] - 0.0001, "its rake under way")
	check_equal(seen.size(), CarrierClaws.RAKES, "a trail a rake: %s" % [seen])
	check(arena.spells.view.rakes() != null, "the view hands them to Feel")
	arena.free_all()


## The casts of one step (a Plus Two's three) turn alike, and the next cast turns from where they
## ended: they count as one cast for its turns, and a cleared runtime starts from its aim again.
func test_one_steps_casts_turn_alike_and_count_as_one() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["plus_two", "claws"])
	var claws: CarrierClaws = CarrierClaws.of(arena.spells)
	var rounds: Array[Array] = []
	for n in 2:
		check(arena.cast(0, 0), "cast %d" % n)
		var sides: Array[int] = []
		for _f in 60:
			arena.run(STEP)
			if claws.rake_count() == 3:
				for at in claws.rake_slots():
					if claws.rake_on(at):
						sides.append(claws.cast_side(at))
				break
		rounds.append(sides)
		arena.run(1.5)
	check_equal(rounds[0].size(), 3, "three casts the first time")
	check(rounds[0].count(rounds[0][0]) == 3 and rounds[1].count(rounds[1][0]) == 3, "each step's casts turn alike: %s" % [rounds])
	check_equal(rounds[1][0], -CarrierClaws.rake_side(rounds[0][0], CarrierClaws.RAKES - 1), "the next starts where they ended, flipped once")
	arena.spells.clear()
	check_equal(claws.pose_side(0, Vector2.LEFT), StaffPoses.up_side(Vector2.LEFT), "cleared: from its aim's side again")
	arena.free_all()
