extends "res://tests/support/card_rig.gd"
## The Broadside card (content/spells/modifiers/broadside/; the owner's yes of 2026-12-24, asked for as
## "Rank"): the shots the other cards add fly side by side instead of in a fan, the gaps as wide at any
## distance. Which carriers it works on is played by tests/core/test_card_rules.gd, its combos by
## tests/content/spells/test_combos.gd.

const BROADSIDE: StringName = &"broadside"


## The heights of the live shots, sorted.
func _heights() -> Array[float]:
	var found: Array[float] = []
	for slot in _mgr._high:
		if _mgr.is_alive(slot):
			found.append(_mgr.get_position_of(slot).y)
	found.sort()
	return found


func test_the_card() -> void:
	var card := _check_card(BROADSIDE, 1) as ModifierBase
	check_equal(card.behaviour, ModifierBase.Behaviour.BROADSIDE, "it lines the shots up")
	check(card.description.length() <= StoryValidator.MAX_DESCRIPTION_CHARS, "its description fits the builder")


func test_the_row_keeps_its_width_as_it_flies() -> void:
	var spell: CompiledSpell = _compile_with(&"bolt", [BROADSIDE, &"plus_two", &"plus_three"])
	check_equal(spell.shots, 6, "it adds no shot itself")
	_cast_with(&"bolt", [BROADSIDE, &"plus_two", &"plus_three"], 0, Vector2.ZERO)
	var near: Array[float] = _heights()
	check_equal(near.size(), 6, "six in the air")
	_tick(45)
	var far: Array[float] = _heights()
	check_equal(far.size(), 6, "still")
	for n in 6:
		check(is_equal_approx(near[n], far[n]), "shot %d keeps its way: %s, %s" % [n, near[n], far[n]])
	for n in 5:
		check(is_equal_approx(far[n + 1] - far[n], spell.abreast), "evenly spaced: %s" % (far[n + 1] - far[n]))


func test_one_shot_always_flies_on_the_aim() -> void:
	var rows: Array[Array] = [[BROADSIDE, &"plus_two"], [BROADSIDE, &"plus_three"], [BROADSIDE, &"plus_two", &"plus_three"]]
	for player in rows.size():
		var cards: Array = rows[player]
		_cast_with(&"bolt", cards, player, Vector2.ZERO)
		check(_heights().any(func(y: float) -> bool: return is_zero_approx(y)), "%s: one on the aim" % [cards])
		_mgr.clear()


func test_a_bigger_shot_leaves_the_gaps_as_wide() -> void:
	var plain: CompiledSpell = _compile_with(&"bolt", [BROADSIDE, &"plus_two"])
	var big: CompiledSpell = _compile_with(&"bolt", [BROADSIDE, &"plus_two", &"bigger"])
	check(big.radius > plain.radius, "a bigger bolt")
	check(is_equal_approx(big.abreast - big.radius * 2.0, plain.abreast - plain.radius * 2.0), "the gap between two is as wide")


func test_a_staffs_spread_turns_the_whole_row() -> void:
	var staff: StaffBase = StaffKit.plain_staff(16)
	staff.spread = 20.0
	var turned: bool = false
	for player in 3:
		_spells.install_staff(player, 0, _spells.compile_staff([BROADSIDE, &"plus_two", &"bolt"] as Array[StringName], staff))
		check(_spells.cast_staff(player, 0, Vector2.ZERO, Vector2.RIGHT, 100.0) != SpellsScript.REFUSED, "cast")
		var way: Vector2 = Vector2.ZERO
		var count: int = 0
		for slot in _mgr._high:
			if _mgr.is_alive(slot):
				var own: Vector2 = _mgr.get_velocity_of(slot).normalized()
				check(way == Vector2.ZERO or own.is_equal_approx(way), "every shot flies the same way: %s, %s" % [own, way])
				way = own
				count += 1
		check_equal(count, 3, "three shots")
		turned = turned or absf(way.angle()) > 0.001
		_mgr.clear()
	check(turned, "and the row is turned off the aim")


func test_whole_swarms_fly_side_by_side() -> void:
	var spell: CompiledSpell = _compile_with(&"wisps", [BROADSIDE, &"plus_two"])
	check(spell.abreast > spell.radius * 2.0, "as wide apart as the clouds: %s" % spell.abreast)
	_cast_with(&"wisps", [BROADSIDE, &"plus_two"], 0, Vector2.ZERO)
	var wisps := CarrierWisps.of(_spells)
	var homes: Array[float] = []
	for at in wisps._wp_on.size():
		if wisps._wp_on[at] != 0 and not homes.has(wisps._wp_home[at].y):
			homes.append(wisps._wp_home[at].y)
	homes.sort()
	check_equal(homes.size(), 3, "three swarms, each at a place of its own")
	for n in homes.size():
		check(absf(homes[n] - spell.abreast * (n - 1)) < 0.01, "swarm %d keeps its gap: %s" % [n, homes[n]])


func test_it_does_nothing_on_one_shot() -> void:
	check(_wasted([BROADSIDE, &"bolt"]), "one bolt has nobody beside it, and the builder says so")
	check(not _wasted([BROADSIDE, &"plus_two", &"bolt"]), "with +2 it works")
	check(not _wasted([&"plus_two", BROADSIDE, &"bolt"]), "whatever the order")
	check(_wasted([BROADSIDE, &"wisps"]), "one swarm is one")
	check(not _wasted([BROADSIDE, &"plus_two", &"wisps"]), "three swarms fly side by side")


func test_it_does_nothing_where_nothing_fans_into_the_world() -> void:
	for carrier: StringName in [&"katana", &"whip", &"spray", &"black_hole", &"thunderbolt", &"wall", &"dash", &"pulse"]:
		check(_wasted([BROADSIDE, &"plus_two", carrier]), "wasted on a %s" % carrier)
	check(_wasted([BROADSIDE, &"plus_two", &"orbit", &"bolt"]), "what circles its caster keeps its places on the circle")
	check(_wasted([BROADSIDE, &"plus_two", &"totem", &"bolt"]), "the shots +2 adds are totems there")


func test_beside_a_wall_the_row_moves_over() -> void:
	var gap: float = _compile_with(&"bolt", [BROADSIDE, &"plus_two"]).abreast
	_mgr.grid().add_wall(Rect2(-40.0, -30.0, 80.0, 16.0))
	_cast_with(&"bolt", [BROADSIDE, &"plus_two"], 0, Vector2.ZERO)
	var heights: Array[float] = _heights()
	check_equal(heights.size(), 3, "all three fly")
	for n in heights.size():
		check(is_equal_approx(heights[n], gap * n), "shot %d on the aim or away from the wall: %s" % [n, heights[n]])


func test_between_two_walls_none_is_lost() -> void:
	_mgr.grid().add_wall(Rect2(-40.0, -30.0, 80.0, 16.0))
	_mgr.grid().add_wall(Rect2(-40.0, 14.0, 80.0, 16.0))
	_cast_with(&"bolt", [BROADSIDE, &"plus_two"], 0, Vector2.ZERO)
	check_equal(_heights(), [0.0, 0.0, 0.0] as Array[float], "all three leave along the aim")


func test_beams_lie_side_by_side_as_their_caster_turns() -> void:
	StaffKit.build(_spells, 0, 0, [&"broadside", &"plus_two", &"beam"] as Array[StringName])
	_mgr.set_anchor(0, Vector2.ZERO)
	_spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	check(_spells.cast_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, 100.0) != SpellsScript.REFUSED, "cast")
	var beams: CarrierBeam = CarrierBeam.of(_spells)
	check_equal(beams.beam_count(), 3, "three beams")
	_spells.set_aim(0, Vector2(20.0, 0.0), Vector2.DOWN)
	_tick(2)
	var starts: Array[float] = []
	for at in beams._bm_on.size():
		if beams._bm_on[at] != 0:
			check(beams._bm_dir[at].is_equal_approx(Vector2.DOWN), "each points where its caster aims")
			starts.append(beams._bm_origin[at].x)
	starts.sort()
	var gap: float = _compile_with(&"beam", [BROADSIDE, &"plus_two"]).abreast
	check_equal(starts.size(), 3, "still three")
	for n in 3:
		check(is_equal_approx(starts[n], 20.0 + gap * (n - 1)), "beam %d starts beside the staff: %s" % [n, starts[n]])


func test_beams_beside_a_wall_stay_where_they_started() -> void:
	_mgr.grid().add_wall(Rect2(-40.0, -30.0, 80.0, 16.0))
	StaffKit.build(_spells, 0, 0, [&"broadside", &"plus_two", &"beam"] as Array[StringName])
	_mgr.set_anchor(0, Vector2.ZERO)
	_spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	check(_spells.cast_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, 100.0) != SpellsScript.REFUSED, "cast")
	var beams: CarrierBeam = CarrierBeam.of(_spells)
	var gap: float = _compile_with(&"beam", [BROADSIDE, &"plus_two"]).abreast
	for step in 3:
		var starts: Array[float] = []
		for at in beams._bm_on.size():
			if beams._bm_on[at] != 0:
				starts.append(beams._bm_origin[at].y)
		starts.sort()
		check_equal(starts.size(), 3, "three beams")
		for n in starts.size():
			check(is_equal_approx(starts[n], gap * n), "step %d: beam %d moved over from the wall: %s" % [step, n, starts[n]])
		_spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
		_tick(1)


## True when the first card of `cards` that is Broadside is listed as wasted.
func _wasted(cards: Array) -> bool:
	var row: Array[StringName] = []
	row.assign(cards)
	var staff: StaffBase = StaffBase.new()
	staff.slots = 16
	return _spells.compile_staff(row, staff).wasted.has(row.find(BROADSIDE))
