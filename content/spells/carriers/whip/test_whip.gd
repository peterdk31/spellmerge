extends "res://tests/support/suite.gd"
## The Whip card and its kit (content/spells/carriers/whip/, core/spells/carriers/whip.gd; the owner,
## 2026-12-16): a mana-free melee carrier. The staff uncoils into a lash for its wind-up, then cracks
## it: a thin line far ahead strikes the first body on it, harder near its end (the crack), and pulls
## that body toward the caster (its push turned back along the lash). The caster's own body is
## spared, its blast and `on expire` happen where it struck, and a shield or a deflect works on the
## shots on its line.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")


func _card() -> CarrierCard:
	return load("res://content/spells/carriers/whip/whip.tres") as CarrierCard


func test_the_card_is_a_valid_carrier() -> void:
	var card: CarrierCard = _card()
	check(card != null, "whip.tres loads as a CarrierCard")
	if card == null:
		return
	check_equal(card.id, &"whip", "its id is its folder")
	check_equal(card.carrier, &"whip", "it is a whip")
	check_equal(card.staff_form, &"whip", "its staff becomes a lash")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])
	var problems: Array[Dictionary] = SpellValidator._check_carrier(card)
	check(problems.is_empty(), "valid: %s" % [problems])
	check_equal(card.mana_cost, 0.0, "it costs no mana")
	check(card.wind_up > 0.0, "it winds up, so it can be seen coming")
	check(card.blueprint != null, "it is found by a blueprint, not in the core set")
	check(card.description.length() <= StoryValidator.MAX_DESCRIPTION_CHARS, "its builder line fits")


func test_nothing_is_hit_before_the_crack_then_only_the_first_body() -> void:
	var arena := ArenaScript.new(root)
	var first: Node2D = arena.add_imp(Vector2(40.0, 0.0))
	var behind_it: Node2D = arena.add_imp(Vector2(70.0, 0.0))
	var beside: Node2D = arena.add_imp(Vector2(40.0, 24.0))
	var behind: Node2D = arena.add_imp(Vector2(-30.0, 0.0))
	arena.install_cards(0, 0, ["whip"])
	check(arena.spells.cast_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, 0.0) != SpellsScript.REFUSED, "no mana needed")
	arena.run(_card().wind_up - 0.05)
	check_equal(arena.lost(first), 0, "nothing during the wind-up")
	arena.run(0.5)
	check_equal(arena.lost(first), int(_card().base_damage), "the first imp on the line is struck")
	check_equal(arena.lost(behind_it), 0, "not the one behind it: the lash stops at what it strikes")
	check_equal(arena.lost(beside), 0, "nor one beside the thin line")
	check_equal(arena.lost(behind), 0, "nor one behind the caster")
	check_equal(CarrierWhip.of(arena.spells).lash_count(), 0, "the lash is over")
	arena.free_all()


func test_it_reaches_far_and_cracks_hardest_at_its_end() -> void:
	var arena := ArenaScript.new(root)
	var far: Node2D = arena.add_imp(Vector2(84.0, 0.0))
	var past: Node2D = arena.add_imp(Vector2(84.0, 200.0))
	arena.place_caster(1, Vector2(0.0, 200.0))
	var too_far: Node2D = arena.add_imp(Vector2(130.0, 400.0))
	arena.place_caster(2, Vector2(0.0, 400.0))
	arena.install_cards(0, 0, ["whip"])
	arena.install_cards(1, 0, ["whip"])
	arena.install_cards(2, 0, ["whip"])
	arena.cast(0, 0)
	arena.cast(1, 0)
	arena.cast(2, 0)
	arena.run(1.0)
	check_equal(arena.lost(far), roundi(_card().base_damage * CarrierWhip.TIP_DAMAGE), "an imp near its end takes the crack")
	check(arena.lost(past) > 0, "the same on a second whip")
	check_equal(arena.lost(too_far), 0, "but none past its reach")
	arena.free_all()


func test_the_struck_body_is_pulled_toward_the_caster_not_past_them() -> void:
	for start: float in [98.0, 84.0, 48.0]:
		var arena := ArenaScript.new(root)
		arena.pushable = true
		var imp: Node2D = arena.add_imp(Vector2(start, 0.0))
		arena.install_cards(0, 0, ["whip"])
		arena.cast(0, 0)
		arena.run(1.5)
		var now: float = imp.global_position.x
		check(now < start - 8.0, "an imp at %d is dragged in: now at %f" % [start, now])
		check(now > 10.0, "and stops in front of the caster, not on or past them: %f" % now)
		arena.free_all()


func test_a_wall_cuts_the_lash_short() -> void:
	var arena := ArenaScript.new(root)
	var shown: Array[Vector2] = []
	arena.bus.carrier_ended.connect(func(_caster: int, card: StringName, at: Vector2, _dir: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if card == &"whip":
			shown.append(at))
	var hidden: Node2D = arena.add_imp(Vector2(60.0, 0.0))
	arena.add_wall(Rect2(40.0, -200.0, 8.0, 400.0))
	arena.install_cards(0, 0, ["whip"])
	arena.cast(0, 0)
	arena.run(1.0)
	check_equal(arena.lost(hidden), 0, "no body behind the wall is struck")
	check_equal(shown.size(), 1, "its crack is told once")
	if shown.size() == 1:
		check(shown[0].x <= 40.5, "it cracks at the wall: %s" % shown[0])
	arena.free_all()


func test_its_crack_is_where_it_struck() -> void:
	var arena := ArenaScript.new(root)
	var shown: Array[Vector2] = []
	arena.bus.carrier_ended.connect(func(_caster: int, card: StringName, at: Vector2, _dir: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if card == &"whip":
			shown.append(at))
	arena.add_imp(Vector2(50.0, 0.0))
	arena.install_cards(0, 0, ["whip"])
	arena.cast(0, 0)
	arena.run(1.0)
	check_equal(shown.size(), 1, "one crack")
	if shown.size() == 1:
		check(shown[0].x > 30.0 and shown[0].x < 52.0, "on the imp it struck: %s" % shown[0])
	arena.free_all()


func test_its_caster_is_skipped_and_a_teammate_is_hit() -> void:
	var arena := ArenaScript.new(root)
	var hits: Array = []
	arena.bus.projectile_hit.connect(func(_caster: int, target: Node, _at: Vector2, _tag: int, _shot: int) -> void: hits.append(target))
	var own: Node2D = arena.add_guard(0, Vector2(6.0, 0.0))
	var mate: Node2D = arena.add_mate(Vector2(40.0, 0.0), 1)
	arena.install_cards(0, 0, ["whip"])
	arena.cast(0, 0)
	arena.run(1.0)
	check(not hits.has(own), "the caster's own body is not struck")
	check(hits.has(mate), "a teammate on the line is")
	arena.free_all()


func test_its_blast_and_payload_go_off_where_it_struck() -> void:
	var arena := ArenaScript.new(root)
	var off_line: Node2D = arena.add_imp(Vector2(90.0, 40.0))
	arena.install_cards(0, 0, ["on_expire", "whip", "frost", "nova", "bolt"])
	arena.cast(0, 0)
	arena.run(1.5)
	check(arena.was_given(off_line, &"chill"), "the payload nova went off at its end and chilled an imp off the line")
	arena.free_all()


func test_a_shield_blocks_and_a_deflect_turns_the_shots_on_its_line() -> void:
	var arena := ArenaScript.new(root)
	var enemy: int = ActorSeats.enemy(arena.projectiles.actors)
	var blocked: Array = []
	arena.bus.shot_blocked.connect(func(_actor: int, _at: Vector2, _tag: int, _shot: int) -> void: blocked.append(1))
	arena.install_cards(0, 0, ["shield", "whip"])
	arena.cast(0, 0)
	arena.run(_card().wind_up)
	arena.projectiles.spawn(enemy, Vector2(50.0, 6.0), Vector2(0.0, -40.0), 3.0, 3.0, ManagerScript.LAYER_PLAYER)
	arena.run(0.3)
	check_equal(blocked.size(), 1, "the shield stops a shot on the line")
	arena.free_all()
	arena = ArenaScript.new(root)
	enemy = ActorSeats.enemy(arena.projectiles.actors)
	var deflected: Array = []
	arena.bus.shot_deflected.connect(func(actor: int, _at: Vector2, _tag: int, _shot: int) -> void: deflected.append(actor))
	arena.install_cards(0, 0, ["deflect", "whip"])
	arena.cast(0, 0)
	arena.run(_card().wind_up)
	arena.projectiles.spawn(enemy, Vector2(50.0, 6.0), Vector2(0.0, -40.0), 3.0, 3.0, ManagerScript.LAYER_PLAYER)
	arena.run(0.3)
	check_equal(deflected, [0], "the deflect turns it as the caster's")
	arena.free_all()


func test_four_players_crack_at_once() -> void:
	var arena := ArenaScript.new(root)
	var imps: Array[Node2D] = []
	for player in 4:
		var at := Vector2(0.0, 200.0 * player)
		arena.place_caster(player, at)
		imps.append(arena.add_imp(at + Vector2(30.0, 0.0)))
		arena.install_cards(player, 0, ["whip"])
	for player in 4:
		check(arena.cast(player, 0), "player %d cracks" % player)
	arena.run(1.0)
	for imp in imps:
		check_equal(arena.lost(imp), int(_card().base_damage), "every imp on its player's line took the hit")
	arena.free_all()


func test_its_staff_uncoils_into_a_lash_and_coils_back() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["whip"])
	check_equal(arena.spells.poses().staff_form(0), 0.0, "a staff before it cracks")
	arena.cast(0, 0)
	arena.run(_card().wind_up * 0.5)
	check_equal(arena.spells.poses().staff_form_id(0), &"whip", "its staff turns into a lash")
	var coiled: float = arena.spells.poses().staff_form(0)
	check(coiled > 0.0 and coiled < 1.0, "coming out coiled in the wind-up: %f" % coiled)
	arena.run(_card().wind_up * 0.5 + 0.02)
	check(is_equal_approx(arena.spells.poses().staff_form(0), 1.0), "a whole, straight lash as it cracks")
	arena.run(1.0)
	check_equal(arena.spells.poses().staff_form(0), 0.0, "a staff again once it settles")
	arena.free_all()


func test_the_lash_uncoils_smoothly_and_lies_straight_as_it_cracks() -> void:
	var tip := Vector2(16.0, 0.0)
	var coiled: Vector2 = StaffWhip.contact(tip, Vector2(0.35, 1.0))
	var straight: Vector2 = StaffWhip.contact(tip, Vector2(1.0, 1.0))
	check(coiled.distance_to(tip) < StaffWhip.LASH_LONG * 0.3, "coiled near the tip: %s" % coiled)
	check(straight.is_equal_approx(tip + Vector2(StaffWhip.LASH_LONG, 0.0)), "straight along the staff at the crack: %s" % straight)
	check(StaffWhip.contact(tip, Vector2(1.0, 1.5)).x > straight.x, "longer as its cards grew it")
	# No jump: a small step of its channel moves its end a little (docs/STYLE.md, "Smooth").
	var was: Vector2 = StaffWhip.contact(tip, Vector2(0.0, 1.0))
	var most: float = 0.0
	for i in range(1, 101):
		var now: Vector2 = StaffWhip.contact(tip, Vector2(i / 100.0, 1.0))
		most = maxf(most, now.distance_to(was))
		was = now
	check(most < 6.0, "its end never jumps: at most %f a step" % most)


func test_the_lash_node_draws_and_hides() -> void:
	var lash := StaffWhip.new()
	var sprite := Sprite2D.new()
	root.add_child(lash)
	root.add_child(sprite)
	lash.show_on(sprite, Vector2(16.0, 0.0), 0.6, 1.0, 0.0, Color.WHITE, 0.5, PackedColorArray())
	check(lash.visible and is_equal_approx(lash.amount(), 0.6), "shown part way uncoiled")
	lash.fade(0.0)
	check(not lash.visible, "a fade to nothing hides it")
	lash.free()
	sprite.free()


func test_clearing_the_runtime_ends_a_lash_in_its_wind_up() -> void:
	var arena := ArenaScript.new(root)
	var near: Node2D = arena.add_imp(Vector2(30.0, 0.0))
	arena.install_cards(0, 0, ["on_expire", "whip", "frost", "nova", "bolt"])
	arena.cast(0, 0)
	arena.run(0.05)
	arena.spells.clear()
	arena.run(1.0)
	check_equal(arena.lost(near), 0, "no strike after the clear")
	check_equal(CarrierWhip.of(arena.spells).lash_count(), 0, "nothing left")
	arena.free_all()


func test_the_pulling_hit_is_a_copy() -> void:
	var arena := ArenaScript.new(root)
	var staff: CompiledStaff = arena.install_cards(0, 0, ["whip"])
	var spell: CompiledSpell = staff.nodes[0]
	var near: HitProfile = CarrierWhip._pulling(spell, null, 0.25)
	var tip: HitProfile = CarrierWhip._pulling(spell, null, 1.0)
	check(near != spell.hit and tip != spell.hit, "never the shared hit")
	check(is_equal_approx(near.knockback, spell.hit.knockback * 0.25), "a near body pulled less")
	check(is_equal_approx(tip.knockback, spell.hit.knockback), "a body at its end its whole pull")
	check(is_equal_approx(near.damage, spell.hit.damage), "a plain hit short of the crack")
	check(is_equal_approx(tip.damage, spell.hit.damage * CarrierWhip.TIP_DAMAGE), "the crack harder")
	check(is_equal_approx(spell.hit.knockback, _card().knockback), "the shared one is untouched")
	arena.free_all()


func test_its_moments_have_their_cues_and_sounds() -> void:
	for cue: StringName in [_card().cast_cue, _card().end_cue]:
		check(ResourceLoader.exists("res://content/cues/%s.tres" % cue), "cue %s exists" % cue)
	for sound: StringName in [_card().cast_sound, _card().hit_sound]:
		check(ResourceLoader.exists("res://content/spells/carriers/whip/sounds/%s/%s.tres" % [sound, sound]), "sound %s exists" % sound)


func test_it_pulls_along_any_aim() -> void:
	# A body's hurt circle may sit off its hit shape's middle (up, for a standing body): struck from
	# its far edge, it is still pulled back along the lash, up or down as well as across.
	for aim: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2(-1.0, 1.0).normalized()]:
		var arena := ArenaScript.new(root)
		arena.pushable = true
		var start: Vector2 = aim * 80.0
		var imp: Node2D = arena.add_imp(start)
		arena.install_cards(0, 0, ["whip"])
		arena.spells.cast_staff(0, 0, Vector2.ZERO, aim, 0.0)
		arena.run(1.5)
		var along: float = imp.global_position.dot(aim)
		check(along < 80.0 - 8.0 and along > 10.0, "aiming %s: dragged in to %f along the aim" % [aim, along])
		arena.free_all()


func test_the_crack_starts_where_its_reach_says() -> void:
	# Measured where the lash meets the body: its hit shape's near edge, short of its middle.
	var tip_from: float = _card().ray_length * CarrierWhip.TIP_FROM
	var arena := ArenaScript.new(root)
	var short: Node2D = arena.add_imp(Vector2(tip_from - 4.0, 0.0))
	arena.place_caster(1, Vector2(0.0, 200.0))
	var past: Node2D = arena.add_imp(Vector2(tip_from + 16.0, 200.0))
	arena.install_cards(0, 0, ["whip"])
	arena.install_cards(1, 0, ["whip"])
	arena.cast(0, 0)
	arena.cast(1, 0)
	arena.run(1.0)
	check_equal(arena.lost(short), int(_card().base_damage), "a plain hit just short of the crack")
	check_equal(arena.lost(past), roundi(_card().base_damage * CarrierWhip.TIP_DAMAGE), "the crack just past it")
	arena.free_all()


func test_its_drawn_lash_ends_where_it_strikes() -> void:
	# The owner, 2026-12-17: "Make it end where it strikes." The carrier tells the staff animation
	# where its lash ends (`StaffPoses.staff_land_point`, from the hand), which its form draws out to.
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["whip"])
	arena.place_caster(1, Vector2(0.0, 200.0))
	arena.install_cards(1, 0, ["reach", "whip"])
	arena.place_caster(2, Vector2(0.0, 400.0))
	arena.add_imp(Vector2(40.0, 400.0))
	arena.install_cards(2, 0, ["whip"])
	arena.cast(0, 0)
	arena.cast(1, 0)
	arena.cast(2, 0)
	var poses: StaffPoses = arena.spells.poses()
	arena.run(_card().wind_up * 0.5)
	var base: Vector2 = poses.staff_land_point(0)
	check(is_equal_approx(base.x, _card().ray_length) and is_zero_approx(base.y), "it uncoils toward its whole reach: %s" % base)
	var reached: float = poses.staff_land_point(1).x
	check(reached > base.x + 8.0, "longer with a Reach card: %f" % reached)
	check(is_equal_approx(poses.staff_land_point(2).x, _card().ray_length), "its reach while it winds up, the body not struck yet")
	arena.run(_card().wind_up * 0.5 + 0.05)
	var struck: float = poses.staff_land_point(2).x
	check(struck > 20.0 and struck < 40.0, "it stops on the near imp it cracks: %f" % struck)
	check(is_equal_approx(poses.staff_land_point(0).x, base.x), "and lies at its whole reach on none")
	arena.free_all()


func test_the_lash_is_drawn_out_to_its_reach_and_eases_to_a_new_one() -> void:
	var tip := Vector2(16.0, 0.0)
	var far := Vector2(140.0, 0.0)
	var near := Vector2(40.0, 6.0)
	check(StaffWhip.lash_points(PackedVector2Array(), tip, 1.0, 1.0, -1.0, far).is_equal_approx(far), "straight onto a far reach at the crack")
	check(StaffWhip.lash_points(PackedVector2Array(), tip, 1.0, 1.0, -1.0, near).distance_to(near) < 0.01, "and onto a near one, turned to it")
	check(StaffWhip.lash_points(PackedVector2Array(), tip, 1.0, 1.0, -1.0, Vector2(4.0, 0.0)).distance_to(tip) <= StaffWhip.SHORTEST + 0.01, "barely out with its end behind the tip")
	check(StaffWhip.lash_points(PackedVector2Array(), tip, 0.2, 1.0, -1.0, far).distance_to(tip) < 0.3 * far.x, "still coiled near the tip early")
	# No jump: its whole walk out to a reach moves its end a little a step (docs/STYLE.md, "Smooth").
	var was: Vector2 = tip
	var most: float = 0.0
	for i in range(1, 101):
		var now: Vector2 = StaffWhip.lash_points(PackedVector2Array(), tip, i / 100.0, 1.0, -1.0, far)
		most = maxf(most, now.distance_to(was))
		was = now
	check(most < 8.0, "its end never jumps on the way out: at most %f a step" % most)
	# The node: shown with a reach it is there at once; a new reach (the crack on a near body) is eased to.
	var lash := StaffWhip.new()
	var sprite := Sprite2D.new()
	root.add_child(lash)
	root.add_child(sprite)
	lash.reach = far
	lash.show_on(sprite, tip, 1.0, 1.0, 0.0, Color.WHITE, 0.5, PackedColorArray())
	check(lash.end_point() == far, "its end at its reach as it is first shown")
	lash.reach = near
	lash.show_on(sprite, tip, 1.0, 1.0, 0.0, Color.WHITE, 0.5, PackedColorArray())
	check(lash.end_point() == far, "not jumped to the new reach")
	var frames: int = 0
	while lash.ease_end(1.0 / 60.0) and frames < 120:
		frames += 1
	check(lash.end_point() == near, "eased onto it")
	check(frames > 2 and frames < 20, "in a few frames: %d" % frames)
	lash.reach = far
	lash.show_on(sprite, tip, 1.0, 1.0, 0.0, Color.WHITE, 0.5, PackedColorArray())
	var before: Vector2 = lash.end_point()
	lash.ease_end(1.0 / 60.0)
	var step: float = lash.end_point().distance_to(before)
	check(step > 0.0 and step < far.distance_to(near), "a frame moves it part of the way: %f" % step)
	# Its animation broken off (`StaffPoses.settle` lets go of its point as it coils back): it keeps
	# its end, never jumping to LASH_LONG.
	var kept: Vector2 = lash.end_point()
	lash.reach = Vector2.INF
	lash.show_on(sprite, tip, 0.8, 1.0, 0.0, Color.WHITE, 0.5, PackedColorArray())
	check(kept.is_finite() and lash.end_point() == kept, "its end kept with no reach while shown: %s" % lash.end_point())
	# No step in its length as its end goes round past the side of the tip's way.
	var last: float = -1.0
	var biggest: float = 0.0
	for i in 181:
		var round_end: Vector2 = tip + Vector2.RIGHT.rotated(deg_to_rad(float(i))) * 30.0
		var drawn: float = StaffWhip.lash_points(PackedVector2Array(), tip, 1.0, 1.0, -1.0, round_end).distance_to(tip)
		if last >= 0.0:
			biggest = maxf(biggest, absf(drawn - last))
		last = drawn
	check(biggest < 2.0, "its length never steps as its end goes round: at most %f a degree" % biggest)
	# Hidden as its staff's forms hide one (by `visible`): the next lash starts at its own reach.
	lash.visible = false
	lash.reach = near
	lash.show_on(sprite, tip, 0.5, 1.0, 0.0, Color.WHITE, 0.5, PackedColorArray())
	check(lash.end_point() == near, "a new lash after it was hidden is not eased from the last one's end")
	lash.fade(0.0)
	check(lash.end_point() == Vector2.INF, "forgotten once it is gone")
	lash.free()
	sprite.free()


## However hard it is struck (Heavy's four times the pull, a Storm's gust on top), a pulled body
## stops in front of its caster, never flung past them: the pull's reach is capped
## (`HitProfile.knock_reach`). Before, Heavy threw an imp at 98 px out to 140 px behind its caster.
func test_a_harder_pull_still_stops_in_front_of_the_caster() -> void:
	for cards: Array in [["heavy", "whip"], ["storm", "whip"], ["heavy", "storm", "whip"]]:
		for start: float in [98.0, 60.0]:
			var arena := ArenaScript.new(root)
			arena.pushable = true
			var imp: Node2D = arena.add_imp(Vector2(start, 0.0))
			arena.install_cards(0, 0, cards)
			arena.cast(0, 0)
			arena.run(1.5)
			var now: float = imp.global_position.x
			check(now < start - 8.0, "%s: an imp at %d is dragged in: now at %f" % [cards, start, now])
			check(now > 10.0, "%s: and stops in front of the caster, not on or past them: %f" % [cards, now])
			arena.free_all()


## Its blast throws with the usual push, not its lash's pull: a body beside where it struck is
## nudged, not flung (the lash's 440 would throw it about 80 px).
func test_its_blast_pushes_as_a_blast_does() -> void:
	var arena := ArenaScript.new(root)
	arena.pushable = true
	arena.add_imp(Vector2(60.0, 0.0))
	var beside: Node2D = arena.add_imp(Vector2(64.0, 24.0))
	arena.install_cards(0, 0, ["blast", "whip"])
	arena.cast(0, 0)
	arena.run(1.5)
	check(arena.lost(beside) > 0, "the blast strikes the body beside where it struck")
	var moved: float = beside.global_position.distance_to(Vector2(64.0, 24.0))
	check(moved < 24.0, "and nudges it, as a blast does: %f px" % moved)
	arena.free_all()


## With Pierce its lash goes on through the first body it strikes and strikes one more behind it,
## pulling each; with none, only the first (as before).
func test_pierce_strikes_one_more_body_along_its_line() -> void:
	check(StaffCompiler.card_works(load("res://content/spells/modifiers/pierce/pierce.tres") as SpellComponent, &"whip"), "Pierce is not wasted on it")
	var arena := ArenaScript.new(root)
	arena.pushable = true
	var first: Node2D = arena.add_imp(Vector2(40.0, 0.0))
	var second: Node2D = arena.add_imp(Vector2(70.0, 0.0))
	var third: Node2D = arena.add_imp(Vector2(90.0, 0.0))
	arena.install_cards(0, 0, ["pierce", "whip"])
	arena.cast(0, 0)
	arena.run(1.5)
	check(arena.lost(first) > 0 and arena.lost(second) > 0, "the first two bodies on its line are struck")
	check_equal(arena.lost(third), 0, "not a third: one pierce, one more body")
	check(second.global_position.x < 70.0 - 8.0, "the second is pulled in too: %f" % second.global_position.x)
	arena.free_all()
