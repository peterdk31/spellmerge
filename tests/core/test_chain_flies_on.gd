extends "res://tests/support/suite.gd"
## Chain flies the thing that hit on to the next foe itself (the owner, 2026-12-18: "Chain should
## always chain the current projectile"): a shot turns to it, a chakram's ring flies on and comes back
## to its caster after its last jump, a saw disc rolls at it, a wisp flies to it, a lob is thrown on
## to it, and no zap line jumps between them. On a carrier with nothing that flies (a swing) it does
## nothing (`ModifierBase.RULES`; tests/core/test_behaviour_table.gd lists where it is wasted).
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")

## A staff's cooldown long enough that it casts once in a test.
const SLOW: float = 5.0


## Casts `cards` along +x at `imps` (positions from the caster at (0, 0)) and runs `seconds`; returns
## the arena, with what was hit in `_hits` (each target once a hit) and the zap lines shown (cues of
## the ray's card, `Spells.RAY_CARD`) counted in `_rays`.
func _play(cards: Array, imps: Array, seconds: float, cooldown: float = SLOW) -> ArenaScript:
	var arena := ArenaScript.new(root)
	_hits = []
	_rays = 0
	arena.bus.projectile_hit.connect(func(_caster: int, target: Node, _at: Vector2, _tag: int, _shot: int) -> void: _hits.append(target))
	arena.bus.carrier_shown.connect(func(_actor: int, card: StringName, _at: Vector2, _dir: Vector2, _length: float, _tint: Color, _look: int) -> void:
		if card == arena.spells.RAY_CARD:
			_rays += 1)
	_imps = []
	for at: Vector2 in imps:
		_imps.append(arena.add_imp(at))
	arena.install_cards(0, 0, cards, cooldown)
	check(arena.cast(0, 0), "%s is cast" % [cards])
	arena.run(seconds)
	return arena


var _hits: Array = []
var _rays: int = 0
var _imps: Array[Node2D] = []


func _hit(n: int) -> bool:
	return _hits.has(_imps[n])


func test_a_chained_bolt_flies_on_from_imp_to_imp_with_no_zap_line() -> void:
	var arena: ArenaScript = _play(["chain", "bolt"], [Vector2(80.0, 0.0), Vector2(80.0, 60.0), Vector2(80.0, 120.0)], 1.5)
	check(_hit(0) and _hit(1) and _hit(2), "the bolt hits all three, one after the other: %d hits" % _hits.size())
	check_equal(_rays, 0, "and no ray jumps between them")
	arena.free_all()


func test_a_chain_that_finds_no_next_imp_leaves_the_bolt_as_it_was() -> void:
	# No imp in a jump's reach: the bolt is spent on the first, as a bolt with no chain is.
	var arena: ArenaScript = _play(["chain", "bolt"], [Vector2(80.0, 0.0), Vector2(200.0, 0.0)], 1.5)
	check(_hit(0), "the first is hit")
	check(not _hit(1), "the bolt was spent there: the one past it is not hit")
	check_equal(arena.projectiles.get_count(), 0, "and it is gone")
	arena.free_all()


func test_a_chained_zap_bolt_jumps_no_zap_line_either() -> void:
	# A zap off a chained bolt is a hit, but no line jumps on from it: only the bolt flies on.
	var arena: ArenaScript = _play(["chain", "zap", "bolt"], [Vector2(80.0, 0.0), Vector2(80.0, 60.0), Vector2(80.0, 120.0)], 1.5)
	check(_hit(0) and _hit(1) and _hit(2), "the bolt still reaches all three")
	check_equal(_rays, 0, "and no ray jumps between them")
	arena.free_all()


func test_a_chained_bolt_spent_with_no_next_imp_still_fires_its_on_hit() -> void:
	# Ended where it hit (its jumps' pierce given back), as a spent bolt is: its `on hit` payload still
	# fires from there, and its spell's shots are all counted out.
	var arena: ArenaScript = _play(["on_hit", "chain", "bolt", "nova", "bolt"], [Vector2(80.0, 0.0)], 0.1)
	var ended: Array = [0]
	arena.projectiles.shot_ended.connect(func(_tag: int) -> void: ended[0] += 1)
	arena.run(1.5)
	check(_hits.size() >= 1, "the bolt hit the imp")
	check(ended[0] >= 9, "the bolt and its nova's eight bolts all ended (%d)" % ended[0])
	check_equal(arena.projectiles.get_count(), 0, "nothing is left flying")
	arena.free_all()


func test_a_piercing_chained_bolt_with_no_next_imp_keeps_its_jumps() -> void:
	# Pierce of its own: it passes the first with no jump to make, and chains from the next it hits.
	var arena: ArenaScript = _play(["chain", "pierce", "bolt"], [Vector2(40.0, 0.0), Vector2(170.0, 0.0), Vector2(170.0, 70.0)], 1.5)
	check(_hit(0) and _hit(1), "it pierced the first and hit the second")
	check(_hit(2), "and its jumps were kept for there: it flew on to the third")
	arena.free_all()


func test_a_chained_chakram_flies_on_then_comes_back_to_its_caster() -> void:
	# The first imp on its way out; the second beside it, past its reach's line.
	var arena: ArenaScript = _play(["chain", "chakram"], [Vector2(40.0, 0.0), Vector2(60.0, 70.0)], 0.0)
	var rings: CarrierChakram = CarrierChakram.of(arena.spells)
	var chased: bool = false
	var back_after: bool = false
	for step in 240:
		arena.run(ArenaScript.STEP)
		for at in 4:
			if rings.throw_on(at) and rings.throw_chase(at).is_finite():
				chased = true
			if chased and rings.throw_on(at) and rings.throw_back(at):
				back_after = true
		if chased and rings.throw_count() == 0:
			break
	check(chased, "the ring flew on to the next imp itself")
	check(_hit(0) and _hit(1), "and hit both")
	check(back_after, "then came back")
	check_equal(rings.throw_count(), 0, "and was caught")
	check_equal(_rays, 0, "no ray jumped")
	arena.free_all()


func test_a_chakram_in_flight_never_holds_up_the_next_throw() -> void:
	# Each ring is its own (the owner, 2026-12-18): its staff is ready again as soon as it would be
	# with no chain, while the chained ring still flies on.
	var ready: Array[int] = []
	for cards: Array in [["chakram"], ["chain", "chakram"]]:
		var arena: ArenaScript = _play(cards, [Vector2(40.0, 0.0), Vector2(60.0, 90.0), Vector2(130.0, 150.0)], 0.0, 0.0)
		var steps: int = 0
		while arena.spells.cooldown_left(0, 0) > 0.0 and steps < 300:
			arena.run(ArenaScript.STEP)
			steps += 1
		ready.append(steps)
		arena.free_all()
	check(ready[0] > 0, "the staff waits a while after a throw (%d steps)" % ready[0])
	check_equal(ready[1], ready[0], "the staff is ready in as many steps with a chain as without")


func test_a_chained_lob_is_thrown_on_to_the_next_imp() -> void:
	var arena: ArenaScript = _play(["chain", "lob"], [Vector2(112.0, 0.0), Vector2(112.0, 80.0)], 2.0)
	check(_hit(0), "the lob bursts on the first")
	check(_hit(1), "and is thrown on to the second")
	check_equal(_rays, 0, "no ray jumped")
	arena.free_all()


func test_a_plain_lob_bursts_once() -> void:
	var arena: ArenaScript = _play(["lob"], [Vector2(112.0, 0.0), Vector2(112.0, 80.0)], 2.0)
	check(_hit(0) and not _hit(1), "with no chain, only where it lands")
	arena.free_all()


func test_a_chained_saw_rolls_on_to_the_next_imp() -> void:
	var arena: ArenaScript = _play(["chain", "saw"], [Vector2(60.0, 0.0), Vector2(60.0, 70.0)], 2.0)
	check(_hit(0) and _hit(1), "the disc grinds the first and rolls on into the second")
	check_equal(_rays, 0, "no ray jumped")
	arena.free_all()


func test_a_chained_wisp_flies_on_to_the_next_imp() -> void:
	var arena: ArenaScript = _play(["chain", "wisps"], [Vector2(80.0, 0.0), Vector2(168.0, 0.0)], 2.6)
	check(_hit(0) and _hit(1), "a wisp that stung the first flies on to the one out of its cloud's reach")
	check_equal(_rays, 0, "no ray jumped")
	arena.free_all()


func test_a_swing_has_nothing_that_flies_so_nothing_chains() -> void:
	var arena: ArenaScript = _play(["chain", "katana"], [Vector2(24.0, 0.0), Vector2(24.0, 70.0)], 1.0)
	check(_hit(0), "the swing hits what it sweeps")
	check(not _hit(1), "and nothing jumps on from it")
	check_equal(_rays, 0, "no ray at all")
	arena.free_all()
