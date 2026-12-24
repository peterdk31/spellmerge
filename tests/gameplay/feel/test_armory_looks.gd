extends "res://tests/support/suite.gd"
## The Armory's looks (docs/milestones/run-loop.md, RL8; gameplay/feel/armory_looks.gd): the stands as
## told, each its build's staffs rising by stages (at least 3 frames a stage), gone when the hub is; a
## seat's pip moves to the build it picked, the old one shrinking away before the new grows in.

const ActorSeats := preload("res://tests/support/actor_seats.gd")
const EventsScript := preload("res://core/events/events.gd")
const LooksScript := preload("res://gameplay/feel/armory_looks.gd")

var _bus: EventsScript
var _looks: LooksScript


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_looks = LooksScript.new()
	_looks.registry = root.get_node("Registry")
	root.add_child(_looks)
	own(_looks)
	_looks.bind(_bus)


func _show() -> void:
	_bus.armory_shown.emit(PackedVector2Array([Vector2(100, 100), Vector2(180, 100)]), [&"brawler", &"marksman"] as Array[StringName])


func test_the_stands_come_in_by_stages_and_go_with_the_hub() -> void:
	_show()
	check_equal(_looks.stands(), 2, "both stands drawn")
	# Frames each share is drawn at: every stage of STAGES, each held at least 3 frames.
	var held: Dictionary = {}
	for frame in 15:
		var share: float = snappedf(LooksScript._share(_looks._come), 0.01)
		held[share] = int(held.get(share, 0)) + 1
		_looks._process(1.0 / 60.0)
	check_equal(held.keys(), [0.0, 0.34, 0.67, 1.0], "the staffs rise by stages, never in one jump")
	for share: float in [0.34, 0.67]:
		check(int(held.get(share, 0)) >= 3, "the stage %.2f held at least 3 frames" % share)
	_bus.armory_shown.emit(PackedVector2Array(), [] as Array[StringName])
	check_equal(_looks.stands(), 0, "out of the hub: none")


func test_a_pip_moves_with_the_pick() -> void:
	_show()
	_bus.starter_picked.emit(0, &"brawler")
	for frame in 12:
		_looks._process(1.0 / 60.0)
	check_equal(_looks.pip_of(0), &"brawler", "the pip on the build picked")
	_bus.starter_picked.emit(0, &"marksman")
	_looks._process(1.0 / 60.0)
	check_equal(_looks.pip_of(0), &"brawler", "the old pip shrinks away first")
	for frame in 12:
		_looks._process(1.0 / 60.0)
	check_equal(_looks.pip_of(0), &"marksman", "then the new one grows in")


## Each build's emblem (a scene of how it plays) is a strip of whole frames; still while nobody is near,
## and a loop begun runs to its end and stops there.
func test_the_emblems_stand_still_until_one_comes_near() -> void:
	for id: StringName in [&"brawler", &"marksman", &"stormcaller", &"warden"]:
		var build := root.get_node("Registry").call("get_resource", &"starter_builds", id) as StarterBuild
		check(build.emblem != null, "%s has its emblem" % id)
		check_equal(build.emblem.get_width() % StarterBuild.EMBLEM_FRAMES, 0, "%s: whole frames" % id)
	_show()
	for frame in 60:
		_looks._process(1.0 / 60.0)
	check_equal(_looks.emblem_frame(0), 0, "nobody near: at rest")
	_looks._emblem_on[0] = 1.0
	var seen: Array[int] = [1]
	for frame in 90:
		_looks._process(1.0 / 60.0)
		if _looks.emblem_frame(0) != seen[-1]:
			seen.append(_looks.emblem_frame(0))
	check_equal(seen, [1, 2, 3, 4, 5, 6, 7, 0] as Array[int], "a loop begun plays to its end, frame by frame, and rests")
	check_equal(_looks.emblem_frame(1), 0, "the other stands still")
	var table: ActorSeats.ActorsScript = own(ActorSeats.table(1)) as ActorSeats.ActorsScript
	var body := Node2D.new()
	root.add_child(own(body))
	body.global_position = _looks._places[1] + Vector2(10.0, 0.0)
	table.set_node(table.actor_of_seat(0), body)
	_looks.actor_table = table
	for frame in 20:
		_looks._process(1.0 / 60.0)
	check(_looks.emblem_frame(1) > 0, "one near the other: it plays")
	check_equal(_looks.emblem_frame(0), 0, "and the first rests")
