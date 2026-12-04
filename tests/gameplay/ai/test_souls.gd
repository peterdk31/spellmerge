extends "res://tests/support/suite.gd"
## The souls (gameplay/ai/README.md, "Souls"; Entities, SoulController, SoulLook): a wizard whose RB
## staff holds a bolt and the Staff Souls sigil (content/sigils/staff_souls) calls a soul every 2.5 s,
## up to four; they float by it, aim and cast the bolt by themselves at their own cooldown and mana, pass
## their friends, can be hurt and fall, come back after a while, are put back when left far behind, go
## when the sigil comes off, and play the same through a snapshot. Each test builds its own world
## (ai_fixture.gd) with Entities on it, stepped by hand in fixed steps.

const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const ContentFight := preload("res://tests/core/content_fight.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const SOULS: SigilBase = preload("res://content/sigils/staff_souls/staff_souls.tres")

const STEP: float = 0.0625
## Ticks a snapshot is played on after, in the content fight (at its own 60 a second).
const AFTER: int = 360

var world: AiFixture = null
var entities: EntitiesScript = null
var wizard: Actor = null
var _wizard_casts: int = 0


func after_each() -> void:
	if entities != null and is_instance_valid(entities):
		entities.free()
	entities = null
	if world != null:
		world.free_all()
	world = null
	wizard = null
	_wizard_casts = 0


## A world with one wizard at the origin holding a bolt on RB with the sigil on it, and Entities.
func _setup() -> void:
	world = AiFixture.new(root, 0)
	entities = EntitiesScript.new()
	entities.events = world.bus
	entities.projectiles = world.projectiles
	entities.spells = world.spells
	entities.actors = world.actors
	entities.combat = world.combat
	root.add_child(entities)
	var staff := StaffBase.new()
	staff.id = &"test"
	staff.display_name = "Test staff"
	staff.slots = 3
	staff.cooldown = 0.25
	staff.max_mana = 100.0
	staff.mana_regen = 20.0
	staff.head = preload("res://content/wizard/staffs/star/head@2x.png")
	var hands: Array[StaffBase] = [staff, null, null, null]
	wizard = world.wizard(0, Vector2.ZERO, null, staff, [[&"bolt"], [], [], []], hands)
	world.players.append(wizard)
	# Put on as a player puts it on: from the sigils bag, through the inventory.
	wizard.inventory.registry = world.registry
	wizard.inventory.add(ItemStack.of(ItemKinds.SIGIL, SOULS.id, 1))
	check_equal(wizard.inventory.put_sigil(0, SOULS.id), Inventory.Refusal.NONE, "the sigil put on RB's staff")
	wizard.caster.cast_done.connect(func(_at: int, _o: Vector2, _d: Vector2) -> void: _wizard_casts += 1)


## `seconds` of the world: the wizard (its caster asks for the souls), every enemy, the systems and
## Entities (the souls step there).
func _run(seconds: float) -> void:
	for i in roundi(seconds / STEP):
		wizard.step(STEP)
		wizard.set_local_place(wizard.position + wizard.velocity * STEP)
		for enemy in world.enemies:
			if is_instance_valid(enemy) and enemy.is_inside_tree():
				enemy.step(STEP)
				enemy.set_local_place(enemy.position + enemy.velocity * STEP)
		world.combat.step(STEP)
		world.projectiles.step(STEP)
		world.spells.call("step", STEP)
		world.board.step(STEP)
		entities.step(STEP)


func _souls() -> Array[Actor]:
	return entities.souls_of(wizard.id)


func test_souls_come_one_by_one_up_to_four() -> void:
	_setup()
	_run(2.375)
	check_equal(_souls().size(), 0, "none before 2.5 s")
	for n in range(1, 5):
		_run(2.5)
		check_equal(_souls().size(), n, "%d after %.1f s" % [n, 2.5 * n])
	_run(10.0)
	check_equal(_souls().size(), 4, "never more than four")
	check_equal(entities.count(EntitiesScript.SOUL, wizard.id), 4, "four rows")
	var soul: Actor = _souls()[0]
	check(soul.caster.staff_of(0) == wizard.caster.staff_of(0) and soul.caster.cards_of(0)[0] == &"bolt", "a soul holds a copy of the staff and its bolt")
	check_equal(soul.belongs_to, wizard.id, "it belongs to its holder")
	check_equal(soul.team(), wizard.team(), "on its holder's team")
	check(soul.get_node_or_null(^"Look") is SoulLook and soul.get_node_or_null(^"Face") is Face, "it is drawn as a soul, with a face")
	check(not soul.ticking, "Entities steps it")


func test_souls_follow_their_holder_to_spots_of_their_own() -> void:
	_setup()
	_run(10.0)
	for i in 48:
		wizard.set_local_place(wizard.place() + Vector2(4.0, 0.0))
		_run(STEP)
	_run(3.0)
	var spots: Array[Vector2] = []
	for soul in _souls():
		var from: Vector2 = soul.place() - wizard.place()
		check(from.length() <= 48.0, "a soul floats by its holder (%s from it)" % from)
		spots.append(from.snapped(Vector2(8.0, 8.0)))
	for i in spots.size():
		check_equal(spots.count(spots[i]), 1, "each soul has a spot of its own")


func test_souls_aim_and_cast_by_themselves_and_the_holder_never_does() -> void:
	_setup()
	var imp: Actor = world.imp(Vector2(140.0, 0.0))
	var start: float = imp.health.health
	var soul_casts: Array[int] = [0]
	# A hit on the wizard holds its time a little (the hit-stop): a soul by 3 s.
	_run(3.0)
	check_equal(_souls().size(), 1, "one soul")
	if _souls().is_empty():
		return
	var soul: Actor = _souls()[0]
	soul.caster.cast_done.connect(func(_at: int, _o: Vector2, _d: Vector2) -> void: soul_casts[0] += 1)
	# Its holder holds the staff's button down all the while.
	wizard.intent.hold(0, true)
	_run(2.0)
	check(soul_casts[0] >= 2, "the soul cast its bolt by itself (%d)" % soul_casts[0])
	check(soul.aim.dot((imp.place() - soul.place()).normalized()) > 0.9, "aimed at the imp")
	check(imp.health.health < start, "and hurt it")
	check_equal(_wizard_casts, 0, "its holder never cast that staff")


func test_a_souls_spells_pass_its_friends() -> void:
	_setup()
	_run(2.5)
	var soul: Actor = _souls()[0]
	check_equal(world.projectiles.passed_by(soul.id), ProjectileManagerScript.PLAYER_LAYERS, "its spells pass every wizard and the wizards' side")
	check_equal(world.projectiles.passed_by(wizard.id), 0, "its holder's own spells pass nobody")


func test_a_fallen_soul_comes_back_after_a_while() -> void:
	_setup()
	_run(10.0)
	var soul: Actor = _souls()[0]
	var soul_id: int = soul.id
	soul.health.take(EntitiesScript.SOUL_HEALTH + 1.0)
	_run(STEP)
	check_equal(_souls().size(), 3, "it fell")
	check_equal(entities.count(EntitiesScript.SOUL, wizard.id), 4, "its row is kept: no fifth soul comes")
	check_equal(world.projectiles.passed_by(soul_id), 0, "its id passes nobody once it fell")
	_run(EntitiesScript.SOUL_RETURN - 0.25)
	check_equal(_souls().size(), 3, "not back yet")
	_run(0.5)
	check_equal(_souls().size(), 4, "back after SOUL_RETURN seconds")
	for back in _souls():
		check(back.health.health > 0.0, "standing")


func test_foes_hurt_souls() -> void:
	_setup()
	_run(2.5)
	var soul: Actor = _souls()[0]
	var before: float = soul.health.health
	var imp: Actor = world.imp(Vector2(200.0, 0.0))
	world.combat.hit(imp.id, soul, 3)
	check(soul.health.health < before, "a foe's hit hurts a soul")


func test_a_soul_left_far_behind_is_put_back() -> void:
	_setup()
	_run(2.5)
	var soul: Actor = _souls()[0]
	wizard.set_local_place(Vector2(EntitiesScript.SOUL_LEASH + 200.0, 0.0))
	_run(STEP)
	check(soul.place().distance_to(wizard.place()) < 8.0, "put back at its holder's feet")


func test_the_sigil_taken_off_sends_the_souls_away() -> void:
	_setup()
	_run(5.0)
	check_equal(_souls().size(), 2, "two souls")
	wizard.inventory.take_sigil(0, SOULS.id)
	check_equal(entities.count(EntitiesScript.SOUL, wizard.id), 0, "they go")
	_run(5.0)
	check_equal(entities.count(EntitiesScript.SOUL, wizard.id), 0, "and none come")


## A fight whose wizard's staff holds the sigil (put on through its inventory) rolled back from a
## snapshot taken with souls out plays on as it did, twice (online-ready N10b): the souls are made
## again by Entities (`remake_body`) with their staff.
func test_a_soul_fight_rolled_back_plays_on_the_same() -> void:
	var fight := ContentFight.new(root, ContentFight.CARD, preload("res://content/spells/carriers/bolt/bolt.tres"))
	var body: Actor = fight.fight.players[0]
	body.inventory.registry = fight.fight.registry
	body.inventory.add(ItemStack.of(ItemKinds.SIGIL, SOULS.id, 1))
	check_equal(body.inventory.put_sigil(0, SOULS.id), Inventory.Refusal.NONE, "the sigil put on RB's staff")
	# Two souls out (2.5 s a soul at 60 ticks a second), a third coming after the snapshot.
	for i in 330:
		fight.step()
	check_equal(fight.entities.souls_of(body.id).size(), 2, "two souls out")
	var snapshot := Snapshot.take(fight.areas(), fight.world)
	for problem in snapshot.problems:
		check(false, problem)
	var first := Desync.new()
	for i in AFTER:
		fight.step()
		first.capture(fight.areas())
	check(fight.entities.souls_of(body.id).size() >= 3, "a soul came after the snapshot")
	for again in 2:
		for problem in fight.restore(snapshot, 329):
			check(false, problem)
		var souls: Array[Actor] = fight.entities.souls_of(body.id)
		check_equal(souls.size(), 2, "the two souls are back (%d)" % again)
		for soul in souls:
			check(soul.get_node_or_null(^"Mind") is SoulController and soul.caster.cards_of(0).has(&"bolt"), "made again with its mind and staff")
			check(soul.get_node_or_null(^"Look") is SoulLook and soul.get_node_or_null(^"Face") is Face, "and its look and face")
		var later := Desync.new()
		for i in AFTER:
			fight.step()
			later.capture(fight.areas())
		check_equal(Desync.first_parting(first, later), -1, "the soul fight rolled back (%d) plays on as it did: %s" % [again, Desync.compare(first, later)])
	fight.free_all()


func test_souls_go_with_their_holder() -> void:
	_setup()
	_run(5.0)
	var ids: Array[int] = []
	for soul in _souls():
		ids.append(soul.id)
	check_equal(ids.size(), 2, "two souls")
	wizard.leave_play()
	entities.step(STEP)
	check_equal(entities.count(EntitiesScript.SOUL), 0, "its holder gone, its standing souls end")
	for id in ids:
		check_equal(world.projectiles.passed_by(id), 0, "and their ids pass nobody")


func test_a_quiet_clear_ends_the_souls_and_their_passing() -> void:
	_setup()
	_run(5.0)
	var ids: Array[int] = []
	for soul in _souls():
		ids.append(soul.id)
	entities.clear()
	check_equal(entities.count(EntitiesScript.SOUL), 0, "a new world's clear ends them")
	for id in ids:
		check_equal(world.projectiles.passed_by(id), 0, "and their ids pass nobody")
	_run(2.5)
	check_equal(_souls().size(), 1, "and they gather again, one by one")


func test_the_staff_off_its_hand_sends_its_souls_away() -> void:
	_setup()
	_run(5.0)
	check_equal(_souls().size(), 2, "two souls")
	wizard.caster.empty_hand(0)
	check_equal(entities.count(EntitiesScript.SOUL, wizard.id), 0, "the staff put away: they go")


## An enemy holding a summoning staff (an enemy's staff entry may name sigils): its souls fight for it,
## but pass nobody: enemies hurt each other, and a soul of theirs hurts the wizards.
func test_an_enemys_souls_pass_nobody() -> void:
	_setup()
	world.entities = entities
	var enemy: Actor = world.staffed_enemy([[&"bolt"]], Vector2(300.0, 0.0))
	var sigils: Array[SigilBase] = [SOULS]
	enemy.caster.set_sigils(0, sigils)
	_run(2.5)
	var souls: Array[Actor] = entities.souls_of(enemy.id)
	check_equal(souls.size(), 1, "the enemy's soul came")
	if souls.is_empty():
		return
	check_equal(souls[0].team(), enemy.team(), "on its holder's team")
	check_equal(world.projectiles.passed_by(souls[0].id), 0, "its spells pass nobody")
