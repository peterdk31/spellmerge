extends "res://tests/support/suite.gd"
## The souls (gameplay/ai/README.md, "Souls"; Entities, an AIBrain kept by its holder, SoulLook): a
## wizard whose RB staff holds a bolt and the Staff Souls sigil (content/sigils/staff_souls) calls a soul
## every 2.5 s, up to four a staff (two such staffs, eight); they keep by it, play the staff as the AI
## does (leading a moving foe, going in with a swing and back, healing their holder with a mend and never
## a foe, dashing only within their leash) at its own cooldown and mana, pass their friends, can be hurt
## and fall, come back after a while, are put back when left far behind, go when the sigil comes off, and
## play the same through a snapshot. Each test builds its own world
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
## Steps of the world counted (`_run_counted`).
var _ticks: int = 0


func after_each() -> void:
	if entities != null and is_instance_valid(entities):
		entities.free()
	entities = null
	if world != null:
		world.free_all()
	world = null
	wizard = null
	_summoner = null
	_wizard_casts = 0
	_ticks = 0


## A world with one wizard at the origin holding `cards` on RB with the sigil on it (and `second`, when
## given, on LB, the sigil on it too), and Entities.
func _setup(cards: Array = [&"bolt"], second: Array = []) -> void:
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
	var hands: Array[StaffBase] = [staff, staff if not second.is_empty() else null, null, null]
	wizard = world.wizard(0, Vector2.ZERO, null, staff, [cards, second, [], []], hands)
	world.players.append(wizard)
	# Put on as a player puts it on: from the sigils bag, through the inventory.
	wizard.inventory.registry = world.registry
	wizard.inventory.add(ItemStack.of(ItemKinds.SIGIL, SOULS.id, 2 if not second.is_empty() else 1))
	check_equal(wizard.inventory.put_sigil(0, SOULS.id), Inventory.Refusal.NONE, "the sigil put on RB's staff")
	if not second.is_empty():
		check_equal(wizard.inventory.put_sigil(1, SOULS.id), Inventory.Refusal.NONE, "and on LB's")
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


## Regression (2026-12-23): a soul leaving in the steps let go of its own totem only as its node left the
## tree, when Entities, the parent of both, was busy: the totem stayed ("Parent node is busy").
func test_a_soul_leaving_in_the_steps_takes_its_totem_along() -> void:
	_soul_leaves_with_its_totem(true)


## The same as its holder leaves between ticks or at a tick's close.
func test_a_soul_leaving_outside_the_steps_takes_its_totem_along() -> void:
	_soul_leaves_with_its_totem(false)


func _soul_leaves_with_its_totem(in_steps: bool) -> void:
	_setup()
	_run(3.0)
	var soul: Actor = _souls()[0]
	world.bus.entity_spawn_requested.emit(soul.id, EntitiesScript.TOTEM, Vector2(40.0, 0.0), 20.0, 1 << 20)
	var totem: Actor = entities.body_of_kind(EntitiesScript.TOTEM, soul.id)
	check(totem != null and totem.is_inside_tree(), "its totem stands")
	if totem == null:
		return
	TreeLater.holding = in_steps
	entities.enemy_gone(wizard.id)
	check(not TreeLater.in_play(soul) and not TreeLater.in_play(totem), "both out of play at once")
	TreeLater.run()
	check(not soul.is_inside_tree() and not totem.is_inside_tree(), "and out of the tree after them")
	check_equal(entities.count(), 0, "none left")


func test_souls_come_one_by_one_up_to_four() -> void:
	_setup()
	wizard.harm = 1.4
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
	check_equal(soul.harm, 1.4, "hitting as hard for its place")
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
	# The imp stands through the soul's bolts (its own health is halved, 2026-12-05): this is about the aim.
	imp.health.max_health = 1000.0
	imp.health.reset(1000.0)
	var start: float = imp.health.health
	var soul_casts: Array[int] = [0]
	# A hit on the wizard holds its time a little (the hit-stop): a soul by 2.6 s.
	_run(2.6)
	check_equal(_souls().size(), 1, "one soul")
	if _souls().is_empty():
		return
	var soul: Actor = _souls()[0]
	# It stands through the imp's hits (a soul has 1 health): this is about its aim.
	soul.health.max_health = 100000.0
	soul.health.reset(100000.0)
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


## A fallen soul leaves a wisp (`SoulWisps`: asked in the step, drawn after it), which fades out over
## WISP_TIME; every soul's glow is the one shared art and blend, loaded with the script.
func test_a_fallen_soul_leaves_a_wisp_that_fades_and_every_glow_is_shared() -> void:
	_setup()
	_run(5.0)
	var souls: Array[Actor] = _souls()
	check(souls.size() >= 2, "two souls out")
	for soul in souls:
		var look := soul.get_node(^"Look") as SoulLook
		check(look.glow.texture == SoulLook.GLOW_ART and look.glow.material == SoulLook.GLOW_BLEND, "%s: the shared glow" % soul.name)
	check_equal(SoulLook.GLOW_ART.get_width(), SoulLook.GLOW_PIXELS, "the glow's art is GLOW_PIXELS wide")
	var wisps: SoulWisps = entities.get_node(^"Wisps") as SoulWisps
	check_equal(wisps.showing(), 0, "no wisp before a soul falls")
	souls[0].health.take(EntitiesScript.SOUL_HEALTH + 1.0)
	_run(STEP)
	check_equal(wisps.showing(), 1, "a wisp where it fell")
	_run(SoulWisps.WISP_TIME + STEP)
	check_equal(wisps.showing(), 0, "faded out")


func test_foes_hurt_souls() -> void:
	_setup()
	_run(2.5)
	var soul: Actor = _souls()[0]
	var before: float = soul.health.health
	var imp: Actor = world.imp(Vector2(200.0, 0.0))
	world.combat.hit(imp.id, soul, 3)
	check(soul.health.health < before, "a foe's hit hurts a soul")


## The owner, 2026-12-04 ("Let's try with 1hp"): a soul has 1 health, so one foe's hit of 1 damage pops
## it, and it comes back after SOUL_RETURN as any fallen soul.
func test_one_hit_of_one_damage_ends_a_soul() -> void:
	_setup()
	_run(2.5)
	check_equal(_souls().size(), 1, "one soul")
	var soul: Actor = _souls()[0]
	check_equal(soul.health.health, 1.0, "it has 1 health")
	var imp: Actor = world.imp(Vector2(200.0, 0.0))
	world.combat.hit(imp.id, soul, 1)
	_run(STEP)
	check_equal(_souls().size(), 0, "one hit of 1 damage popped it")
	check_equal(entities.souls_of_staff(wizard.id, 0), 1, "its row is kept, a fallen soul counted")
	_run(EntitiesScript.SOUL_RETURN + 0.25)
	check(_souls().size() >= 1, "it comes back")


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
	# The staff's one pool the souls cast from (and their turns, hashed with the Caster).
	var pool: float = body.caster.mana_of(0)
	var first := Desync.new()
	for i in AFTER:
		fight.step()
		first.capture(fight.areas())
	check(fight.entities.souls_of_staff(body.id, 0) >= 3, "a soul came after the snapshot (a fallen one counted: a soul has 1 health)")
	for again in 2:
		for problem in fight.restore(snapshot, 329):
			check(false, problem)
		var souls: Array[Actor] = fight.entities.souls_of(body.id)
		check_equal(souls.size(), 2, "the two souls are back (%d)" % again)
		check_equal(body.caster.mana_of(0), pool, "the staff's pool as it was (%d)" % again)
		for soul in souls:
			check(soul.caster.pool_holder == body and soul.caster.pool_hand == 0, "a soul made again casts from its holder's staff's pool")
			check_equal(soul.caster.mana_of(0), pool, "and reads it")
		for soul in souls:
			check(soul.get_node_or_null(^"Mind") is AIController and soul.caster.cards_of(0).has(&"bolt"), "made again with its mind and staff")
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
## and pass nobody's side: enemies hurt each other, and a soul of theirs hurts the wizards. But a soul
## spares its summoner (the owner, 2026-12-04: "Souls spare their summoner").
func test_an_enemys_souls_pass_nobody_but_their_summoner() -> void:
	var souls: Array[Actor] = _enemy_with_a_soul()
	if souls.is_empty():
		return
	var enemy: Actor = _summoner
	check_equal(souls[0].team(), enemy.team(), "on its holder's team")
	check_equal(world.projectiles.passed_by(souls[0].id), 0, "its spells pass no side")
	check_equal(world.projectiles.spared_by(souls[0].id), enemy.id, "but they spare its summoner")
	check_equal(world.projectiles.spared_by(enemy.id), -1, "its summoner's own spare nobody")


## The elite holding a soul's staff, set by `_enemy_with_a_soul`.
var _summoner: Actor = null


## The world (`_setup`) with an enemy at (300, 0) holding a bolt staff with the sigil, run until its
## soul came: its souls (one, checked).
func _enemy_with_a_soul() -> Array[Actor]:
	_setup()
	world.entities = entities
	_summoner = world.staffed_enemy([[&"bolt"]], Vector2(300.0, 0.0))
	# It stands through the souls' bolts, whatever an enemy's own health is: these tests are about the souls.
	_summoner.health.max_health = 1000.0
	_summoner.health.reset(1000.0)
	var sigils: Array[SigilBase] = [SOULS]
	_summoner.caster.set_sigils(0, sigils)
	_run(2.5)
	var souls: Array[Actor] = entities.souls_of(_summoner.id)
	check_equal(souls.size(), 1, "the enemy's soul came")
	return souls


## The soul at (120, 0) casts its bolt west, `between` standing at (60, 0) on its way to the wizard at
## the origin; only the shots and their hits step (nobody walks or casts again). The wizard's health lost
## and `between`'s.
func _soul_casts_through(soul: Actor, between: Actor) -> Array[float]:
	soul.set_local_place(Vector2(120.0, 0.0))
	between.set_local_place(Vector2(60.0, 0.0))
	wizard.set_local_place(Vector2.ZERO)
	# The wizard's own souls (it holds the sigil too) stood aside, out of the bolt's way.
	for own: Actor in _souls():
		own.set_local_place(Vector2(0.0, -200.0))
	soul.aim = Vector2.LEFT
	var wizard_full: float = wizard.health.health
	var between_full: float = between.health.health
	# Its staff ready again (its cooldown and mana stepped, nothing else), the air cleared, it casts.
	var cast: bool = false
	for i in roundi(3.0 / STEP):
		world.projectiles.clear()
		world.combat.step(STEP)
		world.projectiles.step(STEP)
		cast = soul.caster.cast(0)
		if cast:
			break
		soul.caster.step(STEP)
		world.spells.call("step", STEP)
	check(cast, "the soul casts")
	for i in roundi(1.5 / STEP):
		world.combat.step(STEP)
		world.projectiles.step(STEP)
		world.spells.call("step", STEP)
	return [wizard_full - wizard.health.health, between_full - between.health.health]


func test_an_elites_souls_bolt_passes_its_elite_and_hits_the_wizard() -> void:
	var souls: Array[Actor] = _enemy_with_a_soul()
	if souls.is_empty():
		return
	var lost: Array[float] = _soul_casts_through(souls[0], _summoner)
	check_equal(lost[1], 0.0, "its bolt passes its summoner")
	check(lost[0] > 0.0, "and hits the wizard behind it: %s" % [lost])


func test_an_elites_souls_bolt_still_hits_its_other_soul() -> void:
	# Only the summoner's own body is spared, never what belongs to it.
	var souls: Array[Actor] = _enemy_with_a_soul()
	if souls.is_empty():
		return
	for i in 8:
		_run(1.0)
		souls = entities.souls_of(_summoner.id)
		if souls.size() >= 2:
			break
	check_equal(souls.size(), 2, "its second soul came")
	if souls.size() < 2:
		return
	_summoner.set_local_place(Vector2(300.0, 200.0))
	var lost: Array[float] = _soul_casts_through(souls[0], souls[1])
	check(lost[1] > 0.0, "its other soul in its way is hit: %s" % [lost])


## `body` casts its staff on `hand` once it is ready (its cooldown and mana stepped, nothing else; the
## air cleared), then only the shots and their hits step for `seconds`.
func _cast_when_ready(body: Actor, hand: int, seconds: float = 1.0) -> void:
	var cast: bool = false
	for i in roundi(3.0 / STEP):
		world.projectiles.clear()
		world.combat.step(STEP)
		world.projectiles.step(STEP)
		cast = body.caster.cast(hand)
		if cast:
			break
		body.caster.step(STEP)
		world.spells.call("step", STEP)
	check(cast, "%s casts" % body.name)
	for i in roundi(seconds / STEP):
		world.combat.step(STEP)
		world.projectiles.step(STEP)
		world.spells.call("step", STEP)


## An elite holding the souls' staff on RB and a blast on LB, at (300, 0), its soul come: [elite, soul].
func _elite_with_a_blast() -> Array:
	_setup()
	world.entities = entities
	_summoner = world.staffed_enemy([[&"bolt"], [&"fire", &"blast", &"pulse"]], Vector2(300.0, 0.0))
	var sigils: Array[SigilBase] = [SOULS]
	_summoner.caster.set_sigils(0, sigils)
	_run(2.5)
	var souls: Array[Actor] = entities.souls_of(_summoner.id)
	check_equal(souls.size(), 1, "the elite's soul came")
	return [_summoner, souls[0] if not souls.is_empty() else null]


func test_an_elites_blast_spares_its_souls() -> void:
	# The owner, 2026-12-04: "Yes, both ways": a summoner and its souls never hit each other.
	var pair: Array = _elite_with_a_blast()
	var soul: Actor = pair[1]
	if soul == null:
		return
	check(world.projectiles.passes_owned(_summoner.id), "the elite's spells pass what belongs to it")
	soul.set_local_place(_summoner.place() + Vector2(14.0, 0.0))
	var full: float = soul.health.health
	_cast_when_ready(_summoner, 1)
	check_equal(soul.health.health, full, "its blast passes its soul")


func test_another_enemys_blast_still_hits_an_elites_soul() -> void:
	var pair: Array = _elite_with_a_blast()
	var soul: Actor = pair[1]
	if soul == null:
		return
	var other: Actor = world.staffed_enemy([[&"fire", &"blast", &"pulse"]], Vector2(300.0, -200.0))
	world.enemies.erase(other)
	soul.set_local_place(other.place() + Vector2(14.0, 0.0))
	var full: float = soul.health.health
	_cast_when_ready(other, 0)
	check(soul.health.health < full, "another enemy's blast hurts it (everything hurts everything)")


func test_an_elite_hurt_by_its_soul_holds_no_grudge_against_it() -> void:
	var pair: Array = _elite_with_a_blast()
	var soul: Actor = pair[1]
	if soul == null:
		return
	var mind: AIController = world.ai(_summoner)
	check(mind != null, "the elite's mind")
	if mind == null:
		return
	mind.brain.hurt_by(soul.id)
	check(mind.brain.grudge != soul, "no grudge against its own soul")


func test_an_elites_soul_hurt_by_its_elite_holds_no_grudge_against_it() -> void:
	# Its spells pass its summoner: a grudge would have it stand shooting through it (the elite's own
	# attacks hurt its souls, "Everything hurts everything").
	var souls: Array[Actor] = _enemy_with_a_soul()
	if souls.is_empty():
		return
	var mind := souls[0].get_node_or_null(^"Mind") as AIController
	check(mind != null, "the soul's mind")
	if mind == null:
		return
	mind.brain.hurt_by(_summoner.id)
	check(mind.brain.grudge != _summoner, "no grudge against its summoner")
	var other: Actor = _still_imp(Vector2(340.0, 0.0))
	mind.brain.hurt_by(other.id)
	check(mind.brain.grudge == other, "but one against another of its side that hurt it")


func test_an_elites_souls_bolt_still_hits_another_enemy() -> void:
	var souls: Array[Actor] = _enemy_with_a_soul()
	if souls.is_empty():
		return
	_summoner.set_local_place(Vector2(300.0, 200.0))
	var other: Actor = _still_imp(Vector2(100.0, 0.0))
	var lost: Array[float] = _soul_casts_through(souls[0], other)
	check(lost[1] > 0.0, "another enemy in its way is hit (everything hurts everything): %s" % [lost])
	check_equal(lost[0], 0.0, "and stops the bolt short of the wizard")


## An imp that stands for the test, stepped by nobody (it neither walks nor fights back), at `at`.
func _still_imp(at: Vector2) -> Actor:
	var imp: Actor = world.imp(at)
	world.enemies.erase(imp)
	return imp


## The farthest any soul of the wizard stood from it over `seconds` of the world.
func _farthest_over(seconds: float) -> float:
	var most: float = 0.0
	for i in roundi(seconds / STEP):
		_run(STEP)
		for soul in _souls():
			most = maxf(most, soul.place().distance_to(wizard.place()))
	return most


func test_a_soul_plays_by_the_ai_on_its_holders_side_and_warns_of_nothing() -> void:
	_setup()
	_run(2.5)
	var soul: Actor = _souls()[0]
	var mind := soul.get_node_or_null(^"Mind") as AIController
	check(mind != null, "an AI drives it")
	if mind == null:
		return
	check_equal(mind.profile, EntitiesScript.SOUL_PROFILE, "by the souls' profile")
	check(mind.brain.ward == wizard, "kept by its holder")
	check(mind.brain.entities == entities and mind.brain.board == entities.board, "with Entities and its team board")
	check(mind.profile.leash > 0.0, "on a leash")
	check(not mind.brain.warns(), "an ally: it telegraphs nothing")


func test_a_soul_leads_a_moving_foe() -> void:
	_setup()
	var imp: Actor = _still_imp(Vector2(-90.0, -150.0))
	var leads: Array[float] = []
	_run(2.5)
	check_equal(_souls().size(), 1, "one soul")
	if _souls().is_empty():
		return
	var soul: Actor = _souls()[0]
	soul.caster.cast_done.connect(func(_at: int, from: Vector2, way: Vector2) -> void:
		# How far ahead of the imp (along its walk, +x) the cast went, in radians.
		var straight: Vector2 = imp.place() + imp.body_offset - from
		leads.append(absf(straight.angle_to(way)) * signf(way.normalized().x - straight.normalized().x)))
	# The imp walks right at 70 px a second, in the souls' sight.
	imp.velocity = Vector2(70.0, 0.0)
	for i in roundi(2.0 / STEP):
		imp.set_local_place(imp.place() + imp.velocity * STEP)
		_run(STEP)
	check(leads.size() >= 2, "the soul cast at it (%d)" % leads.size())
	for lead in leads:
		check(lead > deg_to_rad(2.0), "each cast aimed ahead of it (%.1f degrees)" % rad_to_deg(lead))


func test_a_soul_with_a_swing_goes_in_and_comes_back_within_its_leash() -> void:
	_setup([&"katana"])
	var near: Actor = _still_imp(Vector2(95.0, 0.0))
	var far: Actor = _still_imp(Vector2(-320.0, 0.0))
	var before: float = near.health.health
	var leash: float = EntitiesScript.SOUL_PROFILE.leash
	var most: float = _farthest_over(6.0)
	check(near.health.health < before, "it went in and swung at the near imp")
	check(most <= leash + 8.0, "never past its leash (%.0f of %.0f)" % [most, leash])
	# The near one gone: the far one is past its leash, so it keeps by its holder.
	near.health.take(near.health.health + 1.0)
	near.leave_play()
	most = _farthest_over(4.0)
	check(most <= leash + 8.0, "nor after the far imp (%.0f)" % most)
	var soul: Actor = _souls()[0]
	# 50: 49.1 px found once the AI no longer rolls an aim error (was 48; 2026-12-06).
	check(soul.place().distance_to(wizard.place()) <= 50.0, "back by its holder (%.1f)" % soul.place().distance_to(wizard.place()))
	check_equal(far.health.health, far.health.max_health, "the far imp, out of its reach, unhurt")


func test_a_soul_with_a_mend_heals_its_holder_and_never_a_foe() -> void:
	_setup([&"mend", &"bolt"])
	var imp: Actor = _still_imp(Vector2(0.0, -130.0))
	imp.health.take(imp.health.max_health * 0.5)
	var imp_hurt: float = imp.health.health
	_run(2.5)
	check_equal(_souls().size(), 1, "one soul")
	var aimed_at_foe: Array[int] = [0]
	if not _souls().is_empty():
		var soul: Actor = _souls()[0]
		soul.caster.cast_done.connect(func(_at: int, from: Vector2, way: Vector2) -> void:
			if way.dot((imp.place() - from).normalized()) > 0.95:
				aimed_at_foe[0] += 1)
	wizard.health.take(wizard.health.max_health * 0.6)
	var hurt: float = wizard.health.health
	_run(4.0)
	check(wizard.health.health > hurt, "its holder healed (%.1f from %.1f)" % [wizard.health.health, hurt])
	check_equal(aimed_at_foe[0], 0, "never cast at the foe")
	check(imp.health.health <= imp_hurt, "the foe not healed")


func test_a_soul_with_a_dash_stays_on_its_leash() -> void:
	_setup([&"dash"])
	var dashes: Array[int] = [0]
	# Within its leash and a dash of its holder, so it closes in by dashing, until a dash would end
	# past its leash.
	_still_imp(Vector2(190.0, 0.0))
	_run(2.5)
	if not _souls().is_empty():
		_souls()[0].caster.cast_done.connect(func(_at: int, _o: Vector2, _w: Vector2) -> void: dashes[0] += 1)
	var leash: float = EntitiesScript.SOUL_PROFILE.leash
	var most: float = _farthest_over(6.0)
	check(dashes[0] >= 1, "it dashed (%d)" % dashes[0])
	# 9: one more than the step's own overshoot (8.09 px found once the AI no longer rolls an aim error and
	# its other rolls fell on other steps, 2026-12-06).
	check(most <= leash + 9.0, "never past its leash (%.0f of %.0f)" % [most, leash])


func test_two_sigil_staffs_call_up_to_eight() -> void:
	_setup([&"bolt"], [&"bolt"])
	_run(2.6)
	check_equal(_souls().size(), 2, "a soul from each staff")
	_run(10.0)
	check_equal(_souls().size(), 8, "four a staff")
	check_equal(entities.souls_of_staff(wizard.id, 0), 4, "four of RB's")
	check_equal(entities.souls_of_staff(wizard.id, 1), 4, "four of LB's")
	_run(5.0)
	check_equal(_souls().size(), 8, "never more than eight")
	var spots: Array[Vector2] = []
	for soul in _souls():
		spots.append((soul.place() - wizard.place()).snapped(Vector2(8.0, 8.0)))
	for i in spots.size():
		check_equal(spots.count(spots[i]), 1, "each of the eight rests at a spot of its own")


## A rolled staff (content/staff_rolls) carrying the sigil, as a chest, the altar or an elite gives it
## (the owner, 2026-12-04: "Yes, staffs and elites too"), on a wizard's hand: as the Warden's, its holder
## never casts it and its souls come, each holding the staff with its rolled numbers.
func test_a_rolled_staff_with_the_sigil_summons_as_the_wardens_does() -> void:
	_setup()
	var rules := root.get_node("Registry").call(&"get_resource", StaffRoll.FOLDER, &"rare") as StaffRollRules
	var stack: ItemStack = StaffRoll.roll(rules, StaffRoll.dice_of(Sim.seeded(4), &"test_souls", 0, 0))
	check(stack != null and stack.rolled != null, "a rolled staff")
	if stack == null:
		return
	stack.cards = stack.fit([&"bolt"] as Array[StringName])
	stack.sigils = [&"staff_souls"] as Array[StringName]
	check(wizard.inventory.put_on_hand(stack, 1), "it goes on LB")
	check(not wizard.caster.may_cast(1), "its holder may not cast it")
	check(not wizard.caster.cast(1), "a press of it does nothing")
	check(wizard.caster.next_cast_sense(1) == null, "and an AI never weighs it")
	_run(2.6)
	check_equal(entities.souls_of_staff(wizard.id, 1), 1, "its first soul came at 2.5 s")
	var mine: Actor = null
	for soul in _souls():
		if soul.caster.cards_of(0) == wizard.caster.cards_of(1) and soul.caster.max_mana_of(0) == stack.rolled.max_mana:
			mine = soul
	check(mine != null, "the soul holds the rolled staff: its cards and its numbers")
	_run(10.0)
	check_equal(entities.souls_of_staff(wizard.id, 1), SigilBase.MOST_SOULS, "up to the most a staff")
	check_equal(_wizard_casts, 0, "the wizard cast nothing")



## A soul holds a copy of its holder's staff (`Entities._place_soul`), so it casts with the staff's
## damage factor too (the owner, 2026-12-07): its bolt hits for the staff's factor times the card's.
func test_souls_cast_with_their_staff_s_damage_factor() -> void:
	_setup()
	var rules := root.get_node("Registry").call(&"get_resource", StaffRoll.FOLDER, &"rare") as StaffRollRules
	var rolled: ItemStack = StaffRoll.roll(rules, StaffRoll.dice_of(Sim.seeded(4), &"test_souls", 0, 0))
	var strong: StaffNumbers = rolled.rolled.with_damage(1.7)
	var stack := ItemStack.of_rolled(rolled.staff, strong, [&"bolt"] as Array[StringName])
	stack.sigils = [&"staff_souls"] as Array[StringName]
	check(wizard.inventory.put_on_hand(stack, 1), "it goes on LB")
	_run(2.6)
	check_equal(entities.souls_of_staff(wizard.id, 1), 1, "its first soul came")
	# The soul of LB's staff (the setup's own staff calls souls too).
	var soul: Actor = null
	for each in _souls():
		if each.caster.cards_of(0) == wizard.caster.cards_of(1) and each.caster.max_mana_of(0) == strong.max_mana:
			soul = each
	check(soul != null, "a soul of the staff")
	if soul == null:
		return
	check_equal(soul.caster.staff_of(0).damage_mult, 1.7, "it holds the staff's factor")
	var ids: Array[StringName] = [&"bolt"]
	var plain: StaffBase = soul.caster.staff_of(0).duplicate() as StaffBase
	plain.damage_mult = 1.0
	var at_one: CompiledStaff = world.spells.compile_staff(ids, plain)
	var its: CompiledStaff = world.spells.compile_staff(soul.caster.cards_of(0), soul.caster.staff_of(0))
	var dealt: float = its.casts[0].group.spells[0].damage
	check(is_equal_approx(dealt, at_one.casts[0].group.spells[0].damage * 1.7), "its bolt deals 1.7 times the card's: %s" % dealt)


## Makes `souls` stand and counts the casts each makes into `ticks` (the step it made it, `_ticks`) and `by_soul` (a
## count a soul, by its id).
func _count_casts(souls: Array[Actor], ticks: Array[int], by_soul: Dictionary) -> void:
	for soul in souls:
		# It stands while counted: a soul that fell would be made again as a new body, uncounted.
		soul.health.max_health = 100000.0
		soul.health.reset(100000.0)
		by_soul[soul.id] = 0
		var id: int = soul.id
		soul.caster.cast_done.connect(func(_at: int, _o: Vector2, _d: Vector2) -> void:
			ticks.append(_ticks)
			by_soul[id] = int(by_soul[id]) + 1)


## `seconds` of the world, counting its steps (`_ticks`); the souls counted (`_count_casts`) stand all
## the while, so no cast goes uncounted (a soul made again is a new body).
func _run_counted(seconds: float) -> void:
	var before: Array[int] = []
	for soul in _souls():
		before.append(soul.id)
	for i in roundi(seconds / STEP):
		_run(STEP)
		_ticks += 1
	var after: Array[int] = []
	for soul in _souls():
		after.append(soul.id)
	check_equal(after, before, "the same souls stood all the while")
	for soul in _souls():
		check(wizard.caster._is_my_soul(soul.id, soul.caster.pool_hand), "its holder knows it as a soul of that staff")


## An imp at `at` that the souls cannot kill.
func _tough_imp(at: Vector2) -> Actor:
	var imp: Actor = world.imp(at)
	imp.health.max_health = 100000.0
	imp.health.reset(100000.0)
	return imp


## The seconds one cast of hand `at`'s staff keeps it busy: its cooldown and the bolt's own delay
## (`Spells.staff_view`'s `delay` of its cycle's one cast).
func _cycle(at: int) -> float:
	var view: Dictionary = world.spells.staff_view(wizard.caster.cards_of(at), wizard.caster.staff_of(at))
	var casts: Array = view.get("casts", [])
	return float((casts[0] as Dictionary).get("delay", 0.0)) if not casts.is_empty() else 0.0


## The owner, 2026-12-04: a staff's souls share its one pool and cooldown. Four souls together cast no
## more often than the staff lets one caster (each cast keeps it busy its whole delay), they take turns,
## and every cast leaves the staff busy for the others.
func test_four_souls_cast_no_more_often_than_the_staffs_cooldown() -> void:
	_setup()
	_run(10.1)
	check_equal(_souls().size(), 4, "four souls out")
	var cycle: float = _cycle(0)
	check(cycle >= 0.25, "a cast keeps the staff busy its cooldown at least (%.2f s)" % cycle)
	_tough_imp(Vector2(140.0, 0.0))
	var ticks: Array[int] = []
	var by_soul: Dictionary = {}
	_count_casts(_souls(), ticks, by_soul)
	_run_counted(6.0)
	check(ticks.size() >= 4, "the souls cast (%d)" % ticks.size())
	check(ticks.size() <= floori(6.0 / cycle) + 1, "four souls cast no more often than one caster of the staff (%d in 6 s, a cast every %.2f s)" % [ticks.size(), cycle])
	for i in range(1, ticks.size()):
		check(float(ticks[i] - ticks[i - 1]) * STEP >= cycle - 0.001, "a cast %.3f s after the one before (the staff is busy %.2f s)" % [float(ticks[i] - ticks[i - 1]) * STEP, cycle])
	var cast_by: int = 0
	for id: int in by_soul:
		if int(by_soul[id]) > 0:
			cast_by += 1
	check(cast_by >= 3, "they take turns: %d of the four cast (%s)" % [cast_by, by_soul])
	check_equal(_wizard_casts, 0, "the wizard cast nothing")


## Every cast of the souls is paid from the holder's staff's one pool (bolt: 5 mana), which the HUD's
## bar shows; once it is empty they cast no more.
func test_the_souls_casts_drain_their_staffs_one_pool() -> void:
	_setup()
	_run(10.1)
	wizard.caster.staff_of(0).mana_regen = 0.0
	wizard.caster.set_mana(0, 30.0)
	_tough_imp(Vector2(140.0, 0.0))
	var ticks: Array[int] = []
	var by_soul: Dictionary = {}
	_count_casts(_souls(), ticks, by_soul)
	_run_counted(2.0)
	check(ticks.size() >= 2, "the souls cast (%d)" % ticks.size())
	check(is_equal_approx(wizard.caster.mana_of(0), 30.0 - 5.0 * ticks.size()), "the pool paid each of the %d casts (%.2f left)" % [ticks.size(), wizard.caster.mana_of(0)])
	for soul in _souls():
		check_equal(soul.caster.mana_of(0), wizard.caster.mana_of(0), "a soul reads its holder's staff's pool")
	_run_counted(8.0)
	check_equal(ticks.size(), 6, "an empty pool casts no more: 30 mana is 6 bolts")
	check(wizard.caster.mana_of(0) < 5.0, "the pool is spent (%.2f)" % wizard.caster.mana_of(0))


## Two staffs with the sigil keep two pools and two cooldowns: each staff's souls pay from their own
## staff's pool and wait on its cooldown only.
func test_two_sigil_staffs_keep_two_pools() -> void:
	_setup([&"bolt"], [&"bolt"])
	_run(12.6)
	check_equal(_souls().size(), 8, "four a staff")
	wizard.caster.staff_of(0).mana_regen = 0.0
	wizard.caster.staff_of(1).mana_regen = 0.0
	wizard.caster.set_mana(0, 100.0)
	wizard.caster.set_mana(1, 100.0)
	var cycle: float = _cycle(0)
	_tough_imp(Vector2(140.0, 0.0))
	var ticks: Array[Array] = [[] as Array[int], [] as Array[int]]
	for soul in _souls():
		var by_soul: Dictionary = {}
		_count_casts([soul] as Array[Actor], ticks[soul.caster.pool_hand], by_soul)
	_run_counted(6.0)
	var most: int = floori(6.0 / cycle) + 1
	for hand in 2:
		var casts: Array = ticks[hand]
		check(casts.size() >= 3, "staff %d's souls cast (%d)" % [hand, casts.size()])
		check(casts.size() <= most, "no more often than its own cooldown (%d)" % casts.size())
		check(is_equal_approx(wizard.caster.mana_of(hand), 100.0 - 5.0 * casts.size()), "staff %d's pool paid its own souls' %d casts (%.2f left)" % [hand, casts.size(), wizard.caster.mana_of(hand)])
	check(ticks[0].size() + ticks[1].size() > most, "together more than one staff lets (%d)" % (ticks[0].size() + ticks[1].size()))


## Regression (the owner, 2026-12-08: "Fix the sigil summons, so the slam shows when they slam"): a
## soul's look drew only its staff's head along its aim, never the staff animation its cast plays, so
## a soul's slam showed no hammer rising and coming down (and its swing no sweep). Its look plays the
## card's `staff_pose` as a wizard's staff does: the hammer on its head while it slams, landed on the
## impact, and the head turning through the columns while it swings.
func test_a_souls_slam_shows_its_hammer_and_its_swing_sweeps() -> void:
	_setup([&"hammer"])
	_still_imp(Vector2(60.0, 0.0))
	var slammed: Array[int] = []
	world.bus.carrier_shown.connect(func(caster: int, card: StringName, _o: Vector2, _d: Vector2, _l: float, _t: Color, _k: int) -> void:
		if card == &"hammer":
			slammed.append(caster))
	var hammered: Dictionary = {}
	for i in roundi(8.0 / STEP):
		_run(STEP)
		for soul in _souls():
			var look := soul.get_node(^"Look") as SoulLook
			look.step(STEP)
			if look.forms.shown() is StaffHammer and look.forms.shown().visible and not look.pose_dir().is_zero_approx() and look.shown_poses().staff_land(soul.id) > 0.0:
				hammered[soul.id] = true
	var souls_slammed: int = 0
	for soul in _souls():
		if slammed.has(soul.id):
			souls_slammed += 1
			check(hammered.has(soul.id), "soul %d slammed and its look showed the hammer, landing" % soul.id)
	check(souls_slammed > 0, "a soul slammed the imp")
	check(not slammed.has(wizard.id), "its holder never did")
	after_each()
	_setup([&"katana"])
	_still_imp(Vector2(60.0, 0.0))
	var swung: Dictionary = {}
	for i in roundi(8.0 / STEP):
		_run(STEP)
		for soul in _souls():
			var look := soul.get_node(^"Look") as SoulLook
			look.step(STEP)
			# Only the columns its swing turns it to, away from its aim (a soul chasing turns its aim too).
			var dir: Vector2 = look.pose_dir()
			var column: int = look.sprite.frame_coords.x
			if dir.is_zero_approx() or column == StaffLook.direction_of(dir):
				continue
			var columns: Array = swung.get(soul.id, [])
			if not columns.has(column):
				columns.append(column)
			swung[soul.id] = columns
	var most: int = 0
	for id: int in swung:
		most = maxi(most, (swung[id] as Array).size())
	# (Its katana flicks to and fro with its storm of cuts, about half as far round as the arc swept.)
	check(most >= 4, "a soul's katana turns its head through the columns (%d seen)" % most)


## Its holder turned into a sheep (the Polymorph card), a soul casts nothing of its staff; and casts on after.
func test_souls_of_a_sheep_cast_nothing() -> void:
	_setup()
	var foe: Actor = world.imp(Vector2(90.0, 0.0), AiFixture.staffed([]))
	foe.drive(null)
	foe.health.grow(10000.0)
	_run(4.0)
	check(_souls().size() > 0, "it has a soul")
	var casts: Array[int] = [0]
	world.bus.actor_cast.connect(func(actor: int, _a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null, _e: Variant = null, _f: Variant = null) -> void:
		if actor != wizard.id:
			casts[0] += 1)
	_run(2.0)
	check(casts[0] > 0, "which casts")
	check(Polymorph.turn(wizard, load("res://content/spells/carriers/polymorph/sheep.tres") as PolymorphKind, 100.0), "turned")
	_run(STEP * 2.0)
	casts[0] = 0
	_run(2.0)
	check_equal(casts[0], 0, "and casts nothing now")
	wizard.polymorph.end()
	_run(2.0)
	check(casts[0] > 0, "and on again")
