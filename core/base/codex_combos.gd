class_name CodexCombos
extends CodexSource
## A codex page's source of combos (meta progression MP12b, docs/milestones/meta-progression.md, "The
## codex"): every combo the registry reads from the cards' combo files (`combos()`, `ComboRecipe`), by
## name. A combo is found when a seat's staffs make it (its runs as contiguous runs of cards on its
## staffs, `ComboRecipe.on_staffs`), told by Spells as the staff is built (`combo_cast`). Each entry's
## detail is its cards ("Fire + Bolt"; two runs: "Frost + Bolt / Lightning + Bolt"), and its look is
## its cards' icons, side by side (`CodexEntry.looks`), so an unknown combo shows their silhouettes.

## The registry folder of the cards (their names and icons).
const CARDS_FOLDER: StringName = &"spells"
## The most cards' icons an entry shows.
const MOST_LOOKS: int = 4


func kind() -> StringName:
	return COMBO


func entries(registry: Object) -> Array[CodexEntry]:
	var found: Array[CodexEntry] = []
	if registry == null or not registry.has_method(&"combos"):
		return found
	var recipes: Array[ComboRecipe] = []
	for recipe: Variant in registry.call(&"combos"):
		if recipe is ComboRecipe:
			recipes.append(recipe)
	recipes.sort_custom(func(a: ComboRecipe, b: ComboRecipe) -> bool: return a.named() < b.named() if a.named() != b.named() else String(a.id) < String(b.id))
	for recipe: ComboRecipe in recipes:
		var runs := PackedStringArray()
		for run: Array[StringName] in recipe.runs:
			var names := PackedStringArray()
			for card: StringName in run:
				names.append(_card_name(registry, card))
			runs.append(" + ".join(names))
		var made: CodexEntry = CodexEntry.make(recipe.id, recipe.named(), " / ".join(runs))
		for card: StringName in recipe.cards():
			if made.looks.size() >= MOST_LOOKS:
				break
			var look: Texture2D = _card_icon(registry, card)
			if look != null:
				made.looks.append(look)
		found.append(made)
	return found


static func _card(registry: Object, card: StringName) -> SpellComponent:
	return registry.call(&"get_resource", CARDS_FOLDER, card) as SpellComponent if registry.has_method(&"get_resource") else null


static func _card_name(registry: Object, card: StringName) -> String:
	var found: SpellComponent = _card(registry, card)
	return found.display_name if found != null and found.display_name != "" else String(card).capitalize()


static func _card_icon(registry: Object, card: StringName) -> Texture2D:
	var found: SpellComponent = _card(registry, card)
	if found == null:
		return null
	return found.icon if found.icon != null else found.icon_small
