extends "res://tests/support/suite.gd"
## The rig of a relic's own test (`content/relics/<id>/test_<id>.gd`; docs/milestones/run-loop.md,
## "Relics"): the relic as content (`_check_relic`), a wizard holding a staff of the given cards on RB
## with the relic in its bag or not (`_wizard`), and the shots its casts make (`_shots_of_cast`: every
## shot of the wizard's seen while the world runs, each once).
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")

## The longest a cast's shots are watched.
const WATCH: float = 3.0

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


## The relic `id` as content: there, with no problems (its grafts' cards real ones), both icons, a
## tier, and it shapes spells.
func _check_relic(id: StringName) -> RelicBase:
	var relic := ItemKinds.content(ItemKinds.RELIC, id, _world.registry) as RelicBase
	check(relic != null, "%s is a relic" % id)
	if relic == null:
		return null
	check(relic.problems().is_empty(), "%s: %s" % [id, relic.problems()])
	var known: Dictionary = {}
	for card: Resource in _world.registry.get_all(&"spells"):
		if card is SpellComponent:
			known[(card as SpellComponent).id] = (card as SpellComponent).kind()
	check(relic.graft_problems(known).is_empty(), "%s: %s" % [id, relic.graft_problems(known)])
	check(relic.icon != null and relic.icon_small != null, "%s has both icons" % id)
	check(relic.description.strip_edges() != "", "%s says what it does" % id)
	check(relic.shapes_spells(), "%s shapes its holder's spells" % id)
	check(relic.active_use == null, "%s is passive" % id)
	return relic


## A wizard holding a staff of `cards` on RB (`slots` slots, a deep pool), `relic` in its bag (&"": none).
func _wizard(cards: Array[StringName], relic: StringName = &"") -> Actor:
	var staff := StaffBase.new()
	staff.id = &"test"
	staff.slots = maxi(cards.size(), 1)
	staff.cooldown = 0.0
	staff.max_mana = 200.0
	var hands: Array[StaffBase] = [staff, null, null, null]
	var body: Actor = _world.wizard(0, Vector2.ZERO, [cards, [], [], []], null, false, hands)
	_world.add(body)
	body.inventory.registry = _world.registry
	if relic != &"":
		body.inventory.add(ItemStack.of(ItemKinds.RELIC, relic, 1))
	return body


## The compiled staff on `body`'s RB.
func _installed(body: Actor) -> CompiledStaff:
	return _world.spells._installed[body.caster.number * SpellLimits.STAFFS] as CompiledStaff


## `body` casts RB once along +x and the world runs WATCH seconds: every shot of its seen, each once
## (by its slot and its sequence), as [count, the radii seen by shot].
func _shots_of_cast(body: Actor) -> Array:
	var seen: Dictionary = {}
	check(body.caster.cast(0), "it casts")
	var projectiles: Fixture.ProjectilesScript = _world.projectiles
	for step in roundi(WATCH / Fixture.STEP):
		for slot in projectiles._high:
			if projectiles.is_alive(slot) and projectiles.get_actor_of(slot) == body.id:
				var key: String = "%d|%d" % [slot, projectiles.get_seq_of(slot)]
				if not seen.has(key):
					seen[key] = projectiles._radius[slot]
		_world.run(1, false)
	return [seen.size(), seen.values()]
