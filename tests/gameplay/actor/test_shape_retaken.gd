extends "res://tests/support/suite.gd"
## A body's shape changed after it is in play asks its view row to take it again (perf plan T4-11i,
## docs/milestones/perf-t4-11.md; gameplay/actor/README.md, "A body's view row"). A detached row
## copies the body's shape (its hurt shape's reach and top, its footprint's box) only when the body's
## size is not the one it took it at (`Actor.set_size`, the one change of a shape in play today), and
## anew after `seen.retake_shape()`: a hurt shape or a footprint changed any other way on a body in
## play would not be seen by a detached row.
##
## Held two ways. (1) A scan of the game's scripts: every write of a hurt shape's or a footprint's
## measures (`radius`, `size`, `offset`, `fit_base`) is in a function that sets a body up before it
## is added (SET_UP), scales it by its size (`Actor.set_size`, which the row follows), or calls
## `retake_shape()`. (2) The row itself: a body in play, its view detached, changed by `set_size` and
## by hand with `retake_shape()`, shows the new shape at the next hand-over.

const ViewReads := preload("res://tests/support/view_reads.gd")
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")

## The functions that write a shape before the body is added, by script: no row reads it yet.
const SET_UP: Dictionary[String, Array] = {
	"res://gameplay/actor/prop_body.gd": ["fill", "_fill_ground"],
	"res://gameplay/ai/entities.gd": ["_make_decoy"],
	"res://gameplay/actor/actor.gd": ["_find_components", "set_size"],
}
## The components whose measures are the shape: their own scripts write them (`fit_base`).
const OWN: Array[String] = ["res://gameplay/actor/hurtbox.gd", "res://gameplay/actor/footprint.gd"]


func test_every_write_of_a_shape_is_at_set_up_or_retakes_it() -> void:
	var write := RegEx.create_from_string("\\b(?:hurtbox|hurt_box|hurt|footprint|ground|foot)\\.(?:radius|size|offset)\\s*(?:[-+*/]?=)(?!=)|\\.fit_base\\(")
	var func_of := RegEx.create_from_string("^(?:static )?func ([A-Za-z_0-9]+)")
	var problems := PackedStringArray()
	var found: int = 0
	for folder: String in ["res://core", "res://gameplay", "res://content"]:
		for path in ViewReads.scripts(folder):
			if OWN.has(path):
				continue
			var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
			var inside: String = ""
			var start: int = 0
			for at in lines.size():
				var hit: RegExMatch = func_of.search(lines[at])
				if hit != null:
					inside = hit.get_string(1)
					start = at
				var code: String = lines[at].get_slice("#", 0)
				if write.search(code) == null:
					continue
				found += 1
				if (SET_UP.get(path, []) as Array).has(inside) or _retakes(lines, start):
					continue
				problems.append("%s:%d (%s) changes a body's shape: call `seen.retake_shape()` there if the body may be in play, or name the set-up function in SET_UP" % [path, at + 1, inside])
	check_equal(problems, PackedStringArray(), "every write of a hurt shape or a footprint is at set-up or retakes the row's shape")
	check(found >= 6, "the scan finds the set-up writes (%d)" % found)


## True when the function from line `start` calls `retake_shape()` before the next function.
func _retakes(lines: PackedStringArray, start: int) -> bool:
	for at in range(start + 1, lines.size()):
		if lines[at].begins_with("func ") or lines[at].begins_with("static func "):
			return false
		if lines[at].contains("retake_shape()"):
			return true
	return false


func test_a_detached_row_takes_a_shape_changed_in_play() -> void:
	var world := Fixture.new(root)
	var body: Actor = world.actor(Vector2(100.0, 100.0), [&"health", &"hurtbox"] as Array[StringName])
	world.table.detach_view()
	Actor.write_views(world.table, PackedInt32Array([body.id]), 1)
	var before: float = body.seen.hurt_radius()
	check(before > 0.0, "the row holds the hurt shape's reach (%.1f)" % before)
	body.set_size(2.0)
	Actor.write_views(world.table, PackedInt32Array([body.id]), 1)
	check(is_equal_approx(body.seen.hurt_radius(), body.hurtbox.outer_radius()) and body.seen.hurt_radius() > before, "scaled by its size: taken again (%.1f)" % body.seen.hurt_radius())
	body.hurtbox.radius += 5.0
	Actor.write_views(world.table, PackedInt32Array([body.id]), 1)
	check(not is_equal_approx(body.seen.hurt_radius(), body.hurtbox.outer_radius()), "changed by hand with no retake: the row keeps the shape it took (why the rule)")
	body.seen.retake_shape()
	Actor.write_views(world.table, PackedInt32Array([body.id]), 1)
	check(is_equal_approx(body.seen.hurt_radius(), body.hurtbox.outer_radius()), "asked to retake it: the new shape (%.1f)" % body.seen.hurt_radius())
	world.free_all()
