extends "res://tests/support/suite.gd"
## The rings a boss crows out over its roof (`StormRings`): each prop its fences stand between hums once, one after
## the other, and they lift the storm's slates until they have died away.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const ROD: PropBase = preload("res://content/props/copper_rod/copper_rod.tres")
const STEP: float = 1.0 / 60.0

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root)


func after_each() -> void:
	fx.free_all()


func _stand(body: Actor, at: Vector2) -> Actor:
	body.position = at
	fx.wire(body)
	root.add_child(body)
	body.ticking = false
	fx.enemies.append(body)
	return body


func test_each_rod_hums_once_in_turn() -> void:
	_check_hums(false)


## The same from the bodies' own copies, as while the tick has a thread of its own.
func test_each_rod_hums_from_a_detached_row() -> void:
	_check_hums(true)


func _check_hums(detached: bool) -> void:
	var boss: Actor = Fixture.staffed([["bolt"]]).scene.instantiate() as Actor
	boss.data = Fixture.staffed([["bolt"]])
	var fences := RodFences.new()
	fences.name = "RodFences"
	fences.rod = ROD.id
	fences.stands = [&"standing"] as Array[StringName]
	boss.add_child(fences)
	_stand(boss, Vector2(200.0, 200.0))
	var rods: Array[int] = []
	for off: Vector2 in [Vector2(-100, -60), Vector2(100, -60), Vector2(-100, 60), Vector2(100, 60)] as Array[Vector2]:
		rods.append(_stand(RoomContents.make_body(ROD) as Actor, Vector2(200.0, 200.0) + off).id)
	# One lies: it is silent.
	var lying: Actor = _stand(RoomContents.make_body(ROD) as Actor, Vector2(200.0, 300.0))
	fx.run(boss, 1)
	check(lying.state_triggers.enter(&"fallen"), "it lies")
	if detached:
		fx.actors.detach_view()
		for body: Actor in fx.enemies:
			body.write_view()
		fx.actors.hand_view()
		fences.rod = &"another"
		fences.stands = [] as Array[StringName]
		check_equal(boss.seen.fence_rod(), ROD.id, "its row keeps its own")
	var rings := StormRings.new()
	var hummed: Array[int] = []
	var when: Array[int] = []
	var step: Array[int] = [0]
	rings.play_cue = func(id: StringName, actor: int, _at: Vector2, _way: Vector2, _size: float) -> void:
		check_equal(id, StormRings.HUMS_CUE, "it hums")
		hummed.append(actor)
		when.append(step[0])
	rings.step(fx.actors.view, STEP)
	check_equal(rings.strength(), 0.0, "none before it crows")
	var cue := StormRings.CueContextScript.new()
	cue.caster = boss.id
	rings.play_part({}, cue)
	for i in roundi(StormRings.REACH / StormRings.SPEED / STEP) + 5:
		step[0] = i
		rings.step(fx.actors.view, STEP)
		if i == 10:
			check(rings.strength() > 0.9, "they lift the slates")
	check_equal(rings.strength(), 0.0, "and die away")
	var sorted: Array[int] = hummed.duplicate()
	sorted.sort()
	rods.sort()
	check_equal(sorted, rods, "each rod once")
	for n in range(1, when.size()):
		check(when[n] - when[n - 1] >= 5, "one after the other: %s" % [when])
