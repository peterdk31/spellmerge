extends "res://tests/support/suite.gd"
## Reactions and statuses in gameplay/feel (#244, part 3): a reaction is a burst bigger than a
## plain hit (a ring, a bigger spray, a longer hit-stop, more shake and its sound together), and
## the status a body's smoke and sound go by is polled from Combat (what is drawn on the body is
## test_status_looks.gd's).

const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const ActorSeats := preload("res://tests/support/actor_seats.gd")

const STEP: float = 0.0625


## Stands in for combat: the statuses an enemy has, as seconds left by status id.
class FakeCombat:
	extends Node
	var left: Dictionary = {}

	func status_left(enemy: Node, status_id: StringName) -> float:
		var own_left: Dictionary = left.get(enemy.get_instance_id(), {}) as Dictionary
		return own_left.get(status_id, 0.0) as float


class Enemy:
	extends Node2D
	var sprite: Sprite2D

	func _init() -> void:
		sprite = Sprite2D.new()
		sprite.name = "Sprite"
		sprite.texture = preload("res://art/vfx/hit_spark.svg")
		add_child(sprite)


var _bus: EventsScript
var _feel: FeelScript
var _combat: FakeCombat
var _actors: ActorSeats.ActorsScript


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	_combat = own(FakeCombat.new()) as FakeCombat
	_feel = own(FeelScript.new()) as FeelScript
	_feel.events = _bus
	_feel.combat = _combat
	_feel.actors = _actors
	_feel.drive_engine = false
	_feel.preset = FeelPresetScript.new()
	# A status is shown as its element card: the cards come from the registry.
	var registry: RegistryScript = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	_feel.registry = registry
	root.add_child(_feel)


func _enemy() -> Enemy:
	var enemy: Enemy = own(Enemy.new()) as Enemy
	root.add_child(enemy)
	return enemy


func _status_on(enemy: Enemy, id: StringName, player: int = 0) -> void:
	_combat.left[enemy.get_instance_id()] = {id: 3.0}
	_bus.status_applied.emit(player, enemy, id)


func test_a_reaction_stops_longer_and_shakes_more_than_a_plain_hit() -> void:
	var death: CueBase = _feel.cue_of(&"enemy_death")
	var flare: CueBase = _feel.cue_of(&"reaction_flare")
	check(death != null and flare != null, "the cues are there")
	if death == null or flare == null:
		return
	check(flare.hold * flare.power >= death.hold, "at least as long as a death's stop")
	check(flare.shake * flare.power > death.shake * 0.5, "a strong shake")
	_bus.reaction_triggered.emit(0, &"flare", Vector2.ZERO, -1)
	check(_feel.trauma() >= flare.shake * flare.power - 0.0001, "and shake, times its power")


func test_a_stronger_reaction_plays_its_cue_bigger() -> void:
	# The power rule (`play_cue`, S6): a reaction's cues differ in colour and power, and power is
	# times every flash's size. Shatter (1.3) against stillness (0.9), the same parts.
	var strong: CueBase = _feel.cue_of(&"reaction_shatter")
	var weak: CueBase = _feel.cue_of(&"reaction_stillness")
	check(strong.power > weak.power, "shatter is the stronger")
	_bus.reaction_triggered.emit(0, &"shatter", Vector2.ZERO, -1)
	var big: int = _feel.flash_info(&"ring_out")["zoom"] as int
	_bus.reaction_triggered.emit(1, &"stillness", Vector2(80.0, 0.0), -1)
	var small: int = _feel.flash_info(&"ring_out")["zoom"] as int
	check(big > small, "its ring is the bigger (%d, %d)" % [big, small])
	check_equal(big, 4, "shatter's ring as before the cues (2.9 x 1.3, rounded)")
	check_equal(small, 3, "stillness's ring as before the cues (2.9 x 0.9, rounded)")


func test_a_repeated_reaction_shows_again_without_its_weight() -> void:
	_bus.reaction_triggered.emit(0, &"thaw", Vector2.ZERO, -1)
	var shake: float = _feel.trauma()
	var rings: int = _feel.flashes_of(&"ring_out")
	_bus.reaction_triggered.emit(0, &"thaw", Vector2(60.0, 0.0), -1)
	check_equal(_feel.flashes_of(&"ring_out"), rings + 1, "its looks every time")
	check(is_equal_approx(_feel.trauma(), shake), "its shake at most every REACTION_REPEAT seconds")


func test_a_reaction_with_no_cue_of_its_own_plays_the_plain_one() -> void:
	_bus.reaction_triggered.emit(0, &"steam", Vector2.ZERO, -1)
	var plain: CueBase = _feel.cue_of(CueBase.REACTION_CUE)
	check(plain != null, "there is a plain reaction cue")
	check_equal(_feel.flash_info(&"ring_out")["core"], plain.color, "its ring in the plain cue's colour")


func test_the_puff_is_bigger_than_a_hit_and_the_ring_ends() -> void:
	_bus.damage_dealt.emit(0, null, 5, Vector2(50.0, 0.0))
	var hit: int = _feel.flash_info(&"puff")["zoom"] as int
	_bus.reaction_triggered.emit(0, &"shatter", Vector2.ZERO, -1)
	check((_feel.flash_info(&"puff")["zoom"] as int) > hit, "a reaction's puff is bigger than a hit's")
	check_equal(_feel.flashes_of(&"ring_out"), 1, "with a ring")
	for i in 40:
		_feel.step(STEP)
	check_equal(_feel.live_flashes(), 0, "ring and puff end")


func test_four_players_reacting_at_once_stay_inside_the_effect_slots() -> void:
	for player in 4:
		_bus.reaction_triggered.emit(player, &"shatter", Vector2(float(player) * 20.0, 0.0), -1)
	check_equal(_feel.flashes_of(&"puff"), 4, "four puffs")
	check(_feel.live_flashes() <= _feel.effect_slots, "inside the effect slots")


func test_a_status_ends_with_combats() -> void:
	var enemy: Enemy = _enemy()
	Actor.set_place_of(enemy, Vector2(40.0, 30.0))
	_status_on(enemy, &"burn")
	_feel.step(STEP)
	check_equal(_feel.live_statuses(), 1, "one status")
	check_equal(_feel.live_flashes(), 0, "and no glow of its own: the things on its body are its look's (test_status_looks.gd)")
	_combat.left.clear()
	for i in 4:
		_feel.step(STEP)
	check_equal(_feel.live_statuses(), 0, "it ends when the status does")


func test_a_frozen_enemy_wins_over_its_other_statuses() -> void:
	var enemy: Enemy = _enemy()
	_combat.left[enemy.get_instance_id()] = {&"burn": 2.0, &"freeze": 1.0}
	_bus.status_applied.emit(0, enemy, &"freeze")
	check_equal(_feel.status_shown(enemy), &"freeze", "freeze first")


func test_a_status_shows_through_a_hit() -> void:
	var enemy: Enemy = _enemy()
	_status_on(enemy, &"hex")
	check_equal(_feel.live_statuses(), 1, "shown")
	_bus.damage_dealt.emit(0, enemy, 3, Vector2.ZERO)
	_feel.step(STEP * 0.1)
	check_equal(_feel.live_statuses(), 1, "its particles go on while the sprite flashes")


func test_a_sprite_with_its_own_material_still_shows_a_status() -> void:
	var enemy: Enemy = _enemy()
	(enemy.get_node("Sprite") as Sprite2D).material = ShaderMaterial.new()
	_status_on(enemy, &"burn")
	check_equal(_feel.live_statuses(), 1, "an own material is not the hit flash")


func test_a_freed_enemy_loses_its_overlay() -> void:
	var enemy: Enemy = _enemy()
	_status_on(enemy, &"gust")
	enemy.free()
	_feel.step(STEP)
	check_equal(_feel.live_statuses(), 0, "no overlay for a freed enemy")


func test_a_crowd_of_statuses_stays_inside_the_slots() -> void:
	for i in FeelScript.STATUS_SLOTS + 8:
		_status_on(_enemy(), &"burn", i % 4)
	check(_feel.live_statuses() <= FeelScript.STATUS_SLOTS, "no more statuses than slots")


func test_without_combat_there_are_no_overlays() -> void:
	_feel.combat = null
	var enemy: Enemy = _enemy()
	_bus.status_applied.emit(0, enemy, &"burn")
	check_equal(_feel.live_statuses(), 0, "nothing to read, nothing shown")


func test_a_status_is_shown_as_its_element_card() -> void:
	for id: StringName in [&"burn", &"chill", &"gust", &"hex", &"static", &"soak"]:
		var card: Array = _feel._status_card(id)
		check(not card.is_empty() and card[ElementBase.STATUS_LOOK_STATUS] == id, "%s is the status of a card" % id)
	check(_feel._status_card(&"chill")[ElementBase.STATUS_LOOK_CARD] == &"frost", "chill is frost's")
	check(_feel._status_card(&"freeze") == _feel._status_card(&"chill"), "freeze, which no element puts on, is shown as the chill it deepens from (frost)")
	check(_feel._status_card(&"nothing").is_empty(), "an unknown status has no card")
	var enemy: Enemy = _enemy()
	_status_on(enemy, &"nothing")
	check_equal(_feel.live_statuses(), 0, "and shows nothing")
