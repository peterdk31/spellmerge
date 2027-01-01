extends "res://tests/support/suite.gd"
## Tests for the trigger events of the staffs (B2a): on block, on kill, on cast, on wall, on hurt
## and on reaction fire their payload from where the event happened, each shot only as often as
## its trigger allows. It runs a real projectile manager and event bus,
## stepped by hand, with cards built in code, and a table of four wizards at actor ids 0-3.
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


const LAST_WORD: SigilBase = preload("res://content/sigils/last_word/last_word.tres")
var _fake: FakeRegistry
var _spells: SpellsScript
var _mgr: ManagerScript
var _bus: EventsScript
## Every projectile_hit as [caster, target, position, tag, hit profile at that moment].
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
	# Connected after Spells, as Combat is: it sees the profile Spells left the hit.
	_bus.projectile_hit.connect(func(caster: int, target: Node, at: Vector2, tag: int, shot: int) -> void: _hits.append([caster, target, at, tag, _spells.hit_profile(tag, shot)]))
	_carrier_card(&"bolt", 300.0, 1.0)
	_carrier_card(&"short", 300.0, 0.1)
	var rune: CarrierCard = _carrier_card(&"rune", 0.0, 10.0)
	# The probe: a shot that does not move marks where a payload fires (a placed rune would
	# appear a step ahead of it, rules R4 F3).
	rune.carrier = &"atom"
	rune.radius = 6.0
	var fire: ElementBase = ElementBase.new()
	fire.status_id = &"burn"
	fire.status_duration = 3.0
	fire.tint = Color(0.88, 0.35, 0.18)
	_put(fire, &"fire")
	var frost: ElementBase = ElementBase.new()
	frost.status_id = &"chill"
	frost.status_duration = 2.0
	_put(frost, &"frost")
	_modifier(&"shield", ModifierBase.Behaviour.SHIELD, 1.0)
	_modifier(&"bounce", ModifierBase.Behaviour.BOUNCE, 1.0)
	var beam: CarrierCard = _carrier_card(&"beam", 0.0, 0.1)
	beam.carrier = &"beam"
	beam.ray_length = 200.0
	var pierce := ModifierBase.new()
	pierce.extra_pierce = 1
	_put(pierce, &"pierce")
	_trigger(&"on_block", TriggerBase.Event.BLOCK)
	_trigger(&"on_kill", TriggerBase.Event.KILL)
	_trigger(&"on_cast", TriggerBase.Event.CAST)
	_trigger(&"on_wall", TriggerBase.Event.WALL)
	_trigger(&"on_hurt", TriggerBase.Event.HURT)
	_trigger(&"on_reaction", TriggerBase.Event.REACTION)
	_trigger(&"on_recast", TriggerBase.Event.RECAST)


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


func _modifier(id: StringName, behaviour: ModifierBase.Behaviour, strength: float) -> void:
	var modifier := ModifierBase.new()
	modifier.behaviour = behaviour
	modifier.behaviour_strength = strength
	_put(modifier, id)


func _trigger(id: StringName, event: TriggerBase.Event) -> void:
	var trigger := TriggerBase.new()
	trigger.event = event
	_put(trigger, id)


## Builds `cards` as `caster`'s staff 0; returns the tag of the payload's first spell (node 1).
func _build(caster: int, cards: Array[StringName]) -> int:
	StaffKit.build(_spells, caster, 0, cards)
	return _spells.current_tag(caster, 0, 1)


## A body at `position`, the body of the actor `owner_actor` (none: -1).
func _target(position: Vector2, layer: int = ManagerScript.LAYER_ENEMY, owner_actor: int = EventsScript.NO_PLAYER) -> Node2D:
	var node := Node2D.new()
	root.add_child(node)
	node.global_position = position
	own(node)
	_mgr.add_target(node, 10.0, layer, owner_actor)
	return node


func _tick(steps: int) -> void:
	for i in steps:
		_mgr.step(DT)
		_spells.step(DT)


func _slots(tag: int) -> Array[int]:
	var found: Array[int] = []
	for slot in _mgr.get_cap():
		if _mgr.is_alive(slot) and _mgr.get_tag_of(slot) == tag:
			found.append(slot)
	return found


func _cast(caster: int, direction: Vector2 = Vector2.RIGHT) -> void:
	_spells.cast_staff(caster, 0, Vector2.ZERO, direction, 10.0)


## The first live shot of `tag` (the carrier's), or -1.
func _first(tag: int) -> int:
	var found: Array[int] = _slots(tag)
	return -1 if found.is_empty() else found[0]


func test_on_cast_fires_at_once_from_the_caster() -> void:
	var held: int = _build(0, [&"on_cast", &"bolt", &"rune"])
	_spells.cast_staff(0, 0, Vector2(30, 40), Vector2.RIGHT, 10.0)
	var runes: Array[int] = _slots(held)
	check_equal(runes.size(), 1, "the payload is there before a single step")
	check(runes.size() == 1 and _mgr.get_position_of(runes[0]).is_equal_approx(Vector2(30, 40)), "from the caster")
	check_equal(_slots(_spells.current_tag(0, 0, 0)).size(), 1, "and the carrier flew as well")


func test_on_wall_fires_at_a_wall_only() -> void:
	var walls: Array[Rect2] = [Rect2(100, -50, 50, 100)]
	_mgr.set_walls(walls)
	var held: int = _build(0, [&"on_wall", &"short", &"rune"])
	_cast(0)
	_tick(20)
	check_equal(_spells.live_shots(held), 0, "a shot that runs out of life in the open does not fire it")
	held = _build(0, [&"on_wall", &"bolt", &"rune"])
	_tick(90)
	_cast(0)
	_tick(30)
	var runes: Array[int] = _slots(held)
	check_equal(runes.size(), 1, "a shot that hits the wall fires it once")
	check(runes.size() == 1 and _mgr.get_position_of(runes[0]).x < 100.0, "in front of the wall")


## Two walls, at x = 60 and x = -60: a bolt cast right with one bounce meets the first, turns,
## and ends on the second.
func _two_walls() -> void:
	_mgr.set_walls([Rect2(60, -50, 20, 100), Rect2(-80, -50, 20, 100)] as Array[Rect2])


func test_on_wall_fires_at_every_bounce_and_at_the_last_wall() -> void:
	_two_walls()
	var held: int = _build(0, [&"bounce", &"on_wall", &"bolt", &"rune"])
	_cast(0)
	_tick(60)
	var runes: Array[int] = _slots(held)
	check_equal(runes.size(), 2, "one at the bounce, one where it ended")
	var xs: Array[float] = []
	for slot in runes:
		xs.append(_mgr.get_position_of(slot).x)
	xs.sort()
	check(xs.size() == 2 and xs[0] > -60.0 and xs[0] < -50.0 and xs[1] < 60.0 and xs[1] > 50.0, "in front of each wall (%s)" % str(xs))


func test_on_wall_sends_a_bounced_payload_the_way_the_shot_goes_on() -> void:
	_mgr.set_walls([Rect2(60, -50, 20, 100)] as Array[Rect2])
	var held: int = _build(0, [&"bounce", &"on_wall", &"bolt", &"short"])
	_cast(0)
	var shots: Array[int] = []
	for _i in 30:
		_tick(1)
		shots = _slots(held)
		if not shots.is_empty():
			break
	check_equal(shots.size(), 1, "the payload flies")
	check(shots.size() == 1 and _mgr.get_velocity_of(shots[0]).x < 0.0, "back off the wall, as the bolt does")


func test_a_beam_fires_on_wall_where_it_meets_one() -> void:
	_mgr.set_walls([Rect2(100, -50, 20, 100)] as Array[Rect2])
	var held: int = _build(0, [&"on_wall", &"beam", &"rune"])
	_cast(0)
	var runes: Array[int] = _slots(held)
	check_equal(runes.size(), 1, "at once, where it stops")
	check(runes.size() == 1 and absf(_mgr.get_position_of(runes[0]).x - 100.0) < 8.0, "at the wall (%s)" % (str(_mgr.get_position_of(runes[0])) if runes.size() == 1 else ""))
	_tick(30)
	check_equal(_slots(held).size(), 1, "a 0.1 s beam has one tick, so once")


func test_a_bouncing_beam_fires_on_wall_at_its_turn_and_its_end() -> void:
	_two_walls()
	var held: int = _build(0, [&"bounce", &"on_wall", &"beam", &"rune"])
	_cast(0)
	var runes: Array[int] = _slots(held)
	check_equal(runes.size(), 2, "at the turn and where it ends, on the other wall")
	var xs: Array[float] = []
	for slot in runes:
		xs.append(_mgr.get_position_of(slot).x)
	xs.sort()
	check(xs.size() == 2 and xs[0] < -50.0 and xs[1] > 50.0, "at both walls (%s)" % str(xs))


func test_on_block_fires_where_the_shield_stopped_the_shot() -> void:
	var held: int = _build(0, [&"shield", &"on_block", &"bolt", &"rune"])
	_cast(0, Vector2.RIGHT)
	_mgr.spawn(EventsScript.NO_PLAYER, Vector2(160, 0), Vector2(-100, 0), 3.0, 3.0, ManagerScript.LAYER_PLAYER, 0, 0)
	_mgr.spawn(EventsScript.NO_PLAYER, Vector2(200, 0), Vector2(-100, 0), 3.0, 3.0, ManagerScript.LAYER_PLAYER, 0, 0)
	_tick(60)
	check_equal(_slots(held).size(), 1, "one block, one payload (a shield of one charge)")


func test_on_block_fires_at_every_block_of_a_bigger_shield() -> void:
	_modifier(&"shield2", ModifierBase.Behaviour.SHIELD, 2.0)
	var held: int = _build(0, [&"shield2", &"on_block", &"bolt", &"rune"])
	_cast(0, Vector2.RIGHT)
	_mgr.spawn(EventsScript.NO_PLAYER, Vector2(160, 0), Vector2(-100, 0), 3.0, 3.0, ManagerScript.LAYER_PLAYER, 0, 0)
	_mgr.spawn(EventsScript.NO_PLAYER, Vector2(200, 0), Vector2(-100, 0), 3.0, 3.0, ManagerScript.LAYER_PLAYER, 0, 0)
	_tick(60)
	check_equal(_slots(held).size(), 2, "two blocks of a two-charge shield, two payloads")


func test_a_beam_on_kill_fires_at_every_kill() -> void:
	var beam: CarrierCard = _carrier_card(&"beam", 0.0, 0.1)
	beam.carrier = &"beam"
	beam.ray_length = 300.0
	beam.pierce = 3
	_bus.projectile_hit.connect(func(player: int, target: Node, at: Vector2, tag: int, shot: int) -> void:
		_bus.kill_landed.emit(player, target, at, tag, shot))
	_target(Vector2(100, 0))
	_target(Vector2(150, 0))
	var killed: int = _build(0, [&"on_kill", &"beam", &"rune"])
	_cast(0)
	_tick(30)
	# The payload is a still probe born on each target: it never hits the body it was born on
	# (`ProjectileManager.exclude`), so count the probes.
	check(_hits.size() >= 2, "the beam hit both targets")
	check_equal(_slots(killed).size(), 2, "a beam that kills two targets fires its on kill twice")


func test_on_kill_and_on_reaction_fire_from_the_hit() -> void:
	# What combat does: tell about the kill and the reaction while the hit is being sent.
	_bus.projectile_hit.connect(func(player: int, target: Node, at: Vector2, tag: int, shot: int) -> void:
		if player == 0:
			_bus.kill_landed.emit(player, target, at, tag, shot)
		else:
			_bus.reaction_landed.emit(player, &"steam", target, at, tag, shot))
	_target(Vector2(100, 0))
	var killed: int = _build(0, [&"on_kill", &"bolt", &"rune"])
	# A hit with no element sets off no reaction (rules R2b): the bolt carries fire.
	var reacted: int = _build(1, [&"on_reaction", &"fire", &"bolt", &"rune"])
	_cast(0)
	_spells.cast_staff(1, 0, Vector2.ZERO, Vector2.RIGHT, 10.0)
	_tick(30)
	# The payload is a still probe born on the target (which it never hits: count the probes).
	var from_kill: Array[int] = _slots(killed)
	check_equal(from_kill.size(), 1, "on kill fired once")
	for slot in from_kill:
		check(absf(_mgr.get_position_of(slot).x - 100.0) < 20.0, "on kill fired from the target")
	check_equal(_slots(reacted).size(), 1, "on reaction fired once")


func test_a_staff_with_the_last_word_casts_the_spell_again_kill_after_kill() -> void:
	# The Last Word (`CardGraft.again`): a spell that kills is cast again from where the foe fell, on along its way, its
	# infusion with it, and so is that one, until one kills nothing.
	_bus.projectile_hit.connect(func(player: int, target: Node, at: Vector2, tag: int, shot: int) -> void:
		(target as Node2D).global_position = Vector2(0, 5000)
		_bus.kill_landed.emit(player, target, at, tag, shot))
	var foes: int = 7
	for n in foes:
		_target(Vector2(100 + 100 * n, 0))
	_build_again(0, [&"fire", &"bolt"] as Array[StringName])
	var paid: Array[float] = []
	_bus.mana_spend_requested.connect(func(_caster: int, _staff: int, amount: float) -> void: paid.append(amount))
	check(_spells.cast_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, 10.0) > 0.0, "the cast itself is paid")
	_tick(600)
	check_equal(paid, [] as Array[float], "what a kill casts asks for no mana")
	check_equal(_hits.size(), foes, "one cast went from kill to kill through all %d" % foes)
	for hit: Array in _hits:
		check_equal((hit[4] as HitProfile).status_id, &"burn", "each with the spell's own infusion")
	_tick(120)
	check_equal(_mgr.get_count(), 0, "and the last one, killing nothing, was the last")


## `caster`'s staff 0 of `cards` with the Last Word on it (content/sigils/last_word): its On Kill casts the whole spell again.
func _build_again(caster: int, cards: Array[StringName]) -> void:
	var shaping: StaffShaping = StaffShaping.of([LAST_WORD] as Array[SigilBase])
	_spells.install_staff(caster, 0, _spells.compile_staff(cards, StaffKit.plain_staff(3), 1.0, -1, PackedInt32Array(), [] as Array[RelicBase], false, shaping))


func test_a_spell_that_hits_at_once_casts_itself_again_once_a_step() -> void:
	# A beam kills inside its own cast: cast again there and then, a whole row of foes would fall in one
	# step, each cast inside the one before it.
	_bus.projectile_hit.connect(func(player: int, target: Node, at: Vector2, tag: int, shot: int) -> void:
		_bus.kill_landed.emit(player, target, at, tag, shot))
	var foes: int = 9
	for n in foes:
		_target(Vector2(60 + 40 * n, 0))
	_build_again(0, [&"beam"] as Array[StringName])
	_cast(0)
	check_equal(_spells.fires_made, 0, "nothing of it inside the cast")
	for step in 30:
		var made: int = _spells.fires_made
		_tick(1)
		check(_spells.fires_made - made <= 1, "step %d: %d casts" % [step, _spells.fires_made - made])
	check(_spells.fires_made >= foes - 1, "and on along the row, a step at a time (%d)" % _spells.fires_made)


func test_a_held_spell_cast_again_ends_with_the_hold() -> void:
	_modifier(&"hold", ModifierBase.Behaviour.HOLD, 1.0)
	_bus.projectile_hit.connect(func(player: int, target: Node, at: Vector2, tag: int, shot: int) -> void:
		(target as Node2D).global_position = Vector2(0, 5000)
		_bus.kill_landed.emit(player, target, at, tag, shot))
	for n in 4:
		_target(Vector2(60 + 40 * n, 0))
	_build_again(0, [&"hold", &"beam"] as Array[StringName])
	_cast(0)
	_tick(30)
	check(_spells.is_holding(0, 0), "held")
	_cast(0)
	_tick(2)
	check(not _spells.is_holding(0, 0), "let go")
	var heard: int = _hits.size()
	_target(Vector2(50, 0))
	_target(Vector2(90, 0))
	_target(Vector2(140, 0))
	_tick(60)
	check_equal(_hits.size(), heard, "nothing of it is left, where a foe fell either")


func test_only_a_foe_s_end_casts_the_spell_again() -> void:
	_build_again(0, [&"bolt"] as Array[StringName])
	_cast(0)
	_tick(1)
	var tag: int = _spells.current_tag(0, 0)
	_spells.actors = _mgr.actors
	for team: int in [ActorSeats.ActorsScript.TEAM_WORLD, _mgr.actors.team_of(0), ActorSeats.ActorsScript.TEAM_ENEMIES]:
		var fallen := own(Actor.new()) as Actor
		fallen.idle_team = team
		var made: int = _spells.fires_made
		_bus.kill_landed.emit(0, fallen, Vector2(50, 0), tag, -1)
		_tick(2)
		check_equal(_spells.fires_made - made, 1 if team == ActorSeats.ActorsScript.TEAM_ENEMIES else 0, "team %d: a prop's or a friend's end is no kill of it" % team)


func test_a_trigger_that_does_not_match_stays_quiet() -> void:
	var held: int = _build(0, [&"on_kill", &"bolt", &"rune"])
	var carrier: int = _spells.current_tag(0, 0, 0)
	_cast(0)
	var slot: int = _first(carrier)
	_bus.reaction_landed.emit(0, &"steam", null, Vector2(10, 0), carrier, -1)
	_bus.shot_blocked.emit(0, Vector2(10, 0), carrier, -1)
	_bus.kill_landed.emit(0, null, Vector2(10, 0), 77, -1)
	_bus.projectile_expired.emit(0, Vector2(10, 0), carrier, -1)
	check(slot >= 0, "the carrier flew")
	check_equal(_spells.live_shots(held), 0, "no other event, a bad tag or a null target fired the kill payload")


func test_on_hurt_fires_from_the_hurt_actor_for_each_live_carrier_every_time() -> void:
	var long_held: int = _build(0, [&"on_hurt", &"bolt", &"rune"])
	_cast(0)
	_tick(2)
	_bus.actor_hurt.emit(1, 3, Vector2(5, 5), 0, &"hit")
	check_equal(_slots(long_held).size(), 0, "another actor's pain fires nothing")
	_bus.actor_hurt.emit(0, 3, Vector2(5, 5), 0, &"hit")
	var runes: Array[int] = _slots(long_held)
	check_equal(runes.size(), 1, "the caster's pain fires the payload")
	check(runes.size() == 1 and _mgr.get_position_of(runes[0]).is_equal_approx(Vector2(5, 5)), "from the hurt actor")
	_tick(1)
	_bus.actor_hurt.emit(0, 3, Vector2(5, 5), 0, &"hit")
	check_equal(_slots(long_held).size(), 2, "a second time")
	_tick(1)
	_bus.actor_hurt.emit(0, 3, Vector2(5, 5), 0, &"hit")
	check_equal(_slots(long_held).size(), 3, "and a third: no count stops it")


func test_on_hurt_stops_when_the_carrier_is_gone() -> void:
	var held: int = _build(0, [&"on_hurt", &"short", &"rune"])
	_cast(0)
	_tick(20)
	_bus.actor_hurt.emit(0, 3, Vector2(5, 5), 0, &"hit")
	check_equal(_spells.live_shots(held), 0, "an expired carrier fires nothing")


## A new press of staff 0 of `caster`, as the caster's input sends it: its live `on recast`
## carriers first, then the cast (refused while the staff is busy).
func _press(caster: int) -> void:
	_spells.press_staff(caster, 0, Vector2.ZERO, Vector2.RIGHT, 10.0)


func test_on_recast_fires_from_each_live_carrier_when_its_staff_is_pressed_again() -> void:
	# A slow shot that lasts past three presses.
	_carrier_card(&"long", 60.0, 3.0)
	var payload: int = _build(0, [&"on_recast", &"long", &"rune"])
	var carrier: int = _spells.current_tag(0, 0, 0)
	_press(0)
	_tick(32)
	check_equal(_slots(payload).size(), 0, "one press fires nothing")
	var first: int = _first(carrier)
	var was: Vector2 = _mgr.get_position_of(first) if first >= 0 else Vector2.INF
	_press(0)
	var fired: Array[int] = _slots(payload)
	check_equal(fired.size(), 1, "the second press fires the first shot's payload, not its own shot's")
	check(fired.size() == 1 and _mgr.get_position_of(fired[0]).is_equal_approx(was), "from where the first shot was")
	_tick(32)
	_press(0)
	check_equal(_slots(payload).size(), 3, "a third press fires both shots still in the air")


func test_on_recast_fires_while_the_staff_is_still_busy() -> void:
	var payload: int = _build(0, [&"on_recast", &"bolt", &"rune"])
	var carrier: int = _spells.current_tag(0, 0, 0)
	_press(0)
	_tick(3)
	_press(0)
	check_equal(_slots(payload).size(), 1, "a press in the wind-down sets it off, though it casts nothing")
	check_equal(_slots(carrier).size(), 1, "and no second bolt left")


func test_a_cast_alone_is_no_recast() -> void:
	_carrier_card(&"long", 60.0, 3.0)
	var payload: int = _build(0, [&"on_recast", &"long", &"rune"])
	_cast(0)
	_tick(32)
	_cast(0)
	check_equal(_slots(payload).size(), 0, "a held button's repeat casts, it does not set anything off")


func test_on_recast_hears_only_its_own_staff() -> void:
	var payload: int = _build(0, [&"on_recast", &"bolt", &"rune"])
	StaffKit.build(_spells, 0, 1, [&"bolt"] as Array[StringName])
	StaffKit.build(_spells, 1, 0, [&"bolt"] as Array[StringName])
	_press(0)
	_tick(3)
	_spells.press_staff(0, 1, Vector2.ZERO, Vector2.RIGHT, 10.0)
	_press(1)
	check_equal(_slots(payload).size(), 0, "another staff of its caster, or another caster, sets nothing off")


func test_on_recast_fires_nothing_once_the_carrier_is_gone() -> void:
	var payload: int = _build(0, [&"on_recast", &"short", &"rune"])
	_press(0)
	_tick(32)
	_press(0)
	check_equal(_slots(payload).size(), 0, "an expired carrier fires nothing")


func test_a_carrier_that_hits_nothing_fires_on_kill_from_its_blast() -> void:
	# A field hits nothing itself, but its blast's area hit carries its tag, so a kill by it is the
	# field's: `on kill` on a field is kept when it has a blast (rules R2b).
	var field: CarrierCard = _carrier_card(&"field", 0.0, 0.1)
	field.carrier = &"field"
	_modifier(&"blast", ModifierBase.Behaviour.BLAST, 24.0)
	StaffKit.build(_spells, 0, 0, [&"on_kill", &"blast", &"field", &"rune"])
	var carrier: int = _spells.current_tag(0, 0, 0)
	var held: int = _spells.current_tag(0, 0, 1)
	_bus.kill_landed.emit(0, null, Vector2(40, 0), carrier, -1)
	check_equal(_slots(held).size(), 1, "a kill under the field's tag fires its payload")
	var bare: CompiledStaff = _spells.compile_staff([&"on_kill", &"field", &"rune"] as Array[StringName], null)
	check(bare.wasted.has(0), "without a blast it is wasted: %s" % bare.wasted)


func test_a_swing_fires_on_hit() -> void:
	# A cell of the trigger table (rules R2b) observed: a swing's sweep hits under its own tag.
	var swing: CarrierCard = _carrier_card(&"swing", 0.0, 0.1)
	swing.carrier = &"swing"
	swing.ray_length = 40.0
	swing.arc = 120.0
	_trigger(&"on_hit", TriggerBase.Event.HIT)
	_target(Vector2(25, 0))
	var struck: int = _build(1, [&"on_hit", &"swing", &"rune"])
	_cast(1)
	_tick(20)
	# The payload is a still probe born on the target (which it never hits: count the probes).
	check_equal(_slots(struck).size(), 1, "the swing's on hit fired")
