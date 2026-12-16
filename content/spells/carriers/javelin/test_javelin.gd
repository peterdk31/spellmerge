extends "res://tests/support/suite.gd"
## The Javelin card and its kit (content/spells/carriers/javelin/, core/spells/carriers/javelin.gd;
## the owner, 2026-12-16): a mana-free melee carrier. The staff draws back into a spear for its
## wind-up, then lunges: one thrust pierces every body on a narrow line ahead at once, and the last of
## them, the farthest, is driven back hard; knocked into a wall it is pinned there a moment
## (`HitProfile.wall_hold`, Combat's `held_left`). The caster's own body is spared, its blast and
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
	check(card.description.length() <= StoryValidator.MAX_LORE_CHARS, "its builder line fits")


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
	check_equal(arena.combat.held_left(last), 0.0, "no wall behind it: nothing holds it")
	arena.free_all()


func test_the_last_body_is_pinned_on_a_wall_behind_it() -> void:
	var arena := ArenaScript.new(root)
	arena.pushable = true
	var pinned: Array = []
	arena.bus.cue_shown.connect(func(_caster: int, cue: StringName, at: Vector2, _dir: Vector2, _size: float, _tint: Color, _look: int) -> void:
		if cue == &"wall_pin":
			pinned.append(at))
	var last: Node2D = arena.add_imp(Vector2(40.0, 0.0))
	arena.add_wall(Rect2(76.0, -200.0, 16.0, 400.0))
	arena.install_cards(0, 0, ["javelin"])
	arena.cast(0, 0)
	var held: float = 0.0
	var pace_held: float = 1.0
	for _i in 30:
		arena.run(1.0 / 30.0)
		if arena.combat.held_left(last) > 0.0 and held == 0.0:
			pace_held = arena.combat.pace_of(last)
		held = maxf(held, arena.combat.held_left(last))
	check(held > CarrierJavelin.PIN_SECONDS * 0.5, "the wall holds it (%f s left at most)" % held)
	check_equal(pinned.size(), 1, "the pin's cue once, where it met the wall")
	if pinned.size() == 1:
		check(absf((pinned[0] as Vector2).x - 76.0) <= 6.0, "at the wall's face: %s" % pinned[0])
	check(arena.lost(last) >= _card().base_damage * 2, "and the wall's knock on top of the lunge: %d" % arena.lost(last))
	check(last.global_position.x < 76.0, "it stays on the near side of the wall: %s" % last.global_position)
	check_equal(pace_held, 0.0, "it walks nowhere while it is held")
	arena.run(CarrierJavelin.PIN_SECONDS + 0.1)
	check_equal(arena.combat.held_left(last), 0.0, "and is let go after")
	check_equal(arena.combat.pace_of(last), 1.0, "free to walk again")
	arena.free_all()


func test_only_the_last_body_is_pinned() -> void:
	var arena := ArenaScript.new(root)
	arena.pushable = true
	var near: Node2D = arena.add_imp(Vector2(30.0, 0.0))
	var last: Node2D = arena.add_imp(Vector2(46.0, 0.0))
	arena.add_wall(Rect2(60.0, -200.0, 16.0, 400.0))
	arena.install_cards(0, 0, ["javelin"])
	arena.cast(0, 0)
	var near_held: float = 0.0
	var last_held: float = 0.0
	for _i in 30:
		arena.run(1.0 / 30.0)
		near_held = maxf(near_held, arena.combat.held_left(near))
		last_held = maxf(last_held, arena.combat.held_left(last))
	check(last_held > 0.0, "the last one is pinned")
	check_equal(near_held, 0.0, "the one it went through first is not")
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
	check(driving.slam >= 1 and driving.wall_hold > 0.0, "with a slam and a hold")
	check_equal(spell.hit.wall_hold, 0.0, "the shared one is untouched")
	check_equal(driving.scaled(0.5, 0.5).wall_hold, driving.wall_hold, "an echo of it still pins")
	check_equal(driving.copy().wall_hold, driving.wall_hold, "and so does a copy")
	arena.free_all()


func test_its_moments_have_their_cues() -> void:
	var registry_cues: Array[StringName] = [_card().cast_cue, _card().end_cue, &"wall_pin"]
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
