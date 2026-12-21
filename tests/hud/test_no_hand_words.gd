extends "res://tests/support/suite.gd"
## The owner, 2026-12-21: "The whole terminology about "hands" eg. "Swap hands" does not make sense.
## Simply omit the "hands" terminology." A wizard's four staff places are named by their staff, their
## button (RB, RT, LB, LT) or "staff slot" / "empty slot", never "hand" (hud/README.md, "Never "hand"";
## docs/STYLE.md, "UI"). The code still calls them hands; only what a player reads is checked: the
## string constants of the HUD's scripts and of the player's refusals (strings, and those in arrays and
## dictionaries' values; words built inside a function are not seen), and the content's shown words (the keys `_shown` reads
## of its `.tres` files, a combo's name and what it does). The idioms that mean a real hand (a ring cast "from the hand",
## a spell that "hands" control over) and the card Quick Hand (and "Quick Hands", two of it) is let through.

## The scripts whose string constants are shown: the HUD's, and the player's refusal words.
const SCRIPT_FOLDERS: Array[String] = ["res://hud"]
const SCRIPTS: Array[String] = ["res://gameplay/player/player.gd"]
const CONTENT: String = "res://content"
## Words that may say "hand" without meaning a staff slot: names, and the body's own hand.
const IDIOMS: Array[String] = ["quick hands", "quick hand", "from the hand", "hands the caster's"]

var _hand: RegEx = RegEx.create_from_string("(?i)\\bhands?\\b")
var _shown: RegEx = RegEx.create_from_string("(?s)\\b(display_name|shown_name|description|words|title|lore|play_word|name) = \"((?:[^\"\\\\]|\\\\.)*)\"")


func test_the_hud_never_says_hand() -> void:
	var paths: Array[String] = SCRIPTS.duplicate()
	for folder: String in SCRIPT_FOLDERS:
		paths.append_array(_files(folder, ".gd"))
	check(paths.size() > 50, "the HUD's scripts found (%d)" % paths.size())
	for path: String in paths:
		var script: Script = load(path) as Script
		if script == null:
			check(false, "%s did not load, so its words were not checked" % path)
			continue
		var constants: Dictionary = script.get_script_constant_map()
		for name: String in constants:
			for words: String in _strings(constants[name]):
				check(not _says_hand(words), "%s %s says \"%s\": name the staff, its button or \"staff slot\"" % [path, name, words])


func test_no_card_perk_or_combo_says_hand() -> void:
	var checked: int = 0
	for path: String in _files(CONTENT, ".tres"):
		for found: RegExMatch in _shown.search_all(FileAccess.get_file_as_string(path)):
			checked += 1
			check(not _says_hand(found.get_string(2)), "%s %s says \"%s\"" % [path, found.get_string(1), found.get_string(2)])
	for path: String in _files(CONTENT, ".json"):
		if not path.get_base_dir().ends_with("/combos"):
			continue
		var combo: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not combo is Dictionary:
			continue
		for key: String in ["name", "does"]:
			checked += 1
			var words: String = String((combo as Dictionary).get(key, ""))
			check(not _says_hand(words), "%s %s says \"%s\"" % [path, key, words])
	check(checked > 100, "the content's shown words found (%d)" % checked)


func test_the_check_catches_a_hand() -> void:
	check(_says_hand("vs empty hand (RB)"), "a slot called a hand")
	check(_says_hand("Hands"), "the jump's old word")
	check(_says_hand("Swap hands"), "swap hands")
	check(not _says_hand("Two Quick Hands take a bolt's whole wind-down away"), "the card's name, two of it")
	check(not _says_hand("Spark ring from the hand"), "the body's own hand")
	check(not _says_hand("Handle with care"), "a word that only starts with hand")


func _says_hand(words: String) -> bool:
	var rest: String = words.to_lower()
	for idiom: String in IDIOMS:
		rest = rest.replace(idiom, "")
	return _hand.search(rest) != null


## The strings a constant holds: itself, or those in its arrays and dictionaries, however deep.
func _strings(value: Variant) -> Array[String]:
	var out: Array[String] = []
	if value is String or value is StringName:
		out.append(String(value))
	elif value is Array or value is PackedStringArray:
		for item: Variant in value:
			out.append_array(_strings(item))
	elif value is Dictionary:
		# Its values only: a key is a code name (an enum's are its names).
		for item: Variant in (value as Dictionary).values():
			out.append_array(_strings(item))
	return out


## Every file under `folder` ending in `ending`, recursively.
func _files(folder: String, ending: String) -> Array[String]:
	var found: Array[String] = []
	var dir: DirAccess = DirAccess.open(folder)
	if dir == null:
		return found
	for sub: String in dir.get_directories():
		found.append_array(_files(folder.path_join(sub), ending))
	for file: String in dir.get_files():
		if file.ends_with(ending):
			found.append(folder.path_join(file))
	return found
