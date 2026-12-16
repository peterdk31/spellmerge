extends "res://tests/support/suite.gd"
## The reactions' icons (`ReactionTable.icons`, content/spells/reactions/<id>@2x.svg; the owner,
## 2026-12-16, "New icons"): every reaction of content/spells/reactions.tres has one, at the HUD's 2x
## detail (32x32 art pixels), and names none that is not a reaction; the codex's Reactions page shows
## each reaction in its icon; a reaction with none (a new one not yet drawn) is still listed, with no
## look (the codex's empty tile), and still reacts.

const TABLE_PATH: String = "res://content/spells/reactions.tres"


func _table() -> ReactionTable:
	return load(TABLE_PATH) as ReactionTable


func _ids(table: ReactionTable) -> Array[StringName]:
	var ids: Array[StringName] = []
	for row: ReactionRow in table.rows:
		if row != null and row.reaction_id != &"" and not ids.has(row.reaction_id):
			ids.append(row.reaction_id)
	return ids


func test_every_reaction_has_an_icon() -> void:
	var table: ReactionTable = _table()
	var ids: Array[StringName] = _ids(table)
	check(not ids.is_empty(), "the table has reactions")
	for id: StringName in ids:
		var icon: Texture2D = table.icon_of(id)
		check(icon != null, "reaction %s has no icon: draw it in tools/icon_art.py (REACTION_ICONS), list it in content/spells/reactions/assets.json and name it in reactions.tres' icons" % id)
		if icon != null:
			check_equal(icon.get_size(), Vector2(32, 32), "%s: 32x32 art pixels" % id)
			check_equal(icon.resource_path, "res://content/spells/reactions/%s@2x.svg" % id, "%s: its file is named after it" % id)
	for id: StringName in table.icons:
		check(ids.has(id), "the icon %s names no reaction" % id)


func test_the_codex_shows_each_reaction_in_its_icon() -> void:
	var table: ReactionTable = _table()
	var source := CodexReactions.new()
	source.table = table
	var entries: Array[CodexEntry] = source.entries(null)
	check_equal(entries.size(), _ids(table).size(), "one entry a reaction")
	for entry: CodexEntry in entries:
		check(entry.look != null and entry.look == table.icon_of(entry.id), "%s: shown in its icon" % entry.id)


func test_a_reaction_with_no_icon_is_still_listed_and_still_reacts() -> void:
	var table := ReactionTable.new()
	var row := ReactionRow.new()
	row.reaction_id = &"test_new"
	row.display_name = "Test New"
	row.status_id = &"burn"
	row.element_id = &"frost"
	table.rows.append(row)
	check(table.icon_of(&"test_new") == null, "no icon: null")
	check(table.find(&"burn", &"frost") == row, "it still reacts")
	var source := CodexReactions.new()
	source.table = table
	var entries: Array[CodexEntry] = source.entries(null)
	check_equal(entries.size(), 1, "still listed")
	if entries.size() == 1:
		check(entries[0].look == null and entries[0].title == "Test New", "listed by name, with no look (an empty tile)")
