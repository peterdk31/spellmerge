extends "res://tests/support/suite.gd"
## Copycat (content/sigils/copycat/): a sigil that copies (`SigilBase.copies`). Its staff's own cards are
## asleep; a press casts the last spell the closest enemy in reach and in sight cast, as its holder's own
## spell (its mana, its damage, its staff's cooldown). With no enemy near it keeps the spell it holds,
## before the first it fizzles for free, and a copy is never copied. Each test builds its own world
## (tests/gameplay/ai/ai_fixture.gd): the bodies stand where they are put, and the enemies cast when the
## test says so.

const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const EntitiesScript := preload("res://gameplay/ai/entities.gd")
const COPYCAT: SigilBase = preload("res://content/sigils/copycat/copycat.tres")
const STEP: float = AiFixture.STEP

var world: AiFixture = null
var body: Actor = null
var entities: EntitiesScript = null
var _casts: int = 0
var _fizzles: int = 0
var _built: int = 0


func before_each() -> void:
	world = AiFixture.new(root, 0)
	body = _wizard(0, Vector2.ZERO)
	_casts = 0
	_fizzles = 0
	_built = 0
	body.caster.cast_done.connect(func(_at: int, _o: Vector2, _d: Vector2) -> void: _casts += 1)
	body.caster.staff_built.connect(func(_at: int) -> void: _built += 1)
	world.bus.cast_fizzled.connect(func(_caster: int, _staff: int) -> void: _fizzles += 1)


func after_each() -> void:
	if entities != null:
		entities.free()
	entities = null
	world.free_all()
	world = null
	body = null


## A wizard of seat `seat` at `at` with a bolt on RB (`damage` times its damage), Copycat on it from the
## bag, and a katana on RT, its own.
func _wizard(seat: int, at: Vector2, damage: float = 1.0) -> Actor:
	var staff := StaffBase.new()
	staff.id = &"test"
	staff.slots = 3
	staff.cooldown = 0.25
	staff.max_mana = 200.0
	staff.mana_regen = 0.0
	staff.damage_mult = damage
	var made: Actor = world.wizard(seat, at, null, staff, [[&"bolt"], [&"katana"], [], []])
	world.players.append(made)
	made.inventory.registry = world.registry
	made.inventory.add(ItemStack.of(ItemKinds.SIGIL, COPYCAT.id, 1))
	check_equal(made.inventory.put_sigil(0, COPYCAT.id), Inventory.Refusal.NONE, "the sigil put on RB's staff")
	return made


## `seconds` of the wizards and the systems (the enemies only stand).
func _run(seconds: float) -> void:
	for i in roundi(seconds / STEP):
		for player in world.players:
			player.step(STEP)
		world.combat.step(STEP)
		world.projectiles.step(STEP)
		world.spells.call("step", STEP)
		if entities != null:
			entities.step(STEP)


## `foe` casts its staff and its wind-up ends.
func _foe_casts(foe: Actor, at: int = 0) -> void:
	check(foe.caster.cast(at), "the enemy casts")
	_run(AiFixture.WIND_UP + STEP)


func _held(of: Actor = body) -> Array[StringName]:
	var spell: CompiledCast = of.caster.copied_spell(0)
	return spell.cards if spell != null else ([] as Array[StringName])


func _ids(cards: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(cards)
	return out


func test_it_is_valid_content() -> void:
	var sigil: SigilBase = ItemKinds.content(ItemKinds.SIGIL, COPYCAT.id, world.registry) as SigilBase
	check(sigil == COPYCAT, "the registry has it")
	check_equal(COPYCAT.problems(), PackedStringArray(), "and it is sound")
	check(COPYCAT.copies() and not COPYCAT.summons(), "it copies")
	check(COPYCAT.icon != null and COPYCAT.icon_small != null, "both icons")
	check_equal(COPYCAT.tier, 2, "rare")


func test_its_own_cards_sleep_and_a_press_fizzles_free_before_the_first_copy() -> void:
	var foe: Actor = world.staffed_enemy([["nova", "atom"]], Vector2(100.0, 0.0))
	_run(0.5)
	check_equal(body.caster.cards_of(0), _ids([&"bolt", &"", &""]), "its own cards are in it still")
	check(not body.caster.cast(0), "a press casts nothing: the enemy has cast nothing")
	check_equal(_fizzles, 1, "it fizzles")
	check_equal(body.caster.mana_of(0), 200.0, "free")
	check_equal(world.spells.cooldown_left(body.id, 0), 0.0, "and the staff is not busy")
	check(not body.caster.cast(0, false), "nor a held button")
	check_equal(_fizzles, 1, "which does not fizzle again and again")
	check(body.caster.cast(1), "its other staff casts its own")
	check(foe != null, "beside an enemy")


func test_a_press_casts_the_enemys_last_spell_as_its_holders() -> void:
	var foe: Actor = world.staffed_enemy([["nova", "atom"], ["fire", "bolt"]], Vector2(100.0, 0.0))
	_foe_casts(foe, 0)
	_foe_casts(foe, 1)
	_run(0.5)
	check_equal(_held(), _ids([&"fire", &"bolt"]), "the last one it cast, from whichever staff")
	var before: float = body.caster.mana_of(0)
	world.projectiles.clear()
	check(body.caster.cast(0), "a press casts")
	check_equal(before - body.caster.mana_of(0), body.caster.copied_spell(0).mana, "for the spell's mana")
	var tag: int = world.spells.current_tag(body.id, 0)
	check_equal(world.spells.cards_of(tag), _ids([&"bolt", &"fire"]), "a fire bolt")
	check_equal(world.spells.live_shots(tag), 1, "in the air, its holder's")
	check(world.spells.cooldown_left(body.id, 0) >= 0.25, "its own staff's cooldown runs")


func test_the_damage_is_its_holders() -> void:
	var strong: Actor = _wizard(1, Vector2(0.0, 40.0), 3.0)
	var foe: Actor = world.staffed_enemy([["bolt"]], Vector2(100.0, 0.0))
	foe.caster.staff_of(0).damage_mult = 9.0
	foe.caster.rebuild()
	_foe_casts(foe)
	check(body.caster.cast(0) and strong.caster.cast(0), "two wizards copy one enemy")
	var plain: float = world.spells.profile(world.spells.current_tag(body.id, 0)).damage
	var more: float = world.spells.profile(world.spells.current_tag(strong.id, 0)).damage
	check(is_equal_approx(more, plain * 3.0), "each by its own staff (%s, %s), the enemy's ×9 on neither" % [plain, more])


func test_it_follows_the_closest_and_keeps_the_last_with_none_near() -> void:
	var near: Actor = world.staffed_enemy([["bolt"]], Vector2(80.0, 0.0))
	var far: Actor = world.staffed_enemy([["atom"]], Vector2(-160.0, 0.0))
	_foe_casts(far)
	_run(0.25)
	check_equal(_held(), _ids([&"atom"]), "the closest that has cast")
	_foe_casts(near)
	_run(1.25)
	check_equal(_held(), _ids([&"bolt"]), "a closer one casts: its spell")
	near.set_local_place(Vector2(300.0, 0.0))
	_run(1.25)
	check_equal(_held(), _ids([&"atom"]), "the other is the closest now, with nobody casting since")
	near.set_local_place(Vector2(500.0, 0.0))
	far.set_local_place(Vector2(-500.0, 0.0))
	_run(1.0)
	check(body.caster.cast(0), "with none in reach it casts on")
	check_equal(_held(), _ids([&"atom"]), "the spell it holds")


## Among several enemies the spell is one to plan with (the owner's session, 2026-12-24): what its holder
## sees is what a press casts, and it stays a second at least.
func test_a_spell_stays_long_enough_to_be_cast() -> void:
	var near: Actor = world.staffed_enemy([["bolt"]], Vector2(80.0, 0.0))
	var far: Actor = world.staffed_enemy([["atom"]], Vector2(-160.0, 0.0))
	_foe_casts(far)
	check_equal(_held(), _ids([&"atom"]), "the first is taken as it is cast")
	_built = 0
	_foe_casts(near)
	check(body.caster.cast(0), "a press")
	check_equal(_held(), _ids([&"atom"]), "casts the spell seen, though a closer enemy has cast since")
	_run(1.0)
	check_equal(_held(), _ids([&"bolt"]), "whose spell comes after")
	for i in 8:
		near.set_local_place(Vector2(80.0 if i % 2 == 1 else 300.0, 0.0))
		_run(0.25)
	check(_built <= 1 + 2, "two seconds of enemies passing each other change it twice at most (%d)" % (_built - 1))


## A foe that cast out of reach and walks in is copied, though nobody casts again.
func test_an_enemy_that_walks_in_is_copied() -> void:
	var foe: Actor = world.staffed_enemy([["atom"]], Vector2(500.0, 0.0))
	_foe_casts(foe)
	_run(0.5)
	check(_held().is_empty(), "too far")
	foe.set_local_place(Vector2(200.0, 0.0))
	_run(1.25)
	check_equal(_held(), _ids([&"atom"]), "in reach: its spell")


func test_an_enemy_behind_a_wall_is_not_copied() -> void:
	world.projectiles.set_bounds(Rect2(-400.0, -400.0, 800.0, 800.0))
	world.projectiles.grid().add_wall(Rect2(32.0, -64.0, 32.0, 128.0))
	var foe: Actor = world.staffed_enemy([["bolt"]], Vector2(120.0, 0.0))
	_foe_casts(foe)
	check(not body.caster.cast(0) and _held().is_empty(), "out of sight")
	foe.set_local_place(Vector2(-120.0, 0.0))
	_run(STEP)
	check(body.caster.cast(0), "in sight")


func test_the_hud_is_told_as_the_spell_changes() -> void:
	check_equal(body.caster.plan_of(0).get("cards"), _ids([]), "no card shown before the first")
	var foe: Actor = world.staffed_enemy([["fire", "bolt"]], Vector2(100.0, 0.0))
	_built = 0
	_foe_casts(foe)
	_run(0.25)
	check_equal(_built, 1, "told once, before any press")
	var plan: Dictionary = body.caster.plan_of(0)
	check_equal(plan.get("cards"), _ids([&"fire", &"bolt"]), "the spell it holds")
	check(bool(plan.get("copied", false)) and (plan.get("sigils") as Array).has(&"copycat"), "as a copied one, with its sigil")
	_run(1.0)
	_foe_casts(foe)
	_run(0.5)
	check_equal(_built, 1, "the same spell again changes nothing")
	check_equal(body.inventory.plan_of(body.inventory.hands()[0]).get("cards"), _ids([&"bolt", &"", &""]), "its own cards in the inventory")


func test_a_staff_in_a_cast_changes_after_it() -> void:
	var foe: Actor = world.staffed_enemy([["hold", "orbit", "atom"], ["bolt"]], Vector2(100.0, 0.0))
	_foe_casts(foe, 0)
	_run(0.25)
	check(body.caster.cast(0), "a copied orbit held on")
	check(body.caster.is_holding(0), "is held")
	_foe_casts(foe, 1)
	_run(1.0)
	check_equal(_held(), _ids([&"hold", &"orbit", &"atom"]), "the staff keeps it while it is on")
	check(body.caster.cast(0) and not body.caster.is_holding(0), "a press switches it off")
	_run(0.5)
	check_equal(_held(), _ids([&"bolt"]), "then the staff takes the new one")


func test_changing_often_ends_no_shot_in_the_air() -> void:
	var foe: Actor = world.staffed_enemy([["linger", "linger", "rune"], ["atom"], ["bolt"]], Vector2(200.0, 0.0))
	_foe_casts(foe, 0)
	body.caster.cast(0)
	var tag: int = world.spells.current_tag(body.id, 0)
	check_equal(world.spells.live_shots(tag), 1, "a copied rune lies there")
	for i in SpellLimits.GENERATIONS + 4:
		# Each change alone: the rune is still there when nothing but new builds came.
		world.spells._last_cast[foe.id] = world.spells._installed[foe.id * SpellLimits.STAFFS + 1 + i % 2].casts[0]
		body.caster._look_for_spell(0)
	check_equal(world.spells.live_shots(tag), 1, "and still does after a dozen changes")


func test_a_copy_is_never_copied() -> void:
	var foe: Actor = _copying_enemy(Vector2(100.0, 0.0))
	check(foe.caster.may_cast(0) and not foe.caster.cast_ready(0.0, 0), "an enemy with it waits for a spell to copy")
	check(body.caster.cast(1), "the wizard casts its own katana")
	_run(0.5)
	foe.step(STEP)
	check_equal(_held(foe), _ids([&"katana"]), "the enemy copies the nearest wizard")
	check(foe.caster.cast_ready(0.0, 0), "and is ready to cast")
	_foe_casts(foe)
	check(world.spells.last_cast(foe.id) == null, "its copy is not told as a spell of its own")
	check(not body.caster.cast(0), "so the wizard has nothing to copy")


## The Favourite, the last boss, is to have one: an enemy with it plays by its own AI.
func test_an_enemy_with_it_plays_the_nearest_wizards_spell() -> void:
	var foe: Actor = _copying_enemy(Vector2(100.0, 0.0))
	var cast_by_it: Array[StringName] = []
	world.bus.cast_left.connect(func(caster: int, _staff: int) -> void:
		if caster == foe.id:
			cast_by_it.append_array(world.spells.leaving_cast().carrier_cards))
	for i in 32:
		_run(STEP)
		foe.step(STEP)
	check(cast_by_it.is_empty(), "nothing before a wizard has cast")
	body.caster.cast(1)
	for i in 64:
		_run(STEP)
		foe.step(STEP)
		foe.set_local_place(foe.position + foe.velocity * STEP)
	check(cast_by_it.has(&"katana") and not cast_by_it.has(&"bolt"), "then the wizard's spell, never its own card: %s" % [cast_by_it])


func test_a_boss_passes_a_harmless_spell_over_and_makes_its_own_attack() -> void:
	var data: EnemyBase = AiFixture.staffed([["bolt"], ["bolt"]])
	data.staffs[0].sigils = [COPYCAT] as Array[SigilBase]
	data.staffs[0].staff.copies_at_most = 14.0
	var copies := AttackPlan.new()
	copies.staffs = PackedInt32Array([0])
	copies.every = 0.5
	var own_one := AttackPlan.new()
	own_one.staffs = PackedInt32Array([1])
	own_one.instead_of = 0
	data.profile = AiFixture.exact().duplicate() as AIProfile
	data.profile.attack_plans = [copies, own_one] as Array[AttackPlan]
	check_equal(data.problems(), PackedStringArray(), "sound data")
	var foe: Actor = world.imp(Vector2(100.0, 0.0), data)
	var staff := StaffBase.new()
	staff.id = &"mason"
	staff.slots = 2
	staff.max_mana = 200.0
	var mason: Actor = world.wizard(1, Vector2(60.0, 0.0), null, staff, [[&"wall"], [&"bolt"], [], []])
	world.players.append(mason)
	var brain: AIBrain = AiFixture.ai(foe).brain
	AiFixture.ai(foe).profile = data.profile
	brain.profile = data.profile
	for i in 40:
		_run(STEP)
		foe.step(STEP)
	check(AIAttackPlans.serves(brain, own_one), "it holds nothing yet: its own attack")
	check(not foe.caster.passes_over(0), "nobody has cast: nothing to pass over")
	check(mason.caster.cast(0), "a wizard casts what no foe may")
	_run(1.5)
	check(foe.caster.passes_over(0), "no spell for a foe: it turns up its nose")
	check(not AIAttackPlans.serves(brain, copies), "and copies nothing")
	check(body.caster.cast(0), "a wizard farther off fires")
	for i in 90:
		_run(STEP)
		foe.step(STEP)
	check(foe.caster.passes_over(0), "the closest one's is still the one it turns down")
	check(foe.caster.copied_spell(0) == null, "so it takes nobody else's, which it would not cast")
	check(mason.caster.cast(1), "a wizard fires")
	for i in 90:
		_run(STEP)
		foe.step(STEP)
	check(not foe.caster.passes_over(0), "that one it takes")
	check_equal(foe.caster.shown_copy_of, mason.id, "from whom it is known, for its look")
	check(not AIAttackPlans.serves(brain, own_one), "so its own attack waits")


## An enemy at `at` with a bolt and Copycat on its one staff.
func _copying_enemy(at: Vector2) -> Actor:
	var data: EnemyBase = AiFixture.staffed([["bolt"]])
	data.staffs[0].sigils = [COPYCAT] as Array[SigilBase]
	check_equal(data.staffs[0].problems(), PackedStringArray(), "a sound staff for an enemy")
	return world.imp(at, data)


func test_beside_a_sigil_that_casts_by_itself_it_casts_the_copy() -> void:
	var full: SigilBase = preload("res://content/sigils/cast_when_full/cast_when_full.tres")
	body.caster.set_sigils(0, [COPYCAT, full] as Array[SigilBase])
	_run(1.0)
	check_equal(_casts, 0, "nothing by itself before the first copy")
	check_equal(_fizzles, 0, "and no fizzle")
	_foe_casts(world.staffed_enemy([["atom"]], Vector2(100.0, 0.0)))
	_run(0.5)
	check_equal(_casts, 1, "then the copied spell, by itself, while its pool is full")


func test_its_souls_cast_what_it_holds() -> void:
	entities = EntitiesScript.new()
	entities.events = world.bus
	entities.projectiles = world.projectiles
	entities.spells = world.spells
	entities.actors = world.actors
	entities.combat = world.combat
	root.add_child(entities)
	var souls: SigilBase = preload("res://content/sigils/staff_souls/staff_souls.tres")
	body.caster.set_sigils(0, [COPYCAT, souls] as Array[SigilBase])
	_run(3.0)
	check_equal(entities.souls_of(body.id).size(), 0, "no soul before there is a spell to cast")
	var foe: Actor = world.staffed_enemy([["atom"], ["bolt"]], Vector2(100.0, 0.0))
	_foe_casts(foe, 0)
	_run(3.0)
	check(not body.caster.cast(0), "its holder casts none of it")
	var out: Array[Actor] = entities.souls_of(body.id)
	check(out.size() >= 1, "a soul is out")
	if out.is_empty():
		return
	check_equal(_held(out[0]), _ids([&"atom"]), "casting the copied spell")
	_foe_casts(foe, 1)
	_run(1.0)
	check_equal(entities.souls_of(body.id)[0], out[0], "the same soul")
	check_equal(_held(out[0]), _ids([&"bolt"]), "casts the new one")
	check(world.spells.last_cast(out[0].id) == null, "and its casts are copies: nobody copies them")


func test_taken_off_the_staff_casts_its_own_cards_again() -> void:
	_foe_casts(world.staffed_enemy([["atom"]], Vector2(100.0, 0.0)))
	_run(0.25)
	body.inventory.take_sigil(0, COPYCAT.id)
	check(not body.caster.copies(0) and body.caster.copied_spell(0) == null, "the copy is gone")
	check(body.caster.cast(0), "a press casts")
	check_equal(world.spells.cards_of(world.spells.current_tag(body.id, 0)), _ids([&"bolt"]), "its own bolt")
	check(world.spells.last_cast(body.id).cards == _ids([&"bolt"]), "which may be copied")


func test_what_it_holds_is_state() -> void:
	var foe: Actor = world.staffed_enemy([["atom"], ["fire", "bolt"]], Vector2(100.0, 0.0))
	_foe_casts(foe, 0)
	check((world.spells.call("actor_part", foe.id)[0] as Array).has(world.spells.last_cast(foe.id)), "a caster's last cast is in its part of the hash")
	_run(0.25)
	var areas: Dictionary = {"caster": body.caster, "spells": world.spells}
	var snapshot: Snapshot = Snapshot.take(areas)
	check_equal(snapshot.problems, PackedStringArray(), "all of it is kept")
	var hashes := PackedInt64Array()
	for again in 2:
		_foe_casts(foe, 1)
		_run(0.25)
		check_equal(_held(), _ids([&"fire", &"bolt"]), "the enemy's next spell")
		hashes.append(SimHash.of(body.caster))
		check_equal(snapshot.restore(areas), PackedStringArray(), "restored")
		check_equal(_held(), _ids([&"atom"]), "the spell it held")
	check_equal(hashes[0], hashes[1], "and it plays on the same")


## Every spell of every enemy and boss is made of cards: its copy, on a wizard's staff, is the same spell
## (its carriers, its shots, its mana), at the wizard's own damage.
func test_every_enemy_and_boss_spell_copies_whole() -> void:
	var staff := StaffBase.new()
	staff.slots = 4
	var spells: int = 0
	var dear: int = 0
	for category: StringName in [&"enemies", &"bosses"]:
		for id: StringName in world.registry.get_ids(category):
			var data: EnemyBase = world.registry.get_resource(category, id) as EnemyBase
			if data == null:
				continue
			var entries: Array[StaffCards] = data.staffs.duplicate()
			for phase: EnemyPhase in data.phases:
				entries.append_array(phase.staffs)
			for entry: StaffCards in entries:
				for cast: CompiledCast in world.spells.compile_staff(entry.cards, entry.staff, 1.0, -1, entry.levels).casts:
					var copy: CompiledStaff = world.spells.compile_staff(cast.cards, staff, 1.0, cast.cards.size(), cast.card_levels)
					var name: String = "%s: %s" % [id, cast.cards]
					var carriers: Array[StringName] = []
					var mana: float = 0.0
					for made: CompiledCast in copy.casts:
						carriers.append_array(made.carrier_cards)
						mana += made.mana
					for card: StringName in cast.carrier_cards:
						check(carriers.has(card), "%s: casts %s" % [name, card])
					check(is_equal_approx(mana, cast.mana), "%s: %s mana, copied %s" % [name, cast.mana, mana])
					if entry.staff.draw == 1:
						check_equal(copy.casts.size(), 1, "%s: one cast" % name)
					dear += 1 if mana > 100.0 else 0
					spells += 1
	check(spells > 50, "%d spells tried" % spells)
	check(dear * 10 < spells, "a common staff's pool pays all but a few of them (%d of %d)" % [dear, spells])


func test_a_spell_dearer_than_its_whole_pool_is_passed_over() -> void:
	body.caster.staff_of(0).max_mana = 12.0
	var cheap: Actor = world.staffed_enemy([["bolt"]], Vector2(160.0, 0.0))
	var dear: Actor = world.staffed_enemy([["nova", "nova", "nova", "bolt"]], Vector2(80.0, 0.0))
	_foe_casts(cheap)
	_foe_casts(dear)
	check(world.spells.last_cast(dear.id).mana > 12.0, "the closest enemy's costs more than the staff holds")
	_run(0.5)
	check_equal(_held(), _ids([&"bolt"]), "the staff takes the next enemy's, which it can cast")
