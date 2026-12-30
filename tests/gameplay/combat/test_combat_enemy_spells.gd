extends "res://tests/support/suite.gd"
## Enemy spells in combat (staffs F6, docs/milestones/M2-staffs.md, "Enemy staffs"): an enemy's
## spell hit on a wizard does what a spell does (damage, push, statuses) and wizards take
## reactions from the same table as enemies, for every spell (CONSUME, BURST, EXTEND, SPREAD, the
## reaction wait); `actor_hurt` and `reaction_landed` carry the enemy's tag (a blast's hits are
## its carrier's, tests/core/test_blast_strikes.gd).
## The enemy is an unseated actor of the test's actor table (actors G3b: hits name actor ids);
## the wizards are seated 0-3 at the actor ids 0-3.
## Hits arrive as `projectile_hit` on a test bus, with hand-made hit
## profiles; time moves by `Combat.step` with a fixed delta.
const CombatScript := preload("res://gameplay/combat/combat.gd")
const EventsScript := preload("res://core/events/events.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const WizardScene := preload("res://content/wizard/base/wizard.tscn")
const SpellsScript := preload("res://core/spells/spells.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const StaffKit := preload("res://tests/support/staff_kit.gd")

const STEP: float = 0.0625

var _bus: EventsScript
var _projectiles: ManagerScript
var _combat: CombatScript
var _spells: SpellsScript
var _actors: ActorSeats.ActorsScript
## The enemy actor the tests' spells come from.
var _caster: int = -1
var _next_tag: int = 0
var _hurt: Array = []
var _landed: Array = []
var _reactions: Array = []
var _triggered: Array[StringName] = []


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_projectiles = own(ManagerScript.new()) as ManagerScript
	_projectiles.events = _bus
	_actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	_projectiles.actors = _actors
	_caster = ActorSeats.enemy(_actors)
	_combat = own(CombatScript.new()) as CombatScript
	_combat.events = _bus
	_combat.projectiles = _projectiles
	_spells = own(SpellsScript.new()) as SpellsScript
	_spells.bind(_projectiles, _bus)
	_combat.spells = _spells
	_combat.actors = _actors
	_combat._ready()
	_next_tag = 0
	for list: Array in [_hurt, _landed, _reactions, _triggered]:
		list.clear()
	_bus.actor_hurt.connect(func(p: int, a: int, _at: Vector2, tag: int, k: StringName) -> void: _hurt.append([p, a, tag, k]))
	_bus.hit_landed.connect(func(p: int, t: Node, a: int, _at: Vector2, k: StringName, _shot: int, _card: StringName) -> void: _landed.append([p, t, a, k]))
	_bus.reaction_landed.connect(func(p: int, id: StringName, t: Node, _at: Vector2, tag: int, _shot: int) -> void: _reactions.append([p, id, t, tag]))
	_bus.reaction_triggered.connect(func(_p: int, id: StringName, _at: Vector2, _shot: int) -> void: _triggered.append(id))


## A wizard actor of seat `index` from the real scene (actors G7), in the tree at `at`; its
## hurtbox registers it in Combat's seat slot.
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
	return wizard


func _enemy(at: Vector2, health: float = 100.0) -> Node2D:
	var enemy := own(Node2D.new()) as Node2D
	enemy.position = at
	root.add_child(enemy)
	_combat.register_actor(enemy, health, 10.0)
	return enemy


## A spell tag of the enemy actor `_caster` whose hit profile is `profile`.
func _enemy_tag(profile: HitProfile) -> int:
	_next_tag += 1
	var tag: int = SpellTag.make(_caster, 0, _next_tag, 1)
	var spell := CompiledSpell.new()
	spell.hit = profile
	_spells._profiles[tag] = spell
	return tag


## A hit of one element that puts its status on.
func _element(damage: int, element: StringName, status: StringName, duration: float = 3.0, strength: float = 40.0) -> HitProfile:
	var profile := HitProfile.new()
	profile.damage = damage
	profile.kind = &"shot"
	profile.element_id = element
	profile.element_ids = [element]
	profile.status_id = status
	profile.status_duration = duration
	profile.status_strength = strength
	return profile


func _hit(wizard: Node2D, profile: HitProfile) -> int:
	var tag: int = _enemy_tag(profile)
	_bus.projectile_hit.emit(_caster, wizard, wizard.position + Vector2(-5.0, 0.0), tag, -1)
	return tag


func _run(seconds: float) -> void:
	for i in int(seconds / STEP):
		_combat.step(STEP)


func test_an_enemys_spell_hurts_a_wizard_like_a_spell() -> void:
	var wizard := _wizard(1, Vector2(100.0, 0.0))
	var profile := _element(5, &"fire", &"burn", 2.0, 2.0)
	profile.knockback = 150.0
	var tag: int = _hit(wizard, profile)
	check_equal(wizard.health.health, wizard.health.max_health - 5, "its damage")
	check_equal(_hurt, [[1, 5, tag, &"shot"]], "actor_hurt names the wizard's actor and carries the enemy's tag")
	check_equal(SpellTag.caster_of(_hurt[0][2]), _caster, "whose caster the runtime can find")
	check_equal(_landed[0][0], _caster, "the hit is the enemy actor's")
	check(_combat.status_left(1, &"burn") > 0.0, "its status goes on")
	check(_combat.knockback_of(1).x > 0.0, "and it pushes")


func test_a_wizard_thaws_like_an_enemy() -> void:
	var wizard := _wizard(0, Vector2(100.0, 0.0))
	var near := _wizard(1, Vector2(120.0, 0.0))
	var far := _wizard(2, Vector2(400.0, 0.0))
	_combat.apply_status(EventsScript.NO_PLAYER, 0, &"burn", 3.0, 1.0)
	var tag: int = _hit(wizard, _element(2, &"frost", &"chill"))
	check_equal(_triggered, [&"thaw"] as Array[StringName], "frost on a burning wizard thaws")
	check(_reactions.size() == 1 and _reactions[0][0] == _caster and _reactions[0][2] == wizard and _reactions[0][3] == tag, "reaction_landed names the enemy's tag, for its on reaction")
	check_equal(_combat.status_left(0, &"burn"), 0.0, "the burn is used up")
	check_equal(_combat.status_left(0, &"chill"), 0.0, "the reaction runs instead of the chill")
	check_equal(wizard.health.health, wizard.health.max_health - 2 - 3, "the hit and the burst")
	check_equal(near.health.health, near.health.max_health - 3, "the burst reaches the wizard beside")
	check_equal(far.health.health, far.health.max_health, "not one far away")
	check_equal(_hurt[-1][2], 0, "the burst's damage carries no spell tag")


func test_a_frozen_wizard_shatters_for_double() -> void:
	var wizard := _wizard(0, Vector2.ZERO)
	for i in 3:
		_combat.apply_status(EventsScript.NO_PLAYER, 0, &"chill", 3.0, 30.0)
	check(_combat.status_left(0, &"freeze") > 0.0, "three chills freeze")
	_hit(wizard, _element(1, &"storm", &"gust"))
	check_equal(_triggered, [&"shatter"] as Array[StringName], "storm on a frozen wizard shatters")
	check_equal(wizard.health.health, wizard.health.max_health - 1 - 12, "the hit, then twice the shatter")
	check_equal(_combat.status_left(0, &"freeze"), 0.0, "the freeze is gone")


func test_a_chilled_wizard_is_stilled_and_a_burn_kindles_the_wizards_near() -> void:
	var wizard := _wizard(0, Vector2.ZERO)
	_wizard(1, Vector2(30.0, 0.0))
	_combat.apply_status(EventsScript.NO_PLAYER, 0, &"chill", 3.0, 30.0)
	_hit(wizard, _element(1, &"void", &"hex"))
	check(_triggered.has(&"stillness") and _combat.status_left(0, &"freeze") > 0.0, "void on a chilled wizard freezes them")
	_triggered.clear()
	_run(1.0)
	_combat.apply_status(EventsScript.NO_PLAYER, 0, &"burn", 3.0, 1.0)
	_hit(wizard, _element(1, &"void", &"hex"))
	check(_triggered.has(&"kindle"), "void on a burning wizard kindles")
	check(_combat.status_left(1, &"burn") > 0.0, "and the wizard beside catches the burn")


func test_a_wizard_waits_before_reacting_again() -> void:
	var wizard := _wizard(0, Vector2.ZERO)
	_combat.apply_status(EventsScript.NO_PLAYER, 0, &"burn", 5.0, 1.0)
	_hit(wizard, _element(1, &"storm", &"gust"))
	check_equal(_triggered, [&"flare"] as Array[StringName], "the first hit reacts")
	_combat.apply_status(EventsScript.NO_PLAYER, 0, &"burn", 5.0, 1.0)
	_hit(wizard, _element(1, &"storm", &"gust"))
	check_equal(_triggered.size(), 1, "one right after does not")
	_run(0.75)
	_combat.apply_status(EventsScript.NO_PLAYER, 0, &"burn", 5.0, 1.0)
	_hit(wizard, _element(1, &"storm", &"gust"))
	check_equal(_triggered.size(), 2, "after the wait it reacts again")


## Owner 2026-11-12: a mend heals whatever it hits, friend or foe, and does nothing else (it
## was a heal for the caster's team and a plain hit on the others).
func test_an_enemys_mend_heals_whatever_it_hits() -> void:
	var wizard := _wizard(0, Vector2.ZERO)
	wizard.health.health = 50
	var imp := _enemy(Vector2(10.0, 0.0))
	_combat.hit(_caster, imp, 30)
	var profile := HitProfile.new()
	profile.damage = 2
	profile.heal = 10
	var tag: int = _enemy_tag(profile)
	_bus.projectile_hit.emit(_caster, wizard, Vector2.ZERO, tag, -1)
	_bus.projectile_hit.emit(_caster, imp, Vector2.ZERO, tag, -1)
	check_equal(wizard.health.health, 60, "an enemy's mend heals a wizard too, and does not hurt it")
	check_equal(_combat.health_of(imp), 80, "it heals its caster's team")


## A card that hits harder in a player's hands (`CarrierCard.foes_damage`, the melee cards) hits a wizard as hard as
## before: the enemy's hit takes the share and its slam is the foes' own, its burn is not touched (an element's is the same whoever casts it).
func test_an_enemys_hit_takes_its_cards_share_for_foes() -> void:
	var wizard := _wizard(0, Vector2(100.0, 0.0))
	var profile := _element(6, &"fire", &"burn", 2.0, 2.0)
	profile.foes_damage = 0.5
	profile.knockback = 150.0
	profile.slam = 8
	profile.foes_slam = 4
	var tag: int = _hit(wizard, profile)
	check_equal(wizard.health.health, wizard.health.max_health - 3, "half its 6 damage")
	check_equal(_combat._slam[_combat._row_of(wizard)], 4, "the foes' slam")
	var asked := HitDamage.new()
	_combat._on_hit_damage_asked(tag, -1, asked)
	check(is_equal_approx(asked.damage, 3.0), "and what it says it will do is what it does")


func test_a_wizards_hit_is_whole_whatever_its_cards_share_for_foes() -> void:
	var wizard := _wizard(0, Vector2.ZERO)
	var enemy := _enemy(Vector2(40.0, 0.0))
	# A staff built for it, so its tag is one of the caster open now.
	var tag: int = StaffKit.build(_spells, wizard.id, 0, [&"katana"])
	check(_spells.cast_by_open(tag), "the wizard's own spell")
	var profile := HitProfile.new()
	profile.damage = 6
	profile.kind = &"shot"
	profile.foes_damage = 0.5
	var spell := CompiledSpell.new()
	spell.hit = profile
	_spells._profiles[tag] = spell
	_bus.projectile_hit.emit(wizard.id, enemy, enemy.position, tag, -1)
	check_equal(_landed[-1][2], 6, "all 6 of it")


## What each weapon did a hit before 2026-12-30, when it was raised for the wizards alone: a foe's still does.
const FOES_HIT: Dictionary[StringName, float] = {
	&"katana": 2.0, &"claws": 1.0, &"scythe": 3.0, &"whip": 3.0, &"javelin": 4.0, &"hammer": 5.0,
}


## The share from the card to the compiled hit: a foe's slam and pin are rounded as they were before the raise.
func test_a_foes_weapons_hit_as_hard_as_before_the_wizards_were_raised() -> void:
	for id: StringName in FOES_HIT:
		var was: float = FOES_HIT[id]
		var hit: HitProfile = StaffKit.first(_spells, [id]).hit
		check(is_equal_approx(hit.damage * hit.foes_damage, was), "a foe's %s does %s" % [id, was])
		check(hit.damage > was, "a wizard's %s does more" % id)
		var heavy: CompiledSpell = StaffKit.first(_spells, [&"heavy", id])
		var before: float = heavy.damage * was / hit.damage
		check_equal(heavy.hit.foes_slam, roundi(before * SpellLimits.SLAM_SHARE), "a foe's heavy %s slams as before" % id)
		var plow: CompiledSpell = StaffKit.first(_spells, [&"plow", id])
		if plow.hit.pin > 0:
			before = plow.damage * was / hit.damage
			check_equal(plow.hit.foes_pin, maxi(roundi(before * SpellLimits.PIN_SHARE), 1), "a foe's %s pins as before" % id)
