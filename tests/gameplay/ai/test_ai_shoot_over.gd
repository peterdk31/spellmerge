extends "res://tests/support/suite.gd"
## What stops feet and what stops shots are one question for every prop, by its state (`PropState.blocks`,
## `hittable`; the owner's gardens, docs/milestones/castle-gardens.md, CG4): a foe shoots across a pond, a
## low wall, a fence and a cut hedge, as a player does, and takes none of them for cover; a tall hedge is
## both. The real props in the AI fixture's world.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const POND: PropBase = preload("res://content/props/garden_pond/garden_pond.tres")
const LOW_WALL: PropBase = preload("res://content/props/garden_wall/garden_wall.tres")
const HEDGE: PropBase = preload("res://content/props/hedge/hedge.tres")
const FENCE: PropBase = preload("res://content/props/iron_fence/iron_fence.tres")
const ROOM := Rect2(0.0, 0.0, 640.0, 400.0)
const AT := Vector2(300.0, 200.0)

var fx: Fixture
var prop: Actor = null


func before_each() -> void:
	fx = Fixture.new(root)
	fx.projectiles.set_bounds(ROOM)


func after_each() -> void:
	if is_instance_valid(prop):
		prop.free()
	prop = null
	fx.free_all()


## `data` stood at AT, in its state `state` (its first for none).
func _stand(data: PropBase, state: StringName = &"") -> void:
	if is_instance_valid(prop):
		prop.free()
	prop = PropBody.make(data)
	PropBody.start_in(prop, state)
	prop.position = AT
	fx.wire(prop)
	root.add_child(prop)
	prop.ticking = false
	fx.projectiles.step(Fixture.STEP)


## Two places level with the prop's ground, one either side of it.
func _sides() -> PackedVector2Array:
	var ground: Rect2 = prop.footprint.rect_at(prop.place())
	var y: float = ground.get_center().y
	return PackedVector2Array([Vector2(ground.position.x - 40.0, y), Vector2(ground.end.x + 40.0, y)])


func test_what_shots_pass_over_is_no_cover_and_still_in_the_way() -> void:
	for low: Array in [[POND, &""], [LOW_WALL, &""], [FENCE, &""], [HEDGE, &"cut"]]:
		_stand(low[0] as PropBase, low[1])
		var at: PackedVector2Array = _sides()
		var said: String = String((low[0] as PropBase).id)
		check(not AISight.walk_clear(fx.projectiles, at[0], at[1]), "%s stops feet" % said)
		check(AISight.ground_clear(fx.projectiles, at[0], at[1]) and AISight.fire_clear(fx.projectiles, at[0], at[1]), "%s is in no line of fire" % said)
		check(AISight.shot_clear(fx.projectiles, at[0], at[1]), "%s is no cover" % said)


func test_a_tall_hedge_is_cover_until_it_is_cut() -> void:
	_stand(HEDGE)
	var at: PackedVector2Array = _sides()
	check(not AISight.shot_clear(fx.projectiles, at[0], at[1]), "tall, it is cover")
	check(not AISight.fire_clear(fx.projectiles, at[0], at[1]), "and in the line of fire")
	for child in prop.get_children():
		if child is PropStateTriggers:
			(child as PropStateTriggers).enter(&"cut")
	fx.projectiles.step(Fixture.STEP)
	check(AISight.shot_clear(fx.projectiles, at[0], at[1]) and AISight.fire_clear(fx.projectiles, at[0], at[1]), "cut in play, shots pass over it")
	check(not AISight.walk_clear(fx.projectiles, at[0], at[1]), "and feet still go round")


## Every prop there is, in each of its states: what shots stop at and what feet stop at, asked of the grid,
## are what the state says.
func test_every_props_ground_is_as_its_state_says() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var low: int = 0
	var tall: int = 0
	for item: Resource in registry.get_all(&"props"):
		var data := item as PropBase
		if data == null or data.states == null or data.scene == null:
			continue
		for state: PropState in data.states.list:
			if not state.blocks or state.gone:
				continue
			_stand(data, state.state_id)
			var ground: Rect2 = prop.footprint.rect_at(prop.place())
			var from := Vector2(ground.position.x - 8.0, ground.get_center().y)
			var to := Vector2(ground.end.x + 8.0, ground.get_center().y)
			if AISight.feet_clear(fx.projectiles, from, to):
				continue  # Smaller than a cell of the grid: no ground at all.
			check_equal(AISight.ground_clear(fx.projectiles, from, to), not state.hittable, "%s, %s: shots pass over it when no hit lands on it" % [data.id, state.state_id])
			low += 0 if state.hittable else 1
			tall += 1 if state.hittable else 0
	check(low >= 5 and tall >= 5, "both kinds are found (%d low, %d tall)" % [low, tall])


## `body` stepped until the wizard is hurt or `most` steps are over: how many it took (-1 for never). It
## walks as in play, round what stops its feet.
func _steps_to_hit(body: Actor, most: int) -> int:
	var full: float = fx.players[0].health.health
	for i in most:
		var before: Vector2 = body.place()
		fx.run(body, 1)
		if body.place() != before:
			var walked: Vector3 = fx.projectiles.grid().walk_body(before, body.place() - before, Vector2.ZERO, body.wall_radius(), false, body.wall_radius())
			body.set_local_place(Vector2(walked.x, walked.y))
		if fx.players[0].health.health < full:
			return i
	return -1


func test_a_foe_shoots_across_a_pond_from_where_it_stands() -> void:
	_stand(POND)
	var at: PackedVector2Array = _sides()
	fx.players[0].set_local_place(at[1])
	var imp: Actor = fx.imp(at[0])
	var brain: AIBrain = Fixture.ai(imp).brain
	fx.run(imp, 2)
	check(brain.line_clear, "the wizard past the pond is in its line of fire")
	check(not brain.ground_clear, "though the water is in its way")
	check(_steps_to_hit(imp, 240) >= 0, "it hit the wizard")
	check(imp.place().x < AT.x, "from its own side of the water: %s" % imp.place())


## A cast that what stops feet stops too (`Carrier.keeps_low`) goes round: the foe looks for a clear place
## rather than stand at the water for good.
func test_a_foe_whose_cast_keeps_low_goes_round() -> void:
	for card: StringName in [&"wisps", &"saw"]:
		_stand(POND)
		var at: PackedVector2Array = _sides()
		fx.players[0].set_local_place(at[1])
		var foe: Actor = fx.staffed_enemy([[card]], at[0])
		var brain: AIBrain = Fixture.ai(foe).brain
		fx.run(foe, 2)
		check(not brain.line_clear, "%s: the water is in its line of fire" % card)
		var hit: bool = _steps_to_hit(foe, 480) >= 0
		check(brain.line_clear, "%s: it finds a place with a clear line" % card)
		# A saw's disc is wide and may still roll along the water's rim.
		check(hit or card == &"saw", "%s: it hits the wizard from there" % card)
		after_each()
		before_each()
