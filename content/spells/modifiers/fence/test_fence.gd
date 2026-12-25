extends "res://tests/support/suite.gd"
## The Electric Fence card (content/spells/modifiers/fence/): lightning joins each shot with it to its
## two nearest others within 96 px, whoever cast them, and zaps whatever crosses it, the caster too, at
## half the shot's damage with its infusions, once a beat (core/spells/spell_fences.gd). The arcs
## of an enemy's cast never shut anybody in (core/spells/fence_gaps.gd).
##
## Good builds are the card's combos (posts that stay, spread about). A stream of plain bolts gains next
## to nothing, as its arcs lie along the bolts' own way: that is fine as it is, and not said on the card.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const LooksScript := preload("res://gameplay/feel/fence_looks.gd")
const RUNES: Array = ["fence", "rune"]


## An arena with a rune of `cards` cast by each seat from each of `places` (a rune stands 28 px ahead).
func _posts(places: Array[Vector2], cards: Array = RUNES) -> ArenaScript:
	var arena := ArenaScript.new(root)
	for seat in places.size():
		arena.place_caster(seat, places[seat])
		arena.install_cards(seat, 0, cards)
		check(arena.cast(seat, 0), "seat %d casts" % seat)
	return arena


func _arcs(arena: ArenaScript) -> int:
	return arena.spells._fences.arc_count()


func test_the_card_is_a_valid_modifier() -> void:
	var card: ModifierBase = load("res://content/spells/modifiers/fence/fence.tres") as ModifierBase
	check(card != null and card.id == &"fence" and card.display_name == "Electric Fence", "fence.tres is the card")
	check_equal(card.behaviour, ModifierBase.Behaviour.FENCE, "the fence behaviour")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])


func test_it_works_on_what_stays_in_the_world_only() -> void:
	var arena := ArenaScript.new(root)
	for carrier: String in ["bolt", "atom", "swap", "rune", "pool", "wall", "rocket"]:
		check(not arena.install_cards(0, 0, ["fence", carrier]).wasted.has(0), "it counts on %s" % carrier)
	for carrier: String in ["beam", "pulse", "katana", "dash", "lob", "portal", "field"]:
		check(arena.install_cards(0, 0, ["fence", carrier]).wasted.has(0), "it does nothing on %s" % carrier)
	arena.free_all()


func test_two_wizards_shots_join_and_zap_what_stands_between() -> void:
	var arena := _posts([Vector2(-28.0, 0.0), Vector2(52.0, 0.0)] as Array[Vector2])
	var between: Node2D = arena.add_imp(Vector2(40.0, 0.0))
	var beside: Node2D = arena.add_imp(Vector2(40.0, 40.0))
	arena.run(1.5)
	check_equal(_arcs(arena), 1, "one arc, shared")
	check(arena.lost(between) > 0, "what stands in it is zapped")
	check_equal(arena.lost(beside), 0, "what stands beside it is not")
	arena.free_all()


## A wall is a post too: its own stones do not stand in the way of its arcs, another wall does.
func test_two_walls_hold_lightning_between_them() -> void:
	var arena := _posts([Vector2(-28.0, 0.0), Vector2(52.0, 0.0)] as Array[Vector2], ["fence", "wall"])
	var between: Node2D = arena.add_imp(Vector2(40.0, 0.0), 500.0)
	arena.run(1.0)
	check_equal(_arcs(arena), 1, "one arc across the gap")
	check(arena.lost(between) > 0, "what stands in the gap is zapped")
	check(not arena.projectiles.line_clear(Vector2(-20.0, 0.0), Vector2(100.0, 0.0)), "the walls still stand in the grid")
	arena.install_cards(2, 0, ["wall"])
	arena.place_caster(2, Vector2(12.0, 0.0))
	check(arena.cast(2, 0), "a plain wall goes up between them")
	arena.run(0.2)
	check_equal(_arcs(arena), 0, "and breaks the arc")
	arena.free_all()


## The net that Linger holds: it is the arcs, not the bolts, that hurt who stands in it.
func test_bolts_that_linger_hold_a_net() -> void:
	var cards: Array = ["fence", "linger", "plus_two", "plus_two", "bolt"]
	var lost: Array[int] = []
	for row: Array in [cards, cards.slice(1)]:
		var arena := ArenaScript.new(root)
		var body: Node2D = arena.add_imp(Vector2(198.0, 13.0), 1000.0)
		arena.install_cards(0, 0, row)
		check(arena.cast(0, 0), "it casts")
		arena.run(3.0)
		lost.append(arena.lost(body))
		arena.free_all()
	check(lost[0] >= lost[1] + 12, "far more with the card than without (%s)" % [lost])


## Runes laid on one spot are nothing to each other, and leave each other's arcs alone.
func test_posts_laid_on_each_other_still_join_the_others() -> void:
	var here := Vector2(-28.0, 0.0)
	var there := Vector2(32.0, 0.0)
	var arena := _posts([here, here, here, there] as Array[Vector2])
	arena.run(0.5)
	check(_arcs(arena) >= 3, "each of the three is joined to the one 60 px off (%d arcs)" % _arcs(arena))
	arena.free_all()


## An arc that forms on a caster spares them, whichever end is theirs, until they have left it.
func test_an_arc_that_forms_on_its_caster_waits_until_they_leave() -> void:
	for seat in 2:
		var arena := ArenaScript.new(root)
		arena.place_caster(0, Vector2(-28.0, 0.0))
		arena.place_caster(1, Vector2(52.0, 0.0))
		for n in 2:
			arena.install_cards(n, 0, RUNES)
			arena.cast(n, 0)
		arena.move_caster(seat, Vector2(40.0, 0.0))
		var body: Node2D = arena.add_guard(seat, Vector2(40.0, 0.0))
		arena.run(1.0)
		check_equal(_arcs(arena), 1, "seat %d stands in the arc" % seat)
		check_equal(arena.lost(body), 0, "seat %d is spared where it formed" % seat)
		arena.move_caster(seat, Vector2(40.0, 60.0))
		arena.run(0.2)
		arena.move_caster(seat, Vector2(40.0, 0.0))
		arena.run(0.5)
		check(arena.lost(body) > 0, "seat %d walks back into it and is zapped" % seat)
		arena.free_all()


## With Broadside the arcs go along as a moving front: what stands in the gaps of the row is struck too.
func test_a_broadside_is_a_moving_fence() -> void:
	var lost: Array[float] = []
	for cards: Array in [["fence", "broadside", "broadside", "plus_two", "plus_two", "bolt"], ["broadside", "broadside", "plus_two", "plus_two", "bolt"]]:
		var arena := ArenaScript.new(root)
		var gap: Node2D = arena.add_imp(Vector2(150.0, 18.0), 5000.0)
		arena.install_cards(0, 0, cards)
		arena.cast(0, 0)
		arena.run(2.0)
		lost.append(arena.lost(gap))
		arena.free_all()
	check(lost[0] > 0.0 and lost[1] == 0.0, "a body in a gap: %.1f with the fence, %.1f without" % [lost[0], lost[1]])


## What a cast deals for its mana to a body that stands in it all along: about what three Pools side by
## side do, and never more than a Beam.
func test_it_is_worth_its_mana_as_a_pool_and_a_beam_are() -> void:
	var pools: float = _worth(["plus_two", "plus_two", "pool"], Vector2(56.0, 0.0))
	var beam: float = _worth(["beam"], Vector2(60.0, 0.0))
	for build: Array in [
		[["fence", "linger", "plus_two", "plus_two", "bolt"], Vector2(198.0, 13.0)],
		[["fence", "nova", "rune"], Vector2(22.0, 10.0)],
		[["fence", "hold", "nova", "orbit", "rune"], Vector2(36.0, 0.0)]]:
		var worth: float = _worth(build[0], build[1])
		check(worth >= pools * 0.7 and worth <= beam, "%s: %.2f damage a mana (three pools %.2f, a beam %.2f)" % [build[0], worth, pools, beam])


## The damage a mana of one cast of `cards` to a body at `at`, four seconds on.
func _worth(cards: Array, at: Vector2) -> float:
	var arena := ArenaScript.new(root)
	var body: Node2D = arena.add_imp(at, 5000.0)
	var mana: float = arena.install_cards(0, 0, cards).casts[0].mana
	arena.cast(0, 0)
	arena.run(4.0)
	var worth: float = arena.lost(body) / mana
	arena.free_all()
	return worth


func test_out_of_reach_or_alone_there_is_no_arc() -> void:
	var arena := _posts([Vector2(-28.0, 0.0), Vector2(72.0, 0.0)] as Array[Vector2])
	arena.run(0.5)
	check_equal(_arcs(arena), 0, "100 px apart")
	arena.free_all()
	arena = _posts([Vector2.ZERO] as Array[Vector2])
	arena.run(0.5)
	check_equal(_arcs(arena), 0, "one rune alone")
	arena.free_all()


func test_a_wall_between_stops_it() -> void:
	var arena := ArenaScript.new(root)
	arena.add_wall(Rect2(36.0, -40.0, 8.0, 80.0))
	for seat in 2:
		arena.place_caster(seat, Vector2(-28.0 + 80.0 * seat, 0.0))
		arena.install_cards(seat, 0, RUNES)
		arena.cast(seat, 0)
	arena.run(0.5)
	check_equal(_arcs(arena), 0, "no arc through a wall")
	arena.free_all()


## Hits come at a beat (SpellLimits.FENCE_BEAT), not at every tick.
func test_a_body_in_it_is_hit_at_a_beat() -> void:
	var arena := _posts([Vector2(-28.0, 0.0), Vector2(52.0, 0.0)] as Array[Vector2])
	arena.add_imp(Vector2(40.0, 0.0))
	var hits: Array[int] = [0]
	arena.bus.hit_landed.connect(func(_c: int, _t: Node, _a: float, _p: Vector2, kind: StringName, _s: int, _card: StringName) -> void:
		if kind == &"ray":
			hits[0] += 1)
	arena.run(1.5)
	check(hits[0] >= 4 and hits[0] <= 5, "about one each 0.3 s after it grew (%d in 1.5 s)" % hits[0])
	arena.free_all()


func test_the_ends_take_turns() -> void:
	var arena := ArenaScript.new(root)
	for seat in 2:
		arena.place_caster(seat, Vector2(-28.0 + 80.0 * seat, 0.0))
		arena.install_cards(seat, 0, ["fence", ["fire", "frost"][seat], "rune"])
		arena.cast(seat, 0)
	arena.add_imp(Vector2(40.0, 0.0))
	arena.run(1.0)
	check(not arena.reactions.is_empty(), "a fire post and a frost post react on what stands between")
	arena.free_all()


## A cast by an enemy is a ring with a way out; the same ring of a wizard's is whole.
func test_an_enemys_ring_has_a_way_out() -> void:
	var gaps := FenceGaps.new()
	var arena := ArenaScript.new(root)
	for count: int in [3, 6, 8]:
		var at := PackedVector2Array()
		var foe := PackedByteArray()
		var keys := PackedInt64Array()
		for n in count:
			at.append(Vector2(200.0, 200.0) + Vector2.from_angle(TAU * n / count) * 80.0)
			foe.append(1)
			keys.append(mini(n, (n + 1) % count) * SpellFences.KEY + maxi(n, (n + 1) % count))
		keys.sort()
		var whole: PackedInt64Array = keys.duplicate()
		keys.resize(gaps.sift(keys, keys.size(), SpellFences.KEY, at, foe, arena.projectiles))
		check(keys.size() < count, "a ring of %d is left open (%d arcs)" % [count, keys.size()])
		foe.fill(0)
		whole.resize(gaps.sift(whole, whole.size(), SpellFences.KEY, at, foe, arena.projectiles))
		check_equal(whole.size(), count, "a wizard's ring of %d is whole" % count)
	arena.free_all()


## Whatever an enemy's posts do, a wizard (a circle of 12 px) at any open spot can walk to any other
## without crossing an arc: walked cell by cell.
func test_no_enemy_fence_shuts_anybody_in() -> void:
	var gaps := FenceGaps.new()
	var arena := ArenaScript.new(root)
	arena.add_wall(Rect2(150.0, 0.0, 12.0, 160.0))
	arena.run(0.05)
	var rng := RandomNumberGenerator.new()
	for round_n in 25:
		rng.seed = round_n
		var at := PackedVector2Array()
		for n in 40:
			var spot := Vector2(rng.randf_range(20.0, 380.0), rng.randf_range(20.0, 380.0))
			if _nearest(spot, at) >= FenceGaps.WAY:
				at.append(spot)
		var foe := PackedByteArray()
		foe.resize(at.size())
		foe.fill(1)
		var keys := PackedInt64Array()
		for i in at.size():
			for j in range(i + 1, at.size()):
				if at[i].distance_to(at[j]) <= 96.0 and arena.projectiles.line_clear(at[i], at[j]):
					keys.append(i * SpellFences.KEY + j)
		var most: int = keys.size()
		keys.resize(gaps.sift(keys, keys.size(), SpellFences.KEY, at, foe, arena.projectiles))
		check(keys.size() > 0 and keys.size() < most, "round %d: some arcs are made (%d of %d)" % [round_n, keys.size(), most])
		check_equal(_pieces(arena, keys, at), 1, "round %d: the ground is one piece" % round_n)
	arena.free_all()


## The same where wizards' arcs stand too, which pass a wall and each other as they like: an enemy's
## add no piece of ground to those the wizards' own make.
func test_no_enemy_fence_closes_what_a_wizards_left_open() -> void:
	var gaps := FenceGaps.new()
	var arena := ArenaScript.new(root)
	arena.add_wall(Rect2(150.0, 60.0, 40.0, 40.0))
	arena.add_wall(Rect2(240.0, 220.0, 40.0, 40.0))
	arena.run(0.05)
	var rng := RandomNumberGenerator.new()
	var mixed: int = 0
	for round_n in 12:
		rng.seed = round_n
		var at := PackedVector2Array()
		var foe := PackedByteArray()
		for n in 50:
			var spot := Vector2(rng.randf_range(20.0, 380.0), rng.randf_range(20.0, 380.0))
			if n < 12 or _nearest(spot, at) >= FenceGaps.WAY:
				at.append(spot)
				foe.append(0 if n < 12 else 1)
		var keys := PackedInt64Array()
		var own := PackedInt64Array()
		for i in at.size():
			for j in range(i + 1, at.size()):
				if at[i].distance_to(at[j]) <= 96.0 and arena.projectiles.line_clear(at[i], at[j]):
					keys.append(i * SpellFences.KEY + j)
					if foe[i] == 0 and foe[j] == 0:
						own.append(i * SpellFences.KEY + j)
		keys.resize(gaps.sift(keys, keys.size(), SpellFences.KEY, at, foe, arena.projectiles))
		mixed += keys.size() - own.size()
		check(_pieces(arena, keys, at) <= _pieces(arena, own, at), "round %d: an enemy's arcs shut nothing in" % round_n)
	check(mixed > 12, "enemies' arcs are made there too (%d)" % mixed)
	arena.free_all()


func _nearest(spot: Vector2, at: PackedVector2Array) -> float:
	var near: float = INF
	for post in at:
		near = minf(near, spot.distance_to(post))
	return near


## How many pieces the ground of 400 x 400 px falls into for a circle of 12 px, `keys`' arcs in it.
func _pieces(arena: ArenaScript, keys: PackedInt64Array, at: PackedVector2Array) -> int:
	const SIZE: int = 200
	const CELL: float = 2.0
	const BODY: float = 12.0
	var free := PackedByteArray()
	free.resize(SIZE * SIZE)
	for y in SIZE:
		for x in SIZE:
			var spot := Vector2(x + 0.5, y + 0.5) * CELL
			var open: bool = not arena.projectiles.circle_blocked(spot, BODY, true)
			for key: int in keys:
				@warning_ignore("integer_division")
				if open and Geometry2D.get_closest_point_to_segment(spot, at[key / SpellFences.KEY], at[key % SpellFences.KEY]).distance_to(spot) < BODY:
					open = false
			free[y * SIZE + x] = 1 if open else 0
	var pieces: int = 0
	for start in free.size():
		if free[start] == 0:
			continue
		pieces += 1
		var walk := PackedInt32Array([start])
		free[start] = 0
		while not walk.is_empty():
			var cell: int = walk[walk.size() - 1]
			walk.remove_at(walk.size() - 1)
			@warning_ignore("integer_division")
			var y: int = cell / SIZE
			var x: int = cell % SIZE
			# Across corners too (the tip of a V is one cell wide): nothing in the way is thinner than BODY x 2.
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
				var to := Vector2i(x, y) + step
				if to.x >= 0 and to.y >= 0 and to.x < SIZE and to.y < SIZE and free[to.y * SIZE + to.x] == 1:
					free[to.y * SIZE + to.x] = 0
					walk.append(to.y * SIZE + to.x)
	return pieces


## It grows, follows its shots, and draws back once they are gone.
func test_its_look_grows_and_draws_back() -> void:
	var looks := LooksScript.new()
	root.add_child(looks)
	var view := FenceView.new()
	view.hold(1)
	view.arcs = 1
	view.a_seq[0] = 1
	view.b_seq[0] = 2
	view.b_was[0] = Vector2(80.0, 0.0)
	view.b_at[0] = Vector2(80.0, 0.0)
	var ramp_of: Callable = func(_actor: int) -> int: return 0
	view.age[0] = SpellLimits.FENCE_GROW * 0.5
	looks.step(view, ramp_of, 0.0, 0.016, 1.0)
	var half: float = looks._rows[0] - 2.0 * LooksScript.MARGIN
	view.age[0] = 1.0
	looks.step(view, ramp_of, 0.1, 0.016, 1.0)
	var whole: float = looks._rows[0] - 2.0 * LooksScript.MARGIN
	check(half > 0.0 and half < whole and is_equal_approx(whole, 80.0), "it grows from post to post (%s, %s)" % [half, whole])
	view.arcs = 0
	looks.step(view, ramp_of, 0.2, LooksScript.GOING * 0.5, 1.0)
	check(looks.shown() == 1 and looks._rows[0] - 2.0 * LooksScript.MARGIN < whole, "then draws back")
	looks.step(view, ramp_of, 0.3, LooksScript.GOING, 1.0)
	check_equal(looks.shown(), 0, "until nothing is left")
	view.hold(40)
	view.arcs = 40
	for n in 40:
		view.a_seq[n] = n + 1
		view.b_seq[n] = n + 2
	looks.step(view, ramp_of, 0.4, 0.016, 1.0)
	check(looks.calm() > 0.0 and looks.calm() < 0.1, "many at once start to calm")
	looks.step(view, ramp_of, 0.9, LooksScript.CALM_SECONDS, 1.0)
	check_equal(looks.calm(), 1.0, "and are calm")
	check_equal((looks.material as ShaderMaterial).get_shader_parameter(&"calm"), 1.0, "as the shader is told")
	looks.free()
