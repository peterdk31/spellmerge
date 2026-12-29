extends "res://tests/support/suite.gd"
## The ghosts (gameplay/ai/README.md, "Ghosts"; Entities, `Risen`, `Ghostly`): a foe a spell with Second Chance
## kills gets up on its killer's side, fights for its seconds with less health than it had, and leaves; two a wizard, no
## boss or mini boss, nothing dropped or told of its end, none raised by a ghost's kills; and it plays the
## same through a snapshot. Each test builds its own world (ai_fixture.gd) with Entities on it, stepped by hand.

const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const ContentFight := preload("res://tests/core/content_fight.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const IMP: EnemyBase = preload("res://content/enemies/ember_imp/ember_imp.tres")
const CARD: ModifierBase = preload("res://content/spells/modifiers/second_chance/second_chance.tres")

const STEP: float = AiFixture.STEP
## Steps a ghost takes to be up.
const RISE: int = ceili(Ghostly.RISE_SECONDS / STEP) + 1
## Ticks a snapshot is played on after.
const AFTER: int = 240

var world: AiFixture = null
var entities: EntitiesScript = null
var wizard: Actor = null
var _died: Array[Node] = []
var _asked: int = 0


func after_each() -> void:
	if entities != null and is_instance_valid(entities):
		entities.free()
	entities = null
	if world != null:
		world.free_all()
	world = null
	wizard = null
	_died.clear()
	_asked = 0


func _setup(players: int = 1) -> void:
	world = AiFixture.new(root, players)
	entities = EntitiesScript.new()
	entities.events = world.bus
	entities.projectiles = world.projectiles
	entities.spells = world.spells
	entities.actors = world.actors
	entities.combat = world.combat
	root.add_child(entities)
	world.entities = entities
	wizard = world.players[0]
	for at in players:
		world.players[at].set_place(Vector2(-60.0, 40.0 * at))
	world.bus.enemy_died.connect(func(_by: int, enemy: Node, _at: Vector2, _shot: int) -> void: _died.append(enemy))
	world.bus.ghost_requested.connect(func(_by: int, _whom: Node, _at: Vector2, _s: float) -> void: _asked += 1)


## `by`'s spell with the card kills `foe`: the ask core/spells sends, and the death.
func _kill(foe: Actor, by: int = -1, seconds: float = 10.0) -> void:
	world.bus.ghost_requested.emit(by if by >= 0 else wizard.id, foe, foe.place(), seconds)
	world.enemies.erase(foe)
	foe.free()


func _ghosts(of: Actor = null) -> Array[Actor]:
	return entities.ghosts_of((of if of != null else wizard).id)


## A ghost of an imp at `at`, up already.
func _ghost(at: Vector2 = Vector2.ZERO, seconds: float = 10.0) -> Actor:
	_kill(world.imp(at), -1, seconds)
	world.run_all(RISE)
	var up: Array[Actor] = _ghosts()
	return up[-1] if not up.is_empty() else null


## While the enemies' time stands still (`StoppedTime`; the Pocket Watch) a ghost goes on as its raiser's friends
## do: it fights, and its seconds run by its own clock, no faster. While its raiser's stands, it stands with them.
func test_it_goes_on_while_the_enemies_time_stands_still() -> void:
	_setup()
	var ghost: Actor = _ghost()
	world.imp(Vector2(120.0, 0.0))
	world.run_all(roundi((AIBrain.RETARGET_TIME + 0.5) / STEP))
	# The Tick steps no body that stands: the fixture steps the foe no more.
	world.enemies.clear()
	var stopped: StoppedTime = world.actors.stopped
	var steps: int = roundi(2.0 / STEP)
	var cast: Array[int] = [0]
	world.bus.actor_cast.connect(func(by: int, _body: Node) -> void: cast[0] += 1 if by == ghost.id else 0)
	for side: int in [ActorsScript.TEAM_WIZARDS, ActorsScript.TEAM_ENEMIES]:
		stopped.stop_all_but(side, 3.0)
		stopped.step(STEP)
		var left: float = ghost.ghost.left
		cast[0] = 0
		world.run_all(steps)
		var goes: bool = side == ActorsScript.TEAM_WIZARDS
		check(absf(left - ghost.ghost.left - (steps * STEP if goes else 0.0)) < 0.001, "side %d goes on: its seconds ran %s" % [side, left - ghost.ghost.left])
		check((cast[0] > 0) == goes, "side %d goes on: it cast %d times" % [side, cast[0]])
		check(stopped.stands(ghost.team()) != goes, "it is no foe to the stop")
		stopped.clear()


func test_a_kill_of_a_spell_with_the_card_raises_what_it_killed() -> void:
	_setup()
	var foe: Actor = world.imp(Vector2(40.0, 0.0))
	foe.health.reset(1.0)
	var staff: StaffBase = AiFixture.staff_entry([&"second_chance", &"bolt"], 1000.0, 1000.0, 0.0, 0.0).staff
	world.spells.call("install_staff", wizard.id, 0, world.spells.call("compile_staff", [&"second_chance", &"bolt"] as Array[StringName], staff))
	var from: Vector2 = wizard.place() + Vector2(14.0, -12.0)
	check(float(world.spells.call("cast_staff", wizard.id, 0, from, from.direction_to(foe.place() + foe.hurtbox.offset), 100.0)) >= 0.0, "it is cast")
	for i in 30:
		world.run_all(1)
		if _asked > 0:
			break
	check_equal(_asked, 1, "one kill, one ask")
	check_equal(_died.size(), 1, "the foe's death is told as ever")
	check_equal(_ghosts().size(), 1, "and it gets up")


func test_a_kill_with_no_such_card_raises_nobody() -> void:
	_setup()
	var foe: Actor = world.imp(Vector2(40.0, 0.0))
	world.combat.call("hit", wizard.id, foe, 1000)
	world.run_all(2)
	check_equal(_died.size(), 1, "it died")
	check_equal(entities.count(), 0, "and stays down")


func test_it_rises_then_stands_on_its_raisers_side_with_less_health() -> void:
	_setup()
	var foe: Actor = world.imp(Vector2(20.0, 0.0))
	foe.stat_scale = 3.0
	foe.players = 2
	_kill(foe)
	var ghost: Actor = _ghosts()[0]
	check_equal(ghost.place(), Vector2(20.0, 0.0), "where the foe fell")
	check(ghost.is_spawning() and not ghost.hurtbox.registered, "getting up nothing hits it")
	world.run_all(RISE)
	check(not ghost.is_spawning() and ghost.hurtbox.registered, "up, it can be hit")
	check_equal(ghost.team(), ActorsScript.TEAM_WIZARDS, "on the wizards' side")
	check_equal(ghost.belongs_to, wizard.id, "belonging to its raiser")
	check_equal(world.actors.ramp_of(ghost.id), world.actors.ramp_of(wizard.id), "casting in its raiser's colours")
	check(is_equal_approx(ghost.health.max_health, IMP.health_for(2, 3.0) * Ghostly.HEALTH_SHARE), "a share of the health it had")
	check_equal(ghost.health.health, ghost.health.max_health, "and full of it")
	check_equal(ghost.caster.staff_count, IMP.staffs.size(), "with its own staffs")


func test_it_goes_for_its_old_friends_and_they_for_it() -> void:
	_setup()
	wizard.set_place(Vector2(-3000.0, 0.0))
	var ghost: Actor = _ghost()
	var foe: Actor = world.imp(Vector2(70.0, 0.0))
	for body: Actor in [foe, ghost] as Array[Actor]:
		body.health.max_health = 1000.0
		body.health.reset(1000.0)
	world.run_all(roundi((AIBrain.RETARGET_TIME + 0.5) / STEP))
	check(AiFixture.ai(ghost).target == foe, "the ghost picks the foe")
	check(AiFixture.ai(foe).target == ghost, "the foe picks the ghost")
	world.run_all(roundi(6.0 / STEP))
	check(foe.health.health < 1000.0, "it hurts the foe")
	check(ghost.health.health < 1000.0, "and is hurt")


func test_its_side_and_its_spells_pass_each_other() -> void:
	_setup(2)
	var ghost: Actor = _ghost()
	check(ghost.allies_pass, "its side's spells pass through it")
	var passes: int = world.projectiles.passed_by(ghost.id)
	check(passes != 0, "and its own through its side")
	var id: int = ghost.id
	ghost.ghost.send_away()
	world.run_all(roundi(1.0 / STEP))
	check_equal(world.projectiles.passed_by(id), 0, "its id passes nobody once it is gone")


func test_it_leaves_as_its_time_is_up_fading() -> void:
	_setup()
	var ghost: Actor = _ghost(Vector2.ZERO, 2.0)
	world.run_all(roundi(1.5 / STEP))
	check(not ghost.ghost.leaving and is_equal_approx(ghost.seen.fade_shown(), 1.0), "it stands, all of it there")
	world.run_all(roundi(0.5 / STEP))
	check(ghost.ghost.leaving, "then it leaves")
	check(not ghost.hurtbox.registered, "nothing hits it any more")
	check(ghost.controller == null, "and nobody drives it")
	var before: float = ghost.seen.fade_shown()
	world.run_all(3)
	check(ghost.seen.fade_shown() < before and ghost.seen.fade_shown() > 0.0, "it fades by and by")
	world.run_all(roundi(1.0 / STEP))
	check_equal(entities.count(), 0, "and is gone")


func test_killed_it_leaves_with_nothing_told_or_dropped() -> void:
	_setup()
	var ghost: Actor = _ghost()
	var died: int = _died.size()
	check(ghost.is_add and ghost.inventory.stacks_in(ItemKinds.bag_of(ItemKinds.COIN)).is_empty(), "it carries no coins")
	world.combat.call("hit", ActorsScript.NONE, ghost, 100000)
	check(is_instance_valid(ghost) and not ghost.is_dying(), "a hit does not free it")
	world.run_all(1)
	check(ghost.ghost.leaving, "it leaves")
	world.run_all(roundi(1.0 / STEP))
	check_equal(entities.count(), 0, "gone")
	check_equal(_died.size(), died, "no second death is told: no loot, no credit")


func test_two_a_wizard_and_a_third_sends_the_oldest_away() -> void:
	_setup(2)
	var first: Actor = _ghost(Vector2(0.0, 0.0))
	var second: Actor = _ghost(Vector2(30.0, 0.0))
	check(first != second and _ghosts().size() == 2, "two stand")
	_kill(world.imp(Vector2(60.0, 0.0)))
	check(first.ghost.leaving and not second.ghost.leaving, "the oldest leaves for the third")
	check_equal(_ghosts().size(), Risen.MOST, "two are up")
	_kill(world.imp(Vector2(0.0, 60.0)), world.players[1].id)
	check_equal(_ghosts(world.players[1]).size(), 1, "another wizard has their own")
	check_equal(_ghosts().size(), Risen.MOST, "which takes none of the first's")


func test_a_blast_that_kills_many_raises_two() -> void:
	_setup()
	for at in 6:
		_kill(world.imp(Vector2(20.0 * at, 0.0)))
	check_equal(entities.count(EntitiesScript.GHOST), Risen.MOST, "no more than two, none sent off as it rises")
	world.run_all(RISE)
	check_equal(_ghosts().size(), Risen.MOST, "and both stand")


func test_a_ghosts_kill_raises_nobody() -> void:
	_setup()
	var ghost: Actor = _ghost()
	_kill(world.imp(Vector2(40.0, 0.0)), ghost.id)
	check_equal(_ghosts().size(), 1, "still the one")


func test_a_foes_kill_raises_nobody() -> void:
	_setup()
	var foe: Actor = world.imp(Vector2(80.0, 0.0))
	_kill(world.imp(Vector2(40.0, 0.0)), foe.id)
	check_equal(entities.count(), 0, "none")


func test_a_totems_kill_counts_for_its_caster() -> void:
	_setup()
	world.bus.entity_spawn_requested.emit(wizard.id, EntitiesScript.TOTEM, Vector2(20.0, 0.0), 20.0, SpellTag.make(wizard.id, 0, 0, 0))
	var totem: Actor = entities.body_of_kind(EntitiesScript.TOTEM, wizard.id)
	check(totem != null, "a totem stands")
	if totem == null:
		return
	_kill(world.imp(Vector2(40.0, 0.0)), totem.id)
	check_equal(_ghosts().size(), 1, "its caster's ghost gets up")


func test_a_possessed_foes_kill_counts_for_who_drives_it() -> void:
	_setup()
	var driven: Actor = world.imp(Vector2(80.0, 0.0))
	check(Possession.begin(wizard, driven, 5.0) != null, "possessed")
	_kill(world.imp(Vector2(40.0, 0.0)), driven.id)
	check_equal(_ghosts().size(), 1, "the wizard's ghost gets up")


func test_killed_over_a_hole_it_gets_up_at_the_edge() -> void:
	_setup()
	var hole := Rect2(100.0, -40.0, 80.0, 80.0)
	world.projectiles.set_holes([hole] as Array[Rect2])
	_kill(world.imp(Vector2(140.0, 0.0)))
	check(not hole.has_point(_ghosts()[0].place()), "on the ground")
	var beside := Vector2(90.0, 0.0)
	_kill(world.imp(beside), wizard.id)
	check_equal(_ghosts()[-1].place(), beside, "one that fell beside it, where it fell")
	world.run_all(RISE + 4)
	check_equal(_ghosts().size(), 2, "and there they stand")


func test_one_with_a_mend_and_a_bolt_spares_its_friends() -> void:
	_setup()
	var data: EnemyBase = AiFixture.staffed([[&"mend", &"bolt"], [&"bolt"]])
	_kill(world.imp(Vector2(40.0, 0.0), data))
	world.run_all(RISE)
	var ghost: Actor = _ghosts()[0]
	check(world.projectiles.passed_by(ghost.id) != 0, "its bolt never hurts them")


func test_a_boss_a_mini_boss_and_a_ghost_do_not_rise() -> void:
	_setup()
	var boss: EnemyBase = IMP.duplicate() as EnemyBase
	boss.boss = true
	_kill(world.imp(Vector2.ZERO, boss))
	var mini: EnemyBase = IMP.duplicate() as EnemyBase
	mini.stagger = &"mini_boss"
	_kill(world.imp(Vector2.ZERO, mini))
	check_equal(entities.count(), 0, "neither gets up")
	check(not Risen.may_rise(_ghost()), "nor a ghost again")


func test_an_elite_rises_as_one() -> void:
	_setup()
	var foe: Actor = IMP.scene.instantiate() as Actor
	foe.data = IMP
	foe.elite_card = &"faster"
	world.wire(foe)
	root.add_child(foe)
	foe.harm = 1.4
	_kill(foe)
	var ghost: Actor = _ghosts()[0]
	check_equal(ghost.harm, 1.4, "hitting as hard for its place")
	check(ghost.is_elite() and ghost.caster.cards_of(0).has(&"faster"), "with its card on its staff")


func test_one_that_lay_in_wait_gets_up_awake() -> void:
	_setup()
	var data: EnemyBase = IMP.duplicate() as EnemyBase
	data.profile = data.profile.duplicate() as AIProfile
	data.profile.wakes_within = 40.0
	var foe: Actor = IMP.scene.instantiate() as Actor
	foe.data = data
	foe.set_local_place(Vector2(500.0, 0.0))
	foe.events = world.bus
	foe.combat = world.combat
	foe.projectiles = world.projectiles
	foe.spells = world.spells
	foe.actors = world.actors
	root.add_child(foe)
	check(AiFixture.ai(foe).is_lying(), "the foe lies in wait")
	_kill(foe)
	check(not AiFixture.ai(_ghosts()[0]).is_lying(), "its ghost does not")


func test_it_goes_with_its_raiser_and_with_a_new_world() -> void:
	_setup()
	_ghost()
	entities.clear()
	check_equal(entities.count(), 0, "a new world has none")
	var ghost: Actor = _ghost()
	wizard.leave_play()
	world.run_all(1)
	check(ghost.ghost.leaving, "its raiser gone, it leaves")


## A fight rolled back from snapshots taken as a ghost rises, stands and leaves plays on as it did.
func test_a_fight_with_a_ghost_rolled_back_plays_on_the_same() -> void:
	var loose: int = roundi(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for at: float in [Ghostly.RISE_SECONDS * 0.5, 1.5, 2.0 + Ghostly.RISE_SECONDS + Ghostly.LEAVE_SECONDS * 0.5]:
		var fight := ContentFight.new(root, ContentFight.CARD, preload("res://content/spells/carriers/bolt/bolt.tres"))
		var body: Actor = fight.fight.players[0]
		var foe: Actor = fight.fight.enemies[1]
		fight.fight.bus.ghost_requested.emit(body.id, foe, foe.place(), 2.0)
		var ticks: int = roundi(at * 60.0)
		for i in ticks:
			fight.step()
		check_equal(fight.entities.count(EntitiesScript.GHOST), 1, "%.1f s: a ghost" % at)
		var snapshot := Snapshot.take(fight.areas(), fight.world)
		for problem in snapshot.problems:
			check(false, problem)
		var first := Desync.new()
		for i in AFTER:
			fight.step()
			first.capture(fight.areas())
		for again in 2:
			for problem in fight.restore(snapshot, ticks - 1):
				check(false, problem)
			check_equal(fight.entities.count(EntitiesScript.GHOST), 1, "%.1f s: the ghost is back" % at)
			var later := Desync.new()
			for i in AFTER:
				fight.step()
				later.capture(fight.areas())
			check_equal(Desync.first_parting(first, later), -1, "%.1f s, rolled back (%d), plays on as it did: %s" % [at, again, Desync.compare(first, later)])
		fight.free_all()
	check_equal(roundi(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), loose, "no ghost of before a restore is left behind")


func test_the_card_says_what_it_does() -> void:
	check_equal(CARD.behaviour, ModifierBase.Behaviour.SECOND_CHANCE, "its behaviour")
	check(CARD.description.length() <= 90, "short")
	check(CARD.blueprint != null and CARD.blueprint.deed == &"", "found as most cards are, by a blueprint that drops")
	check_equal(CARD.foes_copy, 2, "not for foes")
