extends "res://tests/support/suite.gd"
## A swing or a slam no staff holds (the owner, 2026-11-30): cast by a point or a shot (a Penta copy
## on its ring, a payload), it winds up on its own for its animation's wind-up before it strikes,
## and tells the looks of a stand-in that plays that animation where it is held
## (`Spells.read_stand_ins`, a `StandInView`). A staff's own swing or slam is as it was.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const STEP: float = 1.0 / 60.0

var _arena: ArenaScript = null
var _view: StandInView = StandInView.new()


func after_each() -> void:
	if _arena != null:
		_arena.free_all()
		_arena = null


## The stand-ins the runtime tells of now.
func _stand_ins() -> StandInView:
	_arena.spells.read_stand_ins(_view)
	return _view


## Steps until `count` slams are out (2 s at most); true when they are.
func _until_slams(count: int) -> bool:
	for _n in 120:
		if CarrierHammer.of(_arena.spells).slam_count() == count:
			return true
		_arena.run(STEP)
	return false


## The first live slam's row.
func _first_slam() -> int:
	var slams: CarrierHammer = CarrierHammer.of(_arena.spells)
	for at in slams.slam_slots():
		if slams.slam_on(at):
			return at
	return -1


func test_a_staffs_own_slam_has_no_stand_in() -> void:
	_arena = ArenaScript.new(root)
	_arena.install_cards(0, 0, ["hammer"])
	check(_arena.cast(0, 0), "cast")
	var seen: int = 0
	var slammed: bool = false
	for _n in 60:
		_arena.run(STEP)
		slammed = slammed or CarrierHammer.of(_arena.spells).slam_count() > 0
		seen += _stand_ins().count
	check(slammed, "the staff slams")
	check_equal(seen, 0, "and its own body plays it: no stand-in")


func test_a_staffs_own_slam_strikes_as_it_leaves() -> void:
	_arena = ArenaScript.new(root)
	_arena.install_cards(0, 0, ["hammer"])
	check(_arena.cast(0, 0), "cast")
	check(_until_slams(1), "the slam leaves")
	check(CarrierHammer.of(_arena.spells).slam_impact(_first_slam()).is_finite(), "struck at once: its cast wound it up")


func test_each_copy_of_a_penta_slam_has_a_stand_in_on_the_ring() -> void:
	_arena = ArenaScript.new(root)
	_arena.install_cards(0, 0, ["penta", "hammer"])
	check(_arena.cast(0, 0), "cast")
	check(_until_slams(5), "five slams leave")
	var view: StandInView = _stand_ins()
	check_equal(view.count, 5, "a stand-in each")
	var ids: Dictionary = {}
	for n in view.count:
		ids[view.id[n]] = true
		check_equal(view.actor[n], 0, "of the caster's body")
		check(view.hand[n].length() > 8.0, "its hand out on the ring (%s)" % view.hand[n])
		check(view.land[n].is_finite() and view.land[n].dot(-view.hand[n]) > 0.0, "striking in toward the caster")
	check_equal(ids.size(), 5, "each its own")


func test_a_slam_no_staff_holds_winds_up_before_it_strikes() -> void:
	_arena = ArenaScript.new(root)
	_arena.install_cards(0, 0, ["penta", "hammer"])
	check(_arena.cast(0, 0), "cast")
	check(_until_slams(5), "five slams leave")
	var slams: CarrierHammer = CarrierHammer.of(_arena.spells)
	var at: int = _first_slam()
	var wind: float = slams._sl_wind[at]
	check(wind > 0.0, "it winds up on its own")
	check(not slams.slam_impact(at).is_finite(), "so it has not struck as it leaves")
	var waited: float = 0.0
	while waited < 2.0 and slams.slam_on(at) and not slams.slam_impact(at).is_finite():
		_arena.run(STEP)
		waited += STEP
	check(slams.slam_impact(at).is_finite(), "then it strikes")
	check(absf(waited - wind) <= STEP * 1.5, "after its wind-up (%f of %f)" % [waited, wind])


func test_a_stand_in_raises_its_hammer_from_rest_and_lands_it() -> void:
	_arena = ArenaScript.new(root)
	_arena.install_cards(0, 0, ["penta", "hammer"])
	check(_arena.cast(0, 0), "cast")
	check(_until_slams(5), "five slams leave")
	var first: float = _stand_ins().look[StandInView.FORM]
	var most: float = first
	var landed: float = 0.0
	var steps: int = 0
	while _stand_ins().count > 0 and steps < 120:
		most = maxf(most, _view.look[StandInView.FORM])
		landed = maxf(landed, _view.look[StandInView.LAND])
		_arena.run(STEP)
		steps += 1
	check(first < 0.5, "it starts with a staff at rest, not a hammer (%f)" % first)
	check(most > 0.9, "its staff turns into a hammer (%f)" % most)
	check(landed > 0.9, "that lands on the point it strikes (%f)" % landed)
	check(steps >= 3, "over frames, never in one jump (%d)" % steps)


## The owner, 2026-11-30 ("One wait, shown"): a payload already waited its wind-up where its trigger
## fired; the slam's own wind-up, played by its stand-in, takes that wait's place and adds none.
func test_a_payload_slam_waits_its_wind_up_once_with_its_stand_in() -> void:
	_arena = ArenaScript.new(root)
	var imp: Node2D = _arena.add_imp(Vector2(150, 0), 100000)
	_arena.install_cards(0, 0, ["on_hit", "bolt", "hammer"])
	check(_arena.cast(0, 0), "cast")
	var before: int = _arena.lost(imp)
	for _n in 120:
		if _arena.lost(imp) != before:
			break
		_arena.run(STEP)
	check(_arena.lost(imp) != before, "the bolt hits")
	_arena.run(STEP * 2.0)
	var slams: CarrierHammer = CarrierHammer.of(_arena.spells)
	check_equal(slams.slam_count(), 1, "the slam is out at once")
	check_equal(_stand_ins().count, 1, "with its stand-in, through the whole wait")
	var at: int = _first_slam()
	var wind: float = slams._sl_wind[at]
	var waited: float = STEP * 2.0
	while waited < 2.0 and slams.slam_on(at) and not slams.slam_impact(at).is_finite():
		_arena.run(STEP)
		waited += STEP
	check(wind > 0.0 and absf(waited - wind) <= STEP * 3.0, "it strikes one wind-up after the hit, not two (%f of %f)" % [waited, wind])


func test_a_payload_swing_stands_in_where_its_bolt_hit() -> void:
	_arena = ArenaScript.new(root)
	var imp: Node2D = _arena.add_imp(Vector2(150, 0), 100000)
	# A payload spares the body whose hit fired it while it starts on it: the swing strikes the next.
	var behind: Node2D = _arena.add_imp(Vector2(166, 0))
	# (A foe's katana, the arc: a wizard's is a storm of cuts.)
	_arena.install_cards(0, 0, ["on_hit", "bolt", "katana"], 0.0, true)
	check(_arena.cast(0, 0), "cast")
	var swings: CarrierSwing = CarrierSwing.of(_arena.spells)
	for _n in 120:
		if swings.swing_count() > 0:
			break
		_arena.run(STEP)
	check_equal(swings.swing_count(), 1, "the hit swings")
	var winds: bool = false
	for at in swings.swing_slots():
		winds = winds or (swings.swing_on(at) and swings.swing_wind(at) > 0.0)
	check(winds, "winding up on its own")
	var view: StandInView = _stand_ins()
	check_equal(view.count, 1, "with a stand-in")
	check(view.hand[0].distance_to(imp.global_position) < 40.0, "where the bolt hit (%s)" % view.hand[0])
	_arena.run(STEP)
	check_equal(_arena.lost(behind), 0, "leaning back first: no strike yet")
	_arena.run(1.0)
	check(_arena.lost(behind) > 0, "then it sweeps and strikes")
	check_equal(_stand_ins().count, 0, "and its stand-in is over with it")


## The owner, 2026-12-17 ("timer, decoy, spear": the decoy did not animate; now a totem's): a thrust
## a totem casts is held by the totem's body, which is not its actor's own and has no staff, so it
## winds up on its own and a stand-in plays it for that body (`StandInView.holder`), as a point's.
func test_a_totems_thrust_winds_up_and_is_played_by_a_stand_in_for_the_totem() -> void:
	_arena = ArenaScript.new(root)
	_arena.add_entities()
	_arena.install_cards(0, 0, ["totem", "javelin"])
	check(_arena.cast(0, 0), "cast")
	var thrusts: CarrierJavelin = CarrierJavelin.of(_arena.spells)
	var at: int = -1
	for _n in 240:
		_arena.run(STEP)
		for row in thrusts._jv_on.size():
			if thrusts.thrust_on(row):
				at = row
		if at >= 0:
			break
	check(at >= 0, "the totem thrusts")
	if at < 0:
		return
	var totem: Actor = _arena.entities.body_of_kind(&"totem", 0)
	check(totem != null, "a totem stands")
	check(thrusts._jv_wind[at] > 0.0, "the thrust winds up on its own (%f)" % thrusts._jv_wind[at])
	check(not thrusts._jv_point[at].is_finite(), "so it has not lunged as it leaves")
	var view: StandInView = _stand_ins()
	check(view.count >= 1, "a stand-in plays it")
	for n in view.count:
		check_equal(view.actor[n], 0, "a copy of the caster's body")
		if totem != null:
			check_equal(view.holder[n], totem.id, "standing in for the totem that holds it")


func test_a_payload_thrust_a_shot_holds_stands_in_for_no_body() -> void:
	_arena = ArenaScript.new(root)
	_arena.install_cards(0, 0, ["timer", "bolt", "javelin"])
	check(_arena.cast(0, 0), "cast")
	var seen: int = 0
	for _n in 120:
		_arena.run(STEP)
		var view: StandInView = _stand_ins()
		for n in view.count:
			seen += 1
			check_equal(view.holder[n], -1, "a shot or a point is no body it stands in for")
	check(seen > 0, "its thrust is stood in for")
