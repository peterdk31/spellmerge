class_name BodyMomentsList
extends RefCounted
## The `BodyMoments` of the boss folders (`moments.tres`), by folder (a boss's partner in a folder of its
## own there too): found, never named.

const ROOT: String = "res://content/bosses"


static func found() -> Dictionary[StringName, BodyMoments]:
	var all: Dictionary[StringName, BodyMoments] = {}
	_find_in(ROOT, all)
	return all


static func _find_in(at: String, all: Dictionary[StringName, BodyMoments]) -> void:
	for folder: String in DirAccess.get_directories_at(at):
		var inside: String = "%s/%s" % [at, folder]
		var path: String = "%s/moments.tres" % inside
		if ResourceLoader.exists(path):
			var list := load(path) as BodyMoments
			if list != null:
				all[StringName(folder)] = list
		_find_in(inside, all)
