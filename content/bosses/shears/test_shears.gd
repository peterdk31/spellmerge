extends "res://tests/support/suite.gd"
## The Shears's body and data (docs/milestones/castle-gardens.md, "The Shears"), apart from its fight
## (`test_shears_fight.gd`): its data is sound, its two halves are cut from one body, the right half is drawn on one of
## them alone, and only it cuts hedges.
##
## This test is the Shears' own: deleting its folder deletes it (decision 28).
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const SHEARS: EnemyBase = preload("res://content/bosses/shears/shears.tres")
const HALF: EnemyBase = preload("res://content/bosses/shears/right_half/shears_right.tres")
const TWO: int = 0
const LAST: int = 1


func _parts(data: EnemyBase) -> Dictionary[String, BodyPart]:
	var parts: Array[BodyPart] = []
	BodyPart.parts_of((own(data.scene.instantiate()) as Node).get_node(^"Sprite"), parts)
	var named: Dictionary[String, BodyPart] = {}
	for part in parts:
		named[String(part.name)] = part
	return named


func test_its_data_is_sound() -> void:
	check_equal(SHEARS.problems(), PackedStringArray(), "the Shears")
	check_equal(HALF.problems(), PackedStringArray(), "its right half")
	check_equal(HALF.max_health, SHEARS.max_health, "one body's health")
	check_equal(HALF.move_speed, SHEARS.move_speed, "and one body's step")


func test_its_right_half_is_cut_from_it() -> void:
	var whole: Dictionary[String, BodyPart] = _parts(SHEARS)
	for part: BodyPart in _parts(HALF).values():
		if part.name == &"Stand":
			continue
		check(whole.has(part.name), "'%s' is a part of the whole" % part.name)
		check_equal(part.texture, whole[part.name].texture, "'%s' looks the same" % part.name)
		check(part.taken_up, "'%s' leaves no piece: it is brought back" % part.name)
	check(whole["HalfRight"].comes_off and whole["Pin"] is PinPart, "the half comes off, and the pin out")
	check(SHEARS.phases[LAST].look.brought == &"HalfRight", "and are brought back")


func test_every_blade_of_it_cuts_and_nothing_it_throws_does() -> void:
	for data: EnemyBase in [SHEARS, HALF]:
		var sets: Array = [data.staffs]
		for phase in data.phases:
			sets.append(phase.staffs)
		for staffs: Array in sets:
			for entry: StaffCards in staffs:
				var blade: bool = [&"katana", &"scythe"].has(entry.cards[-1])
				check_equal(entry.staff.cuts, blade, "%s: %s" % [data.id, entry.staff.display_name])


func test_every_cast_and_change_has_a_gesture() -> void:
	for data: EnemyBase in [SHEARS, HALF]:
		var cues: Array[StringName] = []
		for one: BodyGesture in ((own(data.scene.instantiate()) as Node).get_node(^"CreatureLook") as CreatureLook).gestures:
			cues.append(one.cue)
		var staffs: Array[StaffCards] = data.staffs.duplicate()
		for phase in data.phases:
			staffs.append_array(phase.staffs)
			check(cues.has(phase.look.change), "%s: its change %s" % [data.id, phase.look.change])
		for entry in staffs:
			check(cues.has(entry.staff.wind_cue), "%s: %s" % [data.id, entry.staff.wind_cue])


func test_the_half_is_not_drawn_while_it_stands_beside_it() -> void:
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(400.0, 0.0))
	var whole: Actor = fx.enemy(SHEARS.scene, _calm())
	var half: Actor = fx.enemy(HALF.scene, _calm())
	var parts: Array[BodyPart] = (whole.get_node(^"CreatureLook") as CreatureLook).parts()
	fx.run(whole, 3)
	check(_shown(parts), "whole at first")
	half.become_half(whole)
	fx.run(whole, 3)
	check(not _shown(parts), "without it while it stands")
	whole.partners.clear()
	fx.run(whole, 3)
	check(_shown(parts), "and whole again")
	fx.free_all()


func _calm() -> EnemyBase:
	var data: EnemyBase = Fixture.staffed([["bolt"]])
	data.max_health = 1000.0
	return data


## Whether what comes off is drawn.
func _shown(parts: Array[BodyPart]) -> bool:
	var shown: bool = true
	for part in parts:
		if part.comes_off:
			shown = shown and part.visible
	return shown
