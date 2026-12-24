class_name BodyMomentsList
extends RefCounted
## The `BodyMoments` of the boss folders (`moments.tres`), by folder: found, never named.

const ROOT: String = "res://content/bosses"


static func found() -> Dictionary[StringName, BodyMoments]:
	var all: Dictionary[StringName, BodyMoments] = {}
	for folder: String in DirAccess.get_directories_at(ROOT):
		var path: String = "%s/%s/moments.tres" % [ROOT, folder]
		if ResourceLoader.exists(path):
			var list := load(path) as BodyMoments
			if list != null:
				all[StringName(folder)] = list
	return all
