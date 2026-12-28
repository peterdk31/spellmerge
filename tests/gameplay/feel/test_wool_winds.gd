extends "res://tests/support/suite.gd"
## Wool gathering at a staff's head as it is about to turn somebody (gameplay/feel/wool_winds.gd, a cue's `wool` part):
## clump on clump, packed as it leaves, as long as the wind-up winds, and gone smoothly.
const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const WoolWindsScript := preload("res://gameplay/feel/wool_winds.gd")


## The spell runtime's view, as Feel asks it.
class Winding extends Node:
	var winding: bool = true
	var left: float = 1.0

	func is_winding(_actor: int, _staff: int) -> bool:
		return winding

	func aim_origin_of(_actor: int) -> Vector2:
		return Vector2(40.0, 40.0)

	func aim_of(_actor: int) -> Vector2:
		return Vector2.RIGHT

	func carrier_reach(_tag: int) -> float:
		return 0.0

	func cooldown_left(_actor: int, _staff: int) -> float:
		return left


func test_its_clumps_come_one_after_another_and_are_packed() -> void:
	var last: int = WoolWindsScript.CLUMPS.size() - 1
	check_equal(WoolWindsScript.swell_of(0, 0.0), 0.0, "none as it begins")
	check(WoolWindsScript.swell_of(0, 0.2) > 0.9 and WoolWindsScript.swell_of(last, 0.2) == 0.0, "the first before the last")
	check_equal(WoolWindsScript.swell_of(last, WoolWindsScript.PACKS_FROM), 1.0, "all there before it is packed")
	check_equal(WoolWindsScript.pack_of(WoolWindsScript.PACKS_FROM), 1.0, "whole till then")
	check(is_equal_approx(WoolWindsScript.pack_of(1.0), WoolWindsScript.PACKED), "then packed")
	check_equal(WoolWindsScript.rise_of(0.5), WoolWindsScript.RAISED, "over the staff's eyes")
	check(WoolWindsScript.rise_of(1.0).is_zero_approx(), "and down at the tip as it leaves")


func test_it_shows_while_the_wind_up_winds() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var feel := own(FeelScript.new()) as FeelScript
	feel.events = bus
	feel.actors = own(ActorSeats.table(4)) as ActorSeats.ActorsScript
	feel.drive_engine = false
	feel.preset = FeelPresetScript.new()
	feel.preset.hit_sound = &""
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	feel.registry = registry
	root.add_child(feel)
	var spells := own(Winding.new()) as Winding
	feel.spells = spells
	var cue: CueBase = registry.get_resource(&"cues", &"wool_wind") as CueBase
	check_equal(cue.problems(), PackedStringArray(), "its cue is sound")
	var foe: int = 20
	feel._cue_tip = foe
	feel._cue_wind = 2
	feel.play_cue(&"wool_wind", foe, Vector2(40.0, 40.0), Vector2.RIGHT, 1.0, Color.WHITE, 0)
	check_equal(feel._wool_winds.playing(), 1, "it gathers")
	for n in 30:
		spells.left -= 1.0 / 60.0
		feel.step(1.0 / 60.0)
	check_equal(feel._wool_winds.playing(), 1, "as long as it winds")
	spells.winding = false
	feel.step(1.0 / 60.0)
	check_equal(feel._wool_winds.playing(), 1, "never gone in one frame")
	for n in 10:
		feel.step(1.0 / 60.0)
	check_equal(feel._wool_winds.playing(), 0, "then gone")
	feel._cue_wind = -1
	feel.play_cue(&"wool_wind", foe, Vector2(40.0, 40.0), Vector2.RIGHT, 1.0, Color.WHITE, 0)
	check_equal(feel._wool_winds.playing(), 0, "nothing outside a wind-up")
