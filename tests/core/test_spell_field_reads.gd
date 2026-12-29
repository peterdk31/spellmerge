extends "res://tests/support/suite.gd"
## No script outside content/spells, core/base and core/spells reads a spell component's or a
## compiled spell's fields (M2 part 11 widened the M1 scan to the component classes). Players,
## bots and the HUD only call `Spells` and answer to its events, so a component can change its
## numbers without touching them.
##
## The scan is a text heuristic: it cannot see a spell reached through an untyped variable, a
## call result (`get_spell().damage`) or `get()`, so reviews still look for those.
## Fields that only a spell has: any receiver counts. (`burst.lifetime` is a CPUParticles2D
## property in gameplay/feel, and is dropped before the scan.)
const UNIQUE_FIELDS: String = "(mana_cost|wind_down|lifetime|display_name|base_damage|damage_scale|orbit_radius|ray_length|shot_mult|damage_mult|speed_mult|radius_mult|wind_down_mult|mana_mult|extra_pierce|behaviour_strength|chain_jumps|homing_curve|trigger_interval|trigger_event|shots_requested|shots_clamped|element_name|carrier_card_name)"
## Fields with common names (`HitProfile` has some of them, and `gameplay/combat` may read that):
## only a variable named like a spell, or declared as a spell class.
const COMMON_FIELDS: String = "(id|damage|speed|complexity|shots|radius|pierce|tint|carrier|spread|icon|event|interval|wind_up|status_id|status_duration|status_strength|element_id|carrier_card_id|trigger_id|behaviour)"
## The classes a variable may be declared as. `HitProfile` is left out on purpose: `gameplay/combat`
## reads it, which is what it is for.
const SPELL_CLASSES: String = "(SpellComponent|CarrierCard|ElementBase|ModifierBase|TriggerBase|CompiledSpell)"
## The classes that are not spells but share a unique field's name (a staff's `display_name`; a
## rolled staff's `StaffNumbers.damage_mult`, its damage factor; an enemy's, a run's or a room kind's `display_name`): a variable declared as one is no
## spell, so its fields never count (StaffNumbers names the staff it makes, RL5a).
const NOT_SPELL_CLASSES: String = "(StaffBase|StaffNumbers|EnemyBase|RunDefinition|RoomKind)"
## Folders that are not game scripts, and the three that may read spell fields.
const SKIPPED_DIRS: PackedStringArray = [".git", ".github", ".godot", "addons", "build", "ci", "docs", "content/spells", "core/base", "core/spells"]
## Fixtures that build or check cards, so they read and set card fields as the test_*.gd files may
## (the card rig is what each card's own test extends; the content fight builds a staff round every
## card, online-ready N12; the getters view makes the spells of a fake's beam and swing rows, as the
## runtime's view hands them to Feel, perf plan T4-10e; the carrier poses sheet times its frames by
## each card's wind-up; the size cards sheet times its frames by the wind-up and outlines what each
## carrier hits by its reach and radius; the melee size sheet outlines each melee carrier's reach; the
## far bot's threat reader reads how wide and how long-lived a carrier's rings and waves are, which no projectile
## row says; the hit sizes list what each spell of a staff takes; the strong builds read what a deck costs).
const SKIPPED_FILES: PackedStringArray = ["tests/support/fake_cards.gd", "tests/support/card_rig.gd", "tests/core/content_fight.gd", "tests/support/getters_view.gd", "tests/screenshots/shot_carrier_poses.gd", "tests/screenshots/shot_size_cards.gd", "tests/screenshots/shot_melee_size_reach.gd", "tests/support/threat_reader.gd", "tests/bots/hit_sizes.gd", "tests/bots/strong_builds.gd"]


func test_the_scanner_catches_field_reads() -> void:
	var bad: PackedStringArray = [
		"var cost: float = spell.mana_cost",
		"if player_spell.wind_down > 0.0:",
		"x = _spell.damage",
		"label.text = bolt.display_name",
		"var left = something.wind_down",
		"var life := s.lifetime",
		"var scale: float = element.damage_scale",
		"n = spell.complexity",
		"var path: int = recipe_spell.shots",
		"if x.chain_jumps > 1:",
	]
	for line in bad:
		check(_reads_field(line), "caught: " + line)
	var good: PackedStringArray = [
		"spells.cast(index, slot, global_position, aim, mana)",
		"events.spell_cast.emit(index, carrier_card_id, pos, aim)",
		"var speed: float = 3.0",
		"data.id",
		"spells.cast(0, 0, a, b, 1.0)  # reads spell.damage later",
		"@export var cooldown: float = 0.0",
		"if component.kind() != SLOT_KINDS[slot]:",
		"var text: String = compiled.description",
		"if not compiled.valid:",
		"var wait: float = spells.cooldown_left(0, 1)",
	]
	for line in good:
		check(not _reads_field(line), "not flagged: " + line)


func test_the_scanner_catches_fields_of_declared_variables() -> void:
	var names: PackedStringArray = _typed_names("var pick: CarrierCard = null\nfunc f(other: CompiledSpell, e: ElementBase) -> void:\nvar p: HitProfile")
	check_equal(names, PackedStringArray(["pick", "other", "e"]), "typed names are found")
	check(_reads_field("var d: int = pick.base_damage", names), "caught: a unique field on a declared variable")
	check(_reads_field("var d: int = other.shots", names), "caught: a common field on a variable declared CompiledSpell")
	check(_reads_field("if e.status_id != &\"\":", names), "caught: a status id on an element")
	check(not _reads_field("pick.kind()", names), "not flagged: kind() on a declared variable")
	check(not _reads_field("var d: int = p.damage", names), "not flagged: a HitProfile field")
	var staffs: PackedStringArray = _typed_names("var made: StaffBase = base.duplicate() as StaffBase", NOT_SPELL_CLASSES)
	check_equal(staffs, PackedStringArray(["made"]), "variables declared as a staff are found")
	check(not _reads_field("made.display_name = name", names, staffs), "not flagged: a staff's own name")
	check(_reads_field("label.text = made.display_name", names), "caught: the same name on a variable not declared a staff")
	check(_reads_field("x = made.display_name + spell.display_name", names, staffs), "caught: a spell's name beside a staff's")
	var rolled: PackedStringArray = _typed_names("for numbers: StaffNumbers in _rolled:", NOT_SPELL_CLASSES)
	check(not _reads_field("if numbers.damage_mult != 1.0:", names, rolled), "not flagged: a rolled staff's damage factor")
	check(_reads_field("if _rolled[at].damage_mult != 1.0:", names, rolled), "caught: the same field on an untyped receiver")


func test_no_script_reads_spell_fields() -> void:
	var offenders: PackedStringArray = PackedStringArray()
	var checked: int = _scan_dir("res://", offenders)
	# Dozens of scripts remain after the skipped folders; far fewer means the walk broke.
	check(checked > 25, "the scan looked at the scripts (%d)" % checked)
	check(offenders.is_empty(), "scripts read spell fields: " + ", ".join(offenders))


## True when a line reads a spell field: a unique field name on any receiver, or a common one
## on a variable named like a spell or one of `typed_names` (variables the file declares as a
## spell class). A field of one of `not_spells` (variables it declares as NOT_SPELL_CLASSES) never
## counts. Comments and declarations do not count.
func _reads_field(line: String, typed_names: PackedStringArray = PackedStringArray(), not_spells: PackedStringArray = PackedStringArray()) -> bool:
	var code: String = line.get_slice("#", 0)
	for not_spell in not_spells:
		var own := RegEx.new()
		own.compile("\\b" + not_spell + "\\s*\\.\\s*\\w+")
		code = own.sub(code, "", true)
	var named := RegEx.new()
	named.compile("(?i)\\w*spell\\w*\\s*\\.\\s*" + COMMON_FIELDS + "\\b")
	if named.search(code) != null:
		return true
	for typed_name in typed_names:
		var typed := RegEx.new()
		typed.compile("\\b" + typed_name + "\\s*\\.\\s*(" + UNIQUE_FIELDS.trim_prefix("(").trim_suffix(")") + "|" + COMMON_FIELDS.trim_prefix("(").trim_suffix(")") + ")\\b")
		if typed.search(code) != null:
			return true
	var unique := RegEx.new()
	unique.compile("[\\w\\)\\]]\\s*\\.\\s*" + UNIQUE_FIELDS + "\\b")
	return unique.search(code.replace("burst.lifetime", "")) != null


## Names of the variables, parameters and loop variables a script declares as one of `classes` (a
## spell class by default).
func _typed_names(text: String, classes: String = SPELL_CLASSES) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	var declared := RegEx.new()
	declared.compile("(\\w+)\\s*:\\s*" + classes + "\\b")
	for found in declared.search_all(text):
		var declared_name: String = found.get_string(1)
		if not names.has(declared_name):
			names.append(declared_name)
	return names


## Scan every .gd below `path` except the skipped folders and the test_*.gd files (tests may
## set fields to build their fixtures). Returns the count scanned.
func _scan_dir(path: String, offenders: PackedStringArray) -> int:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return 0
	var count: int = 0
	for sub in dir.get_directories():
		var sub_path: String = path.path_join(sub)
		if _is_skipped(sub_path):
			continue
		count += _scan_dir(sub_path, offenders)
	for file_name in dir.get_files():
		if file_name.get_extension() != "gd" or file_name.begins_with("test_"):
			continue
		var file_path: String = path.path_join(file_name)
		if SKIPPED_FILES.has(file_path.trim_prefix("res://")):
			continue
		count += 1
		var number: int = 0
		var text: String = FileAccess.get_file_as_string(file_path)
		var typed_names: PackedStringArray = _typed_names(text)
		var not_spells: PackedStringArray = _typed_names(text, NOT_SPELL_CLASSES)
		for line in text.split("\n"):
			number += 1
			if _reads_field(line, typed_names, not_spells):
				offenders.append("%s:%d" % [file_path, number])
	return count


func _is_skipped(path: String) -> bool:
	return SKIPPED_DIRS.has(path.trim_prefix("res://"))
