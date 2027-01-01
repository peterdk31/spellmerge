extends "res://tests/support/suite.gd"
## Every wind-up's gathering on the staff tip (gameplay/feel/wind_gathers.gd; the owner, 2026-12-07:
## "Can we make the enemies staff wind_up animation more visual and easier to read?"): for any
## caster, motes drawn into the tip faster and denser as the release nears, a glow that brightens and
## a flash just before the release; a card's own wind-up look takes the motes' place for its share;
## a crowd shares the motes; nothing changes in one frame.
const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const WindGathersScript := preload("res://gameplay/feel/wind_gathers.gd")
const EffectsQualityScript := preload("res://gameplay/feel/effects_quality.gd")
const FIRE := Color(0.8784, 0.3490, 0.1843, 1)
## The table: enemies at ids 0 to 29, wizards from WIZ (seat 0) on.
const WIZ: int = 30

var bus: EventsScript
var feel: FeelScript
var registry: RegistryScript
var spells: Winding


## The spell runtime's view, as Feel asks it: whether a staff winds, its seconds left, its tip.
class Winding extends Node:
	var winding: Dictionary = {}
	var left: Dictionary = {}
	var tip: Vector2 = Vector2(40, 40)

	func is_winding(actor: int, _staff: int) -> bool:
		return bool(winding.get(actor, false))

	func aim_origin_of(_actor: int) -> Vector2:
		return tip

	func aim_of(_actor: int) -> Vector2:
		return Vector2.RIGHT

	func carrier_reach(_tag: int) -> float:
		return 0.0

	func carrier_pass(_tag: int, _actor: int) -> float:
		return -1.0

	func carrier_landing(_tag: int, _actor: int) -> Vector3:
		return Vector3.INF

	func carrier_lands_on_target(_tag: int) -> bool:
		return false

	func cooldown_left(actor: int, _staff: int) -> float:
		return float(left.get(actor, 0.0))


func before_each() -> void:
	bus = own(EventsScript.new()) as EventsScript
	feel = own(FeelScript.new()) as FeelScript
	feel.events = bus
	feel.actors = own(ActorSeats.table(4, WIZ)) as ActorSeats.ActorsScript
	feel.drive_engine = false
	feel.preset = FeelPresetScript.new()
	feel.preset.hit_sound = &""
	registry = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	feel.registry = registry
	root.add_child(feel)
	spells = own(Winding.new()) as Winding
	feel.spells = spells


func _gathers() -> WindGathersScript:
	return feel.wind_gathers()


## `caster`'s staff 1 starts winding up a cast for `seconds` in `tint`, its carrier's look `look_card`
## (`&""`: none) over all of it.
func _wind(caster: int, seconds: float, tint: Color = FIRE, look_card: StringName = &"") -> void:
	spells.winding[caster] = true
	spells.left[caster] = seconds
	bus.cast_winding.emit(caster, 1, &"bolt", spells.tip, Vector2.RIGHT, seconds, tint, 0, 0, &"", [look_card] as Array[StringName], PackedFloat32Array([seconds]))


## Steps Feel `frames` frames of 1/60 s, every wind-up's seconds left counted down.
func _run(frames: int) -> void:
	for n in frames:
		for caster: int in spells.left:
			spells.left[caster] = maxf(float(spells.left[caster]) - 1.0 / 60.0, 0.0)
		feel.step(1.0 / 60.0)


func _release(caster: int) -> void:
	spells.winding[caster] = false


func test_a_wind_up_gathers_motes_into_its_tip_and_glows() -> void:
	_wind(WIZ, 1.0)
	check_equal(_gathers().winding(), 1, "a wizard's wind-up gathers on its tip")
	_run(30)
	check(_gathers().motes_of(WIZ, 1) > 0, "motes are drawn in")
	check(_gathers().motes_placed > 0, "and drawn")
	check(_gathers().glows_drawn == 1, "its tip glows")


func test_it_rests_with_no_wind_up_and_gathers_the_next_as_the_first() -> void:
	_wind(WIZ, 0.5)
	_run(30)
	check(not _gathers()._rests, "one shown, every step is taken")
	_release(WIZ)
	_run(120)
	check(_gathers()._rests, "all gone, nothing is stepped")
	check(_gathers().motes_placed == 0 and _gathers().glows_drawn == 0, "nor is anything drawn")
	_wind(WIZ, 1.0)
	_run(30)
	check(_gathers().motes_placed > 0 and _gathers().glows_drawn == 1, "the next one gathers and glows")


func test_it_gathers_where_the_tip_is_drawn() -> void:
	_gathers().drawn_tip = func(caster: int, tip: Vector2, _staff: int) -> Vector2: return tip + Vector2(caster, -20.0)
	_wind(3, 0.8)
	_run(2)
	check_equal(_gathers().tip_of(3, 1), spells.tip + Vector2(3.0, -20.0), "at a tall staff's head, over the tip it casts from")


func test_every_caster_gathers_an_enemys_too() -> void:
	var enemy: int = 3
	_wind(enemy, 0.8)
	_run(20)
	check(_gathers().glow_of(enemy, 1).x > 0.0, "an enemy's tip glows")


func test_the_glow_brightens_and_flashes_just_before_the_release() -> void:
	_wind(WIZ, 1.0)
	_run(6)
	var early: float = _gathers().glow_of(WIZ, 1).x
	check(_gathers().glow_of(WIZ, 1).y < 0.01, "no flash early on")
	_run(30)
	var later: float = _gathers().glow_of(WIZ, 1).x
	check(later > early, "brighter as it runs (%f then %f)" % [early, later])
	var peak: float = 0.0
	for n in 24:
		_run(1)
		peak = maxf(peak, _gathers().glow_of(WIZ, 1).y)
	check(peak > 0.9, "it flashes before the release (%f)" % peak)


func test_the_flash_peaks_before_the_release_and_rises_smoothly() -> void:
	check(absf(WindGathersScript.flash_at(WindGathersScript.FLASH_LEAD, 1.0) - 1.0) < 0.0001, "its peak is FLASH_LEAD before the release")
	check(WindGathersScript.flash_at(0.5, 1.0) < 0.001, "nothing far from it")
	var last: float = 0.0
	var left: float = 0.4
	while left > WindGathersScript.FLASH_LEAD:
		var now: float = WindGathersScript.flash_at(left, 1.0)
		check(now >= last - 0.0001, "it rises to its peak")
		check(now - last < 0.4, "never in a jump (a frame: %f to %f)" % [last, now])
		last = now
		left -= 1.0 / 60.0


func test_no_flash_with_screen_flashes_off() -> void:
	feel.flash_enabled = false
	_wind(WIZ, 0.5)
	var peak: float = 0.0
	for n in 30:
		_run(1)
		peak = maxf(peak, _gathers().glow_of(WIZ, 1).y)
	check_equal(peak, 0.0, "the glow alone")
	check(_gathers().glow_of(WIZ, 1).x > 0.0, "it still glows")


func test_it_fades_out_after_the_release_never_at_once() -> void:
	_wind(WIZ, 0.5)
	_run(29)
	var before: Vector3 = _gathers().glow_of(WIZ, 1)
	_release(WIZ)
	_run(1)
	var after: Vector3 = _gathers().glow_of(WIZ, 1)
	check(after.z > 0.5, "the first frame after it still glows (fade %f)" % after.z)
	check_equal(_gathers().winding(), 0, "it no longer winds")
	_run(30)
	check_equal(_gathers().playing(), 0, "and is gone, faded and its motes in")
	check(before.x > 0.0, "it glowed")


func test_a_cards_own_look_takes_the_motes_place() -> void:
	_wind(WIZ, 1.0, FIRE, &"black_hole")
	_run(40)
	check_equal(_gathers().motes_of(WIZ, 1), 0, "no gathering motes while the hole's spiral shows")
	check(_gathers().glow_of(WIZ, 1).x > 0.0, "but its tip glows and will flash")


func test_a_crowd_shares_the_motes() -> void:
	for caster in 30:
		_wind(caster, 2.0)
	_run(90)
	check_equal(_gathers().winding(), 30, "every tip winds and glows")
	check(_gathers().glows_drawn == 30, "every one glows")
	check(_gathers().motes_placed <= WindGathersScript.BUDGET, "the motes stay within the budget (%d)" % _gathers().motes_placed)
	for caster in 30:
		check(_gathers().motes_of(caster, 1) <= int(WindGathersScript.BUDGET / 30.0) + 1, "a tip shows its share")


func test_fewer_motes_at_low_effects() -> void:
	var counts: Dictionary = {}
	for level: EffectsQualityScript.Level in [EffectsQualityScript.Level.HIGH, EffectsQualityScript.Level.LOW]:
		feel.spectacle().set_effects_quality(level)
		for caster in 30:
			_wind(caster, 3.0)
		_run(100)
		counts[level] = _gathers().motes_placed
	var low_most: int = int(WindGathersScript.BUDGET * EffectsQualityScript.new(EffectsQualityScript.Level.LOW).wind_motes)
	check(int(counts[EffectsQualityScript.Level.LOW]) <= low_most, "at most Low's share (%d)" % counts[EffectsQualityScript.Level.LOW])
	check(int(counts[EffectsQualityScript.Level.LOW]) < int(counts[EffectsQualityScript.Level.HIGH]), "Low draws fewer than High (%d, %d)" % [counts[EffectsQualityScript.Level.LOW], counts[EffectsQualityScript.Level.HIGH]])


func test_denser_and_faster_as_the_release_nears() -> void:
	check(WindGathersScript.density_at(1.0) > WindGathersScript.density_at(0.0), "denser")
	check(WindGathersScript.pace_at(1.0, 1.0) > WindGathersScript.pace_at(0.0, 1.0), "faster")
	check(WindGathersScript.pace_at(0.0, 0.25) * 0.25 >= WindGathersScript.SHORT_ROUNDS - 0.001, "a short wind-up's motes reach the tip in time")


func test_its_glow_is_the_elements_else_the_casters() -> void:
	check_equal(WindGathersScript.glow_colour(FIRE, 0, 0), Palette.MATERIALS[&"fire"][2], "fire's light")
	check_equal(WindGathersScript.glow_colour(Color.WHITE, 1, 0), Palette.MATERIALS[&"player_2"][2], "no element: the seat's own")
	check_equal(WindGathersScript.glow_colour(Color.WHITE, ActorsScript.NONE, 0), Palette.MATERIALS[&"blight"][2], "an enemy's: Blight")


func test_a_freeze_holds_it() -> void:
	_wind(WIZ, 1.0)
	_run(30)
	var held: float = _gathers().glow_of(WIZ, 1).x
	for n in 30:
		feel.step(1.0 / 60.0)
	check(absf(_gathers().glow_of(WIZ, 1).x - held) < 0.0001, "a held wind-up holds its glow")


func test_a_new_wind_up_of_the_same_staff_never_cuts_the_glow_short() -> void:
	_wind(WIZ, 0.5)
	_run(28)
	var before: Vector3 = _gathers().glow_of(WIZ, 1)
	# The cast leaves and the next winds up in the same tick: the staff never stops winding.
	_wind(WIZ, 0.5)
	_run(1)
	check_equal(_gathers().playing(), 2, "the one before fades on beside the new one")
	check_equal(_gathers().winding(), 1, "only the new one winds")
	var faded: float = 0.0
	for s in WindGathersScript.MOST:
		if _gathers()._state[s] == WindGathersScript.State.FADING:
			faded = (_gathers()._glow[s] + WindGathersScript.FLASH_STRENGTH * _gathers()._flash[s]) * _gathers()._fade[s]
	check(faded > 0.5 * (before.x + WindGathersScript.FLASH_STRENGTH * before.y), "its glow fades, not gone in a frame (%f)" % faded)


func test_a_short_wind_ups_glow_fades_in_over_frames() -> void:
	_wind(WIZ, 0.1)
	_run(1)
	var first: float = _gathers().glow_of(WIZ, 1).x
	_run(1)
	var second: float = _gathers().glow_of(WIZ, 1).x
	check(first < second, "it grows over frames (%f, %f)" % [first, second])
	check(first < 0.5 * WindGathersScript.GLOW_TO, "not at once")


func test_its_glow_is_over_the_light_and_under_its_motes() -> void:
	# The glow once sat at the light's own z (test_light.gd): it shares the motes' z, over the light,
	# and is drawn under them by tree order (an equal z draws in tree order).
	var gathers: WindGathersScript = WindGathersScript.new()
	check(WindGathersScript.GLOW_Z > FeelScript.LIGHT_Z and WindGathersScript.MOTE_Z > FeelScript.LIGHT_Z, "the glow and the motes are over the light")
	check_equal(WindGathersScript.MOTE_Z, FeelScript.MOTE_Z, "its motes draw with every other mote")
	check(WindGathersScript.GLOW_Z <= WindGathersScript.MOTE_Z, "the glow is not over the motes")
	check(gathers._glows.get_index() < gathers._placed.get_index(), "the glow is drawn before its motes")
	gathers.free()
