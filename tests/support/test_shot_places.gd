extends "res://tests/support/suite.gd"
## No screenshot script moves a thing by writing its node's `global_position`: a live body's place is
## its row of the body table (perf plan C6, core/actors/README.md, "The body table"), so such a write
## is lost at the next tick and the shot stages nothing. A script puts a body, or any node that may be
## one, with `Actor.set_place_of(node, at)`. (Regression: after C6 the scripts still wrote the nodes,
## so the wizards never left their starts; 18 scripts failed their checks in the daily build and the
## others drew their wizards in the wrong places.)
const FOLDER: String = "res://tests/screenshots"


func test_no_shot_script_writes_a_nodes_global_position() -> void:
	var write := RegEx.create_from_string("\\.global_position\\s*[-+*/]?=[^=]")
	var read: int = 0
	for file_name: String in DirAccess.get_files_at(FOLDER):
		if not file_name.ends_with(".gd"):
			continue
		read += 1
		var lines: PackedStringArray = FileAccess.get_file_as_string(FOLDER.path_join(file_name)).split("\n")
		for at in lines.size():
			var line: String = lines[at]
			if line.strip_edges().begins_with("#"):
				continue
			check(write.search(line) == null, "%s:%d writes a node's global_position; put it with Actor.set_place_of(node, at)" % [file_name, at + 1])
	check(read > 20, "the shot scripts are found (%d)" % read)
