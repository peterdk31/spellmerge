extends "res://tests/support/suite.gd"
## No screenshot, benchmark or clip script moves a thing by writing its node's `global_position`: a live body's place is
## its row of the body table (perf plan C6, core/actors/README.md, "The body table"), so such a write
## is lost at the next tick and the shot stages nothing. A script puts a body, or any node that may be
## one, with `Actor.set_place_of(node, at)`. (Regression: after C6 the scripts still wrote the nodes,
## so the wizards never left their starts; 18 scripts failed their checks in the daily build and the
## others drew their wizards in the wrong places.)
const FOLDERS: PackedStringArray = ["res://tests/screenshots", "res://tests/benchmark", "res://tests/clips"]


func test_no_shot_script_writes_a_nodes_global_position() -> void:
	var write := RegEx.create_from_string("\\.global_position\\s*[-+*/]?=[^=]")
	var read: int = 0
	for folder: String in FOLDERS:
		for file_name: String in DirAccess.get_files_at(folder):
			if not file_name.ends_with(".gd"):
				continue
			read += 1
			var lines: PackedStringArray = FileAccess.get_file_as_string(folder.path_join(file_name)).split("\n")
			for at in lines.size():
				var line: String = lines[at]
				if line.strip_edges().begins_with("#"):
					continue
				check(write.search(line) == null, "%s/%s:%d writes a node's global_position; put it with Actor.set_place_of(node, at)" % [folder, file_name, at + 1])
	check(read > 20, "the shot scripts are found (%d)" % read)
