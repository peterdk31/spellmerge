extends "res://tests/support/suite.gd"
## The carriers' moments in gameplay/feel are cues their cards name: `carrier_shown` plays a card's
## `shown_cue` where the carrier shows itself (where a teleport leaves, each end of a swap,
## a portal opening), `carrier_ended` its `end_cue` where a carrier with no
## shot ends (a teleport landing, a slam's strike). The cues use the
## columns of light (`rise`, `fall`) drawn by `shot_flash.gdshader`.
const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")

const FROST := Color(0.5, 0.75, 0.94)

var bus: EventsScript
var feel: FeelScript
var registry: RegistryScript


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


func _card(id: StringName) -> CarrierCard:
	return registry.get_resource(&"spells", id) as CarrierCard


func test_a_teleport_rises_off_where_it_leaves() -> void:
	check_equal(_card(&"teleport").shown_cue, &"vanish", "teleport.tres names the cue `vanish`")
	bus.carrier_shown.emit(0, &"teleport", Vector2(10, 10), Vector2.RIGHT, 96.0, FROST, 0)
	check_equal(feel.flashes_of(&"rise"), 1, "a column of light pulled up off the spot")
	check_equal(feel.flashes_of(&"ring_in"), 0, "its ring is the column's own, flat on the floor")
	check_equal(feel.flashes_of(&"fall"), 0, "nothing lands yet")
	check(feel.flash_info(&"rise")["at"].is_equal_approx(Vector2(10, 10)), "where it left")


func test_a_teleport_strikes_down_where_it_lands() -> void:
	check_equal(_card(&"teleport").end_cue, &"appear", "teleport.tres names the cue `appear`")
	bus.carrier_ended.emit(0, &"teleport", Vector2(106, 10), Vector2.RIGHT, 1.0, FROST, 0)
	check_equal(feel.flashes_of(&"fall"), 1, "a column of light struck down onto the spot")
	check(feel.flash_info(&"fall")["at"].is_equal_approx(Vector2(106, 10)), "where it landed")
	check(feel.trauma() > 0.0, "with a little shake")
	feel.step(feel.flash_kind(&"fall").seconds + 0.05)
	check_equal(feel.flashes_of(&"fall"), 0, "and it is gone after its seconds")


## A storm of carriers ending in one frame (40 strikes) plays END_CUES_A_FRAME end cues that frame
## and the rest in the next frames, each where it was sent (the owner, 2026-12-20: "Can we spread
## them out over multiple frames instead?"), all within END_CUE_WAIT frames.
func test_a_storm_s_end_cues_spread_over_the_next_frames() -> void:
	var most: int = FeelCues.END_CUES_A_FRAME
	var sent: int = 40
	for n in sent:
		bus.carrier_ended.emit(0, &"teleport", Vector2(10.0 + float(n), 10), Vector2.RIGHT, 1.0, FROST, 0)
	check_equal(feel.flashes_of(&"fall"), most, "the frame's share of columns at once")
	var frames: int = 0
	while feel.flashes_of(&"fall") < sent and frames < FeelCues.END_CUE_WAIT:
		feel.step(0.001)
		frames += 1
		check(feel.flashes_of(&"fall") <= most * (frames + 1), "frame %d plays no more than its share" % frames)
	check_equal(feel.flashes_of(&"fall"), sent, "every one played, within %d frames (%d)" % [FeelCues.END_CUE_WAIT, frames])
	check((feel.flash_info(&"fall")["at"] as Vector2).is_equal_approx(Vector2(10.0 + float(sent - 1), 10)), "the last played last, where it was sent")


## End cues sent faster than a frame's share for long wait at most END_CUE_WAIT frames; older ones are
## dropped, never played late.
func test_an_end_cue_never_plays_past_its_wait() -> void:
	var queue: RefCounted = feel.get(&"_end_cues")
	var sent: int = 0
	for frame in 12:
		for n in 40:
			bus.carrier_ended.emit(0, &"teleport", Vector2(10.0 + float(n), 10), Vector2.RIGHT, 1.0, FROST, 0)
			sent += 1
		var count: int = queue.get(&"count")
		if count > 0:
			var oldest: int = (queue.get(&"frame") as PackedInt64Array)[queue.get(&"first")]
			check(feel.get(&"_steps") - oldest <= FeelCues.END_CUE_WAIT, "frame %d: none waits past its wait" % frame)
		check(count <= queue.get(&"MOST"), "the queue is capped")
		feel.step(0.001)
	for frame in FeelCues.END_CUE_WAIT + 2:
		feel.step(0.001)
	check_equal(queue.get(&"count"), 0, "nothing left waiting")
	check_equal(int(queue.get(&"played_total")) + int(queue.get(&"dropped")), sent, "each one played or dropped")
	check(int(queue.get(&"played_total")) <= FeelCues.END_CUES_A_FRAME * (12 + FeelCues.END_CUE_WAIT + 2), "never more than a frame's share a frame")


func test_each_end_of_a_swap_shows() -> void:
	bus.carrier_shown.emit(0, &"swap", Vector2(0, 0), Vector2.RIGHT, 80.0, FROST, 0)
	bus.carrier_shown.emit(0, &"swap", Vector2(80, 0), Vector2.LEFT, 80.0, FROST, 0)
	check_equal(feel.flashes_of(&"fall"), 2, "a column struck down at both ends of the trade")
	check_equal(feel.flashes_of(&"rise"), 2, "and one pulled up, their rings crossing")


## A dash's moments are cues its card names (spell-spectacle-2.md, S5): `dash_start` where it
## leaves (dust kicked up at its feet, and lightning arcs along its way), `dash_land` where it lands
## (a ring in its caster's ramp, a flare of its element, its cards' motes). Its path is `dash_start`'s
## streams (its streaks and cards, until it lands): tests/gameplay/feel/test_streams.gd.
func test_a_dash_kicks_up_dust_and_lands_in_a_ring() -> void:
	const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
	var sparks: int = 1 << (ProjectilesScript.LOOK_SPARKS - 1)
	check_equal(_card(&"dash").shown_cue, &"dash_start", "dash.tres names the cue `dash_start`")
	check_equal(_card(&"dash").end_cue, &"dash_land", "and `dash_land`")
	# The dust is in the room's colours: a room is entered.
	bus.room_entered.emit(&"arena_01", 0)
	var motes: Node = feel.motes()
	var written: int = int(motes.get(&"written"))
	bus.carrier_shown.emit(2, &"dash", Vector2(10, 20), Vector2.DOWN, 80.0, FROST, sparks)
	check(int(motes.get(&"written")) > written, "dust where player 3 left (motes)")
	check_equal(feel.flashes_of(&"arc", 2), 1, "lightning (its sparks) arcs along its way")
	check(feel.flash_info(&"arc")["at"].is_equal_approx(Vector2(10, 20)), "from where it left")
	feel.step(1.0)
	bus.carrier_shown.emit(2, &"dash", Vector2(10, 20), Vector2.DOWN, 80.0, FROST, 0)
	check_equal(feel.flashes_of(&"arc"), 0, "a dash with no lightning arcs nowhere")
	written = int(motes.get(&"written"))
	bus.carrier_ended.emit(2, &"dash", Vector2(60, 30), Vector2.DOWN, 1.0, FROST, sparks)
	check_equal(feel.flashes_of(&"ring_out", 2), 1, "a ring in its caster's ramp where it landed")
	check_equal(feel.flash_info(&"ring_out")["look"], 0, "without its cards")
	check_equal(feel.flashes_of(&"burst", 2), 1, "an infused dash lands in a flare of its element")
	check(int(motes.get(&"written")) > written, "and throws its cards' motes")
	feel.step(1.0)
	bus.carrier_ended.emit(2, &"dash", Vector2(60, 30), Vector2.DOWN, 1.0, FROST, 0)
	check_equal(feel.flashes_of(&"ring_out", 2), 1, "a plain dash lands in its ring")
	check_equal(feel.flashes_of(&"burst"), 0, "with no flare")
	bus.carrier_ended.emit(ActorSeats.enemy(feel.actors), &"dash", Vector2(60, 30), Vector2.DOWN, 1.0, FROST, 0)
	check_equal(feel.flash_info(&"ring_out")["ramp"], ActorSeats.ActorsScript.RAMP_ENEMY, "an enemy's dash lands in the enemy ramp (staffs F7)")


func test_an_enemys_moments_show_in_the_enemy_ramp() -> void:
	var enemy: int = ActorSeats.enemy(feel.actors)
	bus.carrier_shown.emit(enemy, &"teleport", Vector2(10, 10), Vector2.RIGHT, 96.0, FROST, 0)
	bus.carrier_ended.emit(enemy, &"teleport", Vector2(106, 10), Vector2.RIGHT, 1.0, FROST, 0)
	check_equal(feel.flashes_of(&"rise"), 1, "an enemy's teleport leaves")
	check_equal(feel.flashes_of(&"fall"), 1, "and lands, as a wizard's does")


func test_a_card_without_a_cue_plays_none() -> void:
	bus.carrier_shown.emit(0, &"bolt", Vector2.ZERO, Vector2.RIGHT, 0.0, FROST, 0)
	bus.carrier_ended.emit(0, &"bolt", Vector2.ZERO, Vector2.RIGHT, 5.0, FROST, 0)
	bus.carrier_ended.emit(0, &"no_such_card", Vector2.ZERO, Vector2.RIGHT, 5.0, FROST, 0)
	for kind: StringName in [&"rise", &"fall", &"ring_out", &"ring_in", &"burst"]:
		check_equal(feel.flashes_of(kind), 0, "nothing of kind %s" % kind)


func test_a_bad_moment_is_ignored() -> void:
	bus.carrier_ended.emit(0, &"teleport", Vector2(INF, 0.0), Vector2.RIGHT, 1.0, FROST, 0)
	bus.carrier_ended.emit(-5, &"teleport", Vector2.ZERO, Vector2.RIGHT, 1.0, FROST, 0)
	check_equal(feel.flashes_of(&"fall"), 0, "no column for a point off the map or a caster that is none")


func test_a_zap_plays_its_cards_cue_as_long_as_the_zap() -> void:
	# A modifier that shows itself names its own cue (S6 item 8): `carrier_shown` `zap` names the zap
	# card, and its cue draws the arc in the shot's colours, for 0.25 s.
	var card: ModifierBase = registry.get_resource(&"spells", &"zap") as ModifierBase
	check_equal(card.cue, &"zap", "zap.tres names the cue `zap`")
	bus.carrier_shown.emit(1, &"zap", Vector2(10, 20), Vector2.RIGHT, 60.0, FROST, 0)
	check_equal(feel.flashes_of(&"arc", 1), 1, "one arc in the caster's ramp")
	var arc: Dictionary = feel.flash_info(&"arc")
	check(arc["at"].is_equal_approx(Vector2(10, 20)), "from where it zapped")
	check_equal(arc["core"], FROST, "in its shot's colour")
	check_equal(arc["zoom"], 15, "as long as the zap: 60 px is 15 steps of 4")
	check(is_equal_approx(arc["seconds"] as float, 0.25), "a zap's seconds")


func test_a_siphon_pours_its_mana_back_along_the_way_it_is_shown() -> void:
	# The Siphon card shows itself too (`carrier_shown` `siphon`, from a hit to its caster's staff
	# tip): its cue pours a jet back along that way (the owner, 2026-11-16).
	var card: ModifierBase = registry.get_resource(&"spells", &"siphon") as ModifierBase
	check_equal(card.cue, &"siphon_drain", "siphon.tres names the cue `siphon_drain`")
	var spectacle: Object = feel.get(&"_spectacle")
	var jets: Object = spectacle.get(&"jets") if spectacle != null else null
	check(jets != null, "Feel has its spectacle's jets")
	if jets == null:
		return
	jets.call(&"clear")
	bus.carrier_shown.emit(0, &"siphon", Vector2(80, 0), Vector2.LEFT, 80.0, FROST, 0)
	check(bool(jets.call(&"is_pouring")), "it pours")


func test_a_zaps_spark_into_the_air_burns_out_sooner() -> void:
	bus.carrier_shown.emit(0, &"zap", Vector2.ZERO, Vector2.UP, 16.0, FROST, 0)
	check_equal(feel.flashes_of(&"arc"), 1, "one spark (`if_size_upto` 22), not both parts")
	check(is_equal_approx(feel.flash_info(&"arc")["seconds"] as float, 0.15), "0.6 of a zap's seconds, as before the cue")
	bus.carrier_shown.emit(0, &"zap", Vector2.ZERO, Vector2.UP, 0.0, FROST, 0)
	check_equal(feel.flashes_of(&"arc"), 1, "a zap of no length shows nothing")


## A stand-in spell runtime for a wind-up: the staff tip, the aim, and whether staff `staff` of
## `actor` still winds up (props W9c: Feel reads only these of a wind-up).
class Winding extends Node:
	var winding: bool = true
	## Seconds the wind-up has left.
	var left: float = 1.0

	func is_winding(_actor: int, _staff: int) -> bool:
		return winding

	func aim_origin_of(_actor: int) -> Vector2:
		return Vector2(40, 40)

	func aim_of(_actor: int) -> Vector2:
		return Vector2.RIGHT

	func carrier_reach(_tag: int) -> float:
		return 0.0

	func cooldown_left(_actor: int, _staff: int) -> float:
		return left


## A wind-up's ring lasts its wind-up, not the seconds it was first told: a chill that stretches the
## wind-up, or a freeze that holds it (`Spells.hold_winds`), stretches or holds the ring, as the lane.
func test_a_wind_ups_ring_lasts_as_its_wind_up_is_held() -> void:
	var spells := own(Winding.new()) as Winding
	feel.spells = spells
	var foe: int = ActorSeats.enemy(feel.actors)
	bus.cast_winding.emit(foe, 1, &"bolt", Vector2(40, 40), Vector2.RIGHT, 1.0, FROST, 0, 0, &"wind_area", [] as Array[StringName], PackedFloat32Array())
	for i in 12:
		# Frozen: 1.2 s on, the wind-up has its whole second left.
		feel.step(0.1)
	check_equal(feel.flashes_of(&"ring_in"), 1, "held, the ring is still closing in past its second")
	spells.left = 0.05
	feel.step(0.1)
	check_equal(feel.flashes_of(&"ring_in"), 1, "as long as the wind-up winds")
	spells.winding = false
	feel.step(0.05)
	check_equal(feel.flashes_of(&"ring_in"), 0, "and gone as it is over")


## Props W9c's regression (W7's leftover): a wind-up's cue ends with its wind-up. A lit barrel
## shot apart blows at once and its fuse's wind-up is cancelled (`Spells.cancel_wind`); its ring
## played on for the fuse's seconds.
func test_a_wind_ups_cue_ends_when_it_is_cancelled() -> void:
	var spells := own(Winding.new()) as Winding
	feel.spells = spells
	var foe: int = ActorSeats.enemy(feel.actors)
	bus.cast_winding.emit(foe, 1, &"bolt", Vector2(40, 40), Vector2.RIGHT, 1.0, FROST, 0, 0, &"wind_area", [] as Array[StringName], PackedFloat32Array())
	check_equal(feel.flashes_of(&"ring_in"), 1, "the wind-up's ring closes in")
	feel.step(0.1)
	check_equal(feel.flashes_of(&"ring_in"), 1, "while it winds up")
	spells.winding = false
	feel.step(0.05)
	check_equal(feel.flashes_of(&"ring_in"), 0, "gone the frame its wind-up is over, not after its second")


## A flash on a staff tip turns with the tip as its part's way says: along the live aim (`aim`), or
## not at all for a fixed way (`up`: the Thunderbolt's arc crackling up to the sky, the owner,
## 2026-12-20). It was turned along the aim whatever its way.
func test_a_tip_flash_of_a_fixed_way_keeps_its_way_as_the_tip_turns() -> void:
	var spells := own(Winding.new()) as Winding
	feel.spells = spells
	var looks: Array[StringName] = [&"thunderbolt"]
	bus.cast_winding.emit(0, 1, &"thunderbolt", Vector2(40, 40), Vector2.RIGHT, 1.0, FROST, 0, 0, &"", looks, PackedFloat32Array([1.0]))
	feel.step(0.05)
	check_equal(feel.flashes_of(&"arc"), 1, "the arc crackles on the tip")
	check(Vector2(feel.flash_info(&"arc")["dir"]).is_equal_approx(Vector2.UP), "up, though the tip aims right")
	check(Vector2(feel.flash_info(&"arc")["at"]).is_equal_approx(Vector2(40, 40)), "on the tip")


## A clod of earth breaks apart over its card's own cue: the same end with the flag throws up more motes.
func test_a_clod_breaks_as_it_lands() -> void:
	var clod: int = FeelScript.ProjectileManagerScript.LOOK_CLOD
	var thrown: Array[int] = []
	for look: int in [0, clod]:
		var before: int = feel.motes().next_row()
		bus.carrier_ended.emit(0, &"lob", Vector2(10, 10), Vector2.RIGHT, 1.0, FROST, look)
		feel.step(0.01)
		thrown.append(posmod(feel.motes().next_row() - before, feel.motes().cap()))
	check(thrown[1] > thrown[0], "%d motes with it, %d without" % [thrown[1], thrown[0]])


## A clod with void in it is a ball of smoke: it breaks as smoke does, not as earth.
func test_a_ball_of_smoke_breaks_as_smoke() -> void:
	check(FeelScript.SmokeRingsScript.is_smoke(FeelScript.SmokeRingsScript.SMOKE), "a clod's look and void's")
	check(not FeelScript.SmokeRingsScript.is_smoke(FeelScript.ProjectileManagerScript.LOOK_CLOD), "a clod alone is earth")
	var before: int = feel.motes().next_row()
	bus.carrier_ended.emit(0, &"lob", Vector2(10, 10), Vector2.RIGHT, 1.0, FROST, 0)
	feel.step(0.01)
	var plain: int = posmod(feel.motes().next_row() - before, feel.motes().cap())
	before = feel.motes().next_row()
	bus.carrier_ended.emit(0, &"lob", Vector2(10, 10), Vector2.RIGHT, 1.0, FROST, FeelScript.SmokeRingsScript.SMOKE)
	feel.step(0.01)
	check(posmod(feel.motes().next_row() - before, feel.motes().cap()) > plain, "it throws up its own motes")
	check(registry.get_resource(&"cues", &"smoke_breaks") != null, "by its own cue")


## A clod with fire in it is a candle's flame, and goes out as one; with void in it too it is smoke.
func test_a_candles_flame_breaks_as_a_flame() -> void:
	var manager := FeelScript.ProjectileManagerScript
	var fire: int = manager.LOOK_CLOD | 1 << (manager.LOOK_EMBERS - 1)
	check(manager.is_flame(fire), "a clod's look and fire's")
	check(not manager.is_flame(manager.LOOK_CLOD) and not manager.is_flame(fire & ~manager.LOOK_CLOD), "neither alone")
	check(not manager.is_flame(fire | FeelScript.SmokeRingsScript.SMOKE), "smoke puts it out")
	check_equal(FeelCues._clod_cue(fire), &"flame_breaks", "by its own cue")
	check(registry.get_resource(&"cues", &"flame_breaks") != null, "which there is")
