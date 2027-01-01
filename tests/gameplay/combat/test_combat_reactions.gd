extends "res://tests/support/suite.gd"
## Element reactions in gameplay/combat (M2 part 8): the six reactions of
## `content/spells/reactions.tres` and the four effect kinds, both ways round for each pair,
## with several players at once. Hits arrive as `projectile_hit` with the tag of a real
## compiled spell built from the real element resources; time moves by `Combat.step`.
## The players are actors 0-3 of the test's actor table, seated 0-3 (actors G3b: hits name actor
## ids). `_foe` makes a body of the wizards' team, for the rules that aim by team (a burst's).
const StaffKit := preload("res://tests/support/staff_kit.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")
const EventsScript := preload("res://core/events/events.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const TeamBody := preload("res://tests/gameplay/combat/team_body.gd")

const STEP: float = 0.0625
const ELEMENTS: Array[StringName] = [&"fire", &"frost", &"storm", &"void"]
## The bolt's damage in these tests.
const BOLT: int = 4


class FakeRegistry:
	extends Node
	var items: Dictionary = {}

	func get_resource(_folder: StringName, id: StringName) -> Resource:
		return items.get(id)


var _bus: EventsScript
var _projectiles: ManagerScript
var _combat: CombatScript
var _spells: SpellsScript
var _actors: ActorSeats.ActorsScript
var _fake: FakeRegistry
## Each reaction_triggered as [player, id, position].
var _reacted: Array = []
## Each status_applied as [player, target, id].
var _applied: Array = []


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_projectiles = own(ManagerScript.new()) as ManagerScript
	_projectiles.events = _bus
	_actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	_projectiles.actors = _actors
	_combat = own(CombatScript.new()) as CombatScript
	_combat.events = _bus
	_combat.projectiles = _projectiles
	_fake = own(FakeRegistry.new()) as FakeRegistry
	_spells = own(SpellsScript.new()) as SpellsScript
	_spells.registry = _fake
	_spells.bind(_projectiles, _bus)
	_combat.spells = _spells
	_combat._ready()
	_reacted.clear()
	_applied.clear()
	_bus.reaction_triggered.connect(func(player: int, id: StringName, at: Vector2, _shot: int) -> void: _reacted.append([player, id, at]))
	_bus.status_applied.connect(func(player: int, target: Node, id: StringName) -> void: _applied.append([player, target, id]))
	var bolt := CarrierCard.new()
	bolt.id = &"bolt"
	bolt.base_damage = BOLT
	bolt.speed = 200.0
	bolt.lifetime = 1.0
	_fake.items[&"bolt"] = bolt
	for element in ELEMENTS + [&"lightning"]:
		_fake.items[element] = load("res://content/spells/elements/%s/%s.tres" % [element, element])


func _enemy(at: Vector2 = Vector2.ZERO, health: float = 100.0) -> Node2D:
	var enemy := own(Node2D.new()) as Node2D
	enemy.position = at
	root.add_child(enemy)
	_combat.register_actor(enemy, health, 10.0)
	return enemy


## A body of the wizards' team (an unseated actor of the test table) at `at`.
func _foe(at: Vector2, health: float = 100.0) -> Node2D:
	var body := own(TeamBody.new()) as TeamBody
	body.actor_id = _actors.open(ActorSeats.ActorsScript.TEAM_WIZARDS, 0)
	body.position = at
	root.add_child(body)
	_combat.register_actor(body, health, 10.0)
	return body


func _tag(player: int, element: StringName) -> int:
	return StaffKit.build(_spells, player, 0, [element, &"bolt"] as Array[StringName])


## A shot of `element` from `player` hits `enemy` from the left.
func _hit(player: int, enemy: Node2D, element: StringName) -> void:
	var tag: int = _tag(player, element)
	_projectiles.step(STEP)
	_bus.projectile_hit.emit(player, enemy, enemy.position + Vector2(-8.0, 0.0), tag, -1)


func _run(seconds: float) -> void:
	for i in int(seconds / STEP):
		_combat.step(STEP)


func _ids() -> Array:
	var ids: Array = []
	for row: Array in _reacted:
		ids.append(row[1])
	return ids


# --- the table ---


func test_every_pair_of_the_four_first_elements_reacts_both_ways_under_one_of_six_names() -> void:
	var table: ReactionTable = load("res://content/spells/reactions.tres") as ReactionTable
	var names: Dictionary = {}
	for a in ELEMENTS:
		for b in ELEMENTS:
			if a == b:
				continue
			var found: bool = false
			for row in table.rows:
				var status_element: StringName = {&"burn": &"fire", &"chill": &"frost", &"gust": &"storm", &"hex": &"void"}.get(row.status_id, &"")
				if status_element == a and row.element_id == b:
					found = true
					names[row.reaction_id] = true
			check(found, "%s on %s reacts" % [b, a])
	check_equal(names.size(), 6, "six reactions in all")


## The reaction lookup reads the body's statuses before the table (perf plan H3b): a body with
## none of them reacts to no element, and a body with one reacts as the table says, for each
## element and each reacting status.
func test_the_reaction_is_the_tables_for_the_status_on_the_body() -> void:
	var table: ReactionTable = load("res://content/spells/reactions.tres") as ReactionTable
	var clean: int = _combat.actor_of(_enemy())
	for element in ELEMENTS + [&"lightning"]:
		check_equal(_combat._reaction_for(clean, element), null, "%s on a body with no status" % element)
	for status in CombatScript.REACTING_STATUSES:
		var row: int = _combat.actor_of(_enemy())
		_combat.apply_status(0, row, status, 10.0, 1.0)
		var at: int = CombatScript.REACTING_STATUSES.find(status)
		for element in ELEMENTS + [&"lightning"]:
			var in_order: Array[ReactionRow] = table.in_order(element, CombatScript.REACTING_STATUSES)
			var wanted: ReactionRow = in_order[at] if at < in_order.size() else null
			check_equal(_combat._reaction_for(row, element), wanted, "%s on a body with %s" % [element, status])


# --- Shatter: frost and storm, consume ---


func test_shatter_eats_chill_for_bonus_damage() -> void:
	var enemy := _enemy()
	_combat.apply_status(0, enemy, &"chill", 3.0, 40.0)
	_hit(0, enemy, &"storm")
	check_equal(_ids(), [&"shatter"], "shatter fired")
	check_equal(_combat.health_of(enemy), 100 - BOLT - 6, "the hit plus the bonus")
	check(not _combat.has_status(enemy, &"chill"), "the chill is gone")
	check(not _combat.has_status(enemy, &"gust"), "storm put no gust on: the reaction ran instead")


func test_shatter_doubles_on_a_frozen_enemy_and_ends_the_freeze() -> void:
	var enemy := _enemy()
	for i in 3:
		_combat.apply_status(0, enemy, &"chill", 3.0, 40.0)
	check(_combat.has_status(enemy, &"freeze"), "frozen to start with")
	_hit(0, enemy, &"storm")
	check_equal(_combat.health_of(enemy), 100 - BOLT - 12, "twice the bonus")
	check(not _combat.has_status(enemy, &"freeze"), "the freeze is broken")
	check_equal(_combat.pace(enemy), 1.0, "the enemy moves again")


func test_shatter_works_the_other_way_round_on_gust() -> void:
	var enemy := _enemy()
	_combat.apply_status(0, enemy, &"gust", 4.0, 0.0001)
	_hit(0, enemy, &"frost")
	check_equal(_ids(), [&"shatter"], "frost on a gusted enemy shatters")
	check_equal(_combat.health_of(enemy), 100 - BOLT - 6, "the hit plus the bonus")
	check(not _combat.has_status(enemy, &"gust"), "the gust is gone")
	check(not _combat.has_status(enemy, &"chill"), "and frost put no chill on")


# --- Thaw: fire and frost, consume then a burst ---


func test_thaw_bursts_around_a_burning_enemy_hit_by_frost() -> void:
	var enemy := _enemy()
	var near := _enemy(Vector2(30.0, 0.0))
	var far := _enemy(Vector2(120.0, 0.0))
	_combat.apply_status(0, enemy, &"burn", 3.0, 2.0)
	_hit(0, enemy, &"frost")
	check_equal(_ids(), [&"thaw"], "thaw fired")
	check_equal(_combat.health_of(enemy), 100 - BOLT - 3, "the struck enemy is in the burst")
	check_equal(_combat.health_of(near), 97, "the neighbour takes the burst")
	check_equal(_combat.health_of(far), 100, "far away is left alone")
	check(not _combat.has_status(enemy, &"burn"), "the burn is used up")
	check(not _combat.has_status(enemy, &"chill"), "no chill: the reaction ran instead")


func test_thaw_on_a_chilled_enemy_hit_by_fire() -> void:
	var enemy := _enemy()
	var near := _enemy(Vector2(0.0, 30.0))
	_combat.apply_status(0, enemy, &"chill", 3.0, 40.0)
	_hit(0, enemy, &"fire")
	check_equal(_ids(), [&"thaw"], "fire on chill thaws")
	check_equal(_combat.health_of(near), 97, "the steam reaches the neighbour")
	check(not _combat.has_status(enemy, &"chill"), "the chill is gone")
	check(not _combat.has_status(enemy, &"burn"), "and no burn went on")


func test_thaw_melts_a_freeze() -> void:
	var enemy := _enemy()
	for i in 3:
		_combat.apply_status(0, enemy, &"chill", 3.0, 40.0)
	_hit(0, enemy, &"fire")
	check_equal(_ids(), [&"thaw"], "fire on a frozen enemy thaws")
	check(not _combat.has_status(enemy, &"freeze"), "no longer frozen")


# --- Flare: fire and storm, a wide weak burst ---


func test_flare_is_wider_and_weaker_than_thaw() -> void:
	var enemy := _enemy()
	var wide := _enemy(Vector2(50.0, 0.0))
	var outside := _enemy(Vector2(100.0, 0.0))
	_combat.apply_status(0, enemy, &"burn", 3.0, 2.0)
	_hit(0, enemy, &"storm")
	check_equal(_ids(), [&"flare"], "flare fired")
	check_equal(_combat.health_of(wide), 98, "a target 50 px away is hit for 2")
	check_equal(_combat.health_of(outside), 100, "100 px is out of reach")
	check(_combat.has_status(enemy, &"burn"), "flare leaves the burn alone")


func test_flare_on_a_gusted_enemy_hit_by_fire() -> void:
	var enemy := _enemy()
	var wide := _enemy(Vector2(0.0, 50.0))
	_combat.apply_status(0, enemy, &"gust", 4.0, 0.0001)
	_hit(0, enemy, &"fire")
	check(_ids().has(&"flare"), "fire on gust flares")
	check_equal(_combat.health_of(wide), 98, "the burst reaches 50 px")


# --- Kindle: fire and void, spread ---


func test_kindle_spreads_burn_to_neighbours_only() -> void:
	var enemy := _enemy()
	var near := _enemy(Vector2(40.0, 0.0))
	var far := _enemy(Vector2(150.0, 0.0))
	_combat.apply_status(0, enemy, &"burn", 3.0, 2.0)
	_hit(1, enemy, &"void")
	check_equal(_ids(), [&"kindle"], "kindle fired")
	check(_combat.has_status(near, &"burn"), "the neighbour burns")
	check(not _combat.has_status(far, &"burn"), "the far enemy does not")
	check(_combat.has_status(enemy, &"burn"), "the source keeps burning")
	check(not _combat.has_status(enemy, &"hex"), "void's own hex did not go on")
	check(_applied.has([1, near, &"burn"]), "status_applied named the player and the neighbour")


func test_kindle_the_other_way_spreads_hex() -> void:
	var enemy := _enemy()
	var near := _enemy(Vector2(40.0, 0.0))
	_combat.apply_status(0, enemy, &"hex", 4.0, 25.0)
	_hit(0, enemy, &"fire")
	check_equal(_ids(), [&"kindle"], "fire on hex kindles")
	check(_combat.has_status(near, &"hex"), "the neighbour is hexed")
	check(not _combat.has_status(enemy, &"burn"), "and fire's burn did not go on")


func test_kindled_burn_is_credited_to_the_player_who_spread_it() -> void:
	var enemy := _enemy()
	var near := _enemy(Vector2(40.0, 0.0), 2)
	_combat.apply_status(0, enemy, &"burn", 3.0, 2.0)
	var killers: Array[int] = []
	_bus.enemy_died.connect(func(player: int, who: Node, _at: Vector2, _shot: int) -> void:
		if who == near:
			killers.append(player))
	_hit(2, enemy, &"void")
	_run(2.0)
	check_equal(killers, [2], "player 2 gets the kill")


# --- Stillness: frost and void, extend ---


func test_stillness_freezes_a_chilled_enemy_for_two_seconds() -> void:
	var enemy := _enemy()
	_combat.apply_status(0, enemy, &"chill", 3.0, 40.0)
	_hit(0, enemy, &"void")
	check_equal(_ids(), [&"stillness"], "stillness fired")
	check(_combat.has_status(enemy, &"freeze"), "frozen")
	check_equal(_combat.status_left(enemy, &"freeze"), 2.0, "for 2 seconds")
	check(not _combat.has_status(enemy, &"hex"), "void's hex did not go on")
	check_equal(_applied[_applied.size() - 1], [0, enemy, &"freeze"], "status_applied said freeze")


func test_stillness_makes_a_freeze_last_longer() -> void:
	var enemy := _enemy()
	for i in 3:
		_combat.apply_status(0, enemy, &"chill", 3.0, 40.0)
	_hit(0, enemy, &"void")
	check_equal(_combat.status_left(enemy, &"freeze"), 3.0, "1 s of freeze plus 2 s")


func test_stillness_the_other_way_lengthens_and_strengthens_hex() -> void:
	var enemy := _enemy()
	_combat.apply_status(0, enemy, &"hex", 4.0, 25.0)
	_hit(0, enemy, &"frost")
	check_equal(_ids(), [&"stillness"], "frost on hex")
	check_equal(_combat.status_left(enemy, &"hex"), 6.0, "two seconds longer")
	check(not _combat.has_status(enemy, &"chill"), "and no chill went on")
	var before: float = _combat.health_of(enemy)
	_combat.hit(0, enemy, 20)
	check_equal(before - _combat.health_of(enemy), 20 + 10, "hex now adds 50 per cent (25 plus 25)")


# --- Rift: storm and void, a burst that pulls ---


func test_rift_bursts_and_pulls_toward_the_centre() -> void:
	var enemy := _enemy()
	var near := _enemy(Vector2(30.0, 0.0))
	var outside := _enemy(Vector2(100.0, 0.0))
	_combat.apply_status(0, enemy, &"gust", 4.0, 0.0001)
	_hit(0, enemy, &"void")
	check_equal(_ids(), [&"rift"], "rift fired")
	check_equal(_combat.health_of(near), 98, "the neighbour takes the burst's 2")
	check(_combat.knockback_of(near).x < 0.0, "and is pulled toward the centre")
	check_equal(_combat.health_of(outside), 100, "out of reach is untouched")


func test_rift_on_a_hexed_enemy_hit_by_storm() -> void:
	var enemy := _enemy()
	var near := _enemy(Vector2(0.0, -30.0))
	_combat.apply_status(0, enemy, &"hex", 4.0, 25.0)
	_hit(0, enemy, &"storm")
	check_equal(_ids(), [&"rift"], "storm on hex")
	check(_combat.knockback_of(near).y > 0.0, "the neighbour is pulled in")
	check(not _combat.has_status(enemy, &"gust"), "no gust went on")


# --- the rest of the contract ---


func test_the_same_element_does_not_react() -> void:
	var own_status: Dictionary = {&"fire": &"burn", &"frost": &"chill", &"storm": &"gust", &"void": &"hex"}
	for element in ELEMENTS:
		var enemy := _enemy(Vector2(200.0 * ELEMENTS.find(element), 0.0))
		_combat.apply_status(0, enemy, own_status[element], 3.0, 10.0)
		_hit(0, enemy, element)
	check(_reacted.is_empty(), "an element on its own status only refreshes it")


func test_a_hit_with_no_element_does_not_react() -> void:
	var enemy := _enemy()
	_combat.apply_status(0, enemy, &"chill", 3.0, 40.0)
	_bus.projectile_hit.emit(0, enemy, enemy.position + Vector2(-8.0, 0.0), StaffKit.build(_spells, 0, 0, [&"bolt"] as Array[StringName]), -1)
	check(_reacted.is_empty(), "plain damage reacts with nothing")
	check(_combat.has_status(enemy, &"chill"), "and leaves the chill")


func test_the_event_names_the_player_and_the_place() -> void:
	var enemy := _enemy(Vector2(40.0, 24.0))
	_combat.apply_status(3, enemy, &"chill", 3.0, 40.0)
	_hit(3, enemy, &"storm")
	check_equal(_reacted.size(), 1, "one event")
	check_equal(_reacted[0][0], 3, "the player who landed the hit")
	check_equal(_reacted[0][2], enemy.position, "at the enemy")


func test_a_killing_hit_sets_off_no_reaction() -> void:
	var enemy := _enemy(Vector2.ZERO, 3)
	_combat.apply_status(0, enemy, &"chill", 3.0, 40.0)
	_hit(0, enemy, &"storm")
	check_equal(_combat.actor_count(), 0, "the enemy died")
	check(_reacted.is_empty(), "nothing is left to react")


func test_a_reaction_can_kill_and_credits_the_player() -> void:
	var enemy := _enemy(Vector2.ZERO, BOLT + 3)
	_combat.apply_status(0, enemy, &"chill", 3.0, 40.0)
	var killers: Array[int] = []
	_bus.enemy_died.connect(func(player: int, _who: Node, _at: Vector2, _shot: int) -> void: killers.append(player))
	_hit(2, enemy, &"storm")
	check_equal(killers, [2], "player 2's shatter finished it")


func test_four_players_react_on_four_enemies_at_once() -> void:
	var enemies: Array[Node2D] = []
	var statuses: Array[StringName] = [&"burn", &"chill", &"gust", &"hex"]
	for player in 4:
		var enemy := _enemy(Vector2(200.0 * player, 0.0))
		enemies.append(enemy)
		_combat.apply_status(player, enemy, statuses[player], 3.0, 10.0)
	# fire on burn: none; frost on chill: none; so pick a different element for each.
	var elements: Array[StringName] = [&"frost", &"storm", &"void", &"storm"]
	for player in 4:
		_hit(player, enemies[player], elements[player])
	check_equal(_ids(), [&"thaw", &"shatter", &"rift", &"rift"], "each hit reacted by its own pair")
	var players: Array[int] = []
	for row: Array in _reacted:
		players.append(row[0] as int)
	check_equal(players, [0, 1, 2, 3], "each reaction names its own player")


func test_reactions_do_not_chain_into_each_other() -> void:
	# A burst's damage is not a projectile hit, so it sets off nothing on the neighbours.
	var enemy := _enemy()
	var near := _enemy(Vector2(30.0, 0.0))
	_combat.apply_status(0, near, &"chill", 3.0, 40.0)
	_combat.apply_status(0, enemy, &"burn", 3.0, 2.0)
	_hit(0, enemy, &"storm")
	check_equal(_ids(), [&"flare"], "only the struck enemy reacted")
	check(_combat.has_status(near, &"chill"), "the neighbour keeps its chill")


func test_a_busy_reaction_leaves_nothing_behind() -> void:
	var crowd: Array[Node2D] = []
	for i in 40:
		crowd.append(_enemy(Vector2(float(i % 8) * 14.0, float(i / 8) * 14.0)))
	_combat.apply_status(0, crowd[0], &"burn", 3.0, 2.0)
	_hit(0, crowd[0], &"storm")
	_run(1.0)
	check_equal(_reacted.size(), 1, "one reaction for one hit")
	check_equal(_combat._pool_depth, 0, "every scratch list was given back")


# --- limits: a reaction cannot be repeated for ever ---


func test_an_enemy_reacts_once_per_wait_and_the_next_hit_does_its_own_status() -> void:
	var enemy := _enemy()
	_combat.apply_status(0, enemy, &"gust", 5.0, 50.0)
	_hit(0, enemy, &"fire")
	_hit(0, enemy, &"fire")
	check_equal(_ids(), [&"flare"], "the second hit inside the wait did not react")
	check(_combat.has_status(enemy, &"burn"), "it burned the enemy instead")
	_run(CombatScript.REACTION_WAIT + STEP)
	_combat.apply_status(0, enemy, &"gust", 5.0, 50.0)
	_hit(0, enemy, &"fire")
	check_equal(_ids(), [&"flare", &"flare"], "after the wait it reacts again")


## No cap on EXTEND (owner, 2026-11-09: "Caps are not logical"): every reaction adds its 2 s, and
## half a second passes between them, so twenty freeze for far longer than the old 4 s limit.
func test_twenty_stillness_hits_keep_adding_to_the_freeze() -> void:
	var enemy := _enemy(Vector2.ZERO, 1000)
	_combat.apply_status(0, enemy, &"chill", 3.0, 40.0)
	for i in 20:
		_hit(0, enemy, &"void")
		_run(CombatScript.REACTION_WAIT + STEP)
	check(_combat.has_status(enemy, &"freeze"), "still frozen")
	check(_combat.status_left(enemy, &"freeze") > 20.0, "every reaction added its time: %.1f s left" % _combat.status_left(enemy, &"freeze"))


func test_twenty_stillness_hits_on_hex_keep_adding_up() -> void:
	var enemy := _enemy(Vector2.ZERO, 100000)
	_combat.apply_status(0, enemy, &"hex", 4.0, 25.0)
	for i in 20:
		_hit(0, enemy, &"frost")
		_run(CombatScript.REACTION_WAIT + STEP)
	check(_combat.status_left(enemy, &"hex") > 20.0, "every reaction added its time: %.1f s" % _combat.status_left(enemy, &"hex"))
	var before: float = _combat.health_of(enemy)
	_combat.hit(0, enemy, 100)
	check(before - _combat.health_of(enemy) > 100 + 100, "and its strength: hex adds more than 100 per cent (%.0f)" % (before - _combat.health_of(enemy)))


func test_shatter_doubles_for_a_frozen_and_gusted_enemy() -> void:
	var enemy := _enemy()
	for i in 3:
		_combat.apply_status(0, enemy, &"chill", 3.0, 40.0)
	_combat.apply_status(0, enemy, &"gust", 5.0, 50.0)
	_hit(0, enemy, &"frost")
	check_equal(_ids(), [&"shatter"], "frost on gust shatters")
	check_equal(_combat.health_of(enemy), 100 - BOLT - 12, "twice the bonus, as for a frozen chill")
	check(not _combat.has_status(enemy, &"freeze"), "the freeze is broken")


func test_a_spread_row_can_use_up_the_status() -> void:
	var table := ReactionTable.new()
	var row := ReactionRow.new()
	row.reaction_id = &"test_spread"
	row.status_id = &"burn"
	row.element_id = &"storm"
	row.effect = ReactionRow.Effect.SPREAD
	row.radius = 48.0
	row.consume_status = true
	table.rows.append(row)
	_combat.reactions = table
	var enemy := _enemy()
	var near := _enemy(Vector2(30.0, 0.0))
	_combat.apply_status(0, enemy, &"burn", 3.0, 2.0)
	_hit(0, enemy, &"storm")
	check(not _combat.has_status(enemy, &"burn"), "the struck enemy lost its burn")
	check(_combat.has_status(near, &"burn"), "the neighbour caught it")


# --- Lightning (#243): Overload with fire, Superconduct with frost ---


func test_lightning_reacts_with_fire_and_frost_both_ways() -> void:
	var table: ReactionTable = load("res://content/spells/reactions.tres") as ReactionTable
	var wanted: Array = [
		[&"burn", &"lightning", &"overload"], [&"static", &"fire", &"overload"],
		[&"chill", &"lightning", &"superconduct"], [&"static", &"frost", &"superconduct"],
	]
	for want: Array in wanted:
		var row: ReactionRow = table.find(want[0], want[1])
		check(row != null and row.reaction_id == want[2], "%s on %s is %s" % [want[1], want[0], want[2]])


func test_overload_bursts_round_a_burning_enemy_hit_by_lightning() -> void:
	var enemy := _enemy()
	var near := _enemy(Vector2(30.0, 0.0))
	var outside := _enemy(Vector2(100.0, 0.0))
	_combat.apply_status(0, enemy, &"burn", 3.0, 1.0)
	_hit(0, enemy, &"lightning")
	check_equal(_ids(), [&"overload"], "overload fired")
	check_equal(_combat.health_of(near), 100 - 4, "the neighbour takes the burst")
	check_equal(_combat.health_of(outside), 100, "out of reach is untouched")
	check(not _combat.has_status(enemy, &"static"), "the reaction ran instead of the charge")


func test_overload_the_other_way_fire_on_a_charged_enemy() -> void:
	var enemy := _enemy()
	var near := _enemy(Vector2(30.0, 0.0))
	_combat.apply_status(1, enemy, &"static", 5.0, 60.0)
	_hit(1, enemy, &"fire")
	# The hit lets the charge go as well: it zaps the one body near, whoever it is (the owner, 2026-12-23).
	check_equal(_ids(), [&"discharge", &"overload"], "the charge goes, then fire on static")
	check_equal(_reacted[1][0], 1, "it names the player who hit")
	check(is_equal_approx(_combat.health_of(near), 100.0 - 2.4 - 4.0), "the neighbour takes the zap and the burst (%s)" % _combat.health_of(near))
	check(not _combat.has_status(enemy, &"burn"), "and fire's burn did not go on")


func test_fire_on_a_charged_enemy_discharges_and_then_bursts() -> void:
	var enemy := _enemy()
	var near := _foe(Vector2(30.0, 0.0))
	_combat.apply_status(1, enemy, &"static", 5.0, 60.0)
	var arcs: Array = []
	_bus.discharge_arc.connect(func(player: int, from: Vector2, to: Vector2) -> void: arcs.append([player, from, to]))
	_hit(1, enemy, &"fire")
	var ids: Array = _ids()
	check_equal(ids.size(), 2, "two reactions, no more: the discharge does not start another")
	check(ids.has(CombatScript.DISCHARGE) and ids.has(&"overload"), "the discharge and the overload both fired")
	check_equal(arcs.size(), 1, "one arc, to the one neighbour")
	# The discharge is 60% of the 4 damage (2.4); the burst is 4.
	check(is_equal_approx(_combat.health_of(near), 100.0 - 2.4 - 4.0), "the neighbour takes the discharge and the burst (%s)" % _combat.health_of(near))
	check_equal(_combat.health_of(enemy), 100 - BOLT - 4, "the struck enemy takes its hit and the burst, not the discharge")


## A merged hit of three shots (the projectile manager's `impact_count`) deals three hits' damage, but
## a charged body discharges one hit's worth, as one by one only the first hit discharges.
func test_a_merged_hit_on_a_charged_enemy_discharges_one_hits_worth() -> void:
	var enemy := _enemy()
	var near := _foe(Vector2(30.0, 0.0))
	_combat.apply_status(1, enemy, &"static", 5.0, 60.0)
	var tag: int = _tag(1, &"fire")
	_projectiles.step(STEP)
	_projectiles.impact_count = 3
	_bus.projectile_hit.emit(1, enemy, enemy.position + Vector2(-8.0, 0.0), tag, -1)
	_projectiles.impact_count = 1
	check(is_equal_approx(_combat.health_of(near), 100.0 - 2.4 - 4.0), "the neighbour takes one hit's discharge and the burst (%s)" % _combat.health_of(near))
	check_equal(_combat.health_of(enemy), 100 - 3 * BOLT - 4, "the struck enemy takes the three hits and the burst")


func test_superconduct_freezes_a_chilled_enemy_hit_by_lightning() -> void:
	var enemy := _enemy()
	_combat.apply_status(0, enemy, &"chill", 3.0, 40.0)
	_hit(0, enemy, &"lightning")
	check_equal(_ids(), [&"superconduct"], "superconduct fired")
	check(_combat.has_status(enemy, &"freeze"), "frozen")
	check_equal(_combat.status_left(enemy, &"freeze"), 1.5, "for 1.5 seconds")
	check(not _combat.has_status(enemy, &"static"), "no charge went on")


func test_superconduct_the_other_way_frost_drains_a_charge_for_damage() -> void:
	var enemy := _enemy()
	_combat.apply_status(0, enemy, &"static", 5.0, 60.0)
	_hit(0, enemy, &"frost")
	check_equal(_ids(), [&"superconduct"], "frost on static")
	check_equal(_combat.health_of(enemy), 100 - BOLT - 4, "the hit plus the bonus")
	check(not _combat.has_status(enemy, &"static"), "the charge is used up")
	check(not _combat.has_status(enemy, &"chill"), "frost's chill did not go on")


# --- the lookup (shot scale H3) ---


## The reaction a hit picks is the plain rule's, read only through Combat's own calls: the row of
## the first of REACTING_STATUSES the target has (a frozen one counts as chilled) for the hit's
## element. For every element of the table and every mix of the statuses, a freeze too, so a
## status added to REACTING_STATUSES without its line in `_status_bits` fails here.
func test_a_hit_reacts_with_the_first_reacting_status_the_target_has() -> void:
	var table: ReactionTable = CombatScript.REACTIONS
	var elements: Array[StringName] = []
	for reaction: ReactionRow in table.rows:
		if reaction != null and not elements.has(reaction.element_id):
			elements.append(reaction.element_id)
	check(elements.size() >= 4, "the table has elements")
	# Each reacting status, then a freeze (chills enough to freeze).
	var statuses: Array[StringName] = []
	statuses.assign(CombatScript.REACTING_STATUSES)
	statuses.append(&"freeze")
	var wrong: Array = []
	var tried: int = 0
	for mix in 1 << statuses.size():
		var enemy := _enemy()
		if (mix >> (statuses.size() - 1)) & 1 == 1:
			for i in CombatScript.CHILL_STACKS_TO_FREEZE:
				_combat.apply_status(0, enemy, &"chill", 100.0, 10.0)
		for i in statuses.size() - 1:
			if (mix >> i) & 1 == 1:
				_combat.apply_status(0, enemy, statuses[i], 100.0, 10.0)
		var row: int = _combat._row_of_node(enemy)
		for element in elements:
			var expected: ReactionRow = null
			for status in CombatScript.REACTING_STATUSES:
				var on: bool = _combat.has_status(enemy, status) or (status == &"chill" and _combat.has_status(enemy, &"freeze"))
				if on and table.find(status, element) != null:
					expected = table.find(status, element)
					break
			if expected != null:
				tried += 1
			if _combat._reaction_for(row, element) != expected:
				wrong.append([mix, element])
	check(tried > 0, "some mixes react")
	check_equal(wrong, [], "the same reaction for every element and mix of statuses")


## Each reaction and arc Combat sends is a row of the manager's hit table first (perf plan H3d),
## named (`HitTable.told`) while its event is told, in the order sent, so the drawing reads it after
## the tick.
func test_each_reaction_and_arc_is_a_row_told_while_sent() -> void:
	var enemy := _enemy()
	var near := _foe(Vector2(30.0, 0.0))
	_combat.apply_status(1, enemy, &"static", 5.0, 60.0)
	var table: HitTable = _projectiles.hit_table
	var told: Array = []
	_bus.reaction_triggered.connect(func(player: int, id: StringName, _at: Vector2, _shot: int) -> void: told.append([HitTable.ROW_REACTION, table.told, id, player]))
	_bus.discharge_arc.connect(func(player: int, _from: Vector2, to: Vector2) -> void: told.append([HitTable.ROW_ARC, table.told, to, player]))
	_hit(1, enemy, &"fire")
	check_equal(told.size(), 3, "the discharge, its arc and the overload")
	var last: int = -1
	for seen: Array in told:
		var row: int = seen[1]
		check(row > last, "each its own row, in the order sent")
		last = row
		check_equal(table.kind[row], seen[0], "of its kind")
		check_equal(table.caster[row], seen[3], "by whom its event names (a discharge's charged body)")
		if seen[0] == HitTable.ROW_REACTION:
			check_equal(table.reaction[row], seen[2], "naming its reaction")
		else:
			check((table.heading[row] as Vector2).is_equal_approx(seen[2]), "to where it jumped")
			check((table.heading[row] as Vector2).is_equal_approx(near.position), "the neighbour")
	check_equal(table.told, -1, "told only while sent")


# --- breaking out to the foes near (HitProfile.outbreak, the Outbreak card) ---


## A shot of `element` with an Outbreak (96 pixels) from `player` hits `enemy`.
func _hit_out(player: int, enemy: Node2D, element: StringName) -> void:
	_fake.items[&"outbreak"] = load("res://content/spells/modifiers/outbreak/outbreak.tres")
	var tag: int = StaffKit.build(_spells, player, 0, [&"outbreak", element, &"bolt"] as Array[StringName])
	_projectiles.step(STEP)
	_bus.projectile_hit.emit(player, enemy, enemy.position + Vector2(-8.0, 0.0), tag, -1)


func test_an_outbreak_strikes_each_foe_near_once_whatever_is_on_it() -> void:
	var struck := _enemy()
	var near := _enemy(Vector2(70.0, 0.0))
	var inside := _enemy(Vector2(30.0, 0.0))
	var far := _enemy(Vector2(140.0, 0.0))
	var friend := _foe(Vector2(0.0, 70.0))
	_combat.apply_status(0, struck, &"burn", 3.0, 0.01)
	_hit_out(0, struck, &"frost")
	check_equal(_combat.health_of(struck), 100.0 - BOLT - 3.0, "the struck one: the hit and the thaw")
	check_equal(_combat.health_of(inside), 97.0, "in the thaw's own circle: once")
	check_equal(_combat.health_of(near), 97.0, "past it: the thaw too")
	check_equal(_combat.health_of(far), 100.0, "past its reach: nothing")
	check_equal(_combat.health_of(friend), 100.0, "no friend of the caster's")
	check_equal(_ids(), [&"thaw", &"thaw"], "shown on both bodies")


func test_without_the_card_a_reaction_stays_in_its_circle() -> void:
	var struck := _enemy()
	var near := _enemy(Vector2(70.0, 0.0))
	_combat.apply_status(0, struck, &"burn", 3.0, 0.01)
	_hit(0, struck, &"frost")
	check_equal(_combat.health_of(near), 100.0, "nothing past the thaw's circle")


func test_an_outbreak_of_each_kind_does_what_the_reaction_does() -> void:
	# [the status on the struck body, the hit's element, what the other has after]
	for row: Array in [[&"chill", &"storm", &""], [&"burn", &"void", &"burn"], [&"chill", &"void", &"freeze"], [&"hex", &"frost", &"hex"], [&"gust", &"void", &""]]:
		var struck := _enemy(Vector2(0.0, 400.0 * _applied.size()))
		var near := _enemy(struck.position + Vector2(70.0, 0.0))
		_combat.apply_status(0, struck, row[0], 3.0, 20.0)
		_hit_out(0, struck, row[1])
		var said: String = "%s on %s" % [row[1], row[0]]
		if row[2] == &"":
			check(_combat.health_of(near) < 100.0, "%s hurts the other" % said)
		else:
			check(_combat.has_status(near, row[2]), "%s: the other has %s" % [said, row[2]])


func test_an_outbreak_of_a_douse_takes_the_burn_off_the_others_too() -> void:
	_fake.items[&"water"] = load("res://content/spells/elements/water/water.tres")
	var struck := _enemy()
	var near := _enemy(Vector2(70.0, 0.0))
	for body in [struck, near] as Array[Node2D]:
		_combat.apply_status(0, body, &"burn", 3.0, 0.01)
	_hit_out(0, struck, &"water")
	check(not _combat.has_status(near, &"burn"), "its burn is out too (%s)" % [_ids()])


func test_a_barrier_keeps_an_outbreak_out() -> void:
	var struck := _enemy()
	var near := _enemy(Vector2(70.0, 0.0))
	_combat.give_shield(near, 1, 9.0)
	_combat.apply_status(0, struck, &"chill", 9.0, 1.0)
	_hit_out(0, struck, &"void")
	check(not _combat.has_status(near, &"freeze"), "not frozen through it")
	var other := _enemy(Vector2(0.0, 400.0))
	var held := _enemy(Vector2(70.0, 400.0))
	_combat.give_shield(held, 1, 9.0)
	_combat.apply_status(0, other, &"chill", 9.0, 1.0)
	_hit_out(0, other, &"storm")
	check_equal(_combat.health_of(held), 100.0, "a shatter does not pass it either")
	check_equal(_combat.shield(held), 0, "and spends it, as a hit does")


func test_a_reaction_of_a_caster_that_is_gone_breaks_out_to_nobody() -> void:
	var struck := _enemy()
	var near := _enemy(Vector2(70.0, 0.0))
	_combat.apply_status(0, struck, &"burn", 3.0, 0.01)
	_actors.close(0)
	_hit_out(0, struck, &"frost")
	check_equal(_combat.health_of(near), 100.0, "whose foe it is can no longer be told")
	check_equal(_combat.get("_pool_depth"), 0, "every scratch list given back")


func test_an_outbreak_waits_as_any_reaction_does_and_is_one_on_reaction() -> void:
	var landed: Array[int] = [0]
	_bus.reaction_landed.connect(func(_by: int, _id: StringName, _whom: Node, _at: Vector2, _spell: int, _shot: int) -> void: landed[0] += 1)
	var foes: Array[Node2D] = []
	for n in 6:
		foes.append(_enemy(Vector2(8.0 * n, 60.0 * (n % 2))))
		_combat.apply_status(0, foes[n], &"chill", 9.0, 1.0)
	for foe in foes:
		_hit_out(0, foe, &"storm")
	check_equal(landed[0], 1, "six hits at once on six chilled foes: one reaction, broken out to five")
	for foe in foes:
		check_equal(_combat.health_of(foe), 100.0 - BOLT - 6.0, "each shattered once")


func test_an_outbreak_kills_and_leaves_nothing_behind() -> void:
	var struck := _enemy()
	var weak: Array[Node2D] = [_enemy(Vector2(60.0, 0.0), 2.0), _enemy(Vector2(-60.0, 0.0), 2.0)]
	var died: Array[Node] = []
	_bus.enemy_died.connect(func(_by: int, whom: Node, _at: Vector2, _shot: int) -> void: died.append(whom))
	_combat.apply_status(0, struck, &"chill", 9.0, 1.0)
	_hit_out(0, struck, &"storm")
	check_equal(died.size(), weak.size(), "both fell")
	check_equal(_combat.get("_pool_depth"), 0, "every scratch list given back")
