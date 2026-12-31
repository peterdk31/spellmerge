extends "res://tests/support/suite.gd"
## The Javelin card and its kit (content/spells/carriers/javelin/, core/spells/carriers/javelin.gd;
## the owner, 2026-12-16 and 2026-12-31): a mana-free melee carrier. The staff draws back into a spear
## for its wind-up, then stabs: its point runs out through every body in an even lane from the hand,
## each struck as it comes to it, and the last of them, the farthest, is driven back hard (a plain,
## stronger push). A foe's strikes its whole line at once. The caster's own body is
## spared, its blast and
## `on expire` happen at its point, and a shield or a deflect works on the shots on its line.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")


func _card() -> CarrierCard:
	return load("res://content/spells/carriers/javelin/javelin.tres") as CarrierCard


func test_the_card_is_a_valid_carrier() -> void:
	var card: CarrierCard = _card()
	check(card != null, "javelin.tres loads as a CarrierCard")
	if card == null:
		return
	check_equal(card.id, &"javelin", "its id is its folder")
	check_equal(card.carrier, &"javelin", "it is a javelin")
	check_equal(card.staff_form, &"spear", "its staff becomes a spear")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])
	var problems: Array[Dictionary] = SpellValidator._check_carrier(card)
	check(problems.is_empty(), "valid: %s" % [problems])
	check_equal(card.mana_cost, 0.0, "it costs no mana")
	check(card.wind_up > 0.0, "it winds up, so it can be seen coming")
	check(card.description.length() <= StoryValidator.MAX_DESCRIPTION_CHARS, "its builder line fits")


func test_nothing_is_hit_before_the_lunge_then_the_whole_line_is() -> void:
	var arena := ArenaScript.new(root)
	var near: Node2D = arena.add_imp(Vector2(18.0, 0.0))
	var far: Node2D = arena.add_imp(Vector2(46.0, 0.0))
	var beside: Node2D = arena.add_imp(Vector2(24.0, 24.0))
	var behind: Node2D = arena.add_imp(Vector2(-20.0, 0.0))
	var past: Node2D = arena.add_imp(Vector2(90.0, 0.0))
	arena.install_cards(0, 0, ["javelin"])
	check(arena.spells.cast_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, 0.0) != SpellsScript.REFUSED, "no mana needed")
	arena.run(_card().wind_up - 0.05)
	check_equal(arena.lost(near), 0, "nothing during the wind-up")
	arena.run(0.5)
	check_equal(arena.lost(near), _card().base_damage, "the near imp on the line is pierced")
	check_equal(arena.lost(far), _card().base_damage, "and the far one behind it")
	check_equal(arena.lost(beside), 0, "not one beside the narrow line")
	check_equal(arena.lost(behind), 0, "nor one behind the caster")
	check_equal(arena.lost(past), 0, "nor one past its reach")
	check_equal(CarrierJavelin.of(arena.spells).thrust_count(), 0, "the thrust is over")
	arena.free_all()


func test_the_last_body_is_driven_back_hardest() -> void:
	var arena := ArenaScript.new(root)
	arena.pushable = true
	var near: Node2D = arena.add_imp(Vector2(18.0, 0.0))
	var last: Node2D = arena.add_imp(Vector2(40.0, 0.0))
	arena.install_cards(0, 0, ["javelin"])
	arena.cast(0, 0)
	arena.run(1.0)
	var near_moved: float = near.global_position.x - 18.0
	var last_moved: float = last.global_position.x - 40.0
	check(near_moved > 0.0, "the near one is pushed along the line: %f" % near_moved)
	check(last_moved > near_moved * (CarrierJavelin.LAST_KNOCK - 0.5), "the last one far harder: %f against %f" % [last_moved, near_moved])
	arena.free_all()


func test_a_wall_cuts_the_line_short() -> void:
	var arena := ArenaScript.new(root)
	var shown: Array[Vector2] = []
	arena.bus.carrier_ended.connect(func(_caster: int, card: StringName, at: Vector2, _dir: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if card == &"javelin":
			shown.append(at))
	var hidden: Node2D = arena.add_imp(Vector2(44.0, 0.0))
	arena.add_wall(Rect2(30.0, -200.0, 8.0, 400.0))
	arena.install_cards(0, 0, ["javelin"])
	arena.cast(0, 0)
	arena.run(1.0)
	check_equal(arena.lost(hidden), 0, "no body behind the wall is struck")
	check_equal(shown.size(), 1, "its point is told once")
	if shown.size() == 1:
		check(shown[0].x <= 30.5, "its point stops at the wall: %s" % shown[0])
	arena.free_all()


func test_its_caster_is_skipped_and_a_teammate_is_hit() -> void:
	var arena := ArenaScript.new(root)
	var hits: Array = []
	arena.bus.projectile_hit.connect(func(_caster: int, target: Node, _at: Vector2, _tag: int, _shot: int) -> void: hits.append(target))
	var own: Node2D = arena.add_guard(0, Vector2(6.0, 0.0))
	var mate: Node2D = arena.add_mate(Vector2(30.0, 0.0), 1)
	arena.install_cards(0, 0, ["javelin"])
	arena.cast(0, 0)
	arena.run(1.0)
	check(not hits.has(own), "the caster's own body is not struck")
	check(hits.has(mate), "a teammate on the line is")
	arena.free_all()


func test_its_blast_and_payload_go_off_at_its_point() -> void:
	var arena := ArenaScript.new(root)
	var past: Node2D = arena.add_imp(Vector2(60.0, 40.0))
	arena.install_cards(0, 0, ["on_expire", "javelin", "frost", "nova", "bolt"])
	arena.cast(0, 0)
	arena.run(1.5)
	check(arena.was_given(past, &"chill"), "the payload nova went off at its point and chilled an imp off the line")
	arena.free_all()


func test_a_shield_blocks_and_a_deflect_turns_the_shots_on_its_line() -> void:
	var arena := ArenaScript.new(root)
	var enemy: int = ActorSeats.enemy(arena.projectiles.actors)
	var blocked: Array = []
	arena.bus.shot_blocked.connect(func(_actor: int, _at: Vector2, _tag: int, _shot: int) -> void: blocked.append(1))
	arena.install_cards(0, 0, ["shield", "javelin"])
	arena.cast(0, 0)
	arena.run(_card().wind_up)
	arena.projectiles.spawn(enemy, Vector2(30.0, 6.0), Vector2(0.0, -40.0), 3.0, 3.0, ManagerScript.LAYER_PLAYER)
	arena.run(0.3)
	check_equal(blocked.size(), 1, "the shield stops a shot on the line")
	arena.free_all()
	arena = ArenaScript.new(root)
	enemy = ActorSeats.enemy(arena.projectiles.actors)
	var deflected: Array = []
	arena.bus.shot_deflected.connect(func(actor: int, _at: Vector2, _tag: int, _shot: int) -> void: deflected.append(actor))
	arena.install_cards(0, 0, ["deflect", "javelin"])
	arena.cast(0, 0)
	arena.run(_card().wind_up)
	arena.projectiles.spawn(enemy, Vector2(30.0, 6.0), Vector2(0.0, -40.0), 3.0, 3.0, ManagerScript.LAYER_PLAYER)
	arena.run(0.3)
	check_equal(deflected, [0], "the deflect turns it as the caster's")
	arena.free_all()


func test_four_players_thrust_at_once() -> void:
	var arena := ArenaScript.new(root)
	var imps: Array[Node2D] = []
	for player in 4:
		var at := Vector2(0.0, 200.0 * player)
		arena.place_caster(player, at)
		imps.append(arena.add_imp(at + Vector2(30.0, 0.0)))
		arena.install_cards(player, 0, ["javelin"])
	for player in 4:
		check(arena.cast(player, 0), "player %d thrusts" % player)
	arena.run(1.0)
	for imp in imps:
		check_equal(arena.lost(imp), _card().base_damage, "every imp on its player's line took the hit")
	arena.free_all()


func test_its_staff_becomes_a_spear_lunges_and_goes_back() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["javelin"])
	check_equal(arena.spells.poses().staff_form(0), 0.0, "a staff before it thrusts")
	arena.cast(0, 0)
	arena.run(_card().wind_up * 0.5)
	check_equal(arena.spells.poses().staff_form_id(0), &"spear", "its staff turns into a spear")
	var growing: float = arena.spells.poses().staff_form(0)
	check(growing > 0.0, "already growing in the wind-up: %f" % growing)
	var drawn_back: float = arena.spells.poses().staff_pose(0).z
	check(drawn_back < 0.0, "drawn back as it winds up: %f" % drawn_back)
	arena.run(_card().wind_up * 0.5 + 0.02)
	check(is_equal_approx(arena.spells.poses().staff_form(0), 1.0), "a whole spear as it lunges")
	check(arena.spells.poses().staff_pose(0).z > 0.0, "pushed forward in the lunge: %f" % arena.spells.poses().staff_pose(0).z)
	check(arena.spells.poses().staff_stretch(0) > 0.2, "and stretched out along the aim")
	check(arena.spells.poses().staff_land(0) > 0.0, "its point put toward where the thrust reaches")
	arena.run(1.0)
	check_equal(arena.spells.poses().staff_form(0), 0.0, "a staff again once it settles")
	arena.free_all()


func test_clearing_the_runtime_ends_a_thrust_in_its_wind_up() -> void:
	var arena := ArenaScript.new(root)
	var near: Node2D = arena.add_imp(Vector2(20.0, 0.0))
	arena.install_cards(0, 0, ["on_expire", "javelin", "frost", "nova", "bolt"])
	arena.cast(0, 0)
	arena.run(0.05)
	arena.spells.clear()
	arena.run(1.0)
	check_equal(arena.lost(near), 0, "no strike after the clear")
	check_equal(CarrierJavelin.of(arena.spells).thrust_count(), 0, "nothing left")
	arena.free_all()


func test_the_driving_hit_is_a_copy() -> void:
	var arena := ArenaScript.new(root)
	var staff: CompiledStaff = arena.install_cards(0, 0, ["javelin"])
	var spell: CompiledSpell = staff.nodes[0]
	var driving: HitProfile = CarrierJavelin._driving(spell, null)
	check(driving != spell.hit, "never the shared hit")
	check(is_equal_approx(driving.knockback, spell.hit.knockback * CarrierJavelin.LAST_KNOCK), "driven harder")
	check(is_equal_approx(driving.damage, spell.hit.damage), "as hard a hit, only a harder push")
	arena.free_all()


func test_its_moments_have_their_cues() -> void:
	var registry_cues: Array[StringName] = [_card().cast_cue, _card().end_cue]
	for cue in registry_cues:
		check(ResourceLoader.exists("res://content/cues/%s.tres" % cue), "cue %s exists" % cue)


func test_a_javelin_that_casts_a_javelin_on_hit_still_drives_its_last_body() -> void:
	# A strike may fire a payload that lunges another thrust at once, on the same scratch.
	var arena := ArenaScript.new(root)
	arena.pushable = true
	var near: Node2D = arena.add_imp(Vector2(18.0, 0.0))
	var last: Node2D = arena.add_imp(Vector2(40.0, 0.0))
	arena.install_cards(0, 0, ["on_hit", "javelin", "javelin"])
	arena.cast(0, 0)
	arena.run(1.0)
	check(arena.lost(near) > 0 and arena.lost(last) > 0, "both on the line are struck")
	check(last.global_position.x - 40.0 > near.global_position.x - 18.0, "and the last is driven harder: %s, %s" % [last.global_position, near.global_position])
	arena.free_all()


## Cast as fast as a staff allows (Faster Casting on a wand's 0.15 s cooldown, the button held), the
## spear's whole animation plays before the next thrust: its after keys go faster rather than being
## cut short (the owner, 2026-12-17: "the animation cuts short"). Its thrust keeps its card's pace.
func test_cast_as_fast_as_it_can_its_spear_animates_fully_each_time() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["faster_casting", "javelin"], 0.15)
	var poses: StaffPoses = arena.spells.poses()
	for n in 3:
		check(arena.cast(0, 0), "thrust %d is cast" % n)
		arena.run(1.0 / 60.0)
		check(arena.run_until_ready(0, 0), "its staff is ready again")
		check(poses.staff_form(0) < 0.01 and absf(poses.staff_pose(0).z) < 0.05 and poses.staff_land(0) < 0.01, "thrust %d's spear is back on the staff, at its last key, as the next is cast: form %f, push %f" % [n, poses.staff_form(0), poses.staff_pose(0).z])
	arena.free_all()



## Its thrusts are scattered off their line by the staff's spread, so Sniper, which narrows it,
## steadies them: it is not wasted on a javelin.
func test_sniper_steadies_its_thrusts() -> void:
	check(StaffCompiler.card_works(load("res://content/spells/modifiers/sniper/sniper.tres") as SpellComponent, &"javelin"), "Sniper is not wasted on it")
	var arena := ArenaScript.new(root)
	check(arena.install_cards(0, 0, ["sniper", "javelin"]).wasted.is_empty(), "nor when it is built")
	arena.free_all()


## Whether a javelin cast by player 0 from (0, 0) along +x strikes an imp (radius 10) at `at`; `foe`:
## compiled for a foe's body.
func _strikes(at: Vector2, foe: bool) -> bool:
	var arena := ArenaScript.new(root)
	var imp: Node2D = arena.add_imp(at)
	var staff: CompiledStaff = arena.install_cards(0, 0, ["javelin"])
	staff.nodes[0].foe = foe
	arena.cast(0, 0)
	arena.run(1.0)
	var struck: bool = arena.lost(imp) > 0
	arena.free_all()
	return struck


## The owner, 2026-12-31: "a stab, that stabs everything from the player to the top point": the lane is as
## wide beside the hand as at the point, where a foe's strike (what its warnings are made for) keeps
## its wedge, narrow at the hand.
func test_a_wizards_lane_is_as_wide_at_the_hand_as_at_the_point() -> void:
	var beside: float = ArenaScript.IMP_RADIUS + _card().radius
	for along: float in [6.0, 20.0, 40.0, 60.0]:
		check(_strikes(Vector2(along, beside - 0.5), false), "%.0f px out, one that reaches into the lane is struck" % along)
		check(not _strikes(Vector2(along, beside + 0.5), false), "%.0f px out, one just beside it is not" % along)
	check(not _strikes(Vector2(6.0, beside - 0.5), true), "a foe's is narrow at its hand, as it was")
	check(_strikes(Vector2(60.0, beside - 1.5), true), "and as wide at its point")
	check(not _strikes(Vector2(-ArenaScript.IMP_RADIUS - 1.0, 0.0), false), "none behind the hand")


func test_the_lane_is_no_narrower_than_the_spear_drawn() -> void:
	# Half an art pixel of outline round the blade.
	check(_card().radius >= StaffSpear.BLADE_HALF_WIDE + 0.5, "the blade is %.1f either side, the lane %.1f" % [StaffSpear.BLADE_HALF_WIDE, _card().radius])


## The step each of three imps in a row (near, middle, at the point) is struck on, counted from the first.
func _steps_struck(foe: bool) -> Array[int]:
	var arena := ArenaScript.new(root)
	var row: Array[Node2D] = [arena.add_imp(Vector2(15.0, 0.0)), arena.add_imp(Vector2(40.0, 0.0)), arena.add_imp(Vector2(64.0, 0.0))]
	var staff: CompiledStaff = arena.install_cards(0, 0, ["javelin"])
	staff.nodes[0].foe = foe
	arena.cast(0, 0)
	var on: Array[int] = [-1, -1, -1]
	for step in 60:
		arena.run(ArenaScript.STEP)
		for i in row.size():
			if on[i] < 0 and arena.lost(row[i]) > 0:
				on[i] = step
	for i in row.size():
		check_equal(arena.lost(row[i]), _card().base_damage, "imp %d is struck, once" % i)
	arena.free_all()
	return [0, on[1] - on[0], on[2] - on[0]] as Array[int]


func test_the_point_goes_through_a_row_near_to_far() -> void:
	var on: Array[int] = _steps_struck(false)
	check(on[1] > 0 and on[2] > on[1], "one after another: %s" % [on])
	check(on[2] <= 5, "within a few steps: %s" % [on])
	check_equal(_steps_struck(true), [0, 0, 0] as Array[int], "a foe's strikes them all at once, as it did")


func test_the_point_only_goes_forward_and_ends_at_its_reach() -> void:
	var arena := ArenaScript.new(root)
	var spell: CompiledSpell = arena.install_cards(0, 0, ["javelin"]).nodes[0]
	arena.cast(0, 0)
	var thrusts: CarrierJavelin = CarrierJavelin.of(arena.spells)
	var last: float = 0.0
	var seen: int = 0
	for step in 60:
		arena.run(ArenaScript.STEP)
		if thrusts.thrust_on(0) and thrusts.thrust_point(0).is_finite():
			if seen == 0:
				check(thrusts.thrust_point(0).x < spell.ray_length * 0.8, "it runs out, not there at once: %f" % thrusts.thrust_point(0).x)
			check(thrusts.thrust_point(0).x >= last, "never back: %f after %f" % [thrusts.thrust_point(0).x, last])
			last = thrusts.thrust_point(0).x
			seen += 1
	check(seen > 3, "seen on its way out (%d steps)" % seen)
	check(is_equal_approx(last, spell.ray_length), "out to its reach: %f of %f" % [last, spell.ray_length])
	arena.free_all()


func test_only_a_wizards_grip_stays() -> void:
	var arena := ArenaScript.new(root)
	for cards: Array[StringName] in [[&"javelin"] as Array[StringName], [&"bigger", &"javelin"] as Array[StringName]]:
		for foe: bool in [false, true]:
			var spell: CompiledSpell = arena.spells.compile_staff(cards, ArenaScript.plain_staff(2), 1.0, -1, PackedInt32Array(), [] as Array[RelicBase], foe).nodes[0]
			check_equal(StaffPoses.grip_point(spell, Vector2.RIGHT * spell.ray_length).is_finite(), not foe, "%s (foe %s)" % [cards, foe])
	arena.free_all()


## The first body struck does not stop the wizard mid-stab, or the spear drawn would hang there while its
## point goes on; a foe's blow stops it as ever.
func test_a_stab_is_not_stopped_by_the_first_body_it_goes_through() -> void:
	for foe: bool in [false, true]:
		var arena := ArenaScript.new(root)
		var near: Node2D = arena.add_imp(Vector2(15.0, 0.0))
		var staff: CompiledStaff = arena.spells.compile_staff([&"javelin"] as Array[StringName], ArenaScript.plain_staff(1), 1.0, -1, PackedInt32Array(), [] as Array[RelicBase], foe)
		check_equal(staff.nodes[0].hit.runs_through, not foe, "only a wizard's runs through")
		arena.spells.install_staff(0, 0, staff)
		arena.cast(0, 0)
		while arena.lost(near) == 0 and arena.time < 1.0:
			arena.run(ArenaScript.STEP)
		check_equal(arena.projectiles.actors.held_left(0) > 0.0, foe, "its caster stopped as the near one is struck (foe %s)" % foe)
		arena.free_all()


## A stab no staff holds (a payload's) winds up on its own, and its stand-in's spear goes only forward
## from that wind-up's blow through the stab: it aims where the stab begins, not at its reach.
func test_a_stand_ins_spear_goes_only_forward() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["timer", "bolt", "javelin"])
	arena.cast(0, 0)
	var view := StandInView.new()
	var last: float = 0.0
	var seen: int = 0
	for step in 120:
		arena.run(ArenaScript.STEP)
		arena.spells.read_stand_ins(view)
		if view.count > 0:
			check(view.land[0].length() >= last - 0.01, "never back: %f after %f" % [view.land[0].length(), last])
			check(view.grip[0].length() <= maxf(CarrierJavelin.GRIP_BACK, CarrierJavelin.GRIP_LEAN) + 0.01, "its grip stays by its hand: %s" % view.grip[0])
			last = view.land[0].length()
			seen += 1
	check(seen > 3, "its stand-in is seen (%d steps)" % seen)
	arena.free_all()
