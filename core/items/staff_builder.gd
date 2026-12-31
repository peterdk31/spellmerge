class_name StaffBuilder
extends RefCounted
## Puts cards together on a rolled staff (gameplay/run/elite_staffs.gd): fills a recipe (`fill`,
## `StaffRecipe`) or grows a wild build card by card (`wild`), and gives only builds in which every card
## works on that staff (`works`, `BuildCheck`). Its content is handed in; its dice are the caller's
## (`Dice`), so the same rolls give the same build on every machine.
##
##     var builder := StaffBuilder.new(content.cards, recipes)
##     var dice := StaffBuilder.Dice.new(sim, PURPOSE, room, first)
##     var build: Array[StringName] = builder.fill(recipe, stack, 4, dice)

const CARRIER: StringName = &"carrier"
## How many times a recipe's own cards are drawn, and an open slot's or a wild build's next card, before
## it is given up.
const FILL_TRIES: int = 4
const CARD_TRIES: int = 6

const DERIVED: Array[StringName] = [&"cards", &"recipes", &"_compiler", &"_by_id"]

## The cards a build may hold (the run's pool's), and the recipes.
var cards: RewardCards = null
var recipes: Array[StaffRecipe] = []
var _compiler: StaffCompiler = null
var _by_id: Dictionary[StringName, SpellComponent] = {}


## The rolls of one build: `sim`'s chance under `purpose` and `key`, counted on from `first`.
class Dice:
	extends RefCounted
	const DERIVED: Array[StringName] = [&"sim"]
	var sim: Sim = null
	var purpose: StringName = &""
	var key: int = 0
	var next: int = 0

	func _init(of_sim: Sim, of_purpose: StringName, of_key: int, first: int) -> void:
		sim = of_sim
		purpose = of_purpose
		key = of_key
		next = first

	func roll() -> float:
		next += 1
		return sim.chance(purpose, key, next - 1)

	func below(count: int) -> int:
		next += 1
		return sim.chance_int(purpose, key, next - 1, count)


func _init(of_cards: RewardCards, of_recipes: Array[StaffRecipe]) -> void:
	cards = of_cards
	recipes = of_recipes
	for at in cards.size():
		_by_id[cards.ids[at]] = cards.cards[at]
	# The lookup holds the table, not this builder: the compiler is this builder's own, and a ring of the
	# two would never be freed.
	var table: Dictionary[StringName, SpellComponent] = _by_id
	_compiler = StaffCompiler.new(func(id: StringName) -> SpellComponent: return table.get(id))


## The recipes among `found` (what the registry's `get_all` gives for `StaffRecipe.FOLDER`).
static func gather(found: Array[Resource]) -> Array[StaffRecipe]:
	var out: Array[StaffRecipe] = []
	for item: Resource in found:
		if item is StaffRecipe:
			out.append(item as StaffRecipe)
	return out


## `build` compiled on the staff `stack` (whatever cards that holds), as a foe holds it.
func compiled(build: Array[StringName], stack: ItemStack) -> CompiledStaff:
	return _compiler.compile(build, stack.as_staff(), 1.0, -1, PackedInt32Array(), [], true)


## Whether every card of `build` works on the staff `stack`, and every cast of it serves on a foe `far`
## pixels off.
func works(build: Array[StringName], stack: ItemStack, far: float = 0.0) -> bool:
	if build.size() > stack.slots():
		return false
	var made: CompiledStaff = compiled(build, stack)
	for cast: CompiledCast in made.casts:
		if maxf(cast.sense.reach, cast.sense.close_reach) < far:
			return false
	return BuildCheck.problems(made, stack.numbers()).is_empty()


## Whether `recipe` can be made of these cards at all, in `room` cards.
func can_fill(recipe: StaffRecipe, room: int) -> bool:
	if recipe.least_cards() > room:
		return false
	for at in recipe.slots.size():
		if recipe.open_kind(at) == &"" and _held(recipe.words(at)).is_empty():
			return false
	return true


## `recipe` filled for the staff `stack` in at most `room` cards: its own cards, then a card in each open
## slot while there is room and one that works; empty when no draw of its own cards works there.
func fill(recipe: StaffRecipe, stack: ItemStack, room: int, dice: Dice) -> Array[StringName]:
	if not can_fill(recipe, room):
		return []
	for _try in FILL_TRIES:
		var picked: Array[StringName] = []
		for at in recipe.slots.size():
			if recipe.open_kind(at) != &"":
				picked.append(&"")
				continue
			var from: Array[StringName] = _held(recipe.words(at))
			picked.append(from[dice.below(from.size())])
		if not works(_closed(picked), stack, recipe.least_reach):
			continue
		for at in recipe.slots.size():
			var kind: StringName = recipe.open_kind(at)
			if kind != &"" and _closed(picked).size() < room:
				picked[at] = _fitting(kind, stack, recipe.least_reach, dice, func(id: StringName) -> Array[StringName]: return _closed(_with(picked, at, id)))
		return _closed(picked)
	return []


## A build of about `room` cards with no recipe: a carrier, then cards drawn from all there are, each kept
## where it does something with what is there already. Empty when no carrier drawn works on `stack`.
func wild(stack: ItemStack, room: int, dice: Dice) -> Array[StringName]:
	room = mini(room, stack.slots())
	var build: Array[StringName] = bare(stack, dice)
	if build.is_empty():
		return build
	for _card in room - 1:
		if build.size() >= room:
			break
		for _try in CARD_TRIES:
			var next: Array[StringName] = _grown(build, cards.ids[dice.below(cards.size())], room, dice)
			if next.size() <= room and works(next, stack):
				build = next
				break
	return build


## One carrier that works on `stack` by itself, or nothing.
func bare(stack: ItemStack, dice: Dice) -> Array[StringName]:
	var out: Array[StringName] = []
	var id: StringName = _fitting(CARRIER, stack, 0.0, dice, func(card: StringName) -> Array[StringName]: return [card])
	if id != &"":
		out.append(id)
	return out


## `build` with the card `id` added: a carrier after it, a card that changes a carrier before it; a trigger
## or a multicast before it with another carrier after, which it needs.
func _grown(build: Array[StringName], id: StringName, room: int, dice: Dice) -> Array[StringName]:
	var next: Array[StringName] = build.duplicate()
	var kind: StringName = cards.kind_of(id)
	if kind == CARRIER:
		next.append(id)
		return next
	next.push_front(id)
	if (kind == &"trigger" or kind == &"multicast") and next.size() < room:
		var carriers: Array[StringName] = _of_kind(CARRIER)
		if not carriers.is_empty():
			next.append(carriers[dice.below(carriers.size())])
	return next


## A card of `kind` whose build (`build_of.call(id)`) works on `stack` as far as `far` (`works`): at most CARD_TRIES drawn, then the
## first of all that does (so a slot stays empty only where no card works); `&""` for none.
func _fitting(kind: StringName, stack: ItemStack, far: float, dice: Dice, build_of: Callable) -> StringName:
	var from: Array[StringName] = _of_kind(kind)
	if from.is_empty():
		return &""
	var at: int = 0
	for _try in CARD_TRIES:
		at = dice.below(from.size())
		if works(build_of.call(from[at]), stack, far):
			return from[at]
	for step in from.size():
		var id: StringName = from[(at + step) % from.size()]
		if works(build_of.call(id), stack, far):
			return id
	return &""


func _of_kind(kind: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for at in cards.size():
		if cards.kinds[at] == kind:
			out.append(cards.ids[at])
	return out


## The ids of `named` there are cards of.
func _held(named: Array[StringName]) -> Array[StringName]:
	return named.filter(func(id: StringName) -> bool: return _by_id.has(id))


static func _with(picked: Array[StringName], at: int, id: StringName) -> Array[StringName]:
	var out: Array[StringName] = picked.duplicate()
	out[at] = id
	return out


## `picked` without its empty places.
static func _closed(picked: Array[StringName]) -> Array[StringName]:
	return picked.filter(func(id: StringName) -> bool: return id != &"")
