extends "res://tests/support/suite.gd"
## The AI reads where a body stands from the body table (perf plan C6b, docs/milestones/perf-plan.md;
## gameplay/ai/README.md): `Actor.place()` or `Actor.place_of(node)`, never a node's
## `global_position`, so the tick can later run with no node read (perf plan change 4). Every
## simulation script under the AI's folder is checked; its looks (`VIEW_ONLY`) draw, and may.

const FOLDER: String = "res://gameplay/ai"
## What reads a node's place in the world.
const NODE_READS: Array[String] = ["global_position", "get_global_position", "global_transform", "to_global"]


func test_no_ai_script_reads_a_nodes_global_position() -> void:
	var scripts: Array[String] = []
	_collect(FOLDER, scripts)
	check(scripts.has("res://gameplay/ai/brain.gd"), "the brain is checked: %d scripts" % scripts.size())
	for path: String in scripts:
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for at in lines.size():
			var line: String = lines[at]
			var comment: int = line.find("#")
			if comment >= 0:
				line = line.substr(0, comment)
			for read: String in NODE_READS:
				check(not line.contains(read), "%s:%d reads a node's place (%s): read the body's row, Actor.place() or Actor.place_of(node)" % [path, at + 1, read])


## Every simulation script under `folder`: its looks (`const VIEW_ONLY: bool = true`, or an
## `ActorLook`, which says it) left out.
func _collect(folder: String, out: Array[String]) -> void:
	for file_name: String in DirAccess.get_files_at(folder):
		var path: String = folder.path_join(file_name)
		if not file_name.ends_with(".gd"):
			continue
		var text: String = FileAccess.get_file_as_string(path)
		if not text.contains("const VIEW_ONLY: bool = true") and not text.contains("\nextends ActorLook"):
			out.append(path)
	for sub: String in DirAccess.get_directories_at(folder):
		_collect(folder.path_join(sub), out)
