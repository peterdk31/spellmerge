extends RefCounted
## A fresh game in the same process, for tests: every autoload of project.godot is freed and made
## again, in the project's order, as the game starts them: what a game is before its first run. A
## run starts from a fresh game's state anyway (`Tick.begin_run`, online-ready N3b); the replay
## test (tests/core/test_replay_game.gd) starts runs from a fresh game and in the same game after
## others, and compares them. Static members (caches) stay. The current scene is left alone: stop
## the run first. With the views detached for the run (tests/support/detached_views.gd) the fresh
## game's are detached too.
##
##     FreshGame.restart(root)

const DetachedViews := preload("res://tests/support/detached_views.gd")


## Free every autoload under `root` and make each again from project.godot, in order.
static func restart(root: Window) -> void:
	# The engine's own order (the last node first): the Tick's thread, if any, ends before any area
	# after the Tick leaves while its steps run (core/sim/tick.gd, `end_thread`).
	var tick: Node = root.get_node_or_null(^"Tick")
	if tick != null and tick.has_method(&"end_thread"):
		tick.call(&"end_thread")
	var names: Array[String] = []
	var paths: Array[String] = []
	for info: Dictionary in ProjectSettings.get_property_list():
		var key: String = info["name"]
		if not key.begins_with("autoload/"):
			continue
		names.append(key.trim_prefix("autoload/"))
		paths.append(String(ProjectSettings.get_setting(key)).trim_prefix("*"))
	for at in range(names.size() - 1, -1, -1):
		var old: Node = root.get_node_or_null(names[at])
		if old != null:
			root.remove_child(old)
			old.free()
	for at in names.size():
		var made: Node = null
		var resource: Resource = load(paths[at])
		if resource is PackedScene:
			made = (resource as PackedScene).instantiate()
		elif resource is Script:
			made = (resource as Script).new() as Node
		if made == null:
			push_error("FreshGame: the autoload %s (%s) could not be made." % [names[at], paths[at]])
			continue
		made.name = names[at]
		root.add_child(made)
	DetachedViews.apply(root)
