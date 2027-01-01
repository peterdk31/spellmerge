extends "res://tests/support/suite.gd"
## The Hammer card and its kit (content/spells/carriers/hammer/, melee I8; docs/milestones/M2-staffs.md,
## "Phase I: melee", "Hammer"): a mana-free melee carrier. The staff rises for its wind-up and comes
## down on the floor ahead of the hand as a hammer, its head's striking end squashing what is under it
## (`CarrierHammer.face_reach`), striking each body there once and throwing it outward; nothing beside
## it is hit (the owner, 2026-12-18: no ring). The caster's own body is skipped and a teammate is hit.
## Its blast and `on expire` happen at the impact, and a shield or deflect works on the shots under it. Every cast here is a
## foe's (`FOE`), the card itself; in a wizard's hands it is a great hammer (its `wizard_move`), tested in
## `tests/core/test_great_hammer.gd`.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")


## The card as a foe holds it.
const FOE: bool = true


func _card() -> CarrierCard:
	return load("res://content/spells/carriers/hammer/hammer.tres") as CarrierCard


func test_the_card_is_a_valid_carrier() -> void:
	var card: CarrierCard = _card()
	check(card != null, "hammer.tres loads as a CarrierCard")
	if card == null:
		return
	check_equal(card.id, &"hammer", "its id is its folder")
	check_equal(card.carrier, &"hammer", "it is a hammer")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])
	check_equal(card.mana_cost, 0.0, "it costs no mana")
	# The owner, 2026-12-18: a heavy single hit, now that it hits only what is under its head.
	check_equal(card.base_damage, 5, "a heavy single hit")
	check(card.wind_up > 0.0, "it winds up, so it can be seen coming")


func test_nothing_is_hit_before_it_strikes_then_only_what_is_under_its_head() -> void:
	var arena := ArenaScript.new(root)
	var near: Node2D = arena.add_imp(Vector2(34.0, 0.0))
	var side: Node2D = arena.add_imp(Vector2(20.0, 14.0))
	var behind: Node2D = arena.add_imp(Vector2(-20.0, 0.0))
	var far: Node2D = arena.add_imp(Vector2(90.0, 0.0))
	arena.install_cards(0, 0, ["hammer"], 0.0, FOE)
	check(arena.spells.cast_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, 0.0) != SpellsScript.REFUSED, "no mana needed")
	arena.run(_card().wind_up - 0.05)
	check_equal(arena.lost(near), 0, "nothing during the wind-up")
	arena.run(0.5)
	check_equal(arena.lost(near), _card().base_damage, "the imp under its head's end is hit once")
	check_equal(arena.lost(side), 0, "not the one beside it (no ring)")
	check_equal(arena.lost(behind), 0, "not the one behind the caster")
	check_equal(arena.lost(far), 0, "nor one past it")
	check_equal(CarrierHammer.of(arena.spells).slam_count(), 0, "the slam is over")
	arena.free_all()


func test_it_throws_bodies_outward_from_the_impact() -> void:
	var arena := ArenaScript.new(root)
	arena.pushable = true
	var ahead: Node2D = arena.add_imp(Vector2(34.0, 0.0))
	var beside: Node2D = arena.add_imp(Vector2(20.0, 14.0))
	arena.install_cards(0, 0, ["hammer"], 0.0, FOE)
	arena.cast(0, 0)
	arena.run(1.0)
	check(ahead.global_position.x > 40.0, "the imp under its head, past the impact, is thrown on: %s" % ahead.global_position)
	check(beside.global_position.is_equal_approx(Vector2(20.0, 14.0)), "the one beside it is not pushed: %s" % beside.global_position)
	arena.free_all()


func test_its_caster_is_skipped_and_a_teammate_is_hit() -> void:
	var arena := ArenaScript.new(root)
	var hits: Array = []
	arena.bus.projectile_hit.connect(func(_caster: int, target: Node, _at: Vector2, _tag: int, _shot: int) -> void: hits.append(target))
	var own: Node2D = arena.add_guard(0, Vector2(8.0, 0.0))
	var mate: Node2D = arena.add_mate(Vector2(34.0, 2.0), 1)
	arena.install_cards(0, 0, ["hammer"], 0.0, FOE)
	arena.cast(0, 0)
	arena.run(1.0)
	check(not hits.has(own), "the caster's own body is not struck")
	check(hits.has(mate), "a teammate under its head is")
	arena.free_all()


func test_its_blast_and_payload_go_off_at_the_impact() -> void:
	var arena := ArenaScript.new(root)
	var past: Node2D = arena.add_imp(Vector2(20.0, 56.0))
	arena.install_cards(0, 0, ["on_expire", "hammer", "frost", "nova", "bolt"], 0.0, FOE)
	arena.cast(0, 0)
	arena.run(1.5)
	check(arena.was_given(past, &"chill"), "the payload nova went off at the impact and chilled an imp far from its head")
	arena.free_all()


func test_a_shield_blocks_and_a_deflect_throws_back_the_shots_under_its_head() -> void:
	var arena := ArenaScript.new(root)
	var enemy: int = ActorSeats.enemy(arena.projectiles.actors)
	var blocked: Array = []
	arena.bus.shot_blocked.connect(func(_actor: int, _at: Vector2, _tag: int, _shot: int) -> void: blocked.append(1))
	arena.install_cards(0, 0, ["shield", "hammer"], 0.0, FOE)
	arena.cast(0, 0)
	arena.projectiles.spawn(enemy, Vector2(32.0, 12.0), Vector2(0.0, -40.0), 3.0, 3.0, ManagerScript.LAYER_PLAYER)
	arena.run(0.5)
	check_equal(blocked.size(), 1, "the shield stops a shot under its head")
	arena.free_all()
	arena = ArenaScript.new(root)
	enemy = ActorSeats.enemy(arena.projectiles.actors)
	var deflected: Array = []
	arena.bus.shot_deflected.connect(func(actor: int, _at: Vector2, _tag: int, _shot: int) -> void: deflected.append(actor))
	arena.install_cards(0, 0, ["deflect", "hammer"], 0.0, FOE)
	arena.cast(0, 0)
	var shot: int = arena.projectiles.spawn(enemy, Vector2(32.0, 12.0), Vector2(0.0, -40.0), 3.0, 3.0, ManagerScript.LAYER_PLAYER)
	arena.run(0.5)
	check_equal(deflected, [0], "the deflect turns it as the caster's")
	check(arena.projectiles.get_velocity_of(shot).y > 0.0, "back out from under it: %s" % arena.projectiles.get_velocity_of(shot))
	arena.free_all()


func test_a_payload_slam_ends_a_sweep() -> void:
	# `on expire · swing · slam`: one press, a sweep, then a slam from the end of its arc.
	var arena := ArenaScript.new(root)
	var slams: Array[Vector2] = []
	arena.bus.carrier_shown.connect(func(_caster: int, carrier_card: StringName, at: Vector2, _dir: Vector2, _length: float, _tint: Color, _look: int) -> void:
		if carrier_card == &"hammer":
			slams.append(at))
	arena.install_cards(0, 0, ["on_expire", "katana", "hammer"], 0.0, FOE)
	arena.cast(0, 0)
	arena.run(1.0)
	check_equal(slams.size(), 1, "one slam after the sweep")
	if slams.size() == 1:
		check(slams[0].length() > 30.0, "struck ahead of the arc's end, not of the hand: %s" % slams[0])
	check_equal(CarrierHammer.of(arena.spells).slam_count(), 0, "and it is over")
	arena.free_all()


func test_four_players_slam_at_once() -> void:
	var arena := ArenaScript.new(root)
	var imps: Array[Node2D] = []
	for player in 4:
		var at := Vector2(0.0, 200.0 * player)
		arena.place_caster(player, at)
		imps.append(arena.add_imp(at + Vector2(34.0, 0.0)))
		arena.install_cards(player, 0, ["hammer"], 0.0, FOE)
	for player in 4:
		check(arena.cast(player, 0), "player %d slams" % player)
	arena.run(1.0)
	for imp in imps:
		check_equal(arena.lost(imp), _card().base_damage, "every imp past its player's impact took the hit")
	arena.free_all()


func test_its_staff_rises_glowing_drops_and_settles() -> void:
	# The card's animation (`staff_pose`), played for the wizard's body by Spells.
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["hammer"], 0.0, FOE)
	arena.spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	arena.cast(0, 0)
	arena.run(0.18)
	var risen: Vector3 = arena.spells.poses().staff_pose(0)
	check(risen.y > 4.0 and risen.z < -2.0 and risen.x < -0.5, "in the wind-up it rises, tilts up and draws back: %s" % risen)
	check(arena.spells.poses().staff_glow(0) > 0.5, "glowing as it charges: %f" % arena.spells.poses().staff_glow(0))
	arena.run(0.1)
	var struck: Vector3 = arena.spells.poses().staff_pose(0)
	check(struck.y < 2.0 and struck.z > 3.0 and struck.x > 0.3, "at the impact it is down, tilted at the floor and thrust ahead: %s" % struck)
	arena.run(0.8)
	check_equal(arena.spells.poses().staff_pose_dir(0), Vector2.ZERO, "then back on the aim")
	check_equal(arena.spells.poses().staff_glow(0), 0.0, "and dark")
	arena.free_all()


func test_its_blow_hangs_at_the_top_then_whips_down() -> void:
	# A hard hit (the owner, 2026-11-08: "start a bit slower and then accelerate"): the drop's key
	# eases "slam", so halfway through the drop the staff has come only a little of the way down,
	# and it covers the rest in the drop's last moments.
	check(is_equal_approx(StaffPoses.pose_ease(0.5, CarrierCard.POSE_EASES["slam"]), 0.0625), "slam eases as x to the fourth")
	check(StaffPoses.pose_ease(0.5, CarrierCard.POSE_EASES["slam"]) < StaffPoses.pose_ease(0.5, CarrierCard.POSE_EASES["in"]), "slower to start than \"in\"")
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["hammer"], 0.0, FOE)
	arena.spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	arena.cast(0, 0)
	# The staff's turn every frame from the cast to past the impact.
	var turns: Array[float] = []
	for n in 24:
		arena.run(1.0 / 60.0)
		turns.append(arena.spells.poses().staff_pose(0).x)
	var top: int = 0
	for n in turns.size():
		top = n if turns[n] < turns[top] else top
	var hit: int = top
	while hit < turns.size() - 1 and turns[hit] < 0.3:
		hit += 1
	var mid: int = top + (hit - top) / 2
	check(hit - top >= 4, "its drop takes a few frames: %d" % (hit - top))
	check(turns[mid] - turns[top] < 0.25 * (turns[hit] - turns[top]), "halfway through its drop it has come less than a quarter of the way down: %s" % [turns])
	arena.free_all()


## The frames from the top of a slam's wind-up (its staff turned furthest back) to its blow
## landing, cast with `cards` and watched for `seconds`; and the frame of the top.
func _drop_frames(cards: Array, seconds: float) -> Vector2i:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, cards, 0.0, FOE)
	arena.spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	arena.cast(0, 0)
	var turns: Array[float] = []
	for n in roundi(seconds * 60.0):
		arena.run(1.0 / 60.0)
		turns.append(arena.spells.poses().staff_pose(0).x)
	arena.free_all()
	var top: int = 0
	for n in turns.size():
		top = n if turns[n] < turns[top] - 0.0001 else top
	var hit: int = top
	while hit < turns.size() - 1 and turns[hit] < 0.3:
		hit += 1
	return Vector2i(hit - top, top)


func test_a_charged_slam_raises_its_hammer_slowly_and_still_smashes_it_down_fast() -> void:
	# The owner, 2026-11-08: with charge the slow wind-up is nice, but the hit "should be really
	# fast, like winding up a hammer and smacking it down". The blow (the last wind key) keeps the
	# card's own pace; charge's 2 s more go to the keys before it (`StaffPoses._time_wind`).
	var plain: Vector2i = _drop_frames(["hammer"], 0.5)
	var charged: Vector2i = _drop_frames(["charge", "hammer"], 2.6)
	check(charged.y > 60, "the charged one takes its time to the top: frame %d" % charged.y)
	check(absi(charged.x - plain.x) <= 1, "and comes down as fast as a plain slam: %d frames, plain %d" % [charged.x, plain.x])
	check(charged.x <= 8, "in a blink: %d frames" % charged.x)


func test_its_hammer_is_told_every_infusion_on_it() -> void:
	# The hammer binds each infusion in a band of its own (StaffLook): the animation hands its look
	# the spell's infusions in slot order, and none once it is over.
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["frost", "fire", "hammer"], 0.0, FOE)
	arena.spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	arena.cast(0, 0)
	arena.run(0.1)
	var infusions: PackedColorArray = arena.spells.poses().staff_infusions(0)
	var frost: ElementBase = arena.spells.registry.call("get_resource", &"spells", &"frost")
	var fire: ElementBase = arena.spells.registry.call("get_resource", &"spells", &"fire")
	check_equal(infusions.size(), 2, "both")
	if infusions.size() == 2:
		check(Color(infusions[0].r, infusions[0].g, infusions[0].b).is_equal_approx(Color(frost.tint.r, frost.tint.g, frost.tint.b)), "frost first, as on the staff")
		check(Color(infusions[1].r, infusions[1].g, infusions[1].b).is_equal_approx(Color(fire.tint.r, fire.tint.g, fire.tint.b)), "then fire")
	arena.run(0.8)
	check(arena.spells.poses().staff_infusions(0).is_empty(), "none once it is over")
	arena.free_all()


func test_its_staff_turns_into_a_hammer_and_back() -> void:
	# The card's `form` channel (its `staff_form` "hammer") (the owner, 2026-11-08): the staff's head grows into a hammer's as it
	# winds up, is one when it strikes, and goes back as it settles (StaffLook draws it).
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["hammer"], 0.0, FOE)
	arena.spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	check_equal(arena.spells.poses().staff_form(0), 0.0, "a staff before it slams")
	arena.cast(0, 0)
	arena.run(0.1)
	var growing: float = arena.spells.poses().staff_form(0)
	check(growing > 0.0 and growing < 1.0, "growing in the wind-up: %f" % growing)
	arena.run(0.16)
	check(is_equal_approx(arena.spells.poses().staff_form(0), 1.0), "a hammer at the impact: %f" % arena.spells.poses().staff_form(0))
	check(is_equal_approx(arena.spells.poses().staff_grown(0), 1.0), "a slam no card grew")
	arena.run(0.8)
	check_equal(arena.spells.poses().staff_form(0), 0.0, "a staff again once it settles")
	arena.free_all()


func test_a_bigger_slam_tells_its_look_how_much_it_grew() -> void:
	# The hammer is drawn as big as the slam's cards grew it (`CompiledSpell.radius_scale`, read by
	# the look through `StaffPoses.staff_grown`), not from the slam's own radius.
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["bigger", "hammer"], 0.0, FOE)
	arena.spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	arena.cast(0, 0)
	arena.run(0.1)
	var bigger: ModifierBase = arena.spells.registry.call("get_resource", &"spells", &"bigger")
	check(is_equal_approx(arena.spells.poses().staff_grown(0), bigger.radius_mult), "grown by the bigger card: %f" % arena.spells.poses().staff_grown(0))
	arena.run(0.8)
	check_equal(arena.spells.poses().staff_grown(0), 1.0, "and 1 once its animation is over")
	arena.free_all()


func test_its_staff_lands_its_tip_on_the_impact_short_of_a_wall() -> void:
	# The card's strike keys `land` the staff (StaffLook puts the drawn tip on the point struck),
	# and the slam strikes a point (`Carrier.strikes_point`): `ray_length` along the locked aim, short of a wall.
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["hammer"], 0.0, FOE)
	arena.spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	arena.cast(0, 0)
	arena.run(0.1)
	check_equal(arena.spells.poses().staff_land(0), 0.0, "rising, it lands nowhere yet")
	arena.run(0.16)
	check(is_equal_approx(arena.spells.poses().staff_land(0), 1.0), "at the impact it lands: %f" % arena.spells.poses().staff_land(0))
	check(arena.spells.poses().staff_land_point(0).is_equal_approx(Vector2(_card().ray_length, 0.0)), "on the impact, ray_length ahead: %s" % arena.spells.poses().staff_land_point(0))
	arena.run(0.8)
	check_equal(arena.spells.poses().staff_land(0), 0.0, "then it lets go")
	arena.add_wall(Rect2(10.0, -20.0, 10.0, 40.0))
	arena.spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	arena.cast(0, 0)
	arena.run(0.26)
	check(arena.spells.poses().staff_land_point(0).x < 10.5, "short of a wall, on the wall: %s" % arena.spells.poses().staff_land_point(0))
	arena.free_all()


## A wall's right and lower faces count as in it: a blow that came down on one was hidden from everybody.
func test_it_strikes_who_stands_against_a_wall_on_every_side() -> void:
	for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		var arena := ArenaScript.new(root)
		var imp: Node2D = arena.add_imp(way * 10.0)
		# The wall's near face is 16 px off, nearer than the blow would land.
		arena.projectiles.set_walls([Rect2(way * 32.0 - Vector2(16.0, 16.0), Vector2(32.0, 32.0))] as Array[Rect2])
		arena.install_cards(0, 0, ["hammer"], 0.0, FOE)
		arena.spells.cast_staff(0, 0, Vector2.ZERO, way, 0.0)
		arena.run(1.0)
		check_equal(arena.lost(imp), _card().base_damage, "%s: struck, with its back to the wall" % way)
		arena.free_all()


func test_its_staff_lands_along_the_aim_turned_to_in_the_wind_up() -> void:
	# Regression: the land point was worked out once, along the aim at the press, while the staff
	# turned with the live aim through the wind-up; turned after the press (plainest with reach), the
	# staff came down toward the press and jumped to the impact when it struck.
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["hammer"], 0.0, FOE)
	arena.spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	arena.cast(0, 0)
	arena.run(0.1)
	arena.spells.set_aim(0, Vector2.ZERO, Vector2.DOWN)
	arena.run(0.12)
	check(arena.spells.poses().staff_land(0) > 0.0, "coming down at the end of the wind-up: %f" % arena.spells.poses().staff_land(0))
	var coming: Vector2 = arena.spells.poses().staff_land_point(0)
	check(coming.is_equal_approx(Vector2(0.0, _card().ray_length)), "toward where it aims now: %s" % coming)
	arena.run(0.04)
	var impact: Vector2 = arena.spells.poses().staff_land_point(0)
	check(impact.is_equal_approx(coming), "and on the impact, with no jump: %s then %s" % [coming, impact])
	arena.free_all()


func test_a_payload_slam_moves_no_body() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["on_hit", "bolt", "hammer"], 0.0, FOE)
	arena.add_imp(Vector2(60.0, 0.0))
	arena.spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	arena.cast(0, 0)
	arena.run(0.5)
	check_equal(arena.spells.poses().staff_glow(0), 0.0, "the bolt's slam, cast where it hit, does not lift the wizard's staff")
	arena.free_all()


func test_clearing_the_runtime_ends_a_slam_in_its_wind_up() -> void:
	# Regression: `Spells.clear` ended beams and swings but left slams on, so a slam winding up
	# when a room was cleared still struck afterwards.
	var arena := ArenaScript.new(root)
	var near: Node2D = arena.add_imp(Vector2(34.0, 0.0))
	arena.install_cards(0, 0, ["hammer"], 0.0, FOE)
	arena.cast(0, 0)
	arena.run(0.05)
	check(arena.spells.is_winding(0, 0), "it is winding up (its cast, docs/milestones/cast-timing.md)")
	arena.spells.clear()
	check(not arena.spells.is_winding(0, 0), "clearing ends it")
	check_equal(CarrierHammer.of(arena.spells).slam_count(), 0, "and no slam is out")
	arena.run(1.0)
	check_equal(arena.lost(near), 0, "and it never strikes")
	arena.free_all()


func test_closing_its_caster_ends_a_slam_in_its_wind_up() -> void:
	# Regression: `Spells.close_caster` ended the caster's beams and swings but not its slams.
	var arena := ArenaScript.new(root)
	var near: Node2D = arena.add_imp(Vector2(34.0, 0.0))
	arena.install_cards(0, 0, ["hammer"], 0.0, FOE)
	arena.cast(0, 0)
	arena.run(0.05)
	check(arena.spells.is_winding(0, 0), "it is winding up")
	arena.spells.close_caster(0)
	check(not arena.spells.is_winding(0, 0), "closing its caster ends it")
	check_equal(CarrierHammer.of(arena.spells).slam_count(), 0, "and no slam is out")
	arena.run(1.0)
	check_equal(arena.lost(near), 0, "and it never strikes")
	arena.free_all()


## The owner, 2026-12-18: what is hit is what is under the drawn head's striking end, at any size:
## its footprint is the end's half width round the impact (`face_reach`), as the look draws it
## (`StaffLook.HAMMER_HALF_THICK`, `StaffHammer.face`). An imp just inside it is hit, one just outside
## is not, plain and with four Bigger.
func test_it_hits_only_under_its_heads_end_at_any_size() -> void:
	for bigger: int in [0, 1, 4]:
		var cards: Array = []
		for n in bigger:
			cards.append("bigger")
		cards.append("hammer")
		var grown: float = pow(1.6, bigger)
		var face: float = floorf(StaffLook.HAMMER_HALF_THICK * grown + 0.5)
		var arena := ArenaScript.new(root)
		var staff: CompiledStaff = arena.install_cards(0, 0, cards, 0.0, FOE)
		var spell: CompiledSpell = staff.nodes[0]
		check_equal(CarrierHammer.face_reach(spell), face, "%d Bigger: the hit's footprint is the drawn end's half width" % bigger)
		check_equal(CarrierHammer.of(arena.spells).lane_radius(spell), face, "%d Bigger: an enemy's lane as wide" % bigger)
		var point: Vector2 = Vector2.RIGHT * spell.ray_length
		var reach: float = face + ArenaScript.IMP_RADIUS
		var inside: Node2D = arena.add_imp(point + Vector2(0.0, reach - 1.0))
		var outside: Node2D = arena.add_imp(point + Vector2(0.0, -reach - 1.0))
		var short: Node2D = arena.add_imp(point - Vector2(reach + 1.0, 0.0))
		var past: Node2D = arena.add_imp(point + Vector2(reach + 1.0, 0.0))
		arena.cast(0, 0)
		arena.run(1.0)
		check(arena.lost(inside) > 0, "%d Bigger: an imp touching its head's end is hit" % bigger)
		check_equal(arena.lost(outside), 0, "%d Bigger: one just past it is not" % bigger)
		check_equal(arena.lost(short), 0, "%d Bigger: nor one just short of it" % bigger)
		check_equal(arena.lost(past), 0, "%d Bigger: nor one just past it, ahead" % bigger)
		arena.free_all()


## Its looks (S6 2): the cue each moment plays (every cue a card names is a cue file:
## tests/content/spells/test_carrier_looks.gd).
func test_its_moments_have_their_cues() -> void:
	var card: CarrierCard = load("res://content/spells/carriers/hammer/hammer.tres") as CarrierCard
	check_equal(card.end_cue, &"hammer", "its end plays the hammer cue")


## A slam's knock is a shove (open-world OW5b, `floor_shoved`: a heavy block slides a cell), sent once
## where it strikes, with no Blast or Spill on it.
func test_its_strike_shoves_where_it_lands() -> void:
	var arena := ArenaScript.new(root)
	var shoves: Array = []
	arena.bus.floor_shoved.connect(func(_caster: int, at: Vector2, radius: float, pull: bool, _tag: int) -> void:
		shoves.append([at, pull, radius]))
	var spell: CompiledSpell = arena.install_cards(0, 0, ["hammer"], 0.0, FOE).nodes[0]
	arena.cast(0, 0)
	arena.run(1.0)
	check_equal(shoves.size(), 1, "one shove, where it struck: %s" % [shoves])
	if shoves.size() == 1:
		check(shoves[0][0].x > 0.0 and not shoves[0][1], "ahead of its caster, a push, not a pull: %s" % [shoves])
		check_equal(shoves[0][2], CarrierHammer.face_reach(spell), "as wide as its head's striking end (the owner, 2026-12-18: no ring)")
	arena.free_all()


## The owner, 2026-12-18: "The caster can move for the animation. Like up to really emphasize that
## the hammer is smacked down into the ground. Can the hammer head compress a bit as it goes against
## the ground?" Look only: its body hops up in the wind-up (11, then 14 pixels), drops with the
## smack, its head squashes hard against the floor just after (its staff squashed 0.38, which its
## hammer's head smushes by: `StaffHammer.show_on`, in its strike's keys), springs back past whole
## within 0.1 s and is whole again soon after.
func test_it_hops_up_drops_and_squashes_its_head_against_the_floor() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["hammer"], 0.0, FOE)
	arena.spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	arena.cast(0, 0)
	var wind: float = _card().wind_up
	var most_lift: float = 0.0
	var squash_at: float = -1.0
	var most_squash: float = 0.0
	var sprung: bool = false
	var dropped: bool = false
	var whole: bool = false
	for n in 30:
		arena.run(1.0 / 60.0)
		var t: float = (n + 1) / 60.0
		var lift: float = arena.spells.poses().staff_pose(0).y
		var stretch: float = arena.spells.poses().staff_stretch(0)
		if t < wind:
			most_lift = maxf(most_lift, lift)
		elif -stretch > most_squash:
			most_squash = -stretch
			squash_at = t - wind
		if t > wind + 0.06 and t < wind + 0.12 and stretch > 0.0:
			sprung = true
		if t > wind and t < wind + 0.03 and lift < 1.0:
			dropped = true
		if t > wind + 0.13 and t < wind + 0.2 and is_zero_approx(stretch):
			whole = true
	check(most_lift >= 12.0, "it hops up in the wind-up: %.1f pixels" % most_lift)
	check(most_squash >= 0.3, "its head squashes hard against the floor: %.2f" % most_squash)
	check(squash_at >= 0.0 and squash_at <= 0.06, "just after the smack: %.3f s" % squash_at)
	check(dropped, "it drops hard with the smack")
	check(sprung, "and springs back past whole")
	check(whole, "whole again within 0.2 s of the smack")
	arena.free_all()
