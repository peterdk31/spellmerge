class_name CodexPage
extends PlaceRow
## A page of the codex (meta progression MP12, docs/milestones/meta-progression.md, "The codex",
## decision 5 and answer 28): what the party has found of one kind, read at the codex, the Archivist's
## place. **One folder is one page** (`content/codex/<id>/<id>.tres`); the codex lists every page, so
## nothing else names it.
##
## - **What it records:** its `source` (a `CodexSource`: `CodexReactions`, every reaction;
##   `CodexFoes`, every foe and boss a run can meet; `CodexCombos`, every combo of the cards' combo
##   files). An entry is seen once on a save,
##   by its id in the save's codex set (`seen_id`: the source's kind and the entry's id, so two pages
##   of one kind share what was seen, and a page renamed keeps it).
## - **Its milestones** (answer 28, a little Runedust, never a blueprint): every `every` entries seen,
##   `every_pays`; the whole page seen, `full_pays` (the numbers are the page's data). Each is reached
##   once on a save, by its id (`milestone_id`: `codex_<page>_<count>`, `codex_<page>_full`), kept in
##   the save's milestones set; `milestones_at(seen, total)` names every one reached at a count.
## - **A row of its place** (`PlaceRow`, at PLACE: the codex): the one generic place menu lists the
##   pages; acting on one (`apply`) changes nothing (a page is read, not bought), and the HUD's codex
##   keeper opens its reader for the seat when the act is done (`place_act_done`).
##
## What is seen lives in the save and the HUD (the codex keeper), never in a run's state: the codex
## is view-side (nothing hashed, nothing written in a step). Pure data with pure questions.

## The registry folder of the pages (content/codex), and the place they are read at (the Archivist's,
## `FolkBase.place`).
const FOLDER: StringName = &"codex"
const PLACE: StringName = &"codex"
## What its row says in place of a price.
const READ_TEXT: String = "Read"

## Its id: its folder's name.
@export var id: StringName = &""
## Its name as the game says it ("Reactions").
@export var shown_name: String = ""
## Its place in the codex's list, lowest first.
@export var order: int = 0
## What it records.
@export var source: CodexSource = null
## Every `every` entries seen pays `every_pays` Runedust; the whole page seen pays `full_pays`
## (0: none).
@export_range(1, 100) var every: int = 5
@export_range(0, 1000) var every_pays: int = 10
@export_range(0, 1000) var full_pays: int = 30


func row_place() -> StringName:
	return PLACE


func row_id() -> StringName:
	return id


func row_order() -> int:
	return order


## Its name, or its id's.
func named() -> String:
	return shown_name if shown_name != "" else String(id).capitalize()


## The row the codex's place menu shows: its name and what its milestones pay; always open to read.
func view(_meta: RunMeta) -> RowView:
	var made: RowView = RowView.make(id, named())
	made.detail = "%d Runedust for every %d found. %d more for the whole page." % [every_pays, every, full_pays]
	made.note = READ_TEXT
	made.enabled = true
	return made


## Reading a page changes nothing: done.
func apply(_meta: RunMeta, _arg: int) -> String:
	return ""


## The kind of find it records (its source's; none without one).
func kind() -> StringName:
	return source.kind() if source != null else &""


## Everything it can record (its source's), in its order.
func entries(registry: Object) -> Array[CodexEntry]:
	return source.entries(registry) if source != null else ([] as Array[CodexEntry])


## The id the save keeps for entry `entry` of kind `of_kind` once seen (`SaveMeta.CODEX_SEEN`).
static func seen_id(of_kind: StringName, entry: StringName) -> StringName:
	return StringName("%s:%s" % [of_kind, entry])


## The id of the milestone of `count` entries seen, or of the whole page (`full`).
func milestone_id(count: int, full: bool = false) -> StringName:
	return StringName("codex_%s_full" % id) if full else StringName("codex_%s_%d" % [id, count])


## Every milestone reached with `seen` of `total` entries seen, each `{"id": StringName, "runedust":
## int}`: one for each `every` entries (`every_pays`), then the whole page's (`full_pays`) once
## `seen` is `total`; none that pays nothing.
func milestones_at(seen: int, total: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var counted: int = mini(seen, total)
	if every_pays > 0 and every > 0:
		var at: int = every
		while at <= counted:
			found.append({"id": milestone_id(at), "runedust": every_pays})
			at += every
	if full_pays > 0 and total > 0 and counted >= total:
		found.append({"id": milestone_id(total, true), "runedust": full_pays})
	return found


## The next milestone after `seen` of `total`: `{"at": count, "runedust": int}`, empty when none is
## left.
func next_milestone(seen: int, total: int) -> Dictionary:
	if seen >= total:
		return {}
	var next_every: int = seen - seen % every + every if every > 0 and every_pays > 0 else total + 1
	if next_every < total:
		return {"at": next_every, "runedust": every_pays}
	var pays: int = full_pays + (every_pays if next_every == total else 0)
	return {"at": total, "runedust": pays} if pays > 0 else {}


## Every page of `registry` (anything that answers `get_all(folder)`), by order, then id.
static func all_of(registry: Object) -> Array[CodexPage]:
	var found: Array[CodexPage] = []
	if registry == null:
		return found
	for resource: Resource in registry.call(&"get_all", FOLDER):
		var page := resource as CodexPage
		if page != null and page.id != &"":
			found.append(page)
	found.sort_custom(func(a: CodexPage, b: CodexPage) -> bool: return a.order < b.order if a.order != b.order else String(a.id) < String(b.id))
	return found


## What is wrong with it, one line each (empty when nothing is): no id, no source or a source of no
## known kind, a source with no entries in `registry`, an entry twice.
func problems(registry: Object) -> PackedStringArray:
	var found := PackedStringArray()
	var named_as: String = String(id) if id != &"" else resource_path
	if id == &"":
		found.append("%s: a codex page with no id: set `id` to its folder's name." % resource_path)
	if source == null:
		found.append("%s: no source: give it a `CodexSource` (`CodexReactions`, `CodexFoes`, `CodexCombos`)." % named_as)
		return found
	if not CodexSource.KINDS.has(source.kind()):
		found.append("%s: its source's kind '%s' is none the codex keeper hears (`CodexSource.KINDS`)." % [named_as, source.kind()])
	var ids: Dictionary[StringName, bool] = {}
	var listed: Array[CodexEntry] = entries(registry)
	if listed.is_empty():
		found.append("%s: its source lists no entries." % named_as)
	for entry: CodexEntry in listed:
		if ids.has(entry.id):
			found.append("%s: the entry '%s' is listed twice." % [named_as, entry.id])
		ids[entry.id] = true
	return found
