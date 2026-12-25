extends "res://tests/support/suite.gd"
## The telegraph of a beam that goes round its caster (gameplay/feel/lanes.gd; Orbit): a lane for each
## copy, where that copy starts, eight at most, turning the way it will; and `StaffBase.orbit_turns_back`,
## every second cast of a staff the other way round.

const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const LanesScript := preload("res://gameplay/feel/lanes.gd")
const AT := Vector2(60.0, -40.0)
const WIND: float = 0.4
## What a beam turns in the step it starts in (120 degrees a second), and a little.
const A_STEP: float = TAU / 3.0 / 60.0 + 0.001

var _arena: ArenaScript


func before_each() -> void:
	_arena = ArenaScript.new(root)
	_arena.place_caster(0, AT)


func after_each() -> void:
	_arena.free_all()


## `cards` on staff A of caster 0, which winds up for WIND.
func _install(cards: Array[StringName], back: bool = false) -> void:
	var staff: StaffBase = ArenaScript.plain_staff(cards.size())
	staff.wind_up = WIND
	staff.orbit_turns_back = back
	_arena.spells.install_staff(0, 0, _arena.spells.compile_staff(cards, staff))


func _aim(way: Vector2) -> void:
	_arena.spells.set_aim(0, AT + way * 14.0, way, AT)


## Winds up the next cast toward `way`, its lanes played on `lanes`; its tag.
func _wind(lanes: LanesScript, way: Vector2) -> int:
	_aim(way)
	check(_arena.cast(0, 0, way), "it winds up")
	var tag: int = _arena.spells.current_tag(0, 0)
	lanes.play(0, tag, WIND, Color.WHITE, 1.0, Vector3.INF, -1.0, TelegraphLanes.Kind.BOSS)
	lanes.step(1.0 / 60.0)
	return tag


## Runs until the cast has left, and gives its beams' ways and turns as they start.
func _beams() -> Array[Vector2]:
	var beams: CarrierBeam = CarrierBeam.of(_arena.spells)
	for step in 60:
		_arena.run(1.0 / 60.0)
		if beams.beam_count() > 0:
			break
	var out: Array[Vector2] = []
	for at in beams.beam_slots():
		if beams.beam_on(at):
			out.append(Vector2(_way_of(beams, at), signf(beams._bm_sweep[at])))
	return out


## Which way live beam `at` points.
func _way_of(beams: CarrierBeam, at: int) -> float:
	return DMath.angle(beams.beam_point(at, 1) - beams.beam_origin(at))


## Every one of `some` points and turns as one of `others` does.
func _all_among(some: Array[Vector2], others: Array[Vector2]) -> bool:
	return some.all(func(a: Vector2) -> bool:
		return others.any(func(b: Vector2) -> bool: return absf(angle_difference(a.x, b.x)) < A_STEP and a.y == b.y))


func _lanes() -> LanesScript:
	var lanes: LanesScript = own(LanesScript.new()) as LanesScript
	root.add_child(lanes)
	lanes.spells = _arena.spells
	return lanes


func test_each_copy_has_a_lane_where_it_starts() -> void:
	var lanes: LanesScript = _lanes()
	# Its cards, and its beams.
	for made: Array in [[[&"orbit", &"beam"], 1], [[&"mirror", &"orbit", &"beam"], 2], [[&"nova", &"orbit", &"beam"], 8], [[&"orbit", &"plus_two", &"beam"], 3], [[&"mirror", &"orbit", &"plus_two", &"beam"], 6], [[&"nova", &"mirror", &"orbit", &"beam"], 16], [[&"nova", &"orbit", &"plus_two", &"beam"], 24], [[&"nova", &"orbit", &"plus_three", &"beam"], 32]]:
		_arena.spells.clear()
		lanes.clear()
		var cards: Array[StringName] = []
		cards.assign(made[0])
		_install(cards)
		# A nova stands turned a little further at each cast: its lanes know.
		for cast in 3:
			_wind(lanes, Vector2.RIGHT)
			# The aim follows the caster until the cast leaves, and the lanes the aim.
			_aim(Vector2.DOWN)
			lanes.step(1.0 / 60.0)
			var shown: Array[Vector2] = lanes.round_lanes_of(0)
			check_equal(shown.size(), mini(int(made[1]), Orbit.LANES_MOST), "%s: a lane for each, at most eight" % [cards])
			var beams: Array[Vector2] = _beams()
			check_equal(beams.size(), made[1], "%s: its beams" % [cards])
			check(_all_among(shown, beams), "%s, cast %d: each lane is a beam's (%s, %s)" % [cards, cast, shown, beams])
			if int(made[1]) <= Orbit.LANES_MOST:
				check(_all_among(beams, shown), "%s, cast %d: and each beam has one" % [cards, cast])
			for n in shown.size():
				for before in n:
					check(absf(angle_difference(shown[n].x, shown[before].x)) > 0.01, "%s: no two alike" % [cards])
			lanes.step(1.0 / 60.0)
			check(lanes.round_lanes_of(0).is_empty(), "the cast has left: they end")
			_arena.spells.view.link()
			CarrierBeam.of(_arena.spells).clear()
			_arena.run(1.0)


func test_a_lane_starts_at_the_staffs_tip_as_its_beam_does() -> void:
	var lanes: LanesScript = _lanes()
	_install([&"mirror", &"orbit", &"beam"] as Array[StringName])
	_wind(lanes, Vector2.UP)
	var tip: Vector2 = AT + Vector2.UP * 14.0
	for lane in 2:
		check(lanes._sprites[lane].global_position.is_equal_approx(tip), "at the tip (%s)" % (lanes._sprites[lane].global_position - AT))
	check(is_equal_approx(lanes.reach_of(0), 240.0), "as long as the beam")
	lanes.break_apart(0, 0)
	check(lanes.round_lanes_of(0).is_empty() and lanes.is_breaking(0), "broken, both break apart")
	check_equal(_beams().size(), 2, "the cast leaves")
	var beams: CarrierBeam = CarrierBeam.of(_arena.spells)
	for at in beams.beam_slots():
		check(not beams.beam_on(at) or beams.beam_origin(at).is_equal_approx(tip), "its beam starts there too")


func test_what_does_not_circle_its_body_shows_no_more_lanes_than_before() -> void:
	var lanes: LanesScript = _lanes()
	for cards: Array in [[&"mirror", &"beam"], [&"nova", &"beam"], [&"nova", &"orbit", &"bolt"], [&"penta", &"orbit", &"beam"], [&"skyfall", &"orbit", &"beam"], [&"totem", &"orbit", &"beam"]]:
		_arena.spells.clear()
		lanes.clear()
		var row: Array[StringName] = []
		row.assign(cards)
		_install(row)
		_wind(lanes, Vector2.RIGHT)
		check(lanes.round_lanes_of(0).is_empty() and lanes.count <= 1, "%s: one at most (%d)" % [cards, lanes.count])


func test_every_second_cast_turns_the_other_way_only_when_its_staff_says_so() -> void:
	var lanes: LanesScript = _lanes()
	check(not StaffBase.new().orbit_turns_back, "off by default")
	for back: bool in [false, true]:
		_arena.spells.clear()
		lanes.clear()
		_install([&"orbit", &"beam"] as Array[StringName], back)
		for cast in 4:
			_wind(lanes, Vector2.RIGHT)
			var way: float = -1.0 if back and cast % 2 == 1 else 1.0
			check_equal(lanes.round_lanes_of(0)[0].y, way, "cast %d: its lane's arrow" % cast)
			var from: float = _beams()[0].x
			_arena.run(0.2)
			var beams: CarrierBeam = CarrierBeam.of(_arena.spells)
			var turned: float = angle_difference(from, _way_of(beams, beams._bm_on.find(1)))
			check(absf(turned - way * TAU / 3.0 * 0.2) < 0.05, "cast %d: and its beam (%.2f rad)" % [cast, turned])
			beams.clear()
			_arena.run(1.0)


## On a detached view, as the game draws while a tick runs: the lanes are the last hand-over's.
func test_the_lanes_are_the_hand_overs_on_a_detached_view() -> void:
	_install([&"mirror", &"orbit", &"beam"] as Array[StringName], true)
	_aim(Vector2.RIGHT)
	_arena.cast(0, 0)
	_arena.run(WIND + 1.5)
	var spells: SpellRuntime = _arena.spells
	var view: SpellsView = spells.view
	var tag: int = spells.current_tag(0, 0)
	spells.detach_view()
	_aim(Vector2.DOWN)
	check(_arena.cast(0, 0, Vector2.DOWN), "the second cast winds up")
	spells.hand_views()
	check_equal([view.carrier_lanes(tag), view.carrier_lane_way(tag)], [2, -1.0], "two lanes, turning back")
	_arena.run(WIND + 0.1)
	check(not spells.is_winding(0, 0), "it leaves")
	check_equal(view.carrier_lane_way(tag), -1.0, "the view keeps it until the next")
	spells.hand_views()
	check_equal(view.carrier_lane_way(tag), 1.0, "and then the cast after it turns on")


func test_a_circling_shot_turns_back_too() -> void:
	_install([&"orbit", &"bolt"] as Array[StringName], true)
	for cast in 2:
		_aim(Vector2.RIGHT)
		_arena.cast(0, 0)
		_arena.run(WIND + 0.1)
		var turned: float = 0.0
		for slot in _arena.projectiles.get_cap():
			if _arena.projectiles.is_alive(slot):
				turned = DMath.angle(_arena.projectiles.get_position_of(slot) - AT)
		check(turned < 0.0 if cast == 1 else turned > 0.0, "cast %d (%.2f rad)" % [cast, turned])
		_arena.projectiles.clear()
		_arena.run(0.5)
