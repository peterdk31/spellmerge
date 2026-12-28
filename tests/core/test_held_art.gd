extends "res://tests/support/suite.gd"
## The art a run holds from its start (2026-12-27): every picture a script preloads or the run's content names, whatever
## place it is for, held to MOST. A picture only one place shows, or one moment, is loaded as that comes near
## (core/base/near_picture.gd, gameplay/feel/ending/ending_art.gd), not preloaded.
# In a process of its own (tests/README.md): another suite's pictures would be counted.
# unit-test-heavy

## Megabytes of video memory, 4 bytes a pixel: 167 as this was set (313 with the rooms' floors, 417 with
## their other large pictures, 482 with the
## ending's).
const MOST: float = 200.0
const TOLD: int = 12


func test_a_run_holds_no_more_art_from_its_start() -> void:
	var registry: Node = root.get_node("Registry")
	registry.call("run_content")
	for id: StringName in registry.call("get_ids", &"runs"):
		registry.call("run_shapes", registry.call("get_resource", &"runs", id))
	var held: Dictionary[String, float] = _held()
	var sum: float = 0.0
	for path: String in held:
		sum += held[path]
	print("HELD ART: %d pictures, %.0f MB (at most %.0f)" % [held.size(), sum, MOST])
	check(held.size() > 500, "the run's art was found")
	var paths: Array = held.keys()
	paths.sort_custom(func(a: String, b: String) -> bool: return held[a] > held[b])
	var biggest := PackedStringArray()
	for path: String in paths.slice(0, TOLD):
		biggest.append("%s %.1f" % [path, held[path]])
	check(sum <= MOST, "%.0f MB held from the start, at most %.0f. The biggest: %s" % [sum, MOST, ", ".join(biggest)])


## Every picture of the project that is loaded now, and its megabytes (one kept as an Image is not on the graphics card).
func _held() -> Dictionary[String, float]:
	var found: Dictionary[String, float] = {}
	for top: String in ["res://art", "res://content", "res://gameplay", "res://hud", "res://core"]:
		var folders: Array[String] = [top]
		while not folders.is_empty():
			var folder: String = folders.pop_back()
			for sub: String in DirAccess.get_directories_at(folder):
				folders.append(folder.path_join(sub))
			for file: String in DirAccess.get_files_at(folder):
				var path: String = folder.path_join(file)
				if not file.ends_with(".png") or not ResourceLoader.has_cached(path):
					continue
				var picture := load(path) as Texture2D
				if picture != null:
					found[path] = float(picture.get_width() * picture.get_height() * 4) / 1.0e6
	return found
