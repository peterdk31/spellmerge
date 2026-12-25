extends "res://tests/support/suite.gd"
## Every body that lists its moments (`BodyMoments`): the list is sound and each moment plays through, and the
## room that shows them (body_moments_room.tscn) opens.


func test_every_list_is_sound() -> void:
	for body: StringName in BodyMomentsList.found():
		var list: BodyMoments = BodyMomentsList.found()[body]
		var scene: Node = own(list.body.instantiate())
		var cues: Array[StringName] = []
		for one: BodyGesture in (scene.get_node(^"CreatureLook") as CreatureLook).gestures:
			cues.append(one.cue)
		check_equal(list.problems(cues), PackedStringArray(), "%s: its list" % body)
		if list.entrance != null:
			check_equal(list.entrance.problems(String(body)), PackedStringArray(), "%s: its entrance" % body)


func test_a_bad_list_is_told() -> void:
	var list := BodyMoments.new()
	var one := BodyMoment.new()
	one.id = &"a"
	one.cue = &"none"
	one.phase = 2
	one.enters = true
	one.wind_up = 9.0
	list.moments = [one, one]
	check_equal(list.problems([]).size(), 10, "no body, and twice four faults and the id twice (%s)" % list.problems([]))


func test_each_moment_plays_through_with_no_jump() -> void:
	var all: Dictionary[StringName, BodyMoments] = BodyMomentsList.found()
	check(not all.is_empty(), "a body lists its moments")
	for body: StringName in all:
		var player := own(MomentsPlayer.of(all[body])) as MomentsPlayer
		root.add_child(player)
		for moment: BodyMoment in all[body].moments:
			player.play(moment.id)
			var last: float = player.pose.tipped
			var jump: float = 0.0
			var steps: int = 0
			while player.step(1.0 / 60.0) and steps < 1000:
				jump = maxf(jump, absf(player.pose.tipped - last))
				last = player.pose.tipped
				steps += 1
			check(absf(steps / 60.0 - moment.seconds) < 0.1, "%s, %s: over in its time" % [body, moment.id])
			check(jump < 25.0, "%s, %s: it turns, never jumps (%.1f degrees a frame)" % [body, moment.id, jump])


func test_the_room_opens() -> void:
	var room: Node = own((load("res://tests/body_moments/body_moments_room.tscn") as PackedScene).instantiate())
	root.add_child(room)
	check((room.get_node(^"Over/Name") as Label).text.contains("idle"), "at the first moment")
