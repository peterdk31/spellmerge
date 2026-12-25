extends "res://tests/support/suite.gd"
## What a fight room is filled with (`RoomFill`): its budget spent, and never more of one kind than its
## `most_in_room`.


func _enemy(id: StringName, cost: int, most: int = 0) -> EnemyBase:
	var data := EnemyBase.new()
	data.id = id
	data.cost = cost
	data.most_in_room = most
	return data


func test_a_kind_comes_no_more_often_than_its_most() -> void:
	var pool: Array[EnemyBase] = [_enemy(&"many", 2), _enemy(&"one", 3, 1), _enemy(&"two", 1, 2)]
	var seen: Dictionary[StringName, int] = {}
	for key in 60:
		var picked: Array[StringName] = RoomFill.spend(pool, 16, MapDice.new(Sim.seeded(key), &"test", 0, 1), 0)
		check(picked.count(&"one") <= 1 and picked.count(&"two") <= 2, "%s" % [picked])
		var cost: int = picked.count(&"many") * 2 + picked.count(&"one") * 3 + picked.count(&"two")
		check(cost >= 15 and cost <= 16, "the budget is still spent (%d)" % cost)
		for id in picked:
			seen[id] = seen.get(id, 0) + 1
	check_equal(seen.size(), 3, "and each kind comes")


func test_a_pool_of_capped_kinds_alone_ends() -> void:
	var pool: Array[EnemyBase] = [_enemy(&"one", 1, 1)]
	check_equal(RoomFill.spend(pool, 16, MapDice.new(Sim.seeded(1), &"test", 0, 1), 0), [&"one"] as Array[StringName], "one, and no more")
