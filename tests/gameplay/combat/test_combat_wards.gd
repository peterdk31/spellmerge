extends "res://tests/support/suite.gd"
## Combat's wards (run loop RL7b, docs/milestones/run-loop.md, "Relics"): a body's wards (told by its
## Inventory's `relics_changed`, DERIVED in Combat) make the damage of their elements 0, from any
## source, while the hit still lands: its push, its status, `hit_landed` (of 0) and the actor's
## `damaged` (0 in the ward's element: its number is the ward's sign); `actor_hurt` (`on hurt`) only
## when some damage was left. A mixed hit loses only the warded share; burn's ticks, static's
## discharge and a reaction with the element in it are warded too; the spell still hurts the rest.
## The wards follow the bag: asked again as a body is registered and after a snapshot
## (`relics_asked`), forgotten as its row is freed. The same harness as test_combat_kit.gd.
const CombatScript := preload("res://gameplay/combat/combat.gd")
const EventsScript := preload("res://core/events/events.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const WizardScene := preload("res://content/wizard/base/wizard.tscn")
const SpellsScript := preload("res://core/spells/spells.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")

const STEP: float = 0.0625

var _bus: EventsScript
var _projectiles: ManagerScript
var _combat: CombatScript
var _spells: SpellsScript
var _actors: ActorSeats.ActorsScript
## The enemy actor the enemies' spells come from.
var _enemy_caster: int = -1
var _wizards: Array[Actor] = []
var _next_tag: int = 0
## Each event as an array of its arguments.
var _landed: Array = []
## The `card` of each `hit_landed`, in order.
var _cards: Array[StringName] = []
var _hurt: Array = []
var _kills: Array = []
var _reactions: Array = []
var _blocked: Array = []
var _healed: Array = []
var _applied: Array = []
var _cues: Array = []


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_projectiles = own(ManagerScript.new()) as ManagerScript
	_projectiles.events = _bus
	_actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	_projectiles.actors = _actors
	_enemy_caster = ActorSeats.enemy(_actors)
	_combat = own(CombatScript.new()) as CombatScript
	_combat.events = _bus
	_combat.projectiles = _projectiles
	_spells = own(SpellsScript.new()) as SpellsScript
	_spells.bind(_projectiles, _bus)
	_combat.spells = _spells
	_combat.actors = _actors
	_combat._ready()
	_wizards.clear()
	_next_tag = 0
	_cards.clear()
	for list: Array in [_landed, _hurt, _kills, _reactions, _blocked, _healed, _applied, _cues]:
		list.clear()
	_bus.hit_landed.connect(func(p: int, t: Node, a: int, _at: Vector2, k: StringName, _shot: int, card: StringName) -> void:
		_landed.append([p, t, a, k])
		_cards.append(card))
	_bus.actor_hurt.connect(func(p: int, a: int, _at: Vector2, tag: int, k: StringName) -> void: _hurt.append([p, a, tag, k]))
	_bus.kill_landed.connect(func(p: int, t: Node, _at: Vector2, tag: int, _shot: int) -> void: _kills.append([p, t, tag]))
	_bus.reaction_landed.connect(func(p: int, id: StringName, t: Node, _at: Vector2, tag: int, _shot: int) -> void: _reactions.append([p, id, t, tag]))
	_bus.shield_blocked.connect(func(p: int, _at: Vector2, tag: int) -> void: _blocked.append([p, tag]))
	_bus.heal_dealt.connect(func(p: int, t: Node, a: int, _at: Vector2) -> void: _healed.append([p, t, a]))
	_bus.status_applied.connect(func(p: int, t: Node, id: StringName) -> void: _applied.append([p, t, id]))
	_bus.cue_shown.connect(func(p: int, id: StringName, at: Vector2, dir: Vector2, _size: float, _tint: Color, _look: int) -> void: _cues.append([p, id, at, dir]))


## A wizard actor of seat `index` from the real scene (actors G7), in the tree at `at`.
func _wizard(index: int, at: Vector2) -> Actor:
	# The wizard opens its own actor as it enters the tree: give it the seat's id in the test
	# table (the lowest free one once the seat's is closed).
	_actors.close(_actors.actor_of_seat(index))
	var wizard := own(WizardScene.instantiate()) as Actor
	PlayerController.seat_wizard(wizard, index, null, [[], [], [], []])
	wizard.events = _bus
	wizard.combat = _combat
	wizard.projectiles = _projectiles
	wizard.spells = _spells
	wizard.actors = _actors
	wizard.position = at
	root.add_child(wizard)
	wizard.ticking = false
	# Its hurtbox registered it in Combat's seat slot.
	_wizards.append(wizard)
	return wizard


func _enemy(at: Vector2, health: float = 100.0) -> Node2D:
	var enemy := own(Node2D.new()) as Node2D
	enemy.position = at
	root.add_child(enemy)
	_combat.register_actor(enemy, health, 10.0)
	return enemy


## A spell tag of `caster` (actor 0, the wizard of seat 0, unless named) whose hit profile is `profile`.
func _tag(profile: HitProfile, caster: int = 0) -> int:
	_next_tag += 1
	var tag: int = SpellTag.make(caster, 0, _next_tag, 1)
	var spell := CompiledSpell.new()
	spell.hit = profile
	_spells._profiles[tag] = spell
	return tag


## Like `_tag`, for an enemy's spell (the unseated enemy actor `_enemy_caster`).
func _enemy_tag(profile: HitProfile) -> int:
	return _tag(profile, _enemy_caster)


func _profile(damage: int, kind: StringName = &"shot") -> HitProfile:
	var profile := HitProfile.new()
	profile.damage = damage
	profile.kind = kind
	return profile


func _run(seconds: float) -> void:
	for i in int(seconds / STEP):
		_combat.step(STEP)



const FIRE: int = 1
const FROST: int = 2
const LIGHTNING: int = 4

## Each `damaged` of the wizard of seat 0, as [amount, element].
var _damaged: Array = []


func _ward(body: Node2D, bits: int) -> void:
	_bus.relics_changed.emit(_combat.actor_of(body), RelicEffects.of_bits(bits))


func _elemental(damage: int, elements: Array[StringName], knockback: float = 0.0) -> HitProfile:
	var profile := _profile(damage)
	profile.element_ids = elements
	profile.element_id = elements[0]
	profile.knockback = knockback
	return profile


func test_the_ward_bits_are_relic_bases() -> void:
	check_equal(FIRE, RelicBase.bit_of(&"fire"), "fire")
	check_equal(FROST, RelicBase.bit_of(&"frost"), "frost")
	check_equal(LIGHTNING, RelicBase.bit_of(&"lightning"), "lightning")
	check_equal(CombatScript.BURN_WARDS, RelicBase.bit_of(&"fire"), "a burn's tick is fire")
	check_equal(CombatScript.DISCHARGE_WARDS, RelicBase.bit_of(&"lightning"), "a discharge is lightning")


func test_a_warded_hit_takes_nothing_but_still_lands() -> void:
	var wizard := _wizard(0, Vector2(100.0, 0.0))
	wizard.damaged.connect(func(_by: int, amount: float, element: StringName) -> void: _damaged.append([amount, element]))
	_ward(wizard, FIRE)
	check_equal(_combat.wards_of(wizard), FIRE, "Combat keeps the ward")
	var profile := _elemental(6, [&"fire"] as Array[StringName], 200.0)
	profile.status_id = &"burn"
	profile.status_duration = 2.0
	profile.status_strength = 1.0
	_bus.projectile_hit.emit(_enemy_caster, wizard, Vector2(90.0, 0.0) + wizard.hurtbox.offset, _enemy_tag(profile), -1)
	check_equal(wizard.health.health, wizard.health.max_health, "no health taken")
	check_equal(_combat.consume_knockback(wizard, 0.0), Vector2(200.0, 0.0), "the push lands")
	check(_combat.has_status(wizard, &"burn"), "the burn lands (the owner's answer S)")
	check_equal(_landed, [[_enemy_caster, wizard, 0, &"shot"]], "hit_landed is told, of 0")
	check_equal(_damaged, [[0.0, &"fire"]], "its actor hears a hit of 0 in the ward's element (its sign)")
	check(_hurt.is_empty(), "nothing hurt: no actor_hurt, so no on hurt")
	_run(1.0)
	check_equal(wizard.health.health, wizard.health.max_health, "its burn's ticks take nothing either")


func test_a_mixed_hit_loses_only_the_warded_share() -> void:
	var wizard := _wizard(0, Vector2(100.0, 0.0))
	_ward(wizard, FIRE)
	_bus.projectile_hit.emit(_enemy_caster, wizard, Vector2(90.0, 0.0), _enemy_tag(_elemental(8, [&"fire", &"frost"] as Array[StringName])), -1)
	check_equal(wizard.health.health, wizard.health.max_health - 4, "the frost half of 8")
	check_equal(_hurt.size(), 1, "it hurt: actor_hurt told")
	_ward(wizard, FIRE | FROST)
	_bus.projectile_hit.emit(_enemy_caster, wizard, Vector2(90.0, 0.0), _enemy_tag(_elemental(8, [&"fire", &"frost"] as Array[StringName])), -1)
	check_equal(wizard.health.health, wizard.health.max_health - 4, "both warded: nothing")


func test_plain_and_other_elements_are_not_warded() -> void:
	var wizard := _wizard(0, Vector2(100.0, 0.0))
	_ward(wizard, FIRE | FROST | LIGHTNING)
	_bus.projectile_hit.emit(_enemy_caster, wizard, Vector2(90.0, 0.0), _enemy_tag(_profile(3)), -1)
	check_equal(wizard.health.health, wizard.health.max_health - 3, "a plain spell hurts")
	_bus.projectile_hit.emit(_enemy_caster, wizard, Vector2(90.0, 0.0), _enemy_tag(_elemental(2, [&"void"] as Array[StringName])), -1)
	check_equal(wizard.health.health, wizard.health.max_health - 5, "void hurts")
	_combat.hit(_enemy_caster, wizard, 1.0)
	check_equal(wizard.health.health, wizard.health.max_health - 6, "a plain hit (contact) hurts")


func test_the_spell_still_hurts_everything_else() -> void:
	var wizard := _wizard(0, Vector2(100.0, 0.0))
	var enemy := _enemy(Vector2(300.0, 0.0))
	_ward(wizard, FIRE)
	var tag: int = _tag(_elemental(5, [&"fire"] as Array[StringName]))
	_bus.projectile_hit.emit(0, wizard, Vector2(90.0, 0.0), tag, -1)
	_bus.projectile_hit.emit(0, enemy, Vector2(290.0, 0.0), tag, -1)
	check_equal(wizard.health.health, wizard.health.max_health, "its own fire does not hurt it")
	check_equal(_combat.health_of(enemy), 95, "and burns the foe")


func test_a_discharge_into_a_lightning_warded_wizard_takes_nothing() -> void:
	var wizard := _wizard(0, Vector2(30.0, 12.0))
	var enemy := _enemy(Vector2.ZERO)
	_projectiles.step(STEP)
	_combat.apply_status(0, enemy, &"static", 5.0, 50.0)
	_combat.hit(0, enemy, 10)
	check_equal(wizard.health.health, wizard.health.max_health - 5, "unwarded, the wizard takes its half")
	_ward(wizard, LIGHTNING)
	_combat.apply_status(0, enemy, &"static", 5.0, 50.0)
	_combat.hit(0, enemy, 10)
	check_equal(wizard.health.health, wizard.health.max_health - 5, "warded, the arc takes nothing more")


func test_a_reaction_with_the_element_in_it_is_warded() -> void:
	# Overload (burn and lightning) is fire and lightning: Ember Ward takes it.
	var wizard := _wizard(0, Vector2(100.0, 0.0))
	_ward(wizard, FIRE)
	_combat.apply_status(_enemy_caster, wizard, &"burn", 3.0, 0.0001)
	_bus.projectile_hit.emit(_enemy_caster, wizard, Vector2(90.0, 0.0), _enemy_tag(_elemental(2, [&"lightning"] as Array[StringName])), -1)
	check(_triggered_any(), "a reaction ran")
	check_equal(wizard.health.health, wizard.health.max_health - 2, "only the lightning hit's own 2")


func _triggered_any() -> bool:
	return not _reactions.is_empty() or _landed.any(func(row: Array) -> bool: return row[3] == &"reaction")


func test_wards_are_asked_as_a_body_registers_and_after_a_snapshot() -> void:
	var asked: Array[int] = []
	_bus.relics_asked.connect(func(actor: int) -> void: asked.append(actor))
	var wizard := _wizard(0, Vector2(100.0, 0.0))
	var id: int = _combat.actor_of(wizard)
	check(asked.has(id), "its registration asked its Inventory for its wards")
	_ward(wizard, FROST)
	# A snapshot restored: the wards (DERIVED) are emptied and asked of every Inventory.
	_bus.relics_asked.connect(func(actor: int) -> void:
		if actor < 0:
			_bus.relics_changed.emit(id, RelicEffects.of_bits(LIGHTNING)))
	_combat.rebuild_derived()
	check(asked.has(-1), "every Inventory asked")
	check_equal(_combat.wards_of(wizard), LIGHTNING, "the wards as its bag tells them now")
	_combat.unregister_actor(wizard)
	check_equal(_combat._wards[id], 0, "a freed row keeps no ward")
