extends "res://tests/support/suite.gd"
## A slam's look in gameplay/feel (melee I8): its wind-up shows only on the staff (no ring on the
## floor: it distracted from the strike, owner 2026-10-30); at the impact (`hammer`) the cue its card's impact look names, `hammer`: a white-hot star (no expanding
## ring: the cracks show its reach) and the ground struck: its mark on the floor (a quake under the
## bodies that outlasts the flash), stone chips, the slammer held a moment, and a shake with a
## punch down the screen, which the screen shake setting turns off. Its flashes are all drawn on
## the floor, under the bodies (owner, 2026-11-08).

const FieldSpellsScript := preload("res://gameplay/feel/field_spells.gd")
const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")

var bus: EventsScript
var feel: FeelScript


func before_each() -> void:
	bus = own(EventsScript.new()) as EventsScript
	feel = own(FeelScript.new()) as FeelScript
	feel.events = bus
	feel.actors = own(ActorSeats.table(4)) as ActorSeats.ActorsScript
	feel.drive_engine = false
	feel.preset = FeelPresetScript.new()
	var registry: RegistryScript = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	feel.registry = registry
	root.add_child(feel)


func test_its_card_names_its_impact_cue_and_its_wind_up_draws_no_ring() -> void:
	var card: CarrierCard = feel.registry.get_resource(&"spells", &"hammer") as CarrierCard
	check_equal(card.end_cue, &"hammer", "hammer.tres names the cue `hammer`")
	check_equal(card.shown_cue, &"", "no cue for its wind-up")


func test_its_strike_shown_is_no_cue_its_end_is() -> void:
	bus.carrier_shown.emit(0, &"hammer", Vector2(20.0, 0.0), Vector2.RIGHT, 16.0, Color.WHITE, 0)
	check_equal(feel.flashes_of(&"quake"), 0, "showing the slam plays no cue (its card's cast look names none)")
	check_equal(feel.trauma(), 0.0, "and no shake")


func test_its_impact_is_a_star_chips_and_a_shake_with_no_ring() -> void:
	bus.carrier_ended.emit(0, &"hammer", Vector2(20.0, 0.0), Vector2.RIGHT, 16.0, Color.WHITE, 0)
	check_equal(feel.flashes_of(&"burst"), 1, "a white-hot star")
	check_equal(feel.flashes_of(&"ring_out"), 0, "no expanding ring (too uniform)")
	check(feel.motes().next_row() > 0, "stone chips off the floor, as motes")
	check(is_equal_approx(feel.trauma(), feel.cue_of(&"hammer").shake), "a shake")
	check(feel.kick().y > 0.0 and is_zero_approx(feel.kick().x), "a punch down the screen")


func test_it_leaves_a_mark_on_the_floor_under_the_bodies_after_the_flash() -> void:
	bus.carrier_ended.emit(0, &"hammer", Vector2(20.0, 0.0), Vector2.RIGHT, 16.0, Color.WHITE, 0)
	check_equal(feel.flashes_of(&"quake"), 1, "a quake where it struck")
	check_equal(feel.flash_info(&"quake").get("zoom"), roundi(16.0 * 3.2 / feel.flash_kind(&"quake").step), "sized by its head's end, about twice it (the owner, 2026-12-18)")
	feel.step(0.05)
	# The whole strike is on the floor, under the bodies (the owner, 2026-11-08: "the impact should be
	# drawn on the floor", not over the training dummy): the cracks, and the burst and star (`floor`).
	check_equal(feel._floor_node.multimesh.visible_instance_count, 3, "the cracks, burst and star in the floor batch")
	check_equal(feel._flash_node.multimesh.visible_instance_count, 0, "nothing drawn over the bodies (its chips are motes)")
	check(feel._floor_node.z_index < 0 and feel._floor_node.z_index > RoomBase.FLOOR_Z, "on the room's floor, under every body (the wizards and enemies draw at 0 and up): %d" % feel._floor_node.z_index)
	feel.step(0.5)
	check_equal(feel.flashes_of(&"burst"), 0, "the star is gone")
	check_equal(feel.flashes_of(&"quake"), 1, "the cracks are still there, cooling")
	feel.step(feel.flash_kind(&"quake").seconds)
	check_equal(feel.flashes_of(&"quake"), 0, "and crumble away")
	check_equal(feel._floor_node.multimesh.visible_instance_count, 0, "nothing left on the floor")


## The slammer's hold as its staff lands is the game's (`HitStop`, tests/gameplay/combat/
## test_hit_stop.gd): Feel draws the strike and holds nobody.
func test_feel_holds_nobody_as_the_staff_lands() -> void:
	bus.carrier_ended.emit(0, &"hammer", Vector2(20.0, 0.0), Vector2.RIGHT, 16.0, Color.WHITE, 0)
	check_equal(feel.actors.held_count, 0, "nobody held by Feel")


func test_the_shake_setting_turns_its_shake_off() -> void:
	feel.shake_enabled = false
	bus.carrier_ended.emit(0, &"hammer", Vector2(20.0, 0.0), Vector2.RIGHT, 16.0, Color.WHITE, 0)
	check_equal(feel.trauma(), 0.0, "no shake")
	check_equal(feel.kick(), Vector2.ZERO, "no punch")
	check_equal(feel.flashes_of(&"quake"), 1, "the floor mark still shows")


## The owner, 2026-12-18: "Remove the ring". Its impact is a small puff at its head's end: none of its
## cue's parts is a ring (its dust settles round the end, not thrown out as a ring), and it sends no
## ripple out through the magic field.
func test_its_impact_throws_no_ring() -> void:
	for part: Dictionary in feel.cue_of(&"hammer").parts:
		check(not part.get("ring", false), "no ring in its cue: %s" % [part])
	check(not FieldSpellsScript.RIPPLE_CUES.has(&"hammer"), "no ripple through the magic field")


## The owner, 2026-12-18: its impact look (star, cracks, chips, dust) is about twice its head's end so
## the smack reads well, while what it hits stays the end (`CarrierHammer.face_reach`, the cue's size).
func test_its_impact_look_is_about_twice_its_heads_end() -> void:
	for part: Dictionary in feel.cue_of(&"hammer").parts:
		if part.get("flash", &"") == &"quake" or part.get("mark", &"") == &"crack" or part.get("kind", &"") == &"dust":
			check(float(part.get("reach", 0.0)) >= 2.0, "its %s reaches past twice its head's end: %s" % [part.get("flash", part.get("mark", part.get("kind"))), part])


## The owner, 2026-12-18 ("The star impact cracks does not look very well when they are enlarged"):
## its star is sized by its head's end, as its cracks are, so a bigger blow draws a bigger burst of more
## rays (the flash shader's star tiers) rather than one small star; a plain one is as it was (zoom 3).
func test_its_star_grows_with_its_heads_end() -> void:
	var zooms: Array[int] = []
	for size: float in [6.0, 14.0, 36.0]:
		# The last one's star gone (it lasts a moment).
		feel.step(0.5)
		bus.carrier_ended.emit(0, &"hammer", Vector2(20.0, 0.0), Vector2.RIGHT, size, Color.WHITE, 0)
		check_equal(feel.flashes_of(&"star"), 1, "a star at size %.0f" % size)
		zooms.append(int(feel.flash_info(&"star").get("zoom")))
	check_equal(zooms[0], 3, "a plain hammer's star as big as it was")
	check(zooms[1] > zooms[0] and zooms[2] > zooms[1], "bigger with each size: %s" % [zooms])
	check_equal(zooms[2], roundi(36.0 * 6.0 / feel.flash_kind(&"star").step), "four Bigger's about six times a plain one's")


## A wizard's great slam breaks the floor; a new world has none of its slabs.
func test_a_new_world_has_no_slabs_of_the_last() -> void:
	feel.play_cue(&"hammer_slam", 0, Vector2(200.0, 150.0), Vector2.RIGHT, 11.0)
	feel.step(0.016)
	check(feel._slam_slabs._drawn, "the floor breaks")
	bus.room_entered.emit(&"arena_01", EventsScript.FIRST_ROOM)
	feel.step(0.016)
	check(not feel._slam_slabs._drawn, "gone with its world")
