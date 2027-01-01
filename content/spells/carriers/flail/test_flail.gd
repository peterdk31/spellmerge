extends "res://tests/support/suite.gd"
## The Flail card and its kit (content/spells/carriers/flail/): a mana-free melee carrier. In a wizard's hands it is an
## overhead smash (its `wizard_move`, core/spells/carriers/smash.gd; the owner, 2026-12-31), tested in
## `tests/core/test_smash.gd`; here its card, and the whirl it stays in a foe's hands (core/spells/carriers/flail.gd; the
## owner, 2026-12-16; every cast here is a foe's build, `FOE`). The staff's head swells into a spiked ball for its
## wind-up, then breaks off on a chain and whirls round its caster for its lifetime, TURNS times,
## gathering speed; it strikes what its chain and head pass, a body again only after REHIT_GAP, goes
## with its caster's hand as it walks, and snaps back onto the staff at the end, where its blast and
## `on expire` happen. The caster's own body is spared, and a shield or a deflect works on the shots
## its head passes.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")


## A staff's cooldown long enough that it casts again only once a whirl and its staff animation are
## over, so they play at the card's own pace (`StaffPoses.leave_rates`).
const SLOW: float = 2.0


## The card as a foe holds it.
const FOE: bool = true


func _card() -> CarrierCard:
	return load("res://content/spells/carriers/flail/flail.tres") as CarrierCard


func test_the_card_is_a_valid_carrier() -> void:
	var card: CarrierCard = _card()
	check(card != null, "flail.tres loads as a CarrierCard")
	if card == null:
		return
	check_equal(card.id, &"flail", "its id is its folder")
	check_equal(card.carrier, &"flail", "it is a flail")
	check_equal(card.staff_form, &"flail", "its staff becomes a flail")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])
	check_equal(card.in_hands(true), card, "and a foe's is that")
	var move: CarrierCard = card.in_hands(false)
	check_equal(move.carrier, &"smash", "a wizard's is an overhead smash")
	check_equal(move.staff_form, &"wrecker", "his staff a flail whose ball leaves it")
	check(card.move_problems().is_empty(), "the same card: %s" % [card.move_problems()])
	check(move.range_problems().is_empty(), "inside every range too: %s" % [move.range_problems()])
	var problems: Array[Dictionary] = SpellValidator._check_carrier(card)
	check(problems.is_empty(), "valid: %s" % [problems])
	check_equal(card.mana_cost, 0.0, "it costs no mana")
	check(card.wind_up > 0.0, "it winds up, so it can be seen coming")
	check(card.blueprint != null, "it is found by a blueprint")
	check(card.description.length() <= StoryValidator.MAX_DESCRIPTION_CHARS, "its builder line fits")


func test_its_whirl_gathers_speed_and_ends_round_whole_turns() -> void:
	check_equal(CarrierFlail.whirl_share(0.0), 0.0, "still at its start")
	check_equal(CarrierFlail.whirl_share(1.0), 1.0, "all the way round at its end")
	var first: float = CarrierFlail.whirl_share(0.1) - CarrierFlail.whirl_share(0.0)
	var later: float = CarrierFlail.whirl_share(0.6) - CarrierFlail.whirl_share(0.5)
	check(later > first * 2.0, "a heavy weight: slow to start, fast once going: %f, %f" % [first, later])
	var at_top: float = CarrierFlail.whirl_share(CarrierFlail.SPIN_UP + 0.01) - CarrierFlail.whirl_share(CarrierFlail.SPIN_UP)
	var past: float = CarrierFlail.whirl_share(0.81) - CarrierFlail.whirl_share(0.8)
	check(is_equal_approx(at_top, past), "then keeps its speed: %f, %f" % [at_top, past])
	check(is_equal_approx(CarrierFlail.TURNS, roundf(CarrierFlail.TURNS)), "whole turns, so the staff ends on its aim")


func test_its_chain_pays_out_and_is_hauled_back() -> void:
	var reach: float = 40.0
	check_equal(CarrierFlail.whirl_reach(0.0, 1.0, reach), CarrierFlail.HEAD_START, "on the staff as it breaks off")
	var paying: float = CarrierFlail.whirl_reach(CarrierFlail.PAY_OUT * 0.5, 1.0, reach)
	check(paying > CarrierFlail.HEAD_START and paying < reach, "paying out: %f" % paying)
	check_equal(CarrierFlail.whirl_reach(0.5, 1.0, reach), reach, "out at its reach")
	var hauling: float = CarrierFlail.whirl_reach(1.0 - CarrierFlail.SNAP * 0.5, 1.0, reach)
	check(hauling < reach and hauling > CarrierFlail.HEAD_START, "hauled back in: %f" % hauling)
	check(is_equal_approx(CarrierFlail.whirl_reach(1.0, 1.0, reach), CarrierFlail.HEAD_START), "back on the staff at the end")
	check(CarrierFlail.whirl_reach(0.05, 0.1, reach) <= reach, "a short whirl shares its time between the two")


func test_nothing_is_hit_before_it_breaks_off_then_all_round_is() -> void:
	var arena := ArenaScript.new(root)
	var ahead: Node2D = arena.add_imp(Vector2(34.0, 0.0))
	var behind: Node2D = arena.add_imp(Vector2(-34.0, 0.0))
	var below: Node2D = arena.add_imp(Vector2(0.0, 34.0))
	var past: Node2D = arena.add_imp(Vector2(100.0, 0.0))
	arena.install_cards(0, 0, ["flail"], 0.0, FOE)
	check(arena.spells.cast_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, 0.0) != SpellsScript.REFUSED, "no mana needed")
	arena.run(_card().wind_up - 0.05)
	check_equal(arena.lost(ahead), 0, "nothing during the wind-up")
	arena.run(_card().lifetime + 0.4)
	check(arena.lost(ahead) > 0, "the imp ahead is struck")
	check(arena.lost(behind) > 0, "and the one behind, as the head comes round")
	check(arena.lost(below) > 0, "and the one beside")
	check_equal(arena.lost(past), 0, "not one past its chain")
	check_equal(CarrierFlail.of(arena.spells).whirl_count(), 0, "the whirl is over")
	arena.free_all()


func test_a_body_is_struck_each_time_the_head_comes_round_not_more() -> void:
	var arena := ArenaScript.new(root)
	# Pushed by each hit, as in play: its push is light enough to leave it in the ring.
	arena.pushable = true
	var hits: Array = []
	arena.bus.projectile_hit.connect(func(_caster: int, target: Node, _at: Vector2, _tag: int, _shot: int) -> void: hits.append(target))
	var imp: Node2D = arena.add_imp(Vector2(0.0, -34.0))
	arena.install_cards(0, 0, ["flail"], 0.0, FOE)
	arena.cast(0, 0)
	arena.run(_card().wind_up + _card().lifetime + 0.3)
	var on_it: int = hits.count(imp)
	check(on_it >= int(CarrierFlail.TURNS), "once for each turn at least: %d" % on_it)
	check(on_it <= int(CarrierFlail.TURNS) + 1, "and never twice on one pass: %d" % on_it)
	arena.free_all()


func test_it_goes_with_its_caster() -> void:
	var arena := ArenaScript.new(root)
	var far: Node2D = arena.add_imp(Vector2(120.0, 0.0))
	arena.install_cards(0, 0, ["flail"], 0.0, FOE)
	arena.cast(0, 0)
	arena.run(_card().wind_up + 0.2)
	check_equal(arena.lost(far), 0, "out of reach where it was cast")
	# Its caster walks on (its hand, where it holds the whirl).
	arena.move_caster(0, Vector2(90.0, 0.0))
	arena.spells.set_aim(0, Vector2(90.0, 0.0), Vector2.RIGHT, Vector2(90.0, 0.0))
	arena.run(_card().lifetime)
	check(arena.lost(far) > 0, "struck once its caster walked it over")
	arena.free_all()


func test_its_caster_is_skipped_and_a_teammate_is_hit() -> void:
	var arena := ArenaScript.new(root)
	var hits: Array = []
	arena.bus.projectile_hit.connect(func(_caster: int, target: Node, _at: Vector2, _tag: int, _shot: int) -> void: hits.append(target))
	var own: Node2D = arena.add_guard(0, Vector2(6.0, 0.0))
	var mate: Node2D = arena.add_mate(Vector2(0.0, 30.0), 1)
	arena.install_cards(0, 0, ["flail"], 0.0, FOE)
	arena.cast(0, 0)
	arena.run(1.6)
	check(not hits.has(own), "the caster's own body is not struck")
	check(hits.has(mate), "a teammate in its ring is")
	arena.free_all()


func test_its_blast_and_payload_go_off_as_it_snaps_back() -> void:
	var arena := ArenaScript.new(root)
	var shown: Array[Vector2] = []
	arena.bus.carrier_ended.connect(func(_caster: int, card: StringName, at: Vector2, _dir: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if card == &"flail":
			shown.append(at))
	var near: Node2D = arena.add_imp(Vector2(60.0, 40.0))
	arena.install_cards(0, 0, ["on_expire", "flail", "frost", "nova", "bolt"], 0.0, FOE)
	arena.cast(0, 0)
	arena.run(_card().wind_up + _card().lifetime + 0.6)
	check_equal(shown.size(), 1, "its click is told once")
	if shown.size() == 1:
		check(shown[0].length() <= CarrierFlail.HEAD_START + 1.0, "where the head is back on the staff: %s" % shown[0])
	check(arena.was_given(near, &"chill"), "the payload nova went off where its whirl ended")
	arena.free_all()


func test_a_shield_blocks_and_a_deflect_turns_the_shots_it_passes() -> void:
	var arena := ArenaScript.new(root)
	var enemy: int = ActorSeats.enemy(arena.projectiles.actors)
	var blocked: Array = []
	arena.bus.shot_blocked.connect(func(_actor: int, _at: Vector2, _tag: int, _shot: int) -> void: blocked.append(1))
	# A staff slow enough that its whirl lasts its card's whole `lifetime` (`StaffPoses.leave_rates`).
	arena.install_cards(0, 0, ["shield", "flail"], SLOW, FOE)
	arena.cast(0, 0)
	arena.run(_card().wind_up + 0.2)
	arena.projectiles.spawn(enemy, Vector2(-30.0, 90.0), Vector2(0.0, -120.0), 3.0, 3.0, ManagerScript.LAYER_PLAYER)
	arena.run(1.0)
	check(blocked.size() >= 1, "the shield stops a shot its head passes")
	arena.free_all()
	arena = ArenaScript.new(root)
	enemy = ActorSeats.enemy(arena.projectiles.actors)
	var deflected: Array = []
	arena.bus.shot_deflected.connect(func(actor: int, _at: Vector2, _tag: int, _shot: int) -> void: deflected.append(actor))
	arena.install_cards(0, 0, ["deflect", "flail"], SLOW, FOE)
	arena.cast(0, 0)
	arena.run(_card().wind_up + 0.2)
	arena.projectiles.spawn(enemy, Vector2(-30.0, 90.0), Vector2(0.0, -120.0), 3.0, 3.0, ManagerScript.LAYER_PLAYER)
	arena.run(1.0)
	check(deflected.has(0), "the deflect turns it as the caster's: %s" % [deflected])
	arena.free_all()


func test_four_players_whirl_at_once() -> void:
	var arena := ArenaScript.new(root)
	var imps: Array[Node2D] = []
	for player in 4:
		var at := Vector2(0.0, 300.0 * player)
		arena.place_caster(player, at)
		imps.append(arena.add_imp(at + Vector2(-30.0, 0.0)))
		arena.install_cards(player, 0, ["flail"], 0.0, FOE)
	for player in 4:
		check(arena.cast(player, 0), "player %d whirls" % player)
	arena.run(1.6)
	for imp in imps:
		check(arena.lost(imp) > 0, "every imp in its player's ring was struck")
	arena.free_all()


func test_its_staff_becomes_a_flail_whirls_and_goes_back() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["flail"], SLOW, FOE)
	var poses: StaffPoses = arena.spells.poses()
	check_equal(poses.staff_form(0), 0.0, "a staff before it whirls")
	arena.cast(0, 0)
	arena.run(_card().wind_up * 0.5)
	check_equal(poses.staff_form_id(0), &"flail", "its staff turns into a flail")
	check(poses.staff_form(0) > 0.0, "already swelling in the wind-up: %f" % poses.staff_form(0))
	check(not poses.staff_land_point(0).is_finite(), "its head on the staff while it winds up")
	arena.run(_card().wind_up * 0.5 + _card().lifetime * 0.5)
	check(is_equal_approx(poses.staff_form(0), 1.0), "a whole flail as it whirls")
	var flails: CarrierFlail = CarrierFlail.of(arena.spells)
	var head: Vector2 = poses.staff_land_point(0)
	check(head.is_finite() and absf(head.length() - (_card().ray_length)) < 0.5, "its look strikes where its head is, out on its chain: %s" % head)
	var turned: float = poses.staff_pose(0).x
	var way: Vector2 = Vector2.RIGHT.rotated(turned)
	check(way.dot(head.normalized()) > 0.99, "the staff turned to point at its head: %s, %s" % [way, head])
	check(flails.whirl_count() == 1, "one whirl")
	arena.run(_card().lifetime * 0.5 + 0.05)
	check(Vector2.RIGHT.rotated(poses.staff_pose(0).x).dot(Vector2.RIGHT) > 0.99, "round whole turns, the staff on its aim again")
	arena.run(1.0)
	check_equal(poses.staff_form(0), 0.0, "a staff again once it settles")
	arena.free_all()


func test_clearing_the_runtime_ends_a_whirl() -> void:
	var arena := ArenaScript.new(root)
	var near: Node2D = arena.add_imp(Vector2(30.0, 0.0))
	arena.install_cards(0, 0, ["on_expire", "flail", "frost", "nova", "bolt"], 0.0, FOE)
	arena.cast(0, 0)
	arena.run(0.05)
	arena.spells.clear()
	arena.run(1.6)
	check_equal(arena.lost(near), 0, "no strike after the clear")
	check_equal(CarrierFlail.of(arena.spells).whirl_count(), 0, "nothing left")
	arena.free_all()


func test_its_moments_have_their_cues_and_sounds() -> void:
	for cue: StringName in [_card().cast_cue, _card().end_cue, CarrierSmash.SLAM_CUE, CarrierSmash.HAUL_CUE]:
		check(ResourceLoader.exists("res://content/cues/%s.tres" % cue), "cue %s exists" % cue)
	var snap: CueBase = load("res://content/cues/%s.tres" % _card().end_cue) as CueBase
	check(snap != null and snap.sound == &"flail_snap", "it snaps back with its click")
	for sound: String in ["flail_cast", "flail_hit", "flail_snap", "flail_heave", "flail_smash", "flail_haul"]:
		check(ResourceLoader.exists("res://content/spells/carriers/flail/sounds/%s/%s.tres" % [sound, sound]), "sound %s exists" % sound)


func test_the_flail_form_draws_its_head_out_on_its_chain() -> void:
	var tip := Vector2(16.0, 0.0)
	var on_staff: Vector2 = StaffFlail.head_at(tip, Vector2(1.0, 1.0), Vector2.INF)
	check(is_equal_approx(on_staff.x, tip.x + StaffFlail.HEAD_RADIUS), "on the tip while it is on the staff: %s" % on_staff)
	var out: Vector2 = StaffFlail.head_at(tip, Vector2(1.0, 1.0), Vector2(0.0, 40.0))
	check(out.is_equal_approx(Vector2(0.0, 40.0)), "out where its carrier whirls it: %s" % out)
	var hauled: Vector2 = StaffFlail.head_at(tip, Vector2(1.0, 1.0), Vector2(4.0, 0.0))
	check(is_equal_approx(hauled.length(), on_staff.length()), "hauled in, back on the tip, never inside the staff: %s" % hauled)
	check(StaffFlail.contact(tip, Vector2(1.0, 1.0)).x > tip.x, "it strikes past the tip")


## Whirled as fast as a staff allows (Faster Casting on a wand's 0.15 s cooldown, the button held),
## each whirl goes all the way round, is hauled back and settles before the next one winds up, its
## ball drawn where it strikes all along (the owner, 2026-12-17: "the flail is cut short when
## continuously casting"): the whirl itself goes round faster, so its hits follow its look, and a body
## in its ring is struck as many times a whirl as by a slow one.
func test_whirled_as_fast_as_it_can_each_whirl_goes_all_the_way_round() -> void:
	var arena := ArenaScript.new(root)
	var imp: Node2D = arena.add_imp(Vector2(0.0, -(_card().ray_length)))
	arena.install_cards(0, 0, ["faster_casting", "flail"], 0.15, FOE)
	var poses: StaffPoses = arena.spells.poses()
	var flails: CarrierFlail = CarrierFlail.of(arena.spells)
	var struck: Array[int] = []
	for n in 3:
		var before: int = arena.lost(imp)
		check(arena.cast(0, 0), "whirl %d is cast" % n)
		arena.run(1.0 / 60.0)
		var row: int = -1
		var looked_on_head: bool = true
		while arena.spells.cooldown_left(0, 0) > 0.0 and arena.time < 30.0:
			arena.run(1.0 / 60.0)
			for at in 16:
				if flails.whirl_on(at):
					row = at
					var head: Vector2 = poses.staff_land_point(0)
					looked_on_head = looked_on_head and head.is_finite() and head.distance_to(Vector2.RIGHT.rotated(flails.whirl_turned(at)) * flails.whirl_reach_of(at)) < 0.5
		check_equal(flails.whirl_count(), 0, "whirl %d is over before the next is cast" % n)
		# Its row keeps how far it went round once it is over.
		var most: float = flails.whirl_turned(row) if row >= 0 else 0.0
		check(absf(most - CarrierFlail.TURNS * TAU) < 0.001, "whirl %d went all the way round: %f" % [n, most])
		check(looked_on_head, "whirl %d's ball is drawn where it strikes all along" % n)
		check(poses.staff_form(0) < 0.01 and absf(poses.staff_pose(0).y) < 0.05, "its staff settled at its last key as the next is cast: form %f" % poses.staff_form(0))
		struck.append(arena.lost(imp) - before)
	check(struck[0] > 0 and struck[0] == struck[1] and struck[1] == struck[2], "each whirl strikes the body in its ring as often: %s" % [struck])
	arena.free_all()



## Its payloads leave outward from the hand through its head (the owner, 2026-12-17: "Outward from
## the head"), wherever round it the head is, never back through its caster: before, `on near`
## aimed at the foe from the head, across its caster when the foe stood on its far side.
func test_its_payloads_leave_outward_from_its_head() -> void:
	for trigger: String in ["on_near", "timer", "on_hit"]:
		var arena := ArenaScript.new(root)
		arena.add_imp(Vector2(-30.0, 0.0))
		arena.add_imp(Vector2(0.0, 36.0))
		arena.install_cards(0, 0, [trigger, "flail", "bolt"], 0.0, FOE)
		arena.cast(0, 0)
		var seen: Array = arena.run_watching_shots(_card().wind_up + _card().lifetime + 0.3)
		check(not seen.is_empty(), "%s: its payload fires" % trigger)
		for pair: Array in seen:
			var origin: Vector2 = pair[0]
			var way: Vector2 = pair[1]
			check(way.dot(origin.normalized()) > 0.7, "%s: a shot at %s leaves outward from the hand, not %s" % [trigger, origin, way])
		arena.free_all()


## It whirls from the true aim (the owner, 2026-12-17): the staff's spread never scatters it, so
## Sniper is wasted on it.
func test_it_whirls_from_the_true_aim_and_sniper_is_wasted() -> void:
	var arena := ArenaScript.new(root)
	check_equal(arena.install_cards(0, 0, ["sniper", "flail"], 0.0, FOE).wasted.size(), 1, "Sniper is wasted on it")
	check(not StaffCompiler.card_works(load("res://content/spells/modifiers/sniper/sniper.tres") as SpellComponent, &"flail"), "and the builder says so")
	arena.free_all()
