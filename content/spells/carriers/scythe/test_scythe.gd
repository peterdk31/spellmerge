extends "res://tests/support/suite.gd"
## The Scythe card (content/spells/carriers/scythe/; the owner, 2026-12-16: "The staff grows a blade:
## a full 360° spin round the wizard, hitting everyone around (unlike Swing's wedge)"): a mana-free
## melee card on the swing carrier (`CarrierSwing`) with a full arc. Its staff grows a crescent blade
## for the wind-up (`staff_form` "scythe", `StaffScythe`) and spins a whole turn round the hand,
## striking every body round it once; the swing's engine is tested in tests/core/test_spells_swing.gd.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")


func _card() -> CarrierCard:
	return load("res://content/spells/carriers/scythe/scythe.tres") as CarrierCard


func _swing() -> CarrierCard:
	return load("res://content/spells/carriers/katana/katana.tres") as CarrierCard


func test_the_card_is_a_valid_carrier() -> void:
	var card: CarrierCard = _card()
	check(card != null, "scythe.tres loads as a CarrierCard")
	if card == null:
		return
	check_equal(card.id, &"scythe", "its id is its folder")
	check_equal(card.carrier, &"swing", "it is a swing, all the way round")
	check_equal(card.staff_form, &"scythe", "its staff grows a scythe's blade")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])
	var problems: Array[Dictionary] = SpellValidator._check_carrier(card)
	check(problems.is_empty(), "valid: %s" % [problems])
	check_equal(card.mana_cost, 0.0, "it costs no mana")
	check(card.description.length() <= StoryValidator.MAX_DESCRIPTION_CHARS, "its builder line fits")
	check(card.blueprint != null, "it is found as a blueprint, not in the core set")


## Its numbers beside the Swing's: a whole turn instead of a third, so a little shorter and slower to
## pay for hitting all round, its spin about as fast round the hand as a swing's sweep.
func test_its_numbers_against_the_swings() -> void:
	var card: CarrierCard = _card()
	var swing: CarrierCard = _swing()
	check_equal(card.arc, 360.0, "a full turn")
	check(card.ray_length < swing.ray_length and card.ray_length >= 32.0, "a shorter reach than a swing's, still past a tile (%s)" % card.ray_length)
	check(card.wind_up > swing.wind_up, "a longer wind-up: the blade grows")
	check(card.wind_up + card.lifetime + card.wind_down > swing.wind_up + swing.lifetime + swing.wind_down, "a touch slower from press to free")
	# How fast the tip goes round: its whole turn (and both leans) over its sweep.
	var spin: float = (card.arc + 2.0 * SpellLimits.SWING_LEAN) / card.lifetime
	var sweep: float = (swing.arc + 2.0 * SpellLimits.SWING_LEAN) / swing.lifetime
	check(spin > sweep * 0.5 and spin < sweep * 1.5, "spun about as fast as a swing sweeps, a blur, not a slow wheel (%.0f°/s, %.0f°/s)" % [spin, sweep])
	check_equal(card.base_damage, swing.base_damage + 1, "a point more than a swing a hit (the owner, 2026-12-23)")


func test_it_strikes_every_body_round_it_once() -> void:
	var arena := ArenaScript.new(root)
	var round_it: Array[Node2D] = []
	for n in 8:
		round_it.append(arena.add_imp(Vector2.RIGHT.rotated(TAU * n / 8.0) * 26.0))
	var past: Node2D = arena.add_imp(Vector2(-70.0, 0.0))
	arena.install_cards(0, 0, ["scythe"])
	check(arena.spells.cast_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, 0.0) != SpellsScript.REFUSED, "no mana needed")
	arena.run(_card().wind_up - 0.05)
	check_equal(arena.lost(round_it[0]), 0, "nothing while the blade grows")
	arena.run(1.0)
	for n in 8:
		check_equal(arena.lost(round_it[n]), int(_card().base_damage), "the imp %d° round is struck once" % (45 * n))
	check_equal(arena.lost(past), 0, "not one past its reach")
	arena.free_all()


func test_it_knocks_a_body_behind_further_behind() -> void:
	var arena := ArenaScript.new(root)
	arena.pushable = true
	var behind: Node2D = arena.add_imp(Vector2(-20.0, 0.0))
	arena.install_cards(0, 0, ["scythe"])
	arena.cast(0, 0)
	arena.run(1.0)
	check(behind.global_position.x < -24.0, "batted outward from the hand, away from the aim (now %s)" % behind.global_position)
	arena.free_all()


## Its staff turns with the blade (`staff_pose`): wound round the spin's own way to where the sweep
## starts (half a turn and SWING_LEAN back, a whole turn on), struck a whole turn and both leans on at
## the sweep's own ease, so the drawn staff stays on its trail, and followed through to a second whole
## turn, on its aim again with no jump. The blade is there from the wind-up's middle to the
## follow-through and gone at the end.
func test_its_staff_spins_with_its_blade() -> void:
	var card: CarrierCard = _card()
	var lean: float = card.arc * 0.5 + SpellLimits.SWING_LEAN
	var last_wind: Dictionary = {}
	var strike: Dictionary = {}
	var turns: Array[float] = []
	for key: Dictionary in card.staff_pose:
		turns.append(float(key.get("turn", 0.0)))
		if key.get("phase") == "wind":
			last_wind = key
		elif key.get("phase") == "strike":
			strike = key
	check(is_equal_approx(float(last_wind.get("turn", 0.0)), 360.0 - lean), "wound round to where its sweep starts (%s)" % last_wind.get("turn"))
	check(is_equal_approx(float(strike.get("turn", 0.0)), 360.0 + lean), "struck a whole turn and both leans on (%s)" % strike.get("turn"))
	check_equal(String(strike.get("ease", "inout")), "inout", "at the sweep's own ease (`CarrierSwing.swing_ease`)")
	for n in range(1, turns.size()):
		check(turns[n] >= turns[n - 1], "it never turns back: key %d (%s after %s)" % [n, turns[n], turns[n - 1]])
	check(is_equal_approx(fposmod(turns[turns.size() - 1], 360.0), 0.0), "it ends on its aim, a whole number of turns round")
	check(float(last_wind.get("form", 0.0)) == 1.0 and float(strike.get("form", 0.0)) == 1.0, "the blade is whole for the spin")
	check_equal(float(card.staff_pose[card.staff_pose.size() - 1].get("form", 0.0)), 0.0, "and gone back into the staff at the end")


## Its guard is a swing's all the way round (`CarrierSwing._swing_guard` over its whole arc): a
## deflecting scythe turns a shot coming at the caster's back, which a deflecting swing's wedge, facing
## the other way, never meets.
func test_a_deflecting_scythe_turns_a_shot_from_behind() -> void:
	check_equal(_turned_from_behind(["deflect", "scythe"]), 1, "the scythe turns it")
	check_equal(_turned_from_behind(["deflect", "katana"]), 0, "a swing's wedge does not")
	check_equal(_turned_from_behind(["scythe"]), 0, "nor a plain scythe")


## Casts `cards` from seat 0's caster at the origin aiming right, with an enemy shot coming at its back
## from the left; returns 1 when the shot is the seat's now (turned), else 0.
func _turned_from_behind(cards: Array) -> int:
	var arena := ArenaScript.new(root)
	var enemy: int = ActorSeats.enemy(arena.projectiles.actors)
	arena.install_cards(0, 0, cards)
	arena.cast(0, 0)
	var shot: int = arena.projectiles.spawn(enemy, Vector2(-50.0, 0.0), Vector2(60.0, 0.0), 2.0, 3.0, ManagerScript.LAYER_PLAYER)
	arena.run(1.0)
	var turned: int = 1 if arena.projectiles.get_actor_of(shot) == 0 else 0
	arena.free_all()
	return turned


## Its payloads leave outward from the hand through the blade (the owner, 2026-12-17: "Outward from
## the head"), wherever round it the blade is, never back through its caster: before, `on near`
## aimed at the foe from the blade and `on expire` along the aim from behind its caster.
func test_its_payloads_leave_outward_from_the_blade() -> void:
	for trigger: String in ["on_near", "timer", "on_expire", "on_hit"]:
		var arena := ArenaScript.new(root)
		# A foe on the far side of the caster from where the blade passes first, and one round it.
		arena.add_imp(Vector2(-30.0, 0.0))
		arena.add_imp(Vector2(0.0, 30.0))
		arena.install_cards(0, 0, [trigger, "scythe", "bolt"])
		arena.cast(0, 0)
		var seen: Array = arena.run_watching_shots(2.0)
		check(not seen.is_empty(), "%s: its payload fires" % trigger)
		for pair: Array in seen:
			var origin: Vector2 = pair[0]
			var way: Vector2 = pair[1]
			check(way.dot(origin.normalized()) > 0.7, "%s: a shot at %s leaves outward from the hand, not %s" % [trigger, origin, way])
		arena.free_all()


## A wedge's `on expire` payload still leaves along its aim: only a whole turn's goes outward.
func test_a_wedge_s_expire_payload_goes_along_its_aim() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["on_expire", "katana", "bolt"])
	arena.cast(0, 0)
	var seen: Array = arena.run_watching_shots(1.5)
	check(not seen.is_empty(), "its payload fires")
	for pair: Array in seen:
		var way: Vector2 = pair[1]
		check(way.x > 0.99, "along its aim: %s" % way)
	arena.free_all()


## Spread and speed do nothing on a whole turn (it starts on the aim and its pace is its life), so
## Sniper and Faster are wasted on it; Sniper still steadies a plain Swing.
func test_sniper_and_faster_are_wasted_on_a_whole_turn() -> void:
	var arena := ArenaScript.new(root)
	for cards: Array in [["sniper", "scythe"], ["faster", "scythe"], ["faster", "katana"]]:
		var staff: CompiledStaff = arena.install_cards(0, 0, cards)
		check_equal(staff.wasted.size(), 1, "%s: the card is wasted" % [cards])
	var swing: CompiledStaff = arena.install_cards(0, 0, ["sniper", "katana"])
	check(swing.wasted.is_empty(), "Sniper steadies a Swing's wedge")
	check(not arena.spells.card_works(&"sniper", &"scythe"), "the builder says Sniper does nothing on a Scythe")
	check(arena.spells.card_works(&"sniper", &"katana"), "and that it works on a Swing")
	arena.free_all()
