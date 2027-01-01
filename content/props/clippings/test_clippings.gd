extends "res://tests/support/suite.gd"
## The heap of hedge clippings (docs/milestones/castle-gardens.md, "The Shears"): swept away at first, it lies there once
## it is asked for, smokes before it burns, flares up at the wizard who steps in it while it
## does, and burns out.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const PropNames := preload("res://tests/content/props/prop_names.gd")
const HEAP: PropBase = preload("res://content/props/clippings/clippings.tres")
const AT: Vector2 = Vector2(200.0, 200.0)
const LEAST_WARNING: float = 1.2

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


func test_it_is_sound() -> void:
	check_equal(HEAP.problems(PropNames.known(_world.registry)), PackedStringArray(), "its data")
	check_equal(HEAP.look_problems(), PackedStringArray(), "its looks")
	check_equal(HEAP.states.list[0].state_id, &"swept", "nothing lies there at first")


func test_it_smokes_before_it_burns_and_burns_out() -> void:
	for state in HEAP.states.list:
		var next: StringName = {&"smokes": &"burns", &"burns": &"burnt"}.get(state.state_id, &"")
		var timed: Array[PropTrigger] = state.triggers.filter(func(one: PropTrigger) -> bool: return one.when == PropTrigger.When.TIMER)
		check_equal(timed.size(), 0 if next == &"" else 1, "'%s' ends by itself or not" % state.state_id)
		if next != &"":
			check_equal(timed[0].then, next, "'%s' goes on to it" % state.state_id)
			check(timed[0].seconds >= LEAST_WARNING, "with time to see it")
		check(not state.blocks, "'%s' is walked over" % state.state_id)


## It is low: no shot ends on it, the Shears' own rings no more than a wizard's, or it could stand by one and be mute.
func test_every_shot_flies_over_it() -> void:
	for state in HEAP.states.list:
		check(not state.hittable, "nothing hits it while it is '%s'" % state.state_id)


## A real fire shot over it: it lights, and the shot flies on; a plain one, or fire far beside it, does nothing.
func test_a_fire_shot_lights_it_and_flies_on() -> void:
	for row: Array in [[[&"fire", &"bolt"], 0.0, true], [[&"bolt"], 0.0, false], [[&"fire", &"bolt"], 60.0, false]]:
		after_each()
		before_each()
		var heap: Actor = _world.add(PropBody.make(HEAP), AT)
		_world.bus.prop_state_requested.emit(heap.id, &"lying")
		var spells: SpellRuntime = _world.spells
		var cards: Array[StringName] = []
		cards.assign(row[0])
		var staff := StaffBase.new()
		staff.slots = 2
		spells.install_staff(0, 0, spells.compile_staff(cards, staff))
		check(spells.cast_staff(0, 0, AT + Vector2(-60.0, row[1] as float), Vector2.RIGHT, 1000.0) >= 0, "it casts")
		var farthest: float = 0.0
		for tick in 60:
			_world.projectiles.step(1.0 / 60.0)
			spells.step(1.0 / 60.0)
			for slot in _world.projectiles.shot_view.slot_high():
				if _world.projectiles.is_alive(slot):
					farthest = maxf(farthest, _world.projectiles.get_position_of(slot).x - AT.x)
		check(farthest > 40.0, "%s flies on (%.0f px past it)" % [row[0], farthest])
		check_equal(heap.state_triggers.state_id(), &"smokes" if row[2] else &"lying", "%s, %.0f px beside it" % [row[0], row[1]])


func test_a_burn_asked_of_it_lights_it() -> void:
	var heap: Actor = _world.add(PropBody.make(HEAP), AT)
	_world.bus.prop_state_requested.emit(heap.id, &"lying")
	heap.tick_step(1.0 / 60.0)
	check_equal(heap.state_triggers.state_id(), &"lying", "it lies there")
	_world.bus.status_requested.emit(-1, heap, &"burn", 1.0, 1.0)
	heap.tick_step(1.0 / 60.0)
	check_equal(heap.state_triggers.state_id(), &"smokes", "a burn asked of it lights it")


func test_only_a_burning_one_hurts_and_only_who_steps_in_it() -> void:
	for state in HEAP.states.list:
		for row in state.triggers:
			if row.cast > 0:
				check_equal(state.state_id, &"burns", "it casts while it burns alone")
				check(row.when == PropTrigger.When.TOUCHED and row.by_player, "as a wizard steps in it")


func test_asked_for_it_goes_through_it_all() -> void:
	var heap: Actor = _world.add(PropBody.make(HEAP), AT)
	_world.bus.prop_state_requested.emit(heap.id, &"smokes")
	var seen: Array[StringName] = []
	for tick in 60 * 7:
		heap.tick_step(1.0 / 60.0)
		if seen.is_empty() or seen[-1] != heap.state_triggers.state_id():
			seen.append(heap.state_triggers.state_id())
	check_equal(seen, [&"smokes", &"burns", &"burnt"] as Array[StringName], "it smokes, burns and is burnt")


## Its smoke is the warning: the heap lies there through all of it. It once went as it began to smoke, its picture kept
## for what a boss with embers of its own lights (`PropLayer.smoulders`).
func test_the_heap_is_seen_while_it_smokes() -> void:
	var heap: Actor = _world.add(PropBody.make(HEAP), AT)
	for state: StringName in [&"lying", &"smokes", &"burns", &"burnt"]:
		check(heap.state_triggers.enter(state), "'%s' entered" % state)
		for frame in 60:
			(heap.get_node("PropLook") as PropLook)._process(1.0 / 60.0)
		var sprite := heap.get_node("Sprite") as Sprite2D
		check(sprite.visible and sprite.self_modulate.a * sprite.modulate.a > 0.99, "it is there while it is '%s'" % state)
