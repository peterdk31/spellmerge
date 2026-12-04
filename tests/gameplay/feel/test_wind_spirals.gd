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


## `caster`'s staff 1 starts winding up a cast for `seconds`, its tip look that of `look_card`.
func _wind(caster: int, look_card: StringName, seconds: float = 0.35, carrier_card: StringName = &"black_hole") -> void:
	bus.cast_winding.emit(caster, 1, carrier_card, spells.tip, Vector2.RIGHT, seconds, VOID, 0, 0, &"", look_card)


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
	check_equal(WindSpiralsScript.pace_at(4.0, 0.0), WindSpiralsScript.START_PACE, "its starting pace at its start")
	check_equal(WindSpiralsScript.pace_at(1.0, 0.0), 1.0, "never quicker than its part's pace")
	check_equal(WindSpiralsScript.pace_at(4.0, 1.0), 4.0, "its part's pace at its end")
	check(WindSpiralsScript.pace_at(4.0, 0.5) < 2.5 * WindSpiralsScript.START_PACE / 1.5, "eased in: slow to quicken")
	var last: float = 0.0
	for n in 11:
		var pace: float = WindSpiralsScript.pace_at(4.0, n / 10.0)
		check(pace >= last, "never slowing (%s at %s)" % [pace, n / 10.0])
		last = pace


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


## A multicast's wind-up sends the card whose look it shows (`look_card`, `CompiledGroup.wind_look_card`):
## its tip shows that card's, whichever carrier is first.
func test_a_multicast_shows_the_look_it_is_sent() -> void:
	_wind(0, &"black_hole", 0.7, &"bolt")
	check_equal(_spirals().winding(), 1, "a bolt first, a Black Hole beside it: the hole's spiral")


func test_an_enemys_wind_up_spirals_beside_its_telegraph() -> void:
	var foe: int = ActorSeats.enemy(feel.actors)
	bus.cast_winding.emit(foe, 1, &"black_hole", spells.tip, Vector2.RIGHT, 0.35, VOID, 0, 0, &"wind_area", &"black_hole")
	check_equal(_spirals().winding(), 1, "its staff tip spirals")
	check_equal(feel.flashes_of(&"ring_in"), 1, "and its telegraph warns as before")


func test_it_respects_the_effects_row_and_particles_off() -> void:
	var spirals: WindSpiralsScript = own(WindSpiralsScript.new()) as WindSpiralsScript
	root.add_child(spirals)
	spirals.spells = spells
	spells.left = 2.0
	spirals.play(0, 1, spells.tip, 16.0, 4.0, 0, VOID)
	for n in 30:
		spirals.step(n / 60.0, null, 1.0)
	check_equal(spirals.motes_alive(), 0, "particles off: no motes")
	check_equal(spirals.motes_placed, 0, "none drawn")
	check_equal(spirals.playing(), 1, "but its wind-up is followed")
