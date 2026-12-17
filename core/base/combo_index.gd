class_name ComboIndex
extends RefCounted
## Every combo (`ComboRecipe`) by the cards its runs start with (meta progression MP12b): which
## combos a caster's staffs make with one staff just built (`made_with`), asking only the combos with
## a run starting with a card on that staff. Made once from the registry's combos (`Registry.combos`)
## by whoever tells them (Spells, `combo_cast`); pure, read-only once made.

var _by_first: Dictionary[StringName, Array] = {}
var _count: int = 0


## The index of `recipes`.
static func of(recipes: Array[ComboRecipe]) -> ComboIndex:
	var made := ComboIndex.new()
	for recipe: ComboRecipe in recipes:
		if recipe == null:
			continue
		made._count += 1
		for run: Array[StringName] in recipe.runs:
			var listed: Array = made._by_first.get(run[0], [])
			if not listed.has(recipe):
				listed.append(recipe)
			made._by_first[run[0]] = listed
	return made


## How many combos it holds.
func size() -> int:
	return _count


## The ids of every combo a caster whose staffs hold `staffs` (each an `Array[StringName]` of card ids
## by slot) makes with staff `built` just built (`ComboRecipe.on_staffs`), each once, by id.
func made_with(staffs: Array, built: int) -> Array[StringName]:
	var found: Array[StringName] = []
	if built < 0 or built >= staffs.size():
		return found
	var asked: Dictionary[ComboRecipe, bool] = {}
	for card: StringName in staffs[built]:
		if card == &"" or not _by_first.has(card):
			continue
		for recipe: ComboRecipe in _by_first[card]:
			if asked.has(recipe):
				continue
			asked[recipe] = true
			if recipe.on_staffs(staffs, built):
				found.append(recipe.id)
	found.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return found
