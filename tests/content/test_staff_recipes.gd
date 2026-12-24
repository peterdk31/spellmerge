extends "res://tests/support/card_rig.gd"
## The rules every staff recipe keeps (content/staff_recipes; core/items/staff_recipe.gd): it is sound, it
## can be filled at its own tier on nearly any staff rolled there, however it is filled every card works
## (nothing wasted, payable, every cast hurts), an enemy's brain plays it, and a pattern leaves a way
## through for a wizard who walks, wherever it starts, also while a second staff is aimed at it.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const WayThrough := preload("res://tests/support/way_through.gd")
const RunScript := preload("res://gameplay/run/run.gd")
## How often each recipe is filled, and played by an enemy.
const FILLS: int = 24
const PLAYS: int = 1
## The fastest a pattern's shot may be (pixels a second).
const FASTEST: float = 500.0
## No recipe names these: they are leaving the game (docs/milestones/card-audit.md).
const LEAVING: Array[StringName] = [&"scatter", &"relay"]

var _builder: StaffBuilder
var _fx: Fixture = null


func before_each() -> void:
	super.before_each()
	_builder = RunScript.elite_builder(_registry, (_registry.call(&"run_content") as RunContent).cards)


func after_each() -> void:
	if _fx != null:
		_fx.free_all()
		_fx = null
	super.after_each()


## The `at`th staff rolled for `recipe`, by turns of its least tier and the one above, and the recipe's build on it.
func _filled(recipe: StaffRecipe, at: int) -> ItemStack:
	var tier: int = mini(recipe.least_tier + at % 2, EliteStaffs.TIER_RULES.size() - 1)
	var sim := Sim.seeded(at + 1)
	var stack: ItemStack = StaffRoll.roll(RunScript.elite_rules(_registry)[EliteStaffs.TIER_RULES[tier]], StaffRoll.dice_of(sim, &"test_recipe", 0, at))
	stack.cards = _builder.fill(recipe, stack, mini(EliteStaffs.BUILD_CARDS[tier], stack.slots()), StaffBuilder.Dice.new(sim, &"test_recipe_build", 0, 0))
	return stack


func test_every_recipe_is_sound_and_named_as_its_file() -> void:
	var ids: Array = _registry.call("get_ids", StaffRecipe.FOLDER)
	check(ids.size() >= 25 and ids.size() == _builder.recipes.size(), "the recipes are found (%d)" % ids.size())
	for id: Variant in ids:
		var recipe := _registry.call("get_resource", StaffRecipe.FOLDER, id) as StaffRecipe
		check(recipe != null and recipe.id == StringName(id), "%s: its id is its file's name" % id)
		if recipe == null:
			continue
		check(recipe.problems(_builder.cards.ids).is_empty(), "%s" % [recipe.problems(_builder.cards.ids)])
		check(recipe.least_cards() <= EliteStaffs.BUILD_CARDS[recipe.least_tier], "%s: its tier's staffs hold its cards" % id)
		for at in recipe.slots.size():
			for card: StringName in LEAVING:
				check(not recipe.words(at).has(card), "%s names %s, which is leaving" % [id, card])


## For either way to fight there is a recipe of each role its staffs are planned by, from the first tier an
## elite's staff may be.
func test_every_plan_has_recipes() -> void:
	for style: StringName in EliteStaffs.PLANS:
		for plan: Array in EliteStaffs.PLANS[style]:
			for roles: Array in plan:
				check(_builder.recipes.any(func(recipe: StaffRecipe) -> bool: return recipe.suits.has(style) and roles.has(recipe.role) and recipe.least_tier <= LootTier.UNCOMMON), "%s: a recipe of %s for an uncommon staff" % [style, roles])


## Read off the compiled staff here, not by `BuildCheck`, whose own test is test_build_check.gd.
func test_however_a_recipe_is_filled_every_card_works() -> void:
	for recipe: StaffRecipe in _builder.recipes:
		var filled: int = 0
		for at in FILLS:
			var stack: ItemStack = _filled(recipe, at)
			if stack.cards.is_empty():
				continue
			filled += 1
			var made: CompiledStaff = _builder.compiled(stack.cards, stack)
			check(made.wasted.is_empty(), "%s: %s wastes slots %s" % [recipe.id, stack.cards, made.wasted.keys()])
			for cast: CompiledCast in made.casts:
				check(cast.mana <= stack.numbers().max_mana, "%s: %s can be paid" % [recipe.id, stack.cards])
				check(cast.sense.harms(), "%s: each cast of %s hurts" % [recipe.id, stack.cards])
				check(maxf(cast.sense.reach, cast.sense.close_reach) >= recipe.least_reach, "%s: %s reaches" % [recipe.id, stack.cards])
			for spell: CompiledSpell in made.nodes:
				check(spell.hit == null or (spell.hit.heal <= 0 and spell.hit.barrier <= 0), "%s: %s helps nobody it hits" % [recipe.id, stack.cards])
		# A staff may be too short or too poor for the richer ones.
		check(filled >= FILLS * 3 / 4, "%s: filled on most staffs (%d of %d)" % [recipe.id, filled, FILLS])


## An enemy that keeps its range or goes in, as the recipe suits, presses it over and over on its own.
func test_an_enemy_s_brain_plays_every_recipe() -> void:
	for recipe: StaffRecipe in _builder.recipes:
		for style: StringName in recipe.suits:
			for at in PLAYS:
				var stack: ItemStack = _filled(recipe, at)
				if stack.cards.is_empty():
					continue
				var casts: int = _played(stack, style)
				check(casts >= 2, "%s (%s): %s cast again and again (%d in ten seconds)" % [recipe.id, style, stack.cards, casts])


## How often an enemy that fights as `style` lets the staff `stack` go in ten seconds at a wizard who stands now near, now afar.
func _played(stack: ItemStack, style: StringName) -> int:
	_fx = Fixture.new(root)
	var profile: AIProfile = Fixture.exact().duplicate() as AIProfile
	profile.aggression = 0.9 if style == StaffRecipe.NEAR else 0.4
	var foe: Actor = _fx.staffed_enemy([Array(stack.cards)], Vector2.ZERO, profile)
	_fx.players[0].set_local_place(Vector2(100.0, 0.0))
	_fx.regather()
	var left: Array[int] = [0]
	_fx.bus.cast_left.connect(func(caster: int, _staff: int) -> void: left[0] += int(caster == foe.id))
	for step in int(10.0 / Fixture.STEP):
		# The wizard stands two seconds at a time, near by and afar in turn.
		if step % 32 == 0:
			_fx.players[0].set_local_place(foe.local_place() + Vector2.from_angle(step * 0.1) * (40.0 if step % 64 == 0 else 110.0))
		_fx.projectiles.call("step", Fixture.STEP)
		_fx.spells.call("step", Fixture.STEP)
		_fx.combat.call("step", Fixture.STEP)
		_fx.board.step(Fixture.STEP)
		# The bodies' own whole steps, which carry a leap out and end a possession.
		foe.tick_step(Fixture.STEP)
		_fx.players[0].tick_step(Fixture.STEP)
		_fx.players[0].health.health = _fx.players[0].health.max_health
	_fx.free_all()
	_fx = null
	return left[0]


## The hardest a pattern gets: its cards bare on a staff with no wind-up to read, over and over as fast as it
## goes, an aimed staff in turn with it.
func test_every_pattern_leaves_a_way_through() -> void:
	var patterns: int = 0
	for recipe: StaffRecipe in _builder.recipes:
		if recipe.role != StaffRecipe.PATTERN:
			continue
		patterns += 1
		for build: Array[StringName] in _choices(recipe):
			after_each()
			before_each()
			_mgr.set_cap(2048)
			var way := WayThrough.new(_spells, _mgr)
			var pattern: CompiledStaff = StaffKit.compile(_spells, build)
			way.play([pattern, StaffKit.compile(_spells, [&"bolt"] as Array[StringName])] as Array[CompiledStaff], PackedFloat32Array([pattern.casts[0].wind_up + pattern.casts[0].delay + 0.1, 0.5]), 6.0)
			check(way.most > 0, "%s: %s fills the air" % [recipe.id, build])
			check(way.lost().is_empty(), "%s: %s leaves no way out from %s" % [recipe.id, build, way.lost()])
			check(way.fastest <= FASTEST, "%s: %s flies at %.0f" % [recipe.id, build, way.fastest])
	check(patterns >= 10, "patterns were tried (%d)" % patterns)


## The builds of `recipe`'s own cards, its open slots empty: one for each card its slots may name.
static func _choices(recipe: StaffRecipe) -> Array[Array]:
	var most: int = 1
	for at in recipe.slots.size():
		if recipe.open_kind(at) == &"":
			most = maxi(most, recipe.words(at).size())
	var out: Array[Array] = []
	for pick in most:
		var build: Array[StringName] = []
		for at in recipe.slots.size():
			if recipe.open_kind(at) == &"":
				var named: Array[StringName] = recipe.words(at)
				build.append(named[pick % named.size()])
		out.append(build)
	return out
