extends "res://tests/support/suite.gd"
## Tests for the live-carrier clock (rules R4d, owner 2026-10-29): every carrier that lasts keeps
## a timer and hears `on hurt` while it lives, and fires from where it is now (a shot, a beam's
## tip, a body, the caster's body during a dash; from a body, along its aim now); the first timer tick and the
## first arc zap come after the interval or half the carrier's life, whichever is shorter. It
## runs a real projectile manager and event bus, stepped by hand, with cards built in code.
const StaffKit := preload("res://tests/support/staff_kit.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")

const DT: float = 1.0 / 60.0


class FakeRegistry:
	extends Node
	var items: Dictionary = {}

	func get_resource(_folder: StringName, id: StringName) -> Resource:
		return items.get(id)


var _fake: FakeRegistry
var _spells: SpellsScript
var _mgr: ManagerScript
var _bus: EventsScript
## Every projectile_hit as [tag, position].
var _hits: Array = []


func before_each() -> void:
	_fake = own(FakeRegistry.new()) as FakeRegistry
	_bus = own(EventsScript.new()) as EventsScript
	_mgr = own(ManagerScript.new()) as ManagerScript
	_mgr.events = _bus
	_mgr.set_cap(512)
	_mgr.actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	_spells = own(SpellsScript.new()) as SpellsScript
	_spells.registry = _fake
	_spells.bind(_mgr, _bus)
	_hits.clear()
	_bus.projectile_hit.connect(func(_caster: int, _target: Node, at: Vector2, tag: int, _shot: int) -> void: _hits.append([tag, at]))
	# A shot of 0.4 s, as short as a nova's.
	_carrier_card(&"short", 300.0, 0.4)
	var rune: CarrierCard = _carrier_card(&"rune", 0.0, 10.0)
	# The probe: a shot that does not move marks where a payload fires (a placed rune would
	# appear a step ahead of it, rules R4 F3).
	rune.carrier = &"atom"
	rune.radius = 6.0
	var beam: CarrierCard = _carrier_card(&"beam", 0.0, 0.4)
	beam.carrier = &"beam"
	beam.ray_length = 200.0
	var totem := ModifierBase.new()
	totem.behaviour = ModifierBase.Behaviour.TOTEM
	totem.behaviour_strength = 1.0
	_put(totem, &"totem")
	var dash: CarrierCard = _carrier_card(&"dash", 100.0, 0.4)
	dash.carrier = &"dash"
	dash.ray_length = 40.0
	var arc := ModifierBase.new()
	arc.behaviour = ModifierBase.Behaviour.ZAP
	arc.behaviour_strength = 2.0
	arc.behaviour_reach = 60.0
	_put(arc, &"zap")
	var timer := TriggerBase.new()
	timer.event = TriggerBase.Event.TIMER
	timer.wind_up = 0.5
	_put(timer, &"on_timer")
	var second := TriggerBase.new()
	second.event = TriggerBase.Event.TIMER
	second.wind_up = 0.5
	_put(second, &"on_timer_2")
	var hurt := TriggerBase.new()
	hurt.event = TriggerBase.Event.HURT
	_put(hurt, &"on_hurt")


func _put(component: SpellComponent, id: StringName) -> void:
	component.id = id
	component.display_name = String(id).capitalize()
	component.complexity = 1
	_fake.items[id] = component


func _carrier_card(id: StringName, speed: float, lifetime: float) -> CarrierCard:
	var carrier_card := CarrierCard.new()
	carrier_card.base_damage = 5
	carrier_card.speed = speed
	carrier_card.lifetime = lifetime
	carrier_card.mana_cost = 2.0
	_put(carrier_card, id)
	return carrier_card


## Builds `cards` as wizard 0's staff 0 and checks none is wasted.
func _build(cards: Array[StringName]) -> void:
	var built: CompiledStaff = StaffKit.compile(_spells, cards)
	check(built.wasted.is_empty(), "%s wastes nothing: %s" % [cards, built.wasted])
	StaffKit.build(_spells, 0, 0, cards)


func _tick(steps: int) -> void:
	for i in steps:
		_mgr.step(DT)
		_spells.step(DT)


func _cast() -> void:
	_spells.cast_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, 10.0)


## Where the live runes (the payloads here) are.
func _runes() -> Array[Vector2]:
	var found: Array[Vector2] = []
	for slot in _mgr.get_cap():
		if not _mgr.is_alive(slot):
			continue
		var spell: CompiledSpell = _spells.profile(_mgr.get_tag_of(slot))
		if spell != null and spell.carrier_card_id == &"rune":
			found.append(_mgr.get_position_of(slot))
	return found


func test_a_timer_on_a_short_shot_ticks_at_half_its_life() -> void:
	_build([&"on_timer", &"short", &"rune"])
	_cast()
	_tick(11)
	check_equal(_runes().size(), 0, "no tick before 0.2 s")
	_tick(2)
	var runes: Array[Vector2] = _runes()
	check_equal(runes.size(), 1, "a 0.4 s shot ticks once, at half its life (the interval is 0.5 s)")
	# 120 px of reach; a shot that bursts out and slows (SpellLimits.SHOT_SPEED_*) has gone about
	# 0.76 of it at half its life.
	check(runes.size() == 1 and absf(runes[0].x - 91.0) < 8.0, "from where the shot is then (%s)" % [runes])
	_tick(30)
	check_equal(_runes().size(), 1, "and only once: it ends before the next")


func test_an_arc_on_a_short_shot_zaps_before_it_ends() -> void:
	var target := Node2D.new()
	root.add_child(target)
	own(target)
	target.global_position = Vector2(60, 30)
	_mgr.add_target(target, 8.0, ManagerScript.LAYER_ENEMY)
	# Arc 2: every 0.5 s, so the 0.4 s shot zaps first at 0.2 s.
	_build([&"zap", &"short"])
	_cast()
	_tick(30)
	check_equal(_hits.size(), 1, "the shot zapped the body off its line once")


func test_a_timer_on_a_beam_fires_from_its_tip() -> void:
	_build([&"on_timer", &"beam", &"rune"])
	_cast()
	_tick(13)
	var runes: Array[Vector2] = _runes()
	check_equal(runes.size(), 1, "a 0.4 s beam ticks at 0.2 s")
	check(runes.size() == 1 and runes[0].distance_to(Vector2(200, 0)) < 2.0, "at its tip (%s)" % [runes])


func test_on_hurt_on_a_beam_fires_while_it_is_on() -> void:
	_build([&"on_hurt", &"beam", &"rune"])
	_cast()
	_tick(2)
	_bus.actor_hurt.emit(0, 3, Vector2(5, 5), 0, &"hit")
	var runes: Array[Vector2] = _runes()
	check_equal(runes.size(), 1, "the caster's pain fires the beam's payload")
	check(runes.size() == 1 and runes[0].is_equal_approx(Vector2(5, 5)), "from the hurt actor")
	_tick(30)
	_bus.actor_hurt.emit(0, 3, Vector2(5, 5), 0, &"hit")
	check_equal(_runes().size(), 1, "an ended beam hears nothing")


## Stands in for Entities: each entity asked for is the body `first + n` (n its order), its anchor
## where it was asked for, as Entities names the actor it made (`Spells.entity_body`). Returns the
## keys it was asked under (`Spells.entity_key`), filled as they come.
func _bodies_for_entities(first: int) -> Array[int]:
	var keys: Array[int] = []
	_bus.entity_spawn_requested.connect(func(_caster: int, _kind: StringName, at: Vector2, _seconds: float, _tag: int) -> void:
		var body: int = first + keys.size()
		keys.append(_spells.entity_key)
		_mgr.set_anchor(body, at)
		_spells.entity_body = body)
	return keys


func test_a_totem_casts_from_its_body_until_it_ends() -> void:
	_build([&"totem", &"rune"])
	_bodies_for_entities(5)
	var tag: int = _spells.current_tag(0, 0, 0)
	_spells.cast_staff(0, 0, Vector2(30, 40), Vector2.RIGHT, 10.0)
	_tick(31)
	var runes: Array[Vector2] = _runes()
	check_equal(runes.size(), 1, "a totem casts at its staff's pace (0.5 s here)")
	# It stands a step ahead of where it was cast.
	var stands: Vector2 = Vector2(30.0 + SpellLimits.TOTEM_AHEAD, 40.0)
	check(runes.size() == 1 and runes[0].is_equal_approx(stands), "from its body (%s)" % [runes])
	_bus.entity_ended.emit(0, &"totem", Vector2(30, 40), tag)
	_tick(60)
	check_equal(_runes().size(), 1, "an ended totem casts no more")


## Two totems of one staff share a tag: the one that ends takes its own rhythm with it, not the
## other's (Entities names its key, `Spells.entity_key`, as it sends the end).
func test_an_ended_totem_takes_only_its_own_rhythm() -> void:
	_build([&"totem", &"rune"])
	var keys: Array[int] = _bodies_for_entities(5)
	var tag: int = _spells.current_tag(0, 0, 0)
	_spells.cast_staff(0, 0, Vector2(30, 40), Vector2.RIGHT, 10.0)
	# Past the cast's delay; the first has cast twice by then.
	_tick(61)
	_spells.cast_staff(0, 0, Vector2(30, 140), Vector2.RIGHT, 10.0)
	check_equal(keys.size(), 2, "two totems asked for")
	if keys.size() != 2:
		return
	_spells.entity_key = keys[0]
	_bus.entity_ended.emit(0, &"totem", Vector2(30, 40), tag)
	_spells.entity_key = 0
	_tick(31)
	var later: Array[Vector2] = []
	for at in _runes():
		if at.y > 100.0:
			later.append(at)
	check_equal(_runes().size(), 3, "two of the first's before it ended, then one of the second's")
	check_equal(later.size(), 1, "the totem still standing casts from where it stands (%s)" % [_runes()])


func test_a_timer_on_a_dash_fires_from_the_caster_as_it_moves() -> void:
	_mgr.set_anchor(0, Vector2.ZERO)
	_build([&"on_timer", &"dash", &"rune"])
	_cast()
	_tick(6)
	_mgr.set_anchor(0, Vector2(15, 0))
	_tick(7)
	var runes: Array[Vector2] = _runes()
	check_equal(runes.size(), 1, "a 0.4 s dash ticks at 0.2 s")
	check(runes.size() == 1 and runes[0].is_equal_approx(Vector2(15, 0)), "from where the caster is then (%s)" % [runes])


## A payload fired from an actor's body goes the way that actor aims now (owner, 2026-11-02): the
## dash goes along +x, but the caster aims down when its timer ticks, so the shot flies down.
func test_a_timer_on_a_dash_fires_along_the_casters_aim_now() -> void:
	_mgr.set_anchor(0, Vector2.ZERO)
	_spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	_build([&"on_timer", &"dash", &"short"])
	_cast()
	_tick(6)
	_mgr.set_anchor(0, Vector2(15, 0))
	_spells.set_aim(0, Vector2(15, 0), Vector2.DOWN)
	_tick(7)
	var ways: Array[Vector2] = []
	for slot in _mgr.get_cap():
		if _mgr.is_alive(slot):
			var spell: CompiledSpell = _spells.profile(_mgr.get_tag_of(slot))
			if spell != null and spell.carrier_card_id == &"short":
				ways.append(_mgr.get_velocity_of(slot).normalized())
	check_equal(ways.size(), 1, "a 0.4 s dash ticks at 0.2 s")
	check(ways.size() == 1 and ways[0].dot(Vector2.DOWN) > 0.99, "its shot flies the way the caster aims now, not along the dash (%s)" % [ways])


## A caster that goes down mid-dash has its aim cleared (`clear_aim`, INF): the timer's payload
## keeps the dash's way. Regression: it flew along an infinite way.
func test_a_timer_on_a_dash_keeps_its_way_when_the_caster_goes_down() -> void:
	_mgr.set_anchor(0, Vector2.ZERO)
	_spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	_build([&"on_timer", &"dash", &"short"])
	_cast()
	_tick(6)
	_spells.clear_aim(0)
	_tick(7)
	var ways: Array[Vector2] = []
	for slot in _mgr.get_cap():
		if _mgr.is_alive(slot):
			var spell: CompiledSpell = _spells.profile(_mgr.get_tag_of(slot))
			if spell != null and spell.carrier_card_id == &"short":
				ways.append(_mgr.get_velocity_of(slot))
	check_equal(ways.size(), 1, "the dash ticked")
	check(ways.size() == 1 and ways[0].is_finite() and ways[0].normalized().dot(Vector2.RIGHT) > 0.99, "its shot flies along the dash's way (%s)" % [ways])


func test_on_hurt_on_a_dash_fires_only_while_it_moves() -> void:
	_mgr.set_anchor(0, Vector2.ZERO)
	_build([&"on_hurt", &"dash", &"rune"])
	_cast()
	_tick(2)
	_bus.actor_hurt.emit(0, 3, Vector2(5, 5), 0, &"hit")
	check_equal(_runes().size(), 1, "hurt during the dash fires")
	_tick(30)
	_bus.actor_hurt.emit(0, 3, Vector2(5, 5), 0, &"hit")
	check_equal(_runes().size(), 1, "after it, nothing")
