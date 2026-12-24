extends "res://tests/support/suite.gd"
## The simulation reads where a body stands from the body table (perf plan C6b and C6c,
## docs/milestones/perf-plan.md; core/actors/README.md, "The body table"): `Actor.place()` or
## `Actor.place_of(node)`, never a node's place, so the tick can later run with no node read (perf
## plan change 4). Every simulation script under FOLDERS is checked; their looks (`VIEW_ONLY`, or an
## `ActorLook`) draw, and may. The body's own script reads its node only where the row is set from it
## or shown on it (ALLOWED), and where only the drawing asks (its looks' screen checks).

const ViewReads := preload("res://tests/support/view_reads.gd")
const FOLDERS: Array[String] = [
	"res://gameplay/ai", "res://gameplay/actor", "res://core/actors", "res://core/projectiles", "res://core/spells",
	"res://gameplay/items", "res://gameplay/combat", "res://gameplay/flow", "res://gameplay/coop", "res://gameplay/rewards",
	"res://gameplay/cover", "res://gameplay/tide", "res://gameplay/player",
]
## What reads a node's place in the world.
const NODE_READS: Array[String] = ["global_position", "get_global_position", "global_transform", "to_global"]
## The functions of a script that may read its node's place, by script.
const ALLOWED: Dictionary[String, Array] = {
	"res://gameplay/actor/actor.gd": [
		# The row read, or written from the node (where it is made, a snapshot's place) and shown on it.
		"place", "place_of", "local_place", "local_place_of", "show_place", "set_place", "set_local_place", "set_place_of", "set_local_place_of", "_read_back", "parent_xform_now", "_xform_of", "_node_place", "_show_closing_place", "_exit_tree", "state_position", "show_places", "rebuild_derived", "_open_id", "_close_id",
		# The drawing's: whether its looks are on screen.
		"step_looks_due", "gd_looks_due", "_on_screen",
	],
	# A plain node's place, where no open body is (tests' stand-ins), counted: every read in core/ goes
	# through it (perf plan change 4, T4-5; a real game reads none, tests/core/test_tick_nodes_game.gd).
	"res://core/actors/actors.gd": ["node_place"],
	# The world's transform (not a body's), kept as the world is shown (perf plan change 4, T4-8b1).
	"res://gameplay/flow/flow.gd": ["_keep_world_xf"],
}
## A read of a body's place under its parent (`position`, not a rectangle's): a node named as a body
## is, not set, and not the place of one out of the tree or out of play (`... if X.is_inside_tree() else
## X.position`, `... if TreeLater.in_play(X) else X.position`).
const BODY_LOCAL: String = "(?<![\\w.])(wizard|body|actor|enemy|mate|target|imp|other|prop|decoy|caster|foe|players\\[[^\\]]*\\]|altars\\[[^\\]]*\\]|_wizards\\[[^\\]]*\\]|get_wizard\\([^)]*\\)|\\(\\w+ as (?:Node2D|Actor))\\)?\\.position\\b(?!\\s*[-+*/]?=[^=])"
## Reads of a place that are no body's, allowed wherever they are: Flow's world (its pieces are laid
## under it), a wall's shape.
const NOT_BODIES: Array[String] = ["shape_node.global_transform"]
## The scripts that are view only as a whole (`ViewReads.looks`).
var _looks: Dictionary[String, bool] = ViewReads.looks()


func test_no_simulation_script_reads_a_nodes_place() -> void:
	var scripts: Array[String] = []
	for folder: String in FOLDERS:
		_collect(folder, scripts)
	check(scripts.has("res://gameplay/ai/brain.gd") and scripts.has("res://gameplay/actor/mover.gd"), "the brain and the mover are checked: %d scripts" % scripts.size())
	var func_line := RegEx.create_from_string("^(static )?func ([A-Za-z_0-9]+)")
	var body_local := RegEx.create_from_string(BODY_LOCAL)
	for path: String in scripts:
		var allowed: Array = ALLOWED.get(path, [])
		var in_func: String = ""
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for at in lines.size():
			var line: String = lines[at]
			var found: RegExMatch = func_line.search(line)
			if found != null:
				in_func = found.get_string(2)
			elif not line.is_empty() and not line.begins_with("\t") and not line.begins_with("#"):
				# A line at the top level (a member, a constant) is in no function.
				in_func = ""

			var comment: int = line.find("#")
			if comment >= 0:
				line = line.substr(0, comment)
			if allowed.has(in_func):
				continue
			for other: String in NOT_BODIES:
				line = line.replace(other, "")
			for read: String in NODE_READS:
				check(not line.contains(read), "%s:%d (%s) reads a node's place (%s): read the body's row, Actor.place() or Actor.place_of(node)" % [path, at + 1, in_func, read])
			if not line.contains("is_inside_tree() else") and not (line.contains("TreeLater.in_play(") and line.contains(") else ")):
				var found_local: RegExMatch = body_local.search(line)
				check(found_local == null, "%s:%d (%s) reads a body's node place under its parent (%s): read its row, Actor.local_place() or Actor.local_place_of(node)" % [path, at + 1, in_func, found_local.get_string() if found_local != null else ""])


## Every simulation script under `folder`: its looks (`ViewReads.looks`) left out.
func _collect(folder: String, out: Array[String]) -> void:
	for file_name: String in DirAccess.get_files_at(folder):
		var path: String = folder.path_join(file_name)
		if not file_name.ends_with(".gd"):
			continue
		if not _looks.has(path):
			out.append(path)
	for sub: String in DirAccess.get_directories_at(folder):
		_collect(folder.path_join(sub), out)
