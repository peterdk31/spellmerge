extends "res://tests/support/suite.gd"
## The flurry (`CarrierFlurry`, core/spells/carriers/flurry.gd): a cast is a burst of straight cuts over a patch
## in front of whoever casts it, one blow in all to each body, and held it never pauses. Played with the
## Katana's storm (content/spells/carriers/katana/), its card.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const STEP: float = 1.0 / 60.0

var _arena: ArenaScript = null
var _flurry: CarrierFlurry = null


func before_each() -> void:
	_arena = ArenaScript.new(root)
	_flurry = CarrierFlurry.of(_arena.spells)


func after_each() -> void:
	_arena.free_all()
	_arena = null


## Holds player 1's staff for `seconds`: each cut as it is made, [its time, its ends].
func _held(seconds: float, walk: Vector2 = Vector2.ZERO) -> Array:
	var cuts: Array = []
	var seen: Dictionary = {}
	var view: SwingView = SwingView.new()
	view.hold_own()
	for step in roundi(seconds / STEP):
		_arena.spells.set_aim(0, _arena._casters[0], Vector2.RIGHT, _arena._casters[0])
		_arena.cast(0, 0)
		_arena.run(STEP)
		_arena.move_caster(0, _arena._casters[0] + walk * STEP)
		_flurry.read_view(view)
		for row in view.rows:
			if not seen.has(view.born[row]):
				seen[view.born[row]] = true
				cuts.append([step * STEP, view.origin[row], view.origin[row] + view.dir[row] * view.far[row] * view.spell[row].ray_length])
	return cuts


## At each of the paces a staff has, the button held: no gap between two cuts is longer than another, bar a step or two
## of rounding, so no seam shows where a burst ends.
func test_held_it_never_pauses() -> void:
	for cooldown: float in [0.05, 0.15, 0.35]:
		_arena.install_cards(0, 0, ["katana"], cooldown)
		var cuts: Array = _held(3.0)
		check(cuts.size() >= 20, "it cuts on (%d in 3 s)" % cuts.size())
		var least: float = INF
		var most: float = 0.0
		for n in range(1, cuts.size()):
			var gap: float = cuts[n][0] - cuts[n - 1][0]
			least = minf(least, gap)
			most = maxf(most, gap)
		check(most <= least + 2.0 * STEP + 0.001 and most < 0.2, "a steady beat at a cooldown of %s: %.3f to %.3f s apart" % [cooldown, least, most])
		after_each()
		before_each()


func test_let_go_it_stops_within_half_a_second() -> void:
	_arena.install_cards(0, 0, ["katana"], 0.15)
	_held(1.0)
	var went: float = 0.0
	while _flurry.burst_count() > 0 and went < 2.0:
		_arena.run(STEP)
		went += STEP
	check(went <= 0.5, "over in %.2f s" % went)


## Slow ("lasts three times as long"): the storm goes on three times as long after the button is let go.
func test_a_longer_life_is_a_longer_burst() -> void:
	var spans: Array[float] = []
	for cards: Array in [["katana"], ["slow", "katana"]]:
		_arena.install_cards(0, 0, cards, 0.15)
		_arena.cast(0, 0)
		_arena.run(0.12)
		spans.append(_flurry.burst_span(0))
		after_each()
		before_each()
	check(is_equal_approx(spans[1], spans[0] * 3.0), "three times as long: %s" % [spans])


func test_each_cut_is_a_straight_line_at_a_new_angle_in_its_patch() -> void:
	var spell: CompiledSpell = _arena.install_cards(0, 0, ["katana"], 0.15).nodes[0]
	var middle: Vector2 = Vector2.RIGHT * CarrierFlurry.patch_ahead(spell)
	var last: float = INF
	var cuts: Array = _held(3.0)
	for cut: Array in cuts:
		var way: Vector2 = cut[2] - cut[1]
		check(way.length() > spell.ray_length * 0.9 and way.length() <= spell.ray_length * 1.2, "as long as its patch is wide (%.0f)" % way.length())
		for end: Vector2 in [cut[1], cut[2]]:
			check((end - middle).length() <= CarrierFlurry.patch_radius(spell) + 0.5, "inside its patch")
		var angle: float = fposmod(way.angle(), PI)
		if last != INF:
			var turn: float = absf(angle - last)
			check(minf(turn, PI - turn) > deg_to_rad(30.0), "never along the one before")
		last = angle


## The same storm on every machine and every run: no die and no clock in it.
func test_two_runs_cut_the_same() -> void:
	_arena.install_cards(0, 0, ["katana"], 0.15)
	var first: Array = _held(2.0)
	after_each()
	before_each()
	_arena.install_cards(0, 0, ["katana"], 0.15)
	check_equal(_held(2.0), first, "cut for cut")


func test_it_goes_with_its_walking_caster_and_its_aim() -> void:
	_arena.install_cards(0, 0, ["katana"], 0.15)
	var cuts: Array = _held(1.0, Vector2(100.0, 0.0))
	var moved: float = (cuts[-1][1].x + cuts[-1][2].x - cuts[0][1].x - cuts[0][2].x) * 0.5
	# (A second's walk, less a wind-up and how far off the middle a cut may lie.)
	check(moved > 65.0, "the cuts are where the walker is now (%.0f px on)" % moved)


## Everything a card adds comes with the burst's first hit on a body: `on hit` casts once, a status is given once,
## and the later cuts are its damage alone.
func test_a_burst_is_one_blow_to_each_body() -> void:
	var near: Node2D = _arena.add_imp(Vector2(36.0, 0.0))
	var other: Node2D = _arena.add_imp(Vector2(44.0, 6.0))
	var hits: Dictionary = {near: 0, other: 0}
	var given: Dictionary = {near: 0, other: 0}
	_arena.bus.hit_landed.connect(func(_c: int, target: Node, _amount: float, _at: Vector2, kind: StringName, _s: int, _card: StringName) -> void:
		if kind == &"cut":
			hits[target] += 1)
	_arena.bus.status_applied.connect(func(_caster: int, target: Node, _id: StringName) -> void:
		if given.has(target):
			given[target] += 1)
	_arena.install_cards(0, 0, ["fire", "on_hit", "katana", "bolt"], 0.15)
	_arena.cast(0, 0)
	var bolts: Array = _arena.run_watching_shots(0.8)
	check(hits[near] >= 3 and hits[other] >= 3, "several cuts land on each (%s)" % [hits.values()])
	check_equal(given.values(), [1, 1], "each set on fire once")
	check_equal(bolts.size(), 2, "one bolt from each body")


func test_every_whole_and_bare_hit_is_told_apart_by_the_compiler() -> void:
	var spell: CompiledSpell = _arena.install_cards(0, 0, ["fire", "katana"]).nodes[0]
	check(spell.bare_hit != null and spell.bare_hit.bare and not spell.hit.bare, "a burst's later hits are bare")
	check_equal(spell.bare_hit.damage, spell.hit.damage, "with the same damage")
	check(spell.bare_hit.knockback == 0.0 and spell.hit.knockback > 0.0, "and no push: a push fills the stagger meter too")
	var bolt: CompiledSpell = _arena.install_cards(0, 0, ["bolt"]).nodes[0]
	check(bolt.bare_hit == null, "what lands once has none")


## A hit copied or scaled (an echo's, a zap's, a black hole's collapse) keeps its push: only a bare one has none.
func test_only_a_bare_hit_loses_its_push() -> void:
	var hit := HitProfile.new()
	hit.damage = 2.0
	hit.knockback = 140.0
	hit.knock_reach = 30.0
	check(hit.copy().knockback == 140.0 and hit.copy().knock_reach == 30.0, "a copy is the same hit")
	check_equal(hit.scaled(0.5, 0.5).knockback, 70.0, "a scaled one pushes its share")
	check_equal(hit.bared().knockback, 0.0, "a bare one does not push")


## Its block is a parry, as the arc's (Shield on a Katana: Combat's stop and Feel's cue).
func test_its_block_is_a_parry_as_a_swings_is() -> void:
	for id: StringName in Carriers.ids():
		check_equal(Carriers.of(id).parries(), id == &"swing" or id == &"flurry", "%s" % id)


## Its caster is never stopped by what its cuts strike or set off.
func test_its_caster_walks_on_through_what_its_cuts_set_off() -> void:
	_arena.add_imp(Vector2(40.0, 0.0), 100000)
	_arena.install_cards(0, 0, ["blast", "katana"], 0.15)
	var hit: HitProfile = _arena.spells.compile_staff([&"katana"] as Array[StringName], ArenaScript.plain_staff(1)).nodes[0].hit
	check(hit.runs_through and hit.bared().runs_through, "every cut's hit runs through")
	var held: float = 0.0
	for _n in 60:
		_arena.cast(0, 0)
		_arena.run(ArenaScript.STEP)
		held = maxf(held, _arena.projectiles.actors.held_left(0))
	check_equal(held, 0.0, "its caster was never held")


## A foe with the card keeps the arc: the storm never starts.
func test_a_foes_katana_is_no_storm() -> void:
	_arena.install_cards(0, 0, ["katana"], 0.0, true)
	_arena.cast(0, 0)
	_arena.run(0.14)
	check_equal(_flurry.burst_count(), 0, "no burst")
	check(_arena.spells.view.swings().rows > 0 or CarrierSwing.of(_arena.spells).swing_on(0), "a swing")


func test_plus_two_cuts_three_patches_and_nova_eight() -> void:
	for pair: Array in [["plus_two", 3], ["nova", 8]]:
		_arena.install_cards(0, 0, [pair[0], "katana"])
		_arena.cast(0, 0)
		_arena.run(0.2)
		check_equal(_flurry.burst_count(), pair[1], "%s: patches" % pair[0])
		after_each()
		before_each()


func test_a_wall_stops_its_cuts() -> void:
	_arena.add_wall(Rect2(30.0, -100.0, 16.0, 200.0))
	var behind: Node2D = _arena.add_imp(Vector2(60.0, 0.0))
	_arena.install_cards(0, 0, ["katana"], 0.15)
	_held(1.0)
	check_equal(_arena.lost(behind), 0, "none behind the wall is cut")


## A point on the face of a wall to the right or below is in the wall: every cut clipped there was nothing at all.
func test_a_wall_close_by_leaves_its_cuts_on_every_side() -> void:
	for side: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		var size: Vector2 = Vector2(64.0, 320.0) if side.y == 0.0 else Vector2(320.0, 64.0)
		_arena.add_wall(Rect2(side * 48.0 - size * 0.5, size))
		var beside: Array[Node2D] = [_arena.add_imp(side * 8.0 + side.orthogonal() * 16.0, 1000), _arena.add_imp(side * 8.0 - side.orthogonal() * 16.0, 1000)]
		_arena.install_cards(0, 0, ["katana"], 0.15)
		var longest: Dictionary = {}
		for _n in 60:
			_arena.spells.set_aim(0, Vector2.ZERO, side, Vector2.ZERO)
			_arena.cast(0, 0)
			_arena.run(ArenaScript.STEP)
			for at in _flurry.burst_slots():
				if _flurry.burst_on(at) and _flurry.cut_of(at) >= 0:
					var cut: int = _flurry.cut_of(at)
					longest[cut] = maxf(longest.get(cut, 0.0), _flurry.cut_from(at).distance_to(_flurry.cut_to(at)))
		check_equal(longest.size(), CarrierFlurry.CUTS, "wall %s: every cut is made" % side)
		for cut: int in longest:
			check(longest[cut] > 20.0, "wall %s: cut %d is a line (%.1f)" % [side, cut, longest[cut]])
		for imp in beside:
			check(_arena.lost(imp) > 0, "wall %s: a foe before it is struck" % side)
		after_each()
		before_each()


## A wizard close under a wall has its hand in the wall (it is held above the feet).
func test_a_hand_in_a_wall_still_cuts_the_foe_beside_it() -> void:
	_arena.add_wall(Rect2(-160.0, -48.0, 320.0, 48.0))
	var beside: Node2D = _arena.add_imp(Vector2(30.0, 8.0), 1000)
	var behind: Node2D = _arena.add_imp(Vector2(30.0, -60.0), 1000)
	var hand: Vector2 = Vector2(0.0, -6.0)
	var way: Vector2 = Vector2(1.0, 0.45).normalized()
	_arena.place_caster(0, hand)
	_arena.install_cards(0, 0, ["katana"], 0.15)
	for _n in 60:
		_arena.spells.set_aim(0, Vector2(6.0, 1.0), way, hand)
		_arena.cast(0, 0)
		_arena.run(ArenaScript.STEP)
	check(_arena.lost(beside) > 0, "the foe beside is struck")
	check_equal(_arena.lost(behind), 0, "and none past the wall")
