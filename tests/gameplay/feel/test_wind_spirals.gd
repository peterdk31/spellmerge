extends "res://tests/support/suite.gd"
## A wind-up's look on the staff tip (gameplay/feel/wind_spirals.gd; the owner, 2026-12-04: "The
## wind_up of a black hole should be spiraling(?) motes being sucked into the wand tip"): a carrier
## card's `wind_look` cue plays on its caster's staff tip as a cast of it winds up, for any caster,
## wizards too; the Black Hole's is a `spiral` part, motes drawn in round the tip and gone into it,
## quicker as the wind-up nears its end, as long as the wind-up winds, following the tip.
const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const WindSpiralsScript := preload("res://gameplay/feel/wind_spirals.gd")
const HoleArmsScript := preload("res://gameplay/feel/hole_arms.gd")
const WindLooksScript := preload("res://gameplay/feel/wind_looks.gd")
const HOLE := preload("res://content/spells/carriers/black_hole/black_hole.tres")
const VOID := Color(0.42, 0.3, 0.62)

var bus: EventsScript
var feel: FeelScript
var registry: RegistryScript
var spells: Winding


## The spell runtime's view, as Feel asks it: whether the staff winds, its seconds left, its tip.
class Winding extends Node:
	var winding: bool = true
	var left: float = 0.35
	var tip: Vector2 = Vector2(40, 40)

	func is_winding(_actor: int, _staff: int) -> bool:
		return winding

	func aim_origin_of(_actor: int) -> Vector2:
		return tip

	func aim_of(_actor: int) -> Vector2:
		return Vector2.RIGHT

	func carrier_reach(_tag: int) -> float:
		return 0.0

	func cooldown_left(_actor: int, _staff: int) -> float:
		return left


func before_each() -> void:
	bus = own(EventsScript.new()) as EventsScript
	feel = own(FeelScript.new()) as FeelScript
	feel.events = bus
	feel.actors = own(ActorSeats.table(4)) as ActorSeats.ActorsScript
	feel.drive_engine = false
	feel.preset = FeelPresetScript.new()
	feel.preset.hit_sound = &""
	registry = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	feel.registry = registry
	root.add_child(feel)
	spells = own(Winding.new()) as Winding
	feel.spells = spells


func _spirals() -> WindSpiralsScript:
	return feel.spectacle().wind_spirals


## `caster`'s staff 1 starts winding up a cast of one carrier for `seconds`, its tip look that of
## `look_card` (`&""`: none), all its wind-up the carrier's share.
func _wind(caster: int, look_card: StringName, seconds: float = 0.35, carrier_card: StringName = &"black_hole") -> void:
	_wind_turns(caster, [look_card] as Array[StringName], PackedFloat32Array([seconds]), seconds, carrier_card)


## `caster`'s staff 1 starts winding up a cast of several carriers for `seconds`: their looks `cards`
## and their shares `shares`, in staff order.
func _wind_turns(caster: int, cards: Array[StringName], shares: PackedFloat32Array, seconds: float, carrier_card: StringName = &"black_hole") -> void:
	spells.left = seconds
	bus.cast_winding.emit(caster, 1, carrier_card, spells.tip, Vector2.RIGHT, seconds, VOID, 0, 0, &"", cards, shares)


## Steps Feel `frames` frames of 1/60 s, the wind-up's seconds left counted down unless `held`.
func _run(frames: int, held: bool = false) -> void:
	for n in frames:
		if not held:
			spells.left = maxf(spells.left - 1.0 / 60.0, 0.0)
		feel.step(1.0 / 60.0)


func test_the_black_hole_names_its_wind_up_look() -> void:
	check_equal(HOLE.wind_look, &"black_hole_wind", "black_hole.tres names `black_hole_wind`")
	var cue: CueBase = registry.get_resource(&"cues", &"black_hole_wind") as CueBase
	check(cue != null, "the cue exists")
	check(cue.problems().is_empty(), "and is sound: %s" % [cue.problems()])
	check_equal(StringName(cue.parts[0].get("part", "")), &"spiral", "a spiral into the staff tip")
	check(HOLE.wind_up > 0.0, "and the Black Hole winds up")


func test_a_wizards_wind_up_spirals_into_its_staff_tip() -> void:
	_wind(0, &"black_hole")
	check_equal(_spirals().winding(), 1, "a wizard's wind-up shows on its staff tip (no telegraph is a look too)")
	_run(12)
	check(_spirals().motes_alive() > 0, "motes are drawn in round the tip")
	check(_spirals().motes_placed > 0, "and drawn")
	check_equal(feel.flashes_of(&"ring_in"), 0, "a wizard's wind-up is still no telegraph")


func test_its_motes_fall_in_toward_the_tip() -> void:
	_wind(0, &"black_hole", 2.0)
	spells.left = 2.0
	_run(30)
	var arms: HoleArmsScript = _spirals()._arms[0]
	var nearer: int = 0
	var counted: int = 0
	for m in HoleArmsScript.MOTES:
		var mote: Vector4 = arms.mote(0, m)
		if not is_finite(mote.x):
			continue
		var offset: Vector2 = Vector2(mote.x, mote.y) - spells.tip
		counted += 1
		if Vector2(mote.z, mote.w).dot(-offset) > 0.0:
			nearer += 1
	check(counted > 0, "it has motes")
	check(nearer * 2 > counted, "most of them heading in to the tip (%d of %d)" % [nearer, counted])


func test_it_quickens_as_the_wind_up_nears_its_end() -> void:
	var start: float = WindSpiralsScript.START_PACE
	check_equal(WindSpiralsScript.pace_at(4.0, 0.0, start), start, "its starting pace at its start")
	check_equal(WindSpiralsScript.pace_at(4.0, 1.0, start), 4.0, "its part's pace at its end")
	check(WindSpiralsScript.pace_at(4.0, 0.5, start) < (start + 4.0) * 0.5, "eased in: slow to quicken")
	var last: float = 0.0
	for n in 11:
		var pace: float = WindSpiralsScript.pace_at(4.0, n / 10.0, start)
		check(pace >= last, "never slowing (%s at %s)" % [pace, n / 10.0])
		last = pace
	_wind(0, &"black_hole", 1.0)
	_run(30)
	var half: float = _spirals().pace_of(0, 1)
	_run(25)
	check(_spirals().pace_of(0, 1) > half, "on a wizard, quicker near its end (%s, then %s)" % [half, _spirals().pace_of(0, 1)])


## The owner, 2026-12-04: a frozen wind-up's spiral holds its pace (it neither quickens nor slows).
func test_a_freeze_holds_its_pace() -> void:
	_wind(0, &"black_hole", 1.0)
	_run(30)
	var held: float = _spirals().pace_of(0, 1)
	_run(60, true)
	check(is_equal_approx(_spirals().pace_of(0, 1), held), "held a second, its pace is as it was (%s, %s)" % [held, _spirals().pace_of(0, 1)])
	_run(10)
	check(_spirals().pace_of(0, 1) > held, "and quickens again as it winds on")


func test_it_lasts_the_wind_up_held_by_a_freeze() -> void:
	_wind(0, &"black_hole")
	_run(60, true)
	check_equal(_spirals().winding(), 1, "a held wind-up, a second on past its 0.35 s, still spirals in")
	spells.left = 0.02
	_run(1, true)
	check_equal(_spirals().winding(), 1, "as long as it winds")
	spells.winding = false
	_run(1)
	check_equal(_spirals().winding(), 0, "and throws no more the frame it is over")


func test_it_follows_the_tip_as_the_staff_turns() -> void:
	_wind(0, &"black_hole", 2.0)
	spells.left = 2.0
	_run(5)
	check_equal(_spirals().tip_of(0, 1), Vector2(40, 40), "on the tip where it began")
	spells.tip = Vector2(46, 32)
	_run(1)
	check_equal(_spirals().tip_of(0, 1), Vector2(46, 32), "on the tip where it is now")


func test_a_cancel_ends_it_cleanly() -> void:
	_wind(0, &"black_hole", 2.0)
	spells.left = 2.0
	_run(20)
	var had: int = _spirals().motes_alive()
	check(had > 0, "motes spiral in")
	spells.winding = false
	_run(1)
	check_equal(_spirals().winding(), 0, "cancelled, it throws no more")
	check(_spirals().motes_alive() > 0, "its motes are not gone in one frame")
	_run(90)
	check_equal(_spirals().playing(), 0, "they fall in and it is over")
	check_equal(_spirals().motes_alive(), 0, "nothing left")


func test_a_new_wind_up_of_the_same_staff_ends_the_last() -> void:
	_wind(0, &"black_hole", 2.0)
	_run(3)
	_wind(0, &"black_hole", 2.0)
	check_equal(_spirals().winding(), 1, "one spiral winds for the staff")


func test_a_card_with_no_wind_look_shows_nothing_new() -> void:
	check_equal((registry.get_resource(&"spells", &"bolt") as CarrierCard).wind_look, &"", "a bolt names none")
	_wind(0, &"bolt", 0.35, &"bolt")
	_wind(1, &"", 0.35, &"bolt")
	check_equal(_spirals().playing(), 0, "no look of its own, no spiral")


## A multicast's looks play in turn (the owner, 2026-12-04: "each card's in turn"): a carrier with no
## look is quiet for its share, then the Black Hole's spiral for its own.
func test_a_multicasts_lookless_share_is_quiet_then_the_hole_spirals() -> void:
	_wind_turns(0, [&"", &"black_hole"] as Array[StringName], PackedFloat32Array([0.25, 0.35]), 0.6, &"hammer")
	check_equal(_spirals().winding(), 0, "a Hammer's share first: quiet")
	_run(12)
	check_equal(_spirals().winding(), 0, "still quiet a fifth of a second in")
	_run(4)
	check_equal(_spirals().winding(), 1, "the hole's share: its spiral")
	_run(20)
	check_equal(_spirals().winding(), 1, "to the wind-up's end")


## Two looks in turn hand over seamlessly: two Black Holes' shares are one spiral going on, its motes
## kept and its pace going on from where it was.
func test_two_holes_in_turn_hand_over_seamlessly() -> void:
	_wind_turns(0, [&"black_hole", &"black_hole"] as Array[StringName], PackedFloat32Array([0.35, 0.35]), 0.7)
	_run(20)
	var before: int = _spirals().motes_alive()
	var pace: float = _spirals().pace_of(0, 1)
	check(before > 0, "the first spiral has motes")
	_run(2)
	check_equal(_spirals().playing(), 1, "one spiral, taken over")
	check_equal(_spirals().winding(), 1, "still winding into the second share")
	check(_spirals().motes_alive() >= before - 4, "its motes kept (%d, %d)" % [before, _spirals().motes_alive()])
	check(absf(_spirals().pace_of(0, 1) - pace) < 1.0, "its pace goes on from where it was (%s, %s)" % [pace, _spirals().pace_of(0, 1)])


## The windows' layout (`wind_looks.gd`): each look for its own share in staff order, the staff's own
## share to the first that has one, nothing for a carrier with none.
func test_each_look_has_its_own_share_in_turn() -> void:
	var looks := WindLooksScript.new()
	var played: Array = []
	looks.play = func(_caster: int, _staff: int, cue: StringName, span: Vector3, _tint: Color, _look: int, _tag: int, follows: bool) -> void: played.append([cue, span, follows])
	var cue_of: Callable = func(card: StringName) -> StringName: return {&"bolt": &"bolt_look", &"black_hole": &"spiral_look"}.get(card, &"")
	looks.spells = spells
	spells.left = 1.0
	# A staff's own 0.2 s, a Bolt (0.1 s, a look), a Hammer (0.3 s, none), a Black Hole (0.4 s).
	looks.begin(0, 1, 1.0, [&"bolt", &"hammer", &"black_hole"] as Array[StringName], PackedFloat32Array([0.1, 0.3, 0.4]), cue_of, VOID, 0, 0)
	var windows: Array = looks.windows_of(0, 1)
	check_equal(windows.size(), 2, "two looks: the slam has none")
	check_equal(windows[0][0], &"bolt_look", "the bolt's first")
	check(windows[0][1].is_equal_approx(Vector3(0.0, 0.3, 1.0)), "for its share and the staff's: %s" % [windows[0][1]])
	check_equal(windows[1][0], &"spiral_look", "then the hole's")
	check(windows[1][1].is_equal_approx(Vector3(0.6, 1.0, 0.0)), "after the slam's quiet share, to the end: %s" % [windows[1][1]])
	check_equal(played.size(), 1, "the first plays at once")
	spells.left = 0.45
	looks.step()
	check_equal(played.size(), 1, "the slam's share: nothing new")
	spells.left = 0.4
	looks.step()
	check_equal(played.size(), 2, "the hole's at its start")
	check(played[1][1].is_equal_approx(Vector3(0.6, 1.0, 1.0)), "handed its window: %s" % [played[1][1]])
	check(not played[0][2] and played[1][2], "the first is a new look, the next follows on")
	spells.winding = false
	looks.step()
	check(looks.windows_of(0, 1).is_empty(), "over with its wind-up")
	looks.begin(0, 1, 0.5, [&"hammer"] as Array[StringName], PackedFloat32Array([0.5]), cue_of, VOID, 0, 0)
	check(looks.windows_of(0, 1).is_empty(), "no look: nothing laid out")


func test_an_enemys_wind_up_spirals_beside_its_telegraph() -> void:
	var foe: int = ActorSeats.enemy(feel.actors)
	bus.cast_winding.emit(foe, 1, &"black_hole", spells.tip, Vector2.RIGHT, 0.35, VOID, 0, 0, &"wind_area", [&"black_hole"] as Array[StringName], PackedFloat32Array([0.35]))
	check_equal(_spirals().winding(), 1, "its staff tip spirals")
	check_equal(feel.flashes_of(&"ring_in"), 1, "and its telegraph warns as before")


func test_it_respects_the_effects_row_and_particles_off() -> void:
	var spirals: WindSpiralsScript = own(WindSpiralsScript.new()) as WindSpiralsScript
	root.add_child(spirals)
	spirals.spells = spells
	spells.left = 2.0
	spirals.play(0, 1, spells.tip, 16.0, 4.0, 0, VOID, Vector3(0.0, 2.0, 2.0), false)
	for n in 30:
		spirals.step(n / 60.0, null, 1.0)
	check_equal(spirals.motes_alive(), 0, "particles off: no motes")
	check_equal(spirals.motes_placed, 0, "none drawn")
	check_equal(spirals.playing(), 1, "but its wind-up is followed")


## A new wind-up whose first look comes after a quiet share (a Hammer, then a Black Hole) is a new
## spiral, never taken over from the last cast's still on that staff (the review of 2026-12-04).
func test_a_new_wind_ups_late_first_look_is_a_new_spiral() -> void:
	_wind(0, &"black_hole", 2.0)
	_run(100)
	check(_spirals().pace_of(0, 1) > 2.5, "the last cast's spiral is quick by now (%s)" % _spirals().pace_of(0, 1))
	_wind_turns(0, [&"", &"black_hole"] as Array[StringName], PackedFloat32Array([0.1, 0.5]), 0.6, &"hammer")
	_run(8)
	check_equal(_spirals().winding(), 1, "one spiral winds, the new one")
	check(_spirals().pace_of(0, 1) < WindSpiralsScript.START_PACE + 0.5, "from its own start, not the last one's pace (%s)" % _spirals().pace_of(0, 1))
