extends "res://tests/support/suite.gd"
## The physics clock's settings in project.godot (performance, 2026-11-02). When a physics step
## costs more than a frame, the engine runs catch-up steps in the next frame, each as slow, so
## the frame gets slower still: at Godot's default of 8 a frame, the desktop stress scene sat at
## 8 steps and 343 ms a frame. With a few at most, a frame that slow plays in slow motion instead
## and comes back as soon as the load drops.
func test_few_catch_up_steps() -> void:
	var steps: int = ProjectSettings.get_setting("physics/common/max_physics_steps_per_frame", 8)
	check(steps >= 2 and steps <= 4, "at most a few physics steps a frame (real time down to 15-30 FPS): %d" % steps)
	check_equal(Engine.max_physics_steps_per_frame, steps, "the engine runs with it")


func test_sixty_steps_a_second() -> void:
	check_equal(Engine.physics_ticks_per_second, 60, "the game's numbers are tuned at 60 steps a second")


## The engine's physics servers are Godot's dummies (the CPU audit, 2026-12-14): bodies move on the
## room grid (`RoomGrid`, core/README.md) and hits are the projectile manager's, so nothing asks the
## physics servers anything. A room's walls are `StaticBody2D`s with `CollisionShape2D`s only as data
## (`RoomBase` reads their rectangles into the grid): a real server would still put each shape in its
## broadphase as a room is laid (about a thousand in a biome) and step its spaces every physics
## frame, for nothing.
func test_no_physics_engine() -> void:
	check_equal(String(ProjectSettings.get_setting("physics/2d/physics_engine", "")), "Dummy", "the 2D physics server is the dummy")
	check_equal(String(ProjectSettings.get_setting("physics/3d/physics_engine", "")), "Dummy", "the 3D physics server is the dummy")


## With the dummy servers a physics query answers nothing, silently: so no game script asks one (a
## call, a signal heard, a body made or extended; a comment may name them), no scene picks by
## physics, and no body moves by the engine. Add one only with a real server back.
func test_nothing_asks_the_physics_servers() -> void:
	var scripts := PackedStringArray()
	_find("res://", [".gd"], scripts)
	check(scripts.size() > 100, "the scripts are found: %d" % scripts.size())
	# Each split, so this file does not name what it looks for.
	var asks: PackedStringArray = [
		"direct" + "_space_state", "PhysicsServer" + "2D.", "PhysicsServer" + "3D.", "intersect" + "_ray(",
		"intersect" + "_point(", "intersect" + "_shape(", "move_and" + "_slide(", "move_and" + "_collide(",
		"get_overlapping" + "_", "body" + "_entered.", "area" + "_entered.", "physics_object" + "_picking =",
		"Area" + "2D.new(", "RayCast" + "2D.new(", "ShapeCast" + "2D.new(", "CharacterBody" + "2D.new(",
		"RigidBody" + "2D.new(", "extends Area" + "2D", "extends CharacterBody" + "2D", "extends RigidBody" + "2D",
		"body" + "_entered\"", "area" + "_entered\"", "Physics" + "RayQueryParameters", "Physics" + "PointQueryParameters",
		"Physics" + "ShapeQueryParameters",
	]
	for path in scripts:
		var text: String = FileAccess.get_file_as_string(path)
		for ask in asks:
			check(not text.contains(ask), "%s uses %s, which the dummy physics server never answers (project.godot, physics/2d/physics_engine)" % [path, ask])
	var scenes := PackedStringArray()
	_find("res://", [".tscn", ".tres"], scenes)
	var nodes: PackedStringArray = ["Area" + "2D", "RayCast" + "2D", "ShapeCast" + "2D", "CharacterBody" + "2D", "RigidBody" + "2D", "AnimatableBody" + "2D", "TileMap" + "Layer"]
	for path in scenes:
		var text: String = FileAccess.get_file_as_string(path)
		for node in nodes:
			check(not text.contains("type=\"%s\"" % node), "%s has a %s, which the dummy physics server never moves or reports" % [path, node])
		check(not text.contains("physics_object" + "_picking = true"), "%s picks by physics, which the dummy server never answers" % path)


## Every file under `path` ending in one of `endings`, but the build's and the engine's own folders.
func _find(path: String, endings: Array[String], found: PackedStringArray) -> void:
	if path in ["res://build", "res://.godot", "res://addons"]:
		return
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for file in dir.get_files():
		for ending in endings:
			if file.ends_with(ending):
				found.append(path.path_join(file))
	for sub in dir.get_directories():
		_find(path.path_join(sub), endings, found)
