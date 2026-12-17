extends "res://tests/support/suite.gd"
## The codex's pages (core/base `CodexPage`, `CodexSource`; meta progression MP12, docs/milestones/
## meta-progression.md, "The codex"): every page folder of content/codex is sound; the reactions page
## lists each reaction once and the foes page every foe a run can meet (no hub dummy); the combos page
## (MP12b) every combo of the cards' combo files, named with its cards and drawn as their icons; a page's
## milestones are every N found and the full page, with their ids; a page is a row of the codex place
## that is read, never bought (its act changes nothing).

const RegistryScript := preload("res://core/registry/registry.gd")
const ComboFiles := preload("res://tests/support/combo_files.gd")


func _registry() -> RegistryScript:
	return root.get_node("Registry") as RegistryScript


func _page(every: int = 5, every_pays: int = 10, full_pays: int = 30) -> CodexPage:
	var page := CodexPage.new()
	page.id = &"test_page"
	page.every = every
	page.every_pays = every_pays
	page.full_pays = full_pays
	return page


func test_every_page_is_sound() -> void:
	var pages: Array[CodexPage] = CodexPage.all_of(_registry())
	var ids: Array[StringName] = []
	for page: CodexPage in pages:
		ids.append(page.id)
		for problem: String in page.problems(_registry()):
			check(false, problem)
		check(page.resource_path.get_file() == "%s.tres" % page.id, "%s: named after its folder" % page.id)
	check_equal(ids, [&"reactions", &"foes", &"combos"] as Array[StringName], "the pages, in order")
	var rows: Array[StringName] = []
	for row: PlaceRow in PlaceRow.rows_at(_registry(), CodexPage.PLACE):
		rows.append(row.row_id())
	check_equal(rows, ids, "the codex place offers the pages")
	var archivist: FolkBase = _registry().get_resource(FolkBase.FOLDER, &"archivist") as FolkBase
	check(archivist != null and archivist.place == CodexPage.PLACE, "the Archivist keeps the codex place")


func test_the_reactions_page_lists_each_reaction_once() -> void:
	var page := _registry().get_resource(CodexPage.FOLDER, &"reactions") as CodexPage
	check_equal(page.kind(), CodexSource.REACTION, "it records reactions")
	var table: ReactionTable = load("res://content/spells/reactions.tres") as ReactionTable
	var ids: Dictionary[StringName, bool] = {}
	for row: ReactionRow in table.rows:
		ids[row.reaction_id] = true
	var entries: Array[CodexEntry] = page.entries(_registry())
	check_equal(entries.size(), ids.size(), "one entry a reaction id")
	var shatter: CodexEntry = null
	for entry: CodexEntry in entries:
		if entry.id == &"shatter":
			shatter = entry
	check(shatter != null and shatter.title == "Shatter" and shatter.detail != "", "named as the table names it, with its pair")


func test_the_foes_page_lists_what_runs_meet() -> void:
	var page := _registry().get_resource(CodexPage.FOLDER, &"foes") as CodexPage
	check_equal(page.kind(), CodexSource.FOE, "it records foes")
	var ids: Array[StringName] = []
	for entry: CodexEntry in page.entries(_registry()):
		ids.append(entry.id)
	check(ids.has(&"old_broom") and ids.has(&"bound_three") and ids.has(&"crypt_mite"), "bosses and foes: %s" % [ids])
	check(not ids.has(&"training_dummy") and not ids.has(&"shooting_dummy"), "the hub's dummies are none of it")
	check(ids.find(&"old_broom") < ids.find(&"crypt_mite"), "bosses first")
	var with_look: int = 0
	for entry: CodexEntry in page.entries(_registry()):
		if entry.look != null and entry.region.has_area():
			with_look += 1
	check(with_look > 0, "foes show their look (a silhouette while unknown)")


func test_the_combos_page_lists_every_combo_file() -> void:
	var page := _registry().get_resource(CodexPage.FOLDER, &"combos") as CodexPage
	check(page != null, "a combos page")
	if page == null:
		return
	check_equal(page.kind(), CodexSource.COMBO, "it records combos")
	var files := PackedStringArray(ComboFiles.file_ids())
	var entries: Array[CodexEntry] = page.entries(_registry())
	check_equal(entries.size(), files.size(), "one entry a combo file")
	var burning: CodexEntry = null
	var superconduct: CodexEntry = null
	var titles: Array[String] = []
	for entry: CodexEntry in entries:
		titles.append(entry.title)
		check(files.has(String(entry.id)), "%s: a combo file's id" % entry.id)
		check(not entry.looks.is_empty() and entry.looks.size() <= CodexCombos.MOST_LOOKS, "%s: drawn as its cards' icons" % entry.id)
		if entry.id == &"burning_bolt":
			burning = entry
		if entry.id == &"superconduct":
			superconduct = entry
	var sorted: Array[String] = titles.duplicate()
	sorted.sort()
	check_equal(titles, sorted, "by name")
	check(burning != null and burning.title == "Burning bolt" and burning.detail == "Fire + Bolt" and burning.looks.size() == 2, "a combo named with its cards: %s" % (burning.detail if burning != null else "none"))
	check(superconduct != null and superconduct.detail == "Frost + Bolt / Lightning + Bolt", "two runs, each its cards: %s" % (superconduct.detail if superconduct != null else "none"))
	var milestones: Array[Dictionary] = page.milestones_at(5, entries.size())
	check_equal(milestones, [{"id": &"codex_combos_5", "runedust": 10}], "its milestones as the others'")


func test_milestones_every_n_and_the_full_page() -> void:
	var page: CodexPage = _page()
	check(page.milestones_at(4, 12).is_empty(), "none under 5")
	check_equal(page.milestones_at(5, 12), [{"id": &"codex_test_page_5", "runedust": 10}], "5 found: 10")
	check_equal(page.milestones_at(11, 12).size(), 2, "5 and 10")
	var full: Array[Dictionary] = page.milestones_at(12, 12)
	check_equal(full.back(), {"id": &"codex_test_page_full", "runedust": 30}, "the full page: 30")
	check_equal(page.milestones_at(10, 10).size(), 3, "a full page of 10: 5, 10 and the full page")
	check(_page(5, 0, 0).milestones_at(10, 10).is_empty(), "a page that pays nothing has none")
	check_equal(page.next_milestone(3, 12), {"at": 5, "runedust": 10}, "next: 5")
	check_equal(page.next_milestone(10, 12), {"at": 12, "runedust": 30}, "next: the full page")
	check_equal(page.next_milestone(7, 10), {"at": 10, "runedust": 40}, "10 is both")
	check(page.next_milestone(12, 12).is_empty(), "none left")
	check_equal(CodexPage.seen_id(CodexSource.REACTION, &"shatter"), &"reaction:shatter", "a seen id: its kind and its id")


func test_a_page_is_read_not_bought() -> void:
	var page := _registry().get_resource(CodexPage.FOLDER, &"reactions") as CodexPage
	var meta := RunMeta.new()
	meta.set_runedust(40)
	var view: RowView = page.view(meta)
	check(view.enabled and view.price == -1 and view.title == "Reactions", "open to read, no price")
	check_equal(view.note, CodexPage.READ_TEXT, "its menu says Read in place of a price")
	var before: RunMeta = meta.copy()
	check_equal(page.apply(meta, 0), "", "reading is done")
	check(meta.equals(before), "and changes nothing")


func test_a_page_s_problems() -> void:
	var page: CodexPage = _page()
	check(page.problems(null).size() > 0, "no source")
	page.source = CodexReactions.new()
	check(page.problems(null).has("test_page: its source lists no entries."), "no entries")
