extends "res://tests/support/suite.gd"
## Every tombstone (graveyard GY5, content/props/tombstone_*): cover that breaks. Each stands 22 by 34
## over ground 24 by 10 with 100 health, whatever its shape; it stops shots and feet, cracks below two
## thirds of its health, splits below a third, and falls into rubble that nothing bumps into or hits.
## Each stage plays on from the last frame of the one before. Found by folder, so a new shape is
## checked too.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const PropNames := preload("res://tests/content/props/prop_names.gd")
const STAGES: Array[StringName] = [&"intact", &"cracked", &"split", &"rubble"]

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


func _stones() -> Array[PropBase]:
	var found: Array[PropBase] = []
	for item: Variant in _world.registry.call("get_all", "props"):
		if item is PropBase and String((item as PropBase).id).begins_with("tombstone_"):
			found.append(item as PropBase)
	return found


func test_each_is_sound_and_the_same_cover() -> void:
	var stones: Array[PropBase] = _stones()
	check(not stones.is_empty(), "tombstones are found")
	for data in stones:
		check_equal(data.problems(PropNames.known(_world.registry)), PackedStringArray(), "%s: its data" % data.id)
		check_equal(data.max_health, 100.0, "%s: its health" % data.id)
		check_equal([data.size, data.footprint_size], [Vector2(22.0, 34.0), Vector2(24.0, 10.0)], "%s: its body and its ground" % data.id)
		check(data.staffs.is_empty() and not data.invincible, "%s: it casts nothing, and breaks" % data.id)


func test_the_fight_breaks_each_stage_by_stage() -> void:
	for data in _stones():
		var stone: Actor = _world.add(PropBody.make(data), Vector2(200.0, 200.0))
		var seen: Array[StringName] = []
		for damage: float in [30.0, 10.0, 30.0]:
			_world.combat.hit(ActorsScript.NONE, stone, damage)
			seen.append(stone.state_triggers.state_id())
			check(stone.footprint.solid and stone.hurtbox.is_on(), "%s: %s, still cover" % [data.id, seen.back()])
		check_equal(seen, [&"intact", &"cracked", &"split"] as Array[StringName], "%s: at 70, 60 and 30 health" % data.id)
		_world.combat.hit(ActorsScript.NONE, stone, 30.0)
		check_equal(stone.state_triggers.state_id(), &"rubble", "%s: its health gone" % data.id)
		check(not stone.footprint.solid and not stone.hurtbox.registered, "%s: rubble blocks nothing" % data.id)
		check(not stone.is_dying(), "%s: its rubble stays" % data.id)
		stone.free()


func test_a_shot_stops_on_it() -> void:
	for data in _stones():
		var stone: Actor = _world.add(PropBody.make(data), Vector2(200.0, 200.0))
		_world.shoot(stone, &"fire")
		check(stone.health.health < stone.health.max_health, "%s: a shot lands on it" % data.id)
		stone.free()


func test_each_stage_is_played_once_and_held() -> void:
	for data in _stones():
		for i in range(1, STAGES.size()):
			var layer: PropLayer = data.look_of(STAGES[i]).layers[0]
			check(layer.frames >= 3 and layer.is_animated(), "%s, %s: its crumble plays %d frames" % [data.id, STAGES[i], layer.frames])
			check_equal(layer.loop_from, layer.frames - 1, "%s, %s: played once, its last frame held" % [data.id, STAGES[i]])
			check_equal(layer.frame_size(), data.look_of(&"intact").layers[0].frame_size(), "%s, %s: its frames the size of the whole stone" % [data.id, STAGES[i]])
			check(data.look_of(STAGES[i]).cue != &"", "%s, %s: it is heard" % [data.id, STAGES[i]])
