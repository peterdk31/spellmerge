extends "res://tests/support/suite.gd"
## The entity kit (staffs B5, gameplay/ai/entities.gd and its use in ai.gd): totems (actors that
## aim themselves) that enemies chase only when no other foe is found and shoot down, the per-player cap, ending by tag, quiet clears, swap moves, and four players at once. Each test
## builds its own small world (ai_fixture.gd, with as many wizards as it needs) and an Entities on
## it, in the tree so the totems are projectile targets at their real positions; `after_each` frees
## both. Time moves by fixed binary-fraction steps. Enemies' own totems are
## test_ai_entities.gd's.

const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")

const STEP: float = 0.0625
const TAG: int = 1 << 20

var world: AiFixture = null
var entities: EntitiesScript = null
## Every entity_ended as [caster, kind, position, tag] (the owner's actor id; the fixture's
## wizards are the actors 0-3, seated 0-3).
var ended: Array[Array] = []


func after_each() -> void:
	if entities != null and is_instance_valid(entities):
		entities.free()
	entities = null
	if world != null:
		world.free_all()
	world = null
	ended.clear()


## A world of `player_count` wizards and Entities on it.
func _setup(player_count: int = 1) -> void:
	world = AiFixture.new(root, player_count)
	entities = EntitiesScript.new()
	entities.events = world.bus
	entities.projectiles = world.projectiles
	entities.spells = world.spells
	entities.actors = world.actors
	entities.combat = world.combat
	# In the tree, so the totems are projectile targets at their real positions.
	root.add_child(entities)
	world.bus.entity_ended.connect(func(player: int, kind: StringName, at: Vector2, tag: int) -> void:
		ended.append([player, kind, at, tag]))


## An imp of the fixture (an actor) whose AI asks these Entities for totems.
func _imp(at: Vector2) -> Actor:
	world.entities = entities
	return world.imp(at)


func _spawn(caster: int, kind: StringName, at: Vector2, seconds: float = 5.0, tag: int = TAG) -> void:
	world.bus.entity_spawn_requested.emit(caster, kind, at, seconds, tag)


## `count` physics frames of the whole world: every imp, Combat, the projectiles, Spells (the
## imps cast their staffs), the entities.
func _run(count: int) -> void:
	for i in count:
		for enemy in world.enemies:
			if is_instance_valid(enemy):
				enemy.step(STEP)
				enemy.set_local_place(enemy.position + enemy.velocity * STEP)
		world.combat.step(STEP)
		world.projectiles.step(STEP)
		world.spells.call("step", STEP)
		entities.step(STEP)


## The first wizard's totem at the origin, its wizard far off; null (a failure) if none was made.
func _totem() -> Actor:
	_setup(1)
	world.players[0].set_local_place(Vector2(-400.0, 0.0))
	_spawn(0, EntitiesScript.TOTEM, Vector2.ZERO)
	var totem: Actor = entities.body_of_kind(&"totem", 0)
	check(totem != null, "a totem is made")
	return totem


# --- Totems as targets -----------------------------------------------------------------------

## No lure (owner, 2026-12-17: "Enemies target it, but prioritizes the players first"): an imp
## nearer a totem still chases the wizard, and the totem only when no other foe is found.
func test_an_imp_nearer_a_totem_still_chases_the_wizard() -> void:
	_setup(1)
	world.players[0].set_local_place(Vector2(60.0, 0.0))
	_spawn(0, EntitiesScript.TOTEM, Vector2(-30.0, 0.0))
	var imp: Actor = _imp(Vector2.ZERO)
	_run(1)
	check(AiFixture.ai(imp).target == world.players[0], "an imp nearer the totem chases the wizard")
	check(imp.aim.x > 0.0, "it turns on the wizard")


func test_an_imp_with_no_other_foe_chases_a_totem() -> void:
	_setup(1)
	_spawn(0, EntitiesScript.TOTEM, Vector2(-30.0, 0.0))
	world.players[0].leave_play()
	var imp: Actor = _imp(Vector2.ZERO)
	_run(1)
	check(AiFixture.ai(imp).target == entities.body_of_kind(&"totem", 0), "with no wizard to chase it chases the totem")
	check(imp.aim.x < 0.0, "it turns on the totem")


func test_a_nearer_wizard_is_chased_before_a_totem_farther_off() -> void:
	_setup(1)
	world.players[0].set_local_place(Vector2(60.0, 0.0))
	_spawn(0, EntitiesScript.TOTEM, Vector2(-150.0, 0.0))
	var imp: Actor = _imp(Vector2(10.0, 0.0))
	_run(1)
	check(AiFixture.ai(imp).target == world.players[0], "a nearer wizard is chased before a totem farther off")


func test_a_totem_is_an_unseated_actor_of_its_owners_team() -> void:
	var totem: Actor = _totem()
	if totem == null:
		return
	check(totem.is_inside_tree(), "a totem is an actor in the world")
	check(totem.home_controller is AimController, "driven by its own controller")
	check_equal(world.actors.team_of(totem.id), world.actors.team_of(0), "on its owner's team")
	check_equal(world.actors.seat_of(totem.id), -1, "no seat drives it")


## The totem aims itself at the nearest actor of another team, and turns when another comes nearer.
func test_a_totem_aims_at_the_nearest_foe() -> void:
	var totem: Actor = _totem()
	if totem == null:
		return
	_imp(Vector2(0.0, 120.0))
	_run(1)
	check(totem.aim.dot(Vector2.DOWN) > 0.99, "it aims at the imp below it (%s)" % totem.aim)


func test_a_totem_turns_to_a_nearer_foe_once_it_looks_again() -> void:
	var totem: Actor = _totem()
	if totem == null:
		return
	_imp(Vector2(0.0, 120.0))
	_run(1)
	_imp(Vector2(-60.0, 0.0))
	_run(int(AIBrain.RETARGET_TIME / STEP) + 1)
	check(totem.aim.dot(Vector2.LEFT) > 0.99, "it aims at a nearer one once it looks again (%s)" % totem.aim)


func test_a_totem_whose_card_does_not_home_stands() -> void:
	var totem: Actor = _totem()
	if totem == null:
		return
	_imp(Vector2(0.0, 120.0))
	_run(int(AIBrain.RETARGET_TIME / STEP) + 2)
	check(totem.global_position.is_equal_approx(Vector2.ZERO), "the totem stands where it was put")


# --- Totems break ----------------------------------------------------------------------------

## A totem 80 px from an imp, its wizard out of play (so the totem is the imp's only foe), shot at
## for 30 seconds; the totem and the imp.
func _shot_down() -> Array[Actor]:
	_setup(1)
	_spawn(0, EntitiesScript.TOTEM, Vector2(80.0, 0.0), 60.0)
	var totem: Actor = entities.body_of_kind(&"totem", 0)
	world.players[0].leave_play()
	var imp: Actor = _imp(Vector2.ZERO)
	_run(int(30.0 / STEP))
	return [totem, imp]


func test_enemy_shots_break_a_totem_once() -> void:
	_shot_down()
	check_equal(ended.size(), 1, "the totem breaks once after enemy shots")
	check_equal(entities.count(), 0, "the broken totem is gone")


func test_a_totem_broken_by_shots_ends_naming_its_owner_kind_tag_and_place() -> void:
	var totem: Actor = _shot_down()[0]
	check_equal(ended.size(), 1, "one end")
	if ended.size() != 1:
		return
	check(ended[0][0] == 0 and ended[0][1] == EntitiesScript.TOTEM and ended[0][3] == TAG, "entity_ended names the player, the kind and the tag")
	# A body like any: the hits push it (its Mover), so it ends where the last one left it.
	check(totem != null and (ended[0][2] as Vector2).is_equal_approx(totem.global_position), "a totem ends where it stood when it broke (%s)" % ended[0][2])


## It belongs to its owner: the owner's shots pass it (its hurt circle is the owner's target), every
## other actor's hurt it (actors G3c).
func test_a_totems_hurt_circle_is_its_owners() -> void:
	_setup(2)
	_spawn(0, EntitiesScript.TOTEM, Vector2.ZERO)
	var totem: Actor = entities.body_of_kind(&"totem", 0)
	check(totem != null and world.projectiles.target_owner_of(totem) == 0, "its hurt circle is owned by its owner, whose shots pass it")


func test_combat_knows_a_totem_with_its_health() -> void:
	_setup(2)
	_spawn(0, EntitiesScript.TOTEM, Vector2.ZERO)
	var totem: Actor = entities.body_of_kind(&"totem", 0)
	check(totem != null and is_equal_approx(world.combat.health_of(totem), SpellLimits.TOTEM_HITS), "Combat knows it with TOTEM_HITS")


func test_a_totem_holds_until_its_health_is_gone() -> void:
	_setup(2)
	_spawn(0, EntitiesScript.TOTEM, Vector2.ZERO)
	var totem: Actor = entities.body_of_kind(&"totem", 0)
	if totem == null:
		check(false, "a totem")
		return
	totem.health.take(SpellLimits.TOTEM_HITS - 1.0, 1)
	_run(1)
	check(entities.count(EntitiesScript.TOTEM) == 1 and ended.is_empty(), "it holds with health left")
	totem.health.take(1.0, 1)
	_run(1)
	check(entities.count() == 0 and ended.size() == 1, "then it breaks, once")
	check(not totem.is_inside_tree() and not world.combat.is_registered(totem), "out of the world: nothing hits or chases it")


## It breaks quietly for Combat: no kill.
func test_a_broken_totem_is_no_kill() -> void:
	_setup(2)
	_spawn(0, EntitiesScript.TOTEM, Vector2.ZERO)
	var totem: Actor = entities.body_of_kind(&"totem", 0)
	if totem == null:
		check(false, "a totem")
		return
	var kills: Array[int] = [0]
	world.bus.kill_landed.connect(func(_by: int, _node: Node, _at: Vector2, _tag: int, _shot: int) -> void: kills[0] += 1)
	world.bus.enemy_died.connect(func(_by: int, _node: Node, _at: Vector2, _shot: int) -> void: kills[0] += 1)
	totem.health.take(SpellLimits.TOTEM_HITS, 1)
	_run(1)
	check_equal(ended.size(), 1, "it broke")
	check_equal(kills[0], 0, "a broken totem is no kill")


func test_a_totem_lasts_its_seconds_then_ends_once() -> void:
	_setup(1)
	_spawn(0, EntitiesScript.TOTEM, Vector2(30.0, 40.0), 1.0)
	_run(int(0.9 / STEP))
	check_equal(entities.count(), 1, "a totem lasts its seconds")
	_run(int(0.2 / STEP))
	check(entities.count() == 0 and ended.size() == 1, "then ends, once")


func test_a_totem_that_ran_out_is_no_target() -> void:
	_setup(1)
	_spawn(0, EntitiesScript.TOTEM, Vector2(30.0, 40.0), 1.0)
	var totem: Actor = entities.body_of_kind(&"totem", 0)
	_run(int(1.1 / STEP))
	check(totem != null and not AIBrain.can_target(totem), "an ended totem is no target")


# --- Totems hold a copy of their wizard's staff -----------------------------------------------

## The first wizard's Sprite turned to another frame of its head sheet (the real scene, living
## staffs H3), and its totem at (10, 10).
func _copied() -> Array:
	_setup(1)
	var sprite := world.players[0].get_node("Sprite") as Sprite2D
	sprite.frame_coords = Vector2i(9, 0)
	_spawn(0, EntitiesScript.TOTEM, Vector2(10.0, 10.0))
	return [sprite, entities.body_of_kind(&"totem", 0)]


func test_a_totem_copies_its_wizards_sprite_and_the_way_it_points() -> void:
	var made: Array = _copied()
	var sprite: Sprite2D = made[0]
	var totem: Actor = made[1]
	check(totem != null and totem.visible, "the totem shows")
	if totem == null:
		return
	var look := totem.get_node("Look") as CopyLook
	check(look.sprite.texture == sprite.texture and look.sprite.frame == sprite.frame, "it copies the wizard's sprite (its staff) and the way it points")


func test_a_totem_stands_where_the_card_put_it() -> void:
	var totem: Actor = _copied()[1]
	check(totem != null and totem.position.is_equal_approx(Vector2(10.0, 10.0)), "it stands where the card put it")


# --- Totems placed again ---------------------------------------------------------------------

## A row's totem is made new each time (online-ready N10b: nothing of an earlier totem carries over,
## which no snapshot holds): the ended one is freed as its row holds the next, which is full, under a
## fresh id. The first totem (hurt, then run out) and the next.
func _placed_again() -> Array:
	_setup(1)
	_spawn(0, EntitiesScript.TOTEM, Vector2.ZERO, 1.0)
	var first: Actor = entities.body_of_kind(&"totem", 0)
	if first == null:
		check(false, "a totem")
		return [null, null]
	first.health.take(1.0, 1)
	_run(int(1.5 / STEP))
	check_equal(entities.count(), 0, "it ran out")
	_spawn(0, EntitiesScript.TOTEM, Vector2(50.0, 0.0))
	return [first, entities.body_of_kind(&"totem", 0)]


func test_a_totem_placed_again_is_a_new_actor_in_place_of_the_freed_one() -> void:
	var made: Array = _placed_again()
	var first: Variant = made[0]
	var again: Actor = made[1] as Actor
	check(again != null and is_instance_valid(again) and again != first, "a new actor")
	check(not is_instance_valid(first), "the ended one is freed")


func test_a_totem_placed_again_is_whole_in_the_world_and_hurtable() -> void:
	var again: Actor = _placed_again()[1] as Actor
	if again == null:
		check(false, "the row's next totem")
		return
	check(again.is_inside_tree() and again.id >= 0, "in the world with an id")
	check(is_equal_approx(again.health.health, SpellLimits.TOTEM_HITS), "with full health")
	check(world.combat.is_registered(again), "hurtable again")


## A totem placed again with no foe about aims the way it was placed, not where its row's last
## totem aimed. Regression: the controller's last aim stayed in the actor's intent.
func test_a_totem_placed_again_aims_the_way_it_was_placed() -> void:
	var totem: Actor = _totem()
	if totem == null:
		return
	var imp: Actor = _imp(Vector2(0.0, 120.0))
	_run(1)
	check(totem.aim.dot(Vector2.DOWN) > 0.99, "it aims at the imp below it (%s)" % totem.aim)
	world.bus.entity_end_requested.emit(0, TAG)
	world.enemies.erase(imp)
	imp.free()
	world.players[0].set_local_place(Vector2(400.0, 0.0))
	_spawn(0, EntitiesScript.TOTEM, Vector2.ZERO)
	_run(2)
	totem = entities.body_of_kind(&"totem", 0)
	check(totem != null, "the row's next totem")
	if totem == null:
		return
	check(totem.aim.dot(Vector2.LEFT) > 0.99, "with no foe it aims the way it was placed, away from its wizard (%s)" % totem.aim)


# --- The cap, ends and clears ----------------------------------------------------------------

## PER_PLAYER totems (tags TAG and on) for the first wizard.
func _full_row() -> void:
	_setup(1)
	for i in EntitiesScript.PER_PLAYER:
		_spawn(0, EntitiesScript.TOTEM, Vector2(float(i) * 10.0, 0.0), 5.0, TAG + i)


func test_per_player_totems_fit() -> void:
	_full_row()
	check(ended.is_empty(), "PER_PLAYER totems fit")


func test_one_totem_more_ends_the_players_oldest_totem() -> void:
	_full_row()
	_spawn(0, EntitiesScript.TOTEM, Vector2(99.0, 0.0), 5.0, TAG + 9)
	check(ended.size() == 1 and ended[0][3] == TAG, "one more totem ends the player's oldest totem")
	check_equal(entities.count(EntitiesScript.TOTEM, 0), EntitiesScript.PER_PLAYER, "the player keeps PER_PLAYER totems")


## Entities of tags TAG and TAG + 1 for player 0, and of TAG for player 1, then an end of player
## 0's TAG asked.
func _end_by_tag() -> void:
	_setup(2)
	_spawn(0, EntitiesScript.TOTEM, Vector2.ZERO, INF, TAG)
	_spawn(0, EntitiesScript.TOTEM, Vector2(10.0, 0.0), INF, TAG)
	_spawn(0, EntitiesScript.TOTEM, Vector2.ZERO, INF, TAG + 1)
	_spawn(1, EntitiesScript.TOTEM, Vector2.ZERO, INF, TAG)
	world.bus.entity_end_requested.emit(0, TAG)


func test_an_end_asked_by_tag_ends_every_entity_of_that_player_and_tag() -> void:
	_end_by_tag()
	check_equal(ended.size(), 2, "entity_end_requested ends both entities of that player and tag")


func test_an_end_asked_by_tag_leaves_other_tags_and_players() -> void:
	_end_by_tag()
	check_equal(entities.count(), 2, "it leaves the other tag, and the other player's same tag")


func test_inf_or_zero_seconds_last_until_asked_to_end() -> void:
	_setup(1)
	_spawn(0, EntitiesScript.TOTEM, Vector2.ZERO, INF)
	_spawn(0, EntitiesScript.TOTEM, Vector2(10.0, 0.0), 0.0)
	_run(int(30.0 / STEP))
	check(entities.count() == 2 and ended.is_empty(), "INF or 0 seconds last until asked to end")


func test_a_new_room_clears_every_entity_quietly() -> void:
	_setup(1)
	_spawn(0, EntitiesScript.TOTEM, Vector2.ZERO)
	_spawn(0, EntitiesScript.TOTEM, Vector2(5.0, 0.0))
	world.bus.room_entered.emit(&"next", 0)
	check(entities.count() == 0 and ended.is_empty(), "a new room clears every entity without entity_ended")
	check(entities.body_of_kind(&"totem", 0) == null, "its totems are gone")


func test_the_end_of_the_run_clears_every_entity_quietly() -> void:
	_setup(1)
	_spawn(0, EntitiesScript.TOTEM, Vector2.ZERO)
	world.bus.run_ended.emit(false)
	check(entities.count() == 0 and ended.is_empty(), "the end of the run clears every entity without entity_ended")


## Four players, each with a full row of totems.
func _four_full() -> void:
	_setup(4)
	for player in 4:
		for i in EntitiesScript.PER_PLAYER:
			_spawn(player, EntitiesScript.TOTEM, Vector2(float(player) * 100.0, float(i)), 5.0, TAG + player)


func test_four_players_fill_their_rows_without_ending_each_others() -> void:
	_four_full()
	# Totems: one of the two kinds the players' rows hold room for (souls the other).
	check(entities.count() == EntitiesScript.PLAYER_SLOTS * EntitiesScript.PER_PLAYER and ended.is_empty(), "four players fill their rows without ending each other's")


func test_a_full_pool_ends_only_the_asking_players_oldest() -> void:
	_four_full()
	_spawn(2, EntitiesScript.TOTEM, Vector2.ZERO, 5.0, TAG + 2)
	check(ended.size() == 1 and ended[0][0] == 2, "a full pool ends only the asking player's oldest")
	for player in 4:
		check_equal(entities.count(EntitiesScript.TOTEM, player), EntitiesScript.PER_PLAYER, "player %d keeps their totems" % (player + 1))


func test_bad_requests_make_nothing() -> void:
	_setup(1)
	_spawn(EntitiesScript.ACTORS, EntitiesScript.TOTEM, Vector2.ZERO)
	_spawn(-1, EntitiesScript.TOTEM, Vector2.ZERO)
	_spawn(0, EntitiesScript.TOTEM, Vector2(NAN, 0.0))
	_spawn(0, EntitiesScript.TOTEM, Vector2.ZERO, NAN)
	_spawn(0, EntitiesScript.TOTEM, Vector2.ZERO, 5.0, SpellTag.make(1, 0, 0, 1))
	check_equal(entities.count(), 0, "bad actor ids, positions and times make nothing, nor a spell tag of another caster")


# --- Swap ------------------------------------------------------------------------------------

func test_a_swap_moves_only_the_enemy_it_names() -> void:
	_setup(1)
	var moved: Actor = _imp(Vector2(50.0, 0.0))
	var other: Actor = _imp(Vector2(-50.0, 0.0))
	world.bus.target_move_requested.emit(0, moved, Vector2(300.0, 200.0))
	check(moved.position.is_equal_approx(Vector2(300.0, 200.0)), "target_move_requested moves the enemy it names")
	check(other.position.is_equal_approx(Vector2(-50.0, 0.0)), "and no other")


func test_a_swap_to_nowhere_is_ignored() -> void:
	_setup(1)
	var moved: Actor = _imp(Vector2(50.0, 0.0))
	world.bus.target_move_requested.emit(0, moved, Vector2(INF, 0.0))
	check(moved.position.is_equal_approx(Vector2(50.0, 0.0)), "a move to nowhere is ignored")
