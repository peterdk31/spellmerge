extends "res://tests/support/suite.gd"
## The rig of a relic's own test (`content/relics/<id>/test_<id>.gd`; docs/milestones/run-loop.md,
## "Relics"): the relic as content (`_check_relic`), a wizard holding a staff of the given cards on RB
## with the relic in its bag or not (`_wizard`), and the shots its casts make (`_shots_of_cast`: every
## shot of the wizard's seen while the world runs, each once). For the self and team wards (RL7c): a
## foe's plain body (`_foe`), what lands on a body (`_watch`, `_landed_on`) and a cast run out
## (`_cast_out`).
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")

## The longest a cast's shots are watched.
const WATCH: float = 3.0

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


## The relic `id` as content (`_check_content`), and a passive one that shapes its holder's spells or body.
func _check_relic(id: StringName) -> RelicBase:
	var relic: RelicBase = _check_content(id)
	if relic == null:
		return null
	check(relic.shapes_spells() or relic.ward != &"" or relic.passes != &"" or relic.walks_void or relic.hovers, "%s shapes its holder's spells, wards an element, passes its spells through, walks the void or hovers" % id)
	check(relic.active_use == null, "%s is passive" % id)
	return relic


## The relic `id` as content (`_check_content`), and an active one: kept by a use that has an effect, and
## recharging after it.
func _check_active_relic(id: StringName) -> RelicBase:
	var relic: RelicBase = _check_content(id)
	if relic == null:
		return null
	check(relic.active_use != null and relic.active_use.effect != null, "%s has a use with an effect" % id)
	check(relic.active_use != null and not relic.active_use.consumed and relic.active_use.cooldown > 0.0, "%s is kept and recharges" % id)
	return relic


## The relic `id` as any relic is: there, with no problems (its grafts' cards real ones), both icons, a
## tier and a description.
func _check_content(id: StringName) -> RelicBase:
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
	return relic


## A wizard of seat `seat` at `at` holding a staff of `cards` on RB (`slots` slots, a deep pool), `relic`
## in its bag (&"": none).
func _wizard(cards: Array[StringName], relic: StringName = &"", seat: int = 0, at: Vector2 = Vector2.ZERO) -> Actor:
	var staff := StaffBase.new()
	staff.id = &"test"
	staff.slots = maxi(cards.size(), 1)
	staff.cooldown = 0.0
	staff.max_mana = 200.0
	var hands: Array[StaffBase] = [staff, null, null, null]
	var body: Actor = _world.wizard(seat, at, [cards, [], [], []], null, false, hands)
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


## The ward `id` (run loop RL7b) wards `element` and nothing else: its holder takes none of that
## element's damage on the floor (the hit lands: a hit of 0 its number shows as the ward's sign) and
## all of another's; Combat knows its wards from the bag, and forgets them once it is dropped.
func _check_ward(id: StringName, element: StringName) -> void:
	var relic: RelicBase = _check_relic(id)
	check(relic != null and relic.ward == element and relic.tier == LootTier.RARE, "%s wards %s, rare" % [id, element])
	var body: Actor = _wizard([&"bolt"], id)
	check_equal(_world.combat.wards_of(body), RelicBase.bit_of(element), "Combat knows its ward from the bag")
	var hits: Array = []
	body.damaged.connect(func(_by: int, amount: float, hit_element: StringName) -> void: hits.append([amount, hit_element]))
	var full: float = body.health.health
	_world.bus.floor_strike_requested.emit(-1, body, element, 5.0, 0)
	check_equal(body.health.health, full, "%s's damage takes nothing" % element)
	check_equal(hits, [[0.0, element]], "the hit lands, as one of 0 in the ward's element")
	var other: StringName = &"void"
	_world.bus.floor_strike_requested.emit(-1, body, other, 5.0, 0)
	check_equal(body.health.health, full - 5.0, "another element's damage hurts as ever")
	check(body.inventory.take(ItemKinds.bag_of(ItemKinds.RELIC), id), "the ward is let go")
	check_equal(_world.combat.wards_of(body), 0, "Combat forgets it")
	_world.bus.floor_strike_requested.emit(-1, body, element, 5.0, 0)
	check_equal(body.health.health, full - 10.0, "without it, %s hurts" % element)


## A foe's plain body at `at` (`health`), registered in Combat: on the enemies' layer and team.
func _foe(at: Vector2, health: float = 200.0) -> Node2D:
	var foe := Node2D.new()
	foe.position = at
	root.add_child(foe)
	_world.combat.register_actor(foe, health, 10.0)
	return foe


## What lands on `body` from now, counted: `hits` (`hit_landed`), `statuses` (`status_applied`) and
## `lost` (health, read by `_landed_on`). Read with `_landed_on`.
func _watch(body: Node2D) -> Dictionary:
	var seen: Dictionary = {"hits": 0, "statuses": 0, "body": body, "health": _health_of(body)}
	_world.bus.hit_landed.connect(func(_by: int, target: Node, _amount: int, _at: Vector2, _kind: StringName, _shot: int, _card: StringName) -> void:
		if target == body:
			seen["hits"] = int(seen["hits"]) + 1)
	_world.bus.status_applied.connect(func(_by: int, target: Node, _status: StringName) -> void:
		if target == body:
			seen["statuses"] = int(seen["statuses"]) + 1)
	return seen


## What landed on the body `seen` watches (`_watch`): [hits, statuses, health lost].
func _landed_on(seen: Dictionary) -> Array:
	return [int(seen["hits"]), int(seen["statuses"]), float(seen["health"]) - _health_of(seen["body"] as Node2D)]


## Whether nothing landed on the body `seen` watches.
func _untouched(seen: Dictionary) -> bool:
	return _landed_on(seen) == [0, 0, 0.0]


## `body`'s health now (an actor's own, else Combat's row's).
func _health_of(body: Node2D) -> float:
	if body is Actor:
		return (body as Actor).health.health
	return _world.combat.health_of(body)


## `body` casts RB once (along its aim: down, +y, unless turned), and the world runs `seconds` with nothing moving by input.
func _cast_out(body: Actor, seconds: float = 3.0) -> void:
	check(body.caster.cast(0), "it casts")
	_world.run(roundi(seconds / Fixture.STEP), false)
