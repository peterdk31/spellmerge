class_name CodexReactions
extends CodexSource
## A codex page's source of reactions (meta progression MP12): every reaction of a reaction table
## (`table`: content/spells/reactions.tres), one entry for each reaction id (a pair of elements reacts
## both ways, two rows with one id), in the table's order. Its entries' detail names the status and
## the element that meet in it, and its look is the reaction's icon (`ReactionTable.icon_of`: none, an
## empty tile).

## The reactions it lists.
@export var table: ReactionTable = null


func kind() -> StringName:
	return REACTION


func entries(_registry: Object) -> Array[CodexEntry]:
	var found: Array[CodexEntry] = []
	if table == null:
		return found
	var at: Dictionary[StringName, CodexEntry] = {}
	for row: ReactionRow in table.rows:
		if row == null or row.reaction_id == &"":
			continue
		var pair: String = "%s and %s" % [String(row.status_id).capitalize(), String(row.element_id).capitalize()]
		if at.has(row.reaction_id):
			continue
		var made: CodexEntry = CodexEntry.make(row.reaction_id, row.display_name if row.display_name != "" else String(row.reaction_id).capitalize(), pair)
		made.look = table.icon_of(row.reaction_id)
		at[row.reaction_id] = made
		found.append(made)
	return found
