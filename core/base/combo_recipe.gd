class_name ComboRecipe
extends RefCounted
## A combo as the game knows it (meta progression MP12b, docs/milestones/meta-progression.md, "The
## codex"): what a combo file (`content/spells/<kind>/<card>/combos/<id>.json`, a card's test
## scenario) says it is, read by the registry (`Registry.combos`), so the codex can list combos and
## Spells can tell one as a staff is built with it (`combo_cast`).
##
## **The match:** a combo is its `runs`, the distinct card lists of its casts (a combo cast four times
## is one run; one that casts two staffs, or two wizards' staffs, is two). It is made by a caster whose
## staffs hold **every run as a contiguous run of cards on one staff** (in slot order, empty slots
## skipped; each run on any staff, two runs on one staff or on two), told for the staff just built when
## one of its runs is on it (`on_staffs`). A run split across two staffs, or with another card inside
## it, is not the combo.
##
## Plain data with pure questions: it knows no area, no event and no save.

## Its id (its file's name), its name and what it does, as the file says.
var id: StringName = &""
var title: String = ""
var does: String = ""
## Its distinct runs of cards, in the file's order: each an `Array[StringName]` with no empty card.
var runs: Array = []


## The combo a combo file's data `data` says (its `id`, `name`, `does` and its `casts`' `cards`); null
## for one with no id or no cards.
static func from_data(data: Dictionary) -> ComboRecipe:
	var made := ComboRecipe.new()
	made.id = StringName(str(data.get("id", "")))
	made.title = str(data.get("name", ""))
	made.does = str(data.get("does", ""))
	var casts: Variant = data.get("casts", [])
	if casts is Array:
		for cast: Variant in casts:
			if not (cast is Dictionary) or not ((cast as Dictionary).get("cards") is Array):
				continue
			var run: Array[StringName] = []
			for card: Variant in (cast as Dictionary)["cards"]:
				if str(card) != "":
					run.append(StringName(str(card)))
			if not run.is_empty() and not made.has_run(run):
				made.runs.append(run)
	if made.id == &"" or made.runs.is_empty():
		return null
	return made


## Its name, or its id's.
func named() -> String:
	return title if title != "" else String(id).capitalize()


## Whether `run` is one of its runs already.
func has_run(run: Array[StringName]) -> bool:
	for kept: Array[StringName] in runs:
		if kept == run:
			return true
	return false


## Every card of its runs, each once, in the order they first appear.
func cards() -> Array[StringName]:
	var found: Array[StringName] = []
	for run: Array[StringName] in runs:
		for card: StringName in run:
			if not found.has(card):
				found.append(card)
	return found


## Whether a caster whose staffs hold `staffs` (each an `Array[StringName]` of card ids by slot, `&""`
## an empty slot) has made it with staff `built` just built: every run on one staff, one of them on
## `built` (-1: any staff).
func on_staffs(staffs: Array, built: int = -1) -> bool:
	var on_built: bool = built < 0
	for run: Array[StringName] in runs:
		var found: bool = false
		for at in staffs.size():
			if has_run_of(staffs[at], run):
				found = true
				if at == built:
					on_built = true
		if not found:
			return false
	return on_built


## Whether the staff `cards` (card ids by slot, `&""` an empty slot, skipped) holds `run` as a
## contiguous run of cards.
static func has_run_of(cards: Array[StringName], run: Array[StringName]) -> bool:
	if run.is_empty():
		return false
	var held: Array[StringName] = []
	for card: StringName in cards:
		if card != &"":
			held.append(card)
	for start in held.size() - run.size() + 1:
		var whole: bool = true
		for at in run.size():
			if held[start + at] != run[at]:
				whole = false
				break
		if whole:
			return true
	return false
