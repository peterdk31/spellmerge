extends "res://tests/support/suite.gd"
## The Katana card (the Swing until the owner, 2026-12-18: "Rename swing into katana";
## content/spells/carriers/katana/, melee I4; docs/milestones/M2-staffs.md, "Phase I:
## melee"): a mana-free melee carrier. In a foe's hands it sweeps a 120° arc round the hand, striking
## every body in it once; in a wizard's it is a storm of cuts (its `wizard_move`, a `flurry`; the owner,
## 2026-12-31). The engine sides are tested in `tests/core/test_spells_swing.gd` and
## `tests/core/test_flurry.gd`; here the card's data, the playground's numbers and how it plays with other cards.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")


func _card() -> CarrierCard:
	return load("res://content/spells/carriers/katana/katana.tres") as CarrierCard


## What a foe's staff of `cards` takes from a body at `at` in one cast.
func _lost(cards: Array, at: Vector2, seconds: float = 1.0) -> int:
	var arena := ArenaScript.new(root)
	var imp: Node2D = arena.add_imp(at)
	arena.install_cards(0, 0, cards, 0.0, true)
	arena.cast(0, 0)
	arena.run(seconds)
	var lost: int = arena.lost(imp)
	arena.free_all()
	return lost


func test_the_card_is_a_valid_carrier() -> void:
	var card: CarrierCard = _card()
	check(card != null, "swing.tres loads as a CarrierCard")
	if card == null:
		return
	check_equal(card.id, &"katana", "its id is its folder")
	check_equal(card.carrier, &"swing", "it is a swing")
	check_equal(card.in_hands(true), card, "and a foe's is that")
	check_equal(card.in_hands(false).carrier, &"flurry", "a wizard's is a storm of cuts")
	check(card.move_problems().is_empty(), "the same card: %s" % [card.move_problems()])
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])


func test_it_has_the_playgrounds_numbers() -> void:
	# The owner's tuning in the melee playground (2026-10-29), as the plan's "Tuning" lists them.
	var card: CarrierCard = _card()
	check_equal(card.mana_cost, 0.0, "it costs no mana")
	check_equal(card.arc, 120.0, "a 120° arc (90 until the owner's melee tuning, 2026-12-08)")
	check_equal(card.ray_length, 48.0, "48 px of reach, a tile and a half (24 in the playground; 32 after the first playtest; 48 the owner, 2026-12-08)")
	check(is_equal_approx(card.wind_up, 0.12), "a 0.12 s wind-up")
	check(is_equal_approx(card.lifetime, 0.06), "a 0.06 s sweep")
	check(is_equal_approx(card.wind_up + card.wind_down, 0.3), "0.3 s from the press until the staff is free (docs/milestones/cast-timing.md)")
	check_equal(card.base_damage, 2, "2 damage")
	check_equal(card.knockback, 140.0, "140 px/s of knockback: a foe pushed about 8 px, still in reach (240 until 2026-12-08)")


## Its staff turns into a katana for the swing (the owner, 2026-12-18: "Swing needs a morph. It shoud
## be a katana"; `staff_form` "katana", `StaffKatana`): the whole staff reshapes into it as it winds
## up, it is whole for the strike, and it goes back into the staff by the end of the follow-through.
func test_its_staff_becomes_a_katana_for_the_swing_and_back() -> void:
	var card: CarrierCard = _card()
	check_equal(card.staff_form, &"katana", "its staff turns into a katana")
	var forms: Array[float] = []
	var last_wind: Dictionary = {}
	var strike: Dictionary = {}
	for key: Dictionary in card.staff_pose:
		forms.append(float(key.get("form", 0.0)))
		if key.get("phase") == "wind":
			last_wind = key
		elif key.get("phase") == "strike":
			strike = key
	check(forms[0] > 0.0 and forms[0] < 1.0, "reshaping already as it winds up (%s)" % forms[0])
	check(float(last_wind.get("form", 0.0)) == 1.0 and float(strike.get("form", 0.0)) == 1.0, "the katana whole for the strike")
	check_equal(forms[forms.size() - 1], 0.0, "and gone back into the staff at the end")


## Its staff's sweep (`staff_pose`) turns as far as the swing itself does (`CarrierSwing._swing_step`:
## from half its arc and SWING_LEAN back to as far past), at the sweep's own ease, so the drawn staff's
## tip stays on its trail; the keys before and after (the wind-up, the follow-through) may pass it.
func test_its_staff_strikes_along_its_arc() -> void:
	var card: CarrierCard = _card()
	var lean: float = card.arc * 0.5 + SpellLimits.SWING_LEAN
	var last_wind: Dictionary = {}
	var strike: Dictionary = {}
	for key: Dictionary in card.staff_pose:
		if key.get("phase") == "wind":
			last_wind = key
		elif key.get("phase") == "strike":
			strike = key
	check(is_equal_approx(float(last_wind.get("turn", 0.0)), -lean), "wound up to half its arc and its lean back (%s of %s)" % [last_wind.get("turn"), -lean])
	check(is_equal_approx(float(strike.get("turn", 0.0)), lean), "it strikes to as far past (%s of %s)" % [strike.get("turn"), lean])
	check_equal(String(strike.get("ease", "inout")), "inout", "at the sweep's own ease (`CarrierSwing.swing_ease`)")


## The owner, 2026-12-08 ("softer knockback"): a swing pushes a foe about 8 px (its knockback over
## Combat's decay: v² / 2·decay), so it stays in reach of the next.
func test_its_push_keeps_a_foe_in_reach() -> void:
	var pushed: float = _card().knockback * _card().knockback / (2.0 * CombatScript.KNOCKBACK_DECAY)
	check(pushed > 6.0 and pushed < 10.0, "about 8 px (%.1f)" % pushed)


func test_it_casts_with_no_mana_at_all() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["katana"], 0.0, true)
	check(arena.spells.cast_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, 0.0) != SpellsScript.REFUSED, "an empty mana bar still swings")
	arena.free_all()


func test_it_hits_in_front_and_not_behind_or_out_of_reach() -> void:
	check_equal(_lost(["katana"], Vector2(18.0, 0.0)), 2, "the imp in front takes the card's damage")
	check_equal(_lost(["katana"], Vector2(-18.0, 0.0)), 0, "the imp behind is not touched")
	check_equal(_lost(["katana"], Vector2(40.0, 0.0)), 2, "it reaches an imp a tile and a quarter out")
	check_equal(_lost(["katana"], Vector2(28.0, 28.0)), 2, "and one 45° off its aim, inside its 120° arc")
	check_equal(_lost(["katana"], Vector2(72.0, 0.0)), 0, "nor one out of its reach")


func test_its_hits_are_katana_hits() -> void:
	var arena := ArenaScript.new(root)
	var imp: Node2D = arena.add_imp(Vector2(18.0, 0.0))
	var kinds: Array[StringName] = []
	arena.bus.hit_landed.connect(func(_caster: int, target: Node, _amount: int, _at: Vector2, kind: StringName, _shot: int, _card: StringName) -> void:
		if target == imp:
			kinds.append(kind))
	arena.install_cards(0, 0, ["katana"], 0.0, true)
	arena.cast(0, 0)
	arena.run(0.5)
	check_equal(kinds, [&"swing"] as Array[StringName], "one hit, of the swing kind (its own stop and shake in Feel)")
	arena.free_all()


func test_it_knocks_the_imp_away_from_the_hand() -> void:
	var arena := ArenaScript.new(root)
	arena.pushable = true
	var imp: Node2D = arena.add_imp(Vector2(18.0, 0.0))
	arena.install_cards(0, 0, ["katana"], 0.0, true)
	arena.cast(0, 0)
	arena.run(1.0)
	check(imp.global_position.length() > 24.0, "the imp is batted away (now %s)" % imp.global_position)
	arena.free_all()


func test_it_knocks_a_raised_hurtbox_along_the_aim() -> void:
	# Regression: a real enemy's hit circle sits above its feet (bone husk: 14 px up). Combat
	# pushed from the hit point toward the feet, so a swing aimed up pulled the imp down onto the
	# caster, and one aimed right pushed it mostly down.
	var offset := Vector2(0.0, -14.0)
	var up := ArenaScript.new(root)
	up.pushable = true
	var above: Node2D = up.add_imp(Vector2(0.0, -6.0), ArenaScript.IMP_HEALTH, offset)
	up.install_cards(0, 0, ["katana"], 0.0, true)
	up.cast(0, 0, Vector2.UP)
	up.run(1.0)
	check(up.lost(above) > 0, "the swing up hits the imp above")
	check(above.global_position.y < -12.0, "and bats it up, away from the caster (now %s)" % above.global_position)
	up.free_all()
	var right := ArenaScript.new(root)
	right.pushable = true
	var beside: Node2D = right.add_imp(Vector2(20.0, 14.0), ArenaScript.IMP_HEALTH, offset)
	right.install_cards(0, 0, ["katana"], 0.0, true)
	right.cast(0, 0, Vector2.RIGHT)
	right.run(1.0)
	var moved: Vector2 = beside.global_position - Vector2(20.0, 14.0)
	check(moved.x > 6.0 and absf(moved.y) < moved.x * 0.25, "a swing right bats it right, not down (moved %s)" % moved)
	right.free_all()


func test_heavy_bats_it_further() -> void:
	var plain := ArenaScript.new(root)
	plain.pushable = true
	var light: Node2D = plain.add_imp(Vector2(18.0, 0.0))
	plain.install_cards(0, 0, ["katana"], 0.0, true)
	plain.cast(0, 0)
	plain.run(1.0)
	var light_way: float = light.global_position.length()
	plain.free_all()
	var heavy := ArenaScript.new(root)
	heavy.pushable = true
	var hard: Node2D = heavy.add_imp(Vector2(18.0, 0.0))
	heavy.install_cards(0, 0, ["heavy", "katana"], 0.0, true)
	heavy.cast(0, 0)
	heavy.run(1.0)
	check(hard.global_position.length() > light_way + 4.0, "a heavy swing knocks further (%.1f against %.1f)" % [hard.global_position.length(), light_way])
	heavy.free_all()


func test_two_presses_swing_forehand_then_backhand() -> void:
	# Both hit the imp, one each way; each winds up first (docs/milestones/cast-timing.md).
	var arena := ArenaScript.new(root)
	var imp: Node2D = arena.add_imp(Vector2(18.0, 0.0))
	arena.install_cards(0, 0, ["katana"], 0.0, true)
	arena.cast(0, 0)
	arena.run(0.14)
	var first: int = _live_side(arena)
	arena.run(0.21)
	check(arena.cast(0, 0), "the second swing is cast after the card's wind-up and wind-down")
	arena.run(0.14)
	var second: int = _live_side(arena)
	arena.run(0.5)
	check_equal(arena.lost(imp), 4, "both swings struck it")
	check(first != 0 and second == -first, "the second turns the other way (%d, then %d)" % [first, second])
	arena.free_all()


## The way the one live swing turns, or 0 for none.
func _live_side(arena: ArenaScript) -> int:
	for at in CarrierSwing.of(arena.spells).swing_slots():
		if CarrierSwing.of(arena.spells).swing_on(at):
			return CarrierSwing.of(arena.spells).swing_side(at)
	return 0


func test_four_players_swing_at_once() -> void:
	var plain: int = _lost(["katana"], Vector2(18.0, 0.0))
	var arena := ArenaScript.new(root)
	var imps: Array[Node2D] = []
	for player in 4:
		var at := Vector2(0.0, 200.0 * player)
		arena.place_caster(player, at)
		imps.append(arena.add_imp(at + Vector2(18.0, 0.0)))
		arena.install_cards(player, 0, ["katana"], 0.0, true)
	for player in 4:
		check(arena.cast(player, 0), "player %d swings" % player)
	arena.run(1.0)
	for imp in imps:
		check_equal(arena.lost(imp), plain, "every imp in front of its player took the same hit")
	arena.free_all()


func test_its_block_is_a_swings_and_a_chain_jumps_is_a_rays() -> void:
	# Review, 2026-11-12: a block tells the carrier that made it (`Projectiles.impact_carrier`),
	# never in the card's place (`impact_carrier_card` stays empty); a chain jump of a swing blocks
	# as a ray (`Spells.RAY_CARD`), so it is no parry.
	var arena := ArenaScript.new(root)
	arena.add_guard(0, Vector2.ZERO)
	var told: Array = []
	arena.bus.shot_blocked.connect(func(_actor: int, _at: Vector2, _tag: int, _shot: int) -> void:
		told.append([arena.projectiles.impact_carrier, arena.projectiles.impact_carrier_card]))
	var compiled: CompiledStaff = arena.install_cards(0, 0, ["shield", "katana"], 0.0, true)
	var spell: CompiledSpell = compiled.casts[0].group.spells[0]
	var tag: int = SpellTag.make(0, 0, spell.node, 0)
	# An enemy shot; once it flies, a jump fired straight through where it is.
	arena.shoot_at(Vector2(60.0, -60.0), Vector2(60.0, 60.0))
	var at: Vector2 = Vector2.INF
	for step in 60:
		arena.run(1.0 / 60.0)
		for slot in arena.projectiles.get_cap():
			if arena.projectiles.is_alive(slot) and arena.projectiles.get_actor_of(slot) != 0:
				at = arena.projectiles.get_position_of(slot)
		if at.is_finite():
			break
	check(at.is_finite(), "the enemy shot flies")
	arena.spells._shoot_ray(spell, tag, 0, at - Vector2(30.0, 0.0), Vector2.RIGHT, 0, 0, null, 60.0)
	check(not told.is_empty(), "the jump stopped the shot")
	if not told.is_empty():
		check_equal(told[0][0], arena.spells.RAY_CARD, "as a ray's block, not the swing's (no parry)")
		check_equal(told[0][1], &"", "and the card's place is left alone")
	arena.free_all()


## Swung as fast as a staff allows (Faster Casting on a staff with no cooldown, the button held), its
## follow-through does not fit alone before the next swing, so the sweep itself goes a little faster
## (`StaffPoses.leave_rates`), never below `StaffPoses.STRIKE_LEAST` (still seen to move): the looks
## read the same shorter sweep the simulation strikes by, so the trail keeps up with the blade.
func test_swung_as_fast_as_it_can_its_sweep_and_its_trail_go_faster_together() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["faster_casting", "katana"], 0.0, true)
	var swings: CarrierSwing = CarrierSwing.of(arena.spells)
	check(arena.cast(0, 0), "it is cast")
	var row: int = -1
	while row < 0 and arena.time < 10.0:
		arena.run(1.0 / 60.0)
		for at in swings.swing_slots():
			if swings.swing_on(at) and swings.swing_age(at) >= swings.swing_wind(at):
				row = at
	check(row >= 0, "it sweeps")
	if row >= 0:
		var sweep: float = swings.swing_sweep(row)
		check(sweep < _card().lifetime - 0.001 and sweep >= StaffPoses.STRIKE_LEAST - 0.0001, "its sweep is shorter than its card's, no shorter than the least: %f" % sweep)
		check(is_equal_approx(arena.spells.view.swings().sweep(row), sweep), "the looks read the sweep it strikes by: %f, %f" % [arena.spells.view.swings().sweep(row), sweep])
	arena.free_all()


# --- The storm: a wizard's ---------------------------------------------------------------------------

## The hits a wizard's staff of `cards`, held for `seconds`, lands on a body at `at`: [how many, what it lost].
func _storm(cards: Array, at: Vector2, seconds: float, cooldown: float = 0.15) -> Array:
	var arena := ArenaScript.new(root)
	var imp: Node2D = arena.add_imp(at)
	var got: Array = [0, 0.0]
	arena.bus.hit_landed.connect(func(_caster: int, target: Node, amount: float, _at: Vector2, _kind: StringName, _shot: int, _card: StringName) -> void:
		if target == imp:
			got[0] += 1
			got[1] += amount)
	arena.install_cards(0, 0, cards, cooldown)
	for step in roundi(seconds * 60.0):
		arena.cast(0, 0)
		arena.run(1.0 / 60.0)
	arena.free_all()
	return got


## The owner, 2026-12-31: "ten a second". Held on a staff of the usual pace, what it does to a foe in the thick of it
## is about a foe's one swing after another.
func test_held_it_cuts_about_ten_times_a_second_for_a_swings_damage() -> void:
	var middle: Array = _storm(["katana"], Vector2(36.0, 0.0), 5.0)
	check(middle[0] >= 45 and middle[0] <= 60, "about ten hits a second: %d in five" % middle[0])
	var swings: float = _card().base_damage * 5.0 / (_card().wind_up + _card().wind_down + 0.15)
	check(middle[1] > swings * 0.85 and middle[1] < swings * 1.2, "%.1f damage in five seconds, the swings' %.1f" % [middle[1], swings])


func test_the_storm_reaches_all_round_its_patch_and_not_behind() -> void:
	for at: Vector2 in [Vector2(18.0, 0.0), Vector2(66.0, 0.0), Vector2(28.0, 28.0), Vector2(28.0, -28.0)]:
		check((_storm(["katana"], at, 1.0)[0] as int) > 0, "it hits a body at %s" % at)
	check_equal(_storm(["katana"], Vector2(-30.0, 0.0), 2.0)[0], 0, "nor one behind")
	check_equal(_storm(["katana"], Vector2(120.0, 0.0), 2.0)[0], 0, "nor one out of its reach")


## One burst tears as much at a strong foe's meter as a wizard's swing did (2 damage, three times over).
func test_a_burst_staggers_about_as_much_as_a_swing_did() -> void:
	var arena := ArenaScript.new(root)
	var hit: HitProfile = arena.install_cards(0, 0, ["katana"]).casts[0].group.spells[0].hit
	var burst: float = hit.damage * hit.stagger * CarrierFlurry.CUTS
	var swing: float = _card().base_damage * _card().wizard_stagger
	check(burst >= swing and burst <= swing * 1.2, "a burst fills %.2f, a swing %.2f" % [burst, swing])
	arena.free_all()


func test_the_storm_nudges_and_keeps_a_foe_in_reach() -> void:
	var arena := ArenaScript.new(root)
	arena.pushable = true
	var imp: Node2D = arena.add_imp(Vector2(26.0, 0.0))
	arena.install_cards(0, 0, ["katana"])
	arena.cast(0, 0)
	arena.run(1.0)
	check(imp.global_position.x > 32.0 and imp.global_position.x < 60.0, "one burst pushes it on, still in the patch (now %s)" % imp.global_position)
	arena.free_all()
