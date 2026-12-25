extends "res://tests/support/suite.gd"
## The look of each carrier card in gameplay/feel (#244, part 2; the glow look, 2026-10-27): a cast
## flash at the staff and, for a ring carrier, a ring (a dash's flashes out, a rune's gathers
## in), a flash where its shot lands in the shot's own colours and cards (a
## rune goes off in a burst of its own), a beam that opens wide and thins, and an enemy's shot
## that always shows the same ember mark no player's flare resembles. The cast and the impact are
## the cues the carrier card names (`CarrierCard.cast_cue`, `impact_cue`; S6 2).
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")


## A registry that knows one more carrier card, made in the test.
## A stand-in runtime that tells one cast leaving (`Spells.leaving_cast`), as the real one does
## while `cast_left` is sent: the player sends its seat's `spell_cast` inside it.
class Leaving:
	extends Node
	var cast: CompiledCast = null

	func leaving_cast() -> CompiledCast:
		return cast

	func leaving_colours() -> Array:
		var first: CompiledSpell = cast.group.spells[0] if cast != null and cast.group != null and not cast.group.is_empty() else null
		return [first.tint if first != null else Color.WHITE, first.look if first != null else 0]


class CardsRegistry:
	extends RegistryScript
	var extra: Resource = null

	func get_resource(folder: StringName, id: StringName) -> Resource:
		if extra != null and folder == &"spells" and id == extra.get("id"):
			return extra
		return super(folder, id)


const CARRIER_CARDS: Array[StringName] = [&"bolt", &"beam", &"dash", &"rune"]
## The beam card's own look (`CarrierCard.look_shader`; docs/milestones/card-looks.md, phase 2).
const BEAM_CARD_SHADER: Shader = preload("res://content/spells/carriers/beam/beam.gdshader")

var bus: EventsScript
var feel: FeelScript
var preset: FeelPresetScript
var projectiles: Node
var registry: CardsRegistry
## Wizards seated 0-3 at the actor ids 0-3: a shot of caster 0-3 lands in hat ramp 0-3.
var actors: ActorSeats.ActorsScript


func before_each() -> void:
	bus = own(EventsScript.new()) as EventsScript
	feel = own(FeelScript.new()) as FeelScript
	projectiles = own(ProjectilesScript.new()) as Node
	actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	projectiles.set("actors", actors)
	feel.actors = actors
	preset = FeelPresetScript.new()
	preset.hit_sound = &""
	feel.events = bus
	feel.projectiles = projectiles
	feel.drive_engine = false
	registry = own(CardsRegistry.new()) as CardsRegistry
	registry.scan()
	feel.registry = registry
	feel.preset = preset
	root.add_child(feel)


## The cue the carrier card `carrier_card` names for its cast or its impact (`CarrierCard.cast_cue`,
## `impact_cue`).
func _card_cue(carrier_card: StringName, cast: bool) -> CueBase:
	var card: CarrierCard = registry.get_resource(&"spells", carrier_card) as CarrierCard
	return feel.cue_of(card.cast_cue if cast else card.impact_cue)


func _cast(player: int, carrier_card: StringName) -> void:
	bus.spell_cast.emit(player, carrier_card, Vector2(10, 10), Vector2.DOWN)


## A shot of `carrier_card` ends on a wall at (50, 50) (the manager names the carrier card, the core colour and
## the look while it sends the impact, as it does for a real shot; the carrier card last cast has no say).
## The `i`-th spot of wall of a row of them, each a spot apart (`Feel.WALL_SPOT`).
func _spot(i: int) -> Vector2:
	return Vector2(8.0 + float(i % 40) * FeelScript.WALL_SPOT, 8.0 + float(i / 40) * FeelScript.WALL_SPOT)


func _impact(player: int, carrier_card: StringName = &"", core: Color = Color.WHITE, look: int = 0, target: Node = null, at: Vector2 = Vector2(50, 50)) -> void:
	projectiles.impact_carrier_card = carrier_card
	projectiles.impact_core = core
	projectiles.impact_look = look
	bus.projectile_impact.emit(player, target, at, Vector2.RIGHT)
	projectiles.impact_carrier_card = &""
	projectiles.impact_core = Color.WHITE
	projectiles.impact_look = 0


## Live flashes of each kind, as [cast, burst, ring out, ring in, rune burst].
func _kinds() -> Array[int]:
	return [feel.flashes_of(&"cast"), feel.flashes_of(&"burst"), feel.flashes_of(&"ring_out"),
			feel.flashes_of(&"ring_in"), feel.flashes_of(&"rune_burst")] as Array[int]


func test_the_looks_are_cues_the_cards_name_not_in_the_preset() -> void:
	check(not ("cast_looks" in preset) and not ("impact_looks" in preset), "the preset has no per-carrier-card looks")
	check(not ("wall_spark_size" in preset) and not ("cast_kick_pixels" in preset), "nor a flare's size or a cast's kick")
	for carrier_card in CARRIER_CARDS:
		check(registry.get_resource(&"spells", carrier_card) is CarrierCard, "%s is a carrier card" % carrier_card)
		check(_card_cue(carrier_card, true) != null, "%s has a cast cue" % carrier_card)
		check(_card_cue(carrier_card, false) != null, "%s has an impact cue" % carrier_card)
	check_equal(_card_cue(&"dash", true).id, &"cast_ring", "a dash has a cast flash of its own")
	var flashes: int = 0
	for part: Dictionary in _card_cue(&"bolt", true).parts:
		if StringName(part.get("part", "flash")) == &"flash":
			flashes += 1
	check_equal(flashes, 1, "a bolt's is the plain spark, with no ring (its sparks are motes, S6 item 3)")
	check_equal(CarrierCard.new().cast_cue, &"cast", "a card naming none casts `cast`")
	check_equal(CarrierCard.new().impact_cue, &"impact", "and lands in `impact`")


func test_a_cast_flashes_at_the_staff_in_its_players_colours() -> void:
	for player in 4:
		_cast(player, &"bolt")
		check_equal(feel.flashes_of(&"cast", player), 1, "player %d's cast flash" % (player + 1))
	check_equal(feel.flash_dress(&"cast"), [Color.WHITE, 0], "white: the shader draws it in the player's ramp")


func test_the_ring_carriers_add_a_ring_to_their_cast() -> void:
	var want: Dictionary = {
		&"bolt": [1, 0, 0, 0, 0], &"beam": [1, 0, 0, 0, 0], &"dash": [1, 0, 1, 0, 0],
		&"rune": [1, 0, 0, 1, 0],
	}
	for carrier_card: StringName in want:
		_cast(0, carrier_card)
		check_equal(_kinds(), want[carrier_card] as Array[int], "%s: a dash flashes a ring out, a rune gathers one in" % carrier_card)
		feel.step(1.0)


func test_a_new_carrier_card_brings_its_own_look() -> void:
	var card := CarrierCard.new()
	card.id = &"test_wave"
	card.cast_cue = &"cast_gather"
	card.impact_cue = &"impact_ring"
	registry.extra = card
	_cast(0, &"test_wave")
	check_equal(feel.flashes_of(&"ring_in"), 1, "its cast gathers a ring in, as the card says")
	_impact(0, &"test_wave")
	check_equal(feel.flashes_of(&"burst"), 1, "it lands in a burst")
	check_equal(feel.flashes_of(&"ring_out"), 1, "and a ring, as the card says")


func test_a_carrier_whose_impact_cue_is_a_quake_cracks_the_floor_where_it_strikes() -> void:
	var card := CarrierCard.new()
	card.id = &"test_meteor"
	card.radius = 12.0
	card.impact_cue = &"quake"
	registry.extra = card
	_impact(0, &"test_meteor")
	check_equal(feel.flashes_of(&"quake"), 1, "the floor cracks where it ends on a wall")
	check_equal(feel.flash_info(&"quake").get("zoom"), roundi(12.0 * 1.5 / feel.flash_kind(&"quake").step), "as big as its radius")
	check(is_equal_approx(feel.trauma(), feel.cue_of(&"quake").shake), "with the ground's shake")
	_impact(0, &"test_meteor", Color.WHITE, 0, own(Node2D.new()) as Node2D)
	check_equal(feel.flashes_of(&"quake"), 2, "and where it strikes a body: one rule for every impact")
	_impact(0, &"bolt")
	check_equal(feel.flashes_of(&"quake"), 2, "a carrier without it leaves no mark")


func test_a_cue_missed_for_want_of_a_registry_is_not_kept() -> void:
	feel.registry = null
	_cast(0, &"dash")
	check_equal(feel.flashes_of(&"ring_out"), 0, "no registry: no cue to play")
	check_equal(feel._carrier_card_cues_of(&"dash"), FeelScript.NO_CARRIER_CARD_CUES, "the defaults")
	check_equal(feel._carrier_card_cues_of(&""), FeelScript.NO_CARRIER_CARD_CUES, "no carrier card id, the defaults")
	feel.registry = registry
	_cast(0, &"dash")
	check_equal(feel.flashes_of(&"ring_out"), 1, "once the registry is there the dash has its ring")
	check_equal(feel._carrier_card_cues_of(&"dash")[FeelScript.CUE_IMPACT], &"impact_ring", "and its flare")
	check_equal(feel._carrier_card_cues_of(&"fire_bolt"), FeelScript.NO_CARRIER_CARD_CUES, "an id that is no carrier card: the defaults")


func test_each_carrier_card_ends_its_own_way() -> void:
	var want: Dictionary = {
		&"bolt": [0, 1, 0, 0, 0], &"beam": [0, 1, 0, 0, 0], &"dash": [0, 1, 1, 0, 0],
		&"rune": [0, 0, 0, 0, 1], &"": [0, 1, 0, 0, 0],
	}
	for carrier_card: StringName in want:
		_impact(0, carrier_card)
		check_equal(_kinds(), want[carrier_card] as Array[int], "%s: a burst, a dash's with a ring, a rune goes off" % carrier_card)
		feel.step(1.0)


func test_the_flare_takes_the_shots_colours_and_cards() -> void:
	var frost := Color("4fd6dc")
	var look: int = ProjectilesScript.pack_look(PackedInt32Array([ProjectilesScript.LOOK_FLECKS, ProjectilesScript.LOOK_GLINTS]))
	_impact(1, &"bolt", frost, look)
	check_equal(feel.flash_dress(&"burst"), [frost, look], "the frost bolt's colour and both its looks")
	_impact(2, &"rune", Color.WHITE, 0)
	check_equal(feel.flash_dress(&"rune_burst"), [Color.WHITE, 0], "a plain rune: white, its player's ramp")
	check_equal(feel.flashes_of(&"rune_burst", 2), 1, "of its player")


func test_the_flare_follows_the_shot_not_the_last_cast() -> void:
	# A rune is cast, then a bolt: a rune that goes off after the bolt was cast still goes off.
	_cast(0, &"rune")
	_cast(0, &"bolt")
	_impact(0, &"rune")
	check_equal(feel.flashes_of(&"rune_burst"), 1, "the rune goes off")
	check_equal(feel.flashes_of(&"burst"), 0, "not as a bolt")


func test_a_flash_ends_after_its_seconds() -> void:
	_impact(0, &"bolt")
	_cast(0, &"bolt")
	feel.step(feel.flash_kind(&"cast").seconds + 0.01)
	check_equal(feel.flashes_of(&"cast"), 0, "the cast flash is gone")
	check_equal(feel.flashes_of(&"burst"), 1, "the burst lasts longer")
	feel.step(feel.flash_kind(&"burst").seconds)
	check_equal(feel.live_flashes(), 0, "and then it is gone too")
	check_equal(feel._flash_node.multimesh.visible_instance_count, 0, "nothing is drawn")


func test_the_batch_draws_the_live_flashes() -> void:
	_impact(0, &"bolt")
	_impact(1, &"dash")
	feel.step(0.01)
	var multimesh: MultiMesh = feel._flash_node.multimesh
	check_equal(multimesh.visible_instance_count, 3, "a burst, and a burst and a ring (a wall's chips are motes)")
	# The first drawn is the oldest: the first wall's burst.
	var buffer: PackedFloat32Array = multimesh.buffer
	var coded: float = (1.0 - buffer[15]) * 16.0
	check_equal(roundi(buffer[2]), (feel.get("_flash_kinds") as Array).find(feel.flash_kind(&"burst")), "the kind travels as the shader reads it: its table row")
	check_equal(floori(coded + 0.5), FeelScript.FLASH_TABLE_CODE, "beside the table's code")
	check(coded - FeelScript.FLASH_TABLE_CODE > FeelScript.FLASH_FROM and coded - FeelScript.FLASH_TABLE_CODE < 0.5, "with its age beside it")
	check(is_equal_approx(buffer[3], 50.0) and is_equal_approx(buffer[7], 50.0), "where it landed")
	check(is_equal_approx(buffer[0], FeelScript.FLASH_GRID), "a quad of the shader's grid")


func test_a_cast_by_an_enemy_or_a_bad_index_changes_nothing() -> void:
	for bad in [-1, 4, 99]:
		bus.spell_cast.emit(bad, &"beam", Vector2(10, 10), Vector2.DOWN)
	check_equal(feel.live_flashes(), 0, "no flash for a bad index")


func test_a_hit_on_a_character_shows_the_flare_too() -> void:
	var enemy: Node2D = own(Node2D.new()) as Node2D
	root.add_child(enemy)
	_impact(2, &"rune", Color.WHITE, 0, enemy)
	check_equal(feel.flashes_of(&"rune_burst", 2), 1, "a flare at the hit")


func test_flashes_past_the_slots_take_the_oldest() -> void:
	# Each on a spot of its own (a staff shows one impact a spot of wall a frame, `Feel.WALL_SPOT`).
	for i in feel.effect_slots + 20:
		_impact(i % 4, &"bolt", Color.WHITE, 0, null, _spot(i))
	check_equal(feel.live_flashes(), feel.effect_slots, "every slot busy, no more")


func test_an_enemy_shot_lands_like_a_spell_in_the_enemy_ramp() -> void:
	# Staffs F7: no ember burst of its own any more; an enemy actor's shot is in the enemy ramp.
	var enemy: int = ActorSeats.enemy(actors)
	for carrier_card in CARRIER_CARDS:
		_cast(0, carrier_card)
		bus.projectile_impact.emit(enemy, null, Vector2(50, 50), Vector2.RIGHT)
		var shown: Dictionary = feel.flash_info(&"burst")
		check(not shown.is_empty() and shown["ramp"] == ActorSeats.ActorsScript.RAMP_ENEMY and shown["core"] == Color.WHITE, "%s: an enemy's plain shot lands in a burst in the enemy ramp" % carrier_card)
		check(shown["core"] != EnemyBase.DEFAULT_HIT_COLOR, "%s: not in ember" % carrier_card)
		feel.step(1.0)





func test_four_players_casting_and_hitting_stay_in_the_pools() -> void:
	var children: int = feel.get_child_count()
	var enemy: int = ActorSeats.enemy(actors)
	for round in 6:
		for player in 4:
			_cast(player, CARRIER_CARDS[(player + round) % CARRIER_CARDS.size()])
			bus.projectile_impact.emit(player, null, Vector2(player * 10, 0), Vector2.RIGHT)
			bus.projectile_impact.emit(enemy, null, Vector2(player * 10, 5), Vector2.LEFT)
	check(feel.live_flashes() <= feel.effect_slots, "inside the effect slots")
	check_equal(feel.get_child_count(), children, "no new nodes were needed")


## The beams Feel draws by the beam card's look now (`BeamUnion`): drawn as a frame draws them, with
## no time passing, so a beam just shown is in it.
func _drawn() -> BeamUnion:
	feel._job_beams._draw_live_beams(0.0)
	return feel.beam_union(BEAM_CARD_SHADER)


func _swell() -> float:
	var union: BeamUnion = _drawn()
	return union.swells[union.beams - 1] if union != null and union.beams > 0 else 0.0


func test_a_beam_opens_wide_then_thins() -> void:
	bus.carrier_shown.emit(0, &"beam", Vector2.ZERO, Vector2.RIGHT, 100.0, Color.RED, 0)
	var first: float = _swell()
	check(first > 1.5, "its rim and glow swell at first")
	feel.step(preset.beam_seconds * 0.5)
	check(_swell() < first, "thinner after")
	check(_swell() < 1.0, "thinner than at rest at last")
	check_equal(_drawn().widths[0], FeelScript.BEAM_TEXTURE_HEIGHT, "never wider: the shader swells its rim, never its pixels")


func test_a_beam_flickers_by_the_preset_depth_on_every_other_step() -> void:
	preset.beam_flare = 0.0
	preset.beam_flicker_rate = 10.0
	preset.beam_flicker_depth = 0.1
	bus.carrier_shown.emit(0, &"beam", Vector2.ZERO, Vector2.RIGHT, 100.0, Color.RED, 0)
	check_equal(_swell(), 1.0, "step 0 is full width")
	feel.step(0.11)
	var t: float = (preset.beam_seconds - 0.11) / preset.beam_seconds
	check(is_equal_approx(_swell(), t * 0.9), "step 1 is 10% thinner")
	feel.step(0.11)
	t = (preset.beam_seconds - 0.22) / preset.beam_seconds
	check(is_equal_approx(_swell(), t), "step 2 is back to full")


func test_a_beam_with_no_flicker_depth_is_steady() -> void:
	preset.beam_flare = 0.0
	preset.beam_flicker_depth = 0.0
	bus.carrier_shown.emit(0, &"beam", Vector2.ZERO, Vector2.RIGHT, 100.0, Color.RED, 0)
	feel.step(0.07)
	var t: float = (preset.beam_seconds - 0.07) / preset.beam_seconds
	check(is_equal_approx(_swell(), t), "only the fade thins it")
	check(is_equal_approx(_drawn().fades[0], t), "and dissolves it by as much")


func test_a_beam_is_drawn_by_the_beam_shader_with_its_cards() -> void:
	bus.carrier_shown.emit(3, &"beam", Vector2.ZERO, Vector2.RIGHT, 100.0, Color.RED, 9)
	var union: BeamUnion = _drawn()
	check(union != null and union.material.shader == BEAM_CARD_SHADER, "a beam, by its card's own shader (card-looks phase 2)")
	if union == null:
		return
	check_equal(union.point_counts[0], 2, "along a path of two points")
	check_equal(union.lengths[0], 100.0, "as long as it got")
	check_equal(union.players[0], 3, "in its caster's hat ramp")
	check_equal(union.looks[0], 9, "with the cast's cards")
	check(union.infusions[0].is_empty(), "a shown beam hands no infusions: its look works them out from its tint and cards")
	check(is_equal_approx(union.glows[0], preset.beam_alpha), "glowing as the preset says")


func test_a_flare_of_zero_leaves_the_beam_as_before() -> void:
	preset.beam_flare = 0.0
	bus.carrier_shown.emit(0, &"beam", Vector2.ZERO, Vector2.RIGHT, 100.0, Color.RED, 0)
	check_equal(_swell(), 1.0, "at rest at the start")


func test_the_screen_shake_setting_follows_the_event() -> void:
	check(feel.shake_enabled, "on by default")
	bus.screen_shake_changed.emit(false)
	check(not feel.shake_enabled, "the event turns it off")
	bus.screen_shake_changed.emit(true)
	check(feel.shake_enabled, "and on again")


func test_the_split_screen_setting_follows_the_event() -> void:
	check_equal(feel.split_mode, SplitScreenSetting.DYNAMIC, "the Voronoi split by default")
	check(feel.split_screen != null and not feel.split_screen.camera.equal, "its views laid the Voronoi way")
	bus.split_screen_changed.emit(SplitScreenSetting.EQUAL)
	check_equal(feel.split_mode, SplitScreenSetting.EQUAL, "the event sets Equal")
	check(feel.split_screen.camera.equal, "and the views are laid on equal panes")
	bus.split_screen_changed.emit(SplitScreenSetting.DYNAMIC)
	check(not feel.split_screen.camera.equal, "and back")


func test_the_effect_slots_setting_sizes_the_batch() -> void:
	check_equal(feel.effect_slots, EffectSlots.DEFAULT, "the default at the start")
	_impact(0, &"bolt")
	bus.effect_slots_changed.emit(128)
	check_equal(feel.effect_slots, 128, "the setting takes")
	check_equal(feel._flash_node.multimesh.instance_count, 128, "the batch has that room")
	check_equal(feel.live_flashes(), 0, "the flashes showing end")
	for i in 200:
		_impact(i % 4, &"bolt", Color.WHITE, 0, null, _spot(i))
	check_equal(feel.live_flashes(), 128, "no more than the setting")
	feel.step(0.01)
	check_equal(feel._flash_node.multimesh.visible_instance_count, 128, "and all of them drawn")
	check_equal(feel.set_effect_slots(5000), EffectSlots.MAX, "a number past the top is the top")
	check_equal(feel.set_effect_slots(1), EffectSlots.MIN, "below the bottom, the bottom")
	check_equal(feel.set_effect_slots(300), 320, "between steps, the nearest step")


func test_a_casts_kick_is_its_cues() -> void:
	var cue: CueBase = feel.cue_of(&"cast_bolt")
	check(cue.kick > 0.0 and cue.kick_way == &"back", "a cast cue kicks the camera back")
	_cast(0, &"bolt")
	check(feel.kick().is_equal_approx(Vector2.UP * cue.kick), "against the aim (down), by the cue's pixels")
	feel.step(1.0)
	bus.spell_cast.emit(0, &"bolt", Vector2(10, 10), Vector2.ZERO)
	check_equal(feel.kick(), Vector2.ZERO, "a cast with no aim kicks nowhere")
	check_equal(feel.flashes_of(&"cast"), 1, "but still flashes")


## A seat's cast cue takes its cast's colours and cards (its first carrier's, of the cast leaving as
## the seat's `spell_cast` is sent: `Spells.leaving_cast`), so its parts that are not `bare` take the
## cast's infusions (a Thunderbolt's rising sparks, the owner, 2026-12-20); a bare part keeps the
## seat's.
func test_a_casts_cue_takes_its_casts_colours_and_cards() -> void:
	var card := CarrierCard.new()
	card.id = &"test_nova_cast"
	# `nova`'s ring is a flash in the cue's ramp, tint and cards (not bare).
	card.cast_cue = &"nova"
	registry.extra = card
	var frost := Color("4fd6dc")
	var look: int = ProjectilesScript.pack_look(PackedInt32Array([ProjectilesScript.LOOK_FLECKS]))
	_cast(1, &"test_nova_cast")
	check_equal(feel.flash_dress(&"ring_out")[1], 0, "before any cast is told: no cards")
	var leaving := own(Leaving.new()) as Leaving
	var carrier := CompiledSpell.new()
	carrier.carrier_card_id = &"test_nova_cast"
	carrier.tint = frost
	carrier.look = look
	leaving.cast = CompiledCast.new()
	leaving.cast.group = CompiledGroup.new()
	leaving.cast.group.spells.append(carrier)
	feel.spells = leaving
	_cast(0, &"test_nova_cast")
	check_equal(feel.flash_dress(&"ring_out"), [frost, look], "the leaving cast's colour and cards")
	_cast(0, &"bolt")
	check_equal(feel.flash_info(&"cast")["look"], 0, "a bare part keeps to the seat's ramp, without the cards")
	leaving.cast = null
	_cast(1, &"test_nova_cast")
	check_equal(feel.flash_dress(&"ring_out")[1], 0, "with no cast leaving: no cards")
	feel.spells = null


## The Thunderbolt calls the sky (the owner, 2026-12-20): its cast flash goes up the screen whatever
## the aim, its sparks rise and the camera kicks down, not back; its wind-up crackles on the tip.
func test_a_thunderbolt_calls_the_sky() -> void:
	var card: CarrierCard = registry.get_resource(&"spells", &"thunderbolt") as CarrierCard
	check_equal(card.cast_cue, &"cast_thunderbolt", "thunderbolt.tres names its own cast cue")
	check_equal(card.wind_look, &"thunderbolt_wind", "and its own wind-up look")
	check_equal(card.cast_sound, &"thunderbolt_charge", "and its own cast sound")
	for id: StringName in [card.cast_cue, card.wind_look]:
		var cue: CueBase = feel.cue_of(id)
		check(cue != null and cue.problems().is_empty(), "%s is a sound cue: %s" % [id, cue.problems() if cue != null else ["missing"]])
	var cast: CueBase = feel.cue_of(card.cast_cue)
	_cast(0, &"thunderbolt")
	check(Vector2(feel.flash_info(&"cast")["dir"]).is_equal_approx(Vector2.UP), "its flash goes up to the sky, not along the aim (down)")
	check(feel.kick().is_equal_approx(Vector2.DOWN * cast.kick), "the camera kicks down by the cue's pixels")
	var jets: Object = feel.get(&"_spectacle").get(&"jets")
	jets.call(&"clear")
	var looks: Array[StringName] = [&"thunderbolt"]
	bus.cast_winding.emit(1, 0, &"thunderbolt", Vector2(40, 40), Vector2.RIGHT, card.wind_up, Color.WHITE, 0, 0, &"", looks, PackedFloat32Array([card.wind_up]))
	check_equal(feel.flashes_of(&"star"), 1, "its wind-up glows on the tip")
	check(is_equal_approx(feel.flash_info(&"star")["seconds"] as float, card.wind_up), "for the whole wind-up")
	check_equal(feel.flashes_of(&"arc"), 1, "a small arc crackles up off the tip")
	check(Vector2(feel.flash_info(&"arc")["dir"]).is_equal_approx(Vector2.UP), "up to the sky")
	check(bool(jets.call(&"is_pouring")), "and sparks crawl up the staff while it winds up")


func test_a_rings_impact_has_the_shots_colour_but_not_its_cards() -> void:
	var frost := Color("4fd6dc")
	var look: int = ProjectilesScript.pack_look(PackedInt32Array([ProjectilesScript.LOOK_FLECKS]))
	_impact(1, &"dash", frost, look)
	check_equal(feel.flash_dress(&"burst"), [frost, look], "its burst: the colour and the cards")
	check_equal(feel.flash_dress(&"ring_out"), [frost, 0], "its ring: the colour only (`no_cards`)")


func test_an_impact_cue_is_of_the_shots_spell() -> void:
	var tags: Array[int] = []
	feel.add_cue_part(&"mark", func(_part: Dictionary, cue: FeelScript.CueContextScript) -> void: tags.append(cue.tag))
	projectiles.impact_tag = 77
	_impact(0, &"rune")
	projectiles.impact_tag = 0
	check_equal(tags, [77] as Array[int], "a rune's burst leaves its scar by the cards of the shot's spell (`impact_tag`)")


## Two beams on screen at once are one merged shape (the owner, 2026-11-27): one node and one
## material, the beam card's, each beam its own row in it with its own path and length.
func test_two_beams_are_drawn_as_one_shape() -> void:
	bus.carrier_shown.emit(0, &"beam", Vector2.ZERO, Vector2.RIGHT, 100.0, Color.RED, 0)
	bus.carrier_shown.emit(1, &"beam", Vector2(0, 50), Vector2.RIGHT, 60.0, Color.BLUE, 0)
	var union: BeamUnion = _drawn()
	check_equal(union.beams if union != null else 0, 2, "two beams")
	if union == null or union.beams != 2:
		return
	check(union.node.visible and union.material.shader == BEAM_CARD_SHADER, "drawn by one node, by the beam card's shader")
	var lengths: Array = [union.lengths[0], union.lengths[1]]
	lengths.sort()
	check_equal(lengths, [60.0, 100.0], "each its own length")


## Only a card its own area draws lends a beam its shader: a ray of another card (a zap of a bolt
## is drawn as a beam, but the bolt's shader draws heads) and an id that is no card draw plain.
func test_a_beam_of_another_card_is_drawn_plain() -> void:
	check(feel._carrier_card_shader_of(&"beam", Carrier.LOOK_BEAM, FeelScript.BEAM_SHADER) == BEAM_CARD_SHADER, "the beam card's own")
	check(feel._carrier_card_shader_of(&"bolt", Carrier.LOOK_BEAM, FeelScript.BEAM_SHADER) == FeelScript.BEAM_SHADER, "a bolt's ray: plain")
	check(feel._carrier_card_shader_of(&"no_such_card", Carrier.LOOK_BEAM, FeelScript.BEAM_SHADER) == FeelScript.BEAM_SHADER, "no card: plain")
