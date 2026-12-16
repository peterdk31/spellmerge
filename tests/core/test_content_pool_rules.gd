extends "res://tests/support/suite.gd"
## The pool seam (meta progression MP4, docs/milestones/meta-progression.md, "The pool filter"): every
## roll site reads its cards, relics and sigils from the run's `ContentPool` (`Sim.pool_of`), never the
## registry's lists, so a new roll site cannot leak a locked item. This reads every script of
## gameplay/ and bench/ (but gameplay/feel/, whose looks draw every card and roll nothing) for a
## registry list (`get_all`, `get_ids`, `scan_folder`) of a folder of the kinds a meta locks
## (`ContentPool.KINDS`: their `ItemKinds.content_of` folders), named on its line or on the few lines
## before it (a loop's `for folder in ItemKinds.content_of(...)`), as a literal, a constant of the
## file, or `content_of` of the kind. A line that may is in ALLOWED, with why.
##
## Each failure names the file, the line and the fix.

## Read for roll sites; FEEL is not (drawing).
const ROOTS: Array[String] = ["res://gameplay", "res://bench"]
const FEEL: String = "res://gameplay/feel"
## The registry's lists.
const LISTS: String = "(get_all|get_ids|scan_folder)[\"']?[,)(]"
## The lines before a list's that may name its folder (a loop over the kind's folders).
const BEFORE: int = 3
## The lines that may list a locked kind's folder: the file, a text of the line, and why.
const ALLOWED: Array[Dictionary] = [
	{"path": "res://gameplay/flow/flow.gd", "has": "registry.get_all(SPELLS_FOLDER)",
		"why": "`_element_ids`: the elements a hand-made map's secret rock may ask for (a test's `start_biome`), no run's roll; a run's gates are the run's pool's (`RunContent.cards`)"},
]
const FIX: String = "read the run's pool (`sim.pool_of(registry)`: `cards()`, `relics()`, `sigils()`, `table()`, `kept()`; core/base/content_pool.gd), or list the line in ALLOWED with why"


func test_no_roll_site_lists_a_locked_kind_outside_the_pool() -> void:
	var read: int = 0
	var allowed_seen: Dictionary = {}
	for root: String in ROOTS:
		for path: String in _scripts(root):
			read += 1
			for found: Dictionary in findings_in(path, FileAccess.get_file_as_string(path)):
				var allowed: int = _allowed(path, String(found["text"]))
				if allowed >= 0:
					allowed_seen[allowed] = true
					continue
				check(false, "%s:%d lists the registry's %s outside the run's pool, so a locked item could enter a run; %s: %s" % [path, found["line"], found["folder"], FIX, String(found["text"]).strip_edges()])
	check(read > 50, "the scripts were read (%d)" % read)
	for at in ALLOWED.size():
		check(allowed_seen.has(at), "ALLOWED's line is still there (else take it out): %s %s" % [ALLOWED[at]["path"], ALLOWED[at]["has"]])


## The rule finds what it is for, and not what only looks like it.
func test_the_rule_finds_what_it_is_for() -> void:
	var finds: Dictionary = {
		"\tvar all: Array[Resource] = registry.get_all(&\"spells\")": true,
		"\tfor id: StringName in registry.call(&\"get_ids\", &\"relics\"):": true,
		"\tvar cards := RewardCards.gather(registry.get_all(ItemKinds.content_of(ItemKinds.CARD)[0]))": true,
		"\tfor folder: StringName in ItemKinds.content_of(ItemKinds.SIGIL):\n\t\tfor found: Resource in registry.get_all(folder):": true,
		"const OWN: StringName = &\"relics\"\nfunc f() -> void:\n\tregistry.get_all(OWN)": true,
		"\tfor resource: Resource in registry.get_all(PROP_FOLDER):": false,
		"\tvar cards: RewardCards = sim.pool_of(registry).cards()": false,
		"\t# registry.get_all(&\"spells\") is not read in a comment": false,
		"\tvar card: Resource = registry.get_resource(&\"spells\", id)": false,
		"\tfor folder: StringName in ItemKinds.premade_of(ItemKinds.STAFF):\n\t\tfor id: StringName in registry.call(&\"get_ids\", folder):": false,
	}
	for source: String in finds:
		check_equal(not findings_in("test.gd", source).is_empty(), finds[source], "the rule finds `%s`" % source.replace("\n", " / "))


## The lines of `source` (the file `path`) that list a locked kind's folder, as {"line": 1-based,
## "text": the line, "folder": what it names}.
static func findings_in(_path: String, source: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lines: PackedStringArray = source.split("\n")
	var names: PackedStringArray = _folder_names(lines)
	var lists := RegEx.create_from_string(LISTS)
	for at in lines.size():
		var code: String = _code_of(lines[at])
		if lists.search(code) == null:
			continue
		for back in range(at, maxi(at - BEFORE, 0) - 1, -1):
			var named: String = _names_folder(_code_of(lines[back]), names)
			if named != "":
				out.append({"line": at + 1, "text": lines[at], "folder": named})
				break
	return out


## How a line may name a locked kind's folder: the folders' literals, `content_of` of the kinds, and
## each constant of the file whose value is a folder.
static func _folder_names(lines: PackedStringArray) -> PackedStringArray:
	var names := PackedStringArray()
	var folders := PackedStringArray()
	for kind: StringName in ContentPool.KINDS:
		names.append("content_of(ItemKinds.%s)" % String(kind).to_upper())
		for folder: StringName in ItemKinds.content_of(kind):
			folders.append(String(folder))
			names.append("\"%s\"" % folder)
	var constant := RegEx.create_from_string("^\\s*const\\s+(\\w+)\\s*(:\\s*\\w+)?\\s*=\\s*&?\"(\\w+)\"")
	for line: String in lines:
		var found: RegExMatch = constant.search(line)
		if found != null and folders.has(found.get_string(3)):
			names.append(found.get_string(1))
	return names


## The name of a locked kind's folder `code` holds ("" for none): a constant as a whole word.
static func _names_folder(code: String, names: PackedStringArray) -> String:
	for name: String in names:
		if name.begins_with("\"") or name.contains("("):
			if code.contains(name):
				return name
		elif RegEx.create_from_string("(^|[^\\w])%s([^\\w]|$)" % name).search(code) != null:
			return name
	return ""


## A line without its comment (a `#` outside a string); its strings kept.
static func _code_of(line: String) -> String:
	var quote: String = ""
	var i: int = 0
	while i < line.length():
		var c: String = line[i]
		if quote.is_empty():
			if c == "#":
				return line.substr(0, i)
			if c == "\"" or c == "'":
				quote = c
		elif c == "\\":
			i += 1
		elif c == quote:
			quote = ""
		i += 1
	return line


## The index in ALLOWED of the line `text` of `path` (-1: not allowed).
static func _allowed(path: String, text: String) -> int:
	for at in ALLOWED.size():
		if ALLOWED[at]["path"] == path and text.contains(String(ALLOWED[at]["has"])):
			return at
	return -1


## Every script under `root` but FEEL, sorted.
static func _scripts(root: String) -> PackedStringArray:
	var out := PackedStringArray()
	_collect(root, out)
	out.sort()
	return out


static func _collect(dir_path: String, out: PackedStringArray) -> void:
	if dir_path == FEEL:
		return
	for file: String in DirAccess.get_files_at(dir_path):
		if file.ends_with(".gd"):
			out.append(dir_path + "/" + file)
	for sub: String in DirAccess.get_directories_at(dir_path):
		_collect(dir_path + "/" + sub, out)
