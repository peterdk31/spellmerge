extends "res://tests/support/suite.gd"
## The hub's awakening in the real hub (hub awakening HA4, docs/milestones/hub-awakening.md, "The
## awakening: three hits, three pulses"; "The layout of the small island"): three plain bolts at the
## Runekeeper on the landing send its three pulses, however fast they come (no cooldown, the owner's
## decision of 2026-12-04: three in one tick too, each pulse told in order); rings 1 and 2 leave the
## great rune circle asleep and the fire pit unlit, ring 3's void wakes the circle and ring 4's fire
## lights the campfire (each prop by its own rule); ring 3 reaches the island's farthest floor; and a
## landing after a run starts at level 0 again (the Runekeeper asleep, the circle asleep, the pit unlit).
## Uses the real autoloads; time moves through the simulation's whole tick (`Tick.run`: the bodies,
## their shots and the rooms' rules), and commands are applied as the frames service applies them at a
## tick's start (`Events.apply_command`).

const StaffKit := preload("res://tests/support/staff_kit.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const KEEPER: PropBase = preload("res://content/props/runekeeper/runekeeper.tres")

const DT: float = 1.0 / 60.0
## The ticks after a hit for its pulse to settle (0.7 s and 1.0 s) and a little more for the hit's
## stop: the plays that wait between the hits.
const AFTER_PULSE_1: int = 48
const AFTER_PULSE_2: int = 66
## The most ticks the third pulse's rings take to reach the circle and the campfire.
const RING_3_TICKS: int = 300

var flow: FlowScript
var input: Node
var events: EventBus
var frames: Node
var combat: Node
var tick: TickScript


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	frames = root.get_node("Frames")
	combat = root.get_node("Combat")
	tick = root.get_node("Tick") as TickScript
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	for index in 4:
		input.leave(index)
	await commands_applied()


func _room() -> RoomBase:
	return root.get_node("Registry").call("get_resource", &"rooms", FlowScript.HUB_ROOM_ID) as RoomBase


func _start() -> void:
	input.add_virtual_device(0)
	events.emit_signal("hub_requested", 0)


func _tick(count: int = 1) -> void:
	for i in count:
		tick.run(DT)


## The hub's prop of `id` standing now (null for none).
func _prop(id: StringName) -> Actor:
	for node: Node in flow.room_props():
		var prop := node as Actor
		if prop != null and prop.prop.id == id:
			return prop
	return null


func _state(body: Actor) -> StringName:
	return body.state_triggers.state_id() if body != null else &""


## A plain bolt lands on the Runekeeper: a hit of no element, as a bolt's (`Combat.hit` with no
## caster, the shot's kind), heard at once.
func _bolt(keeper: Actor) -> void:
	combat.call("hit", ActorsScript.NONE, keeper, 1.0)


func test_three_bolts_wake_the_circle_and_light_the_campfire() -> void:
	_start()
	check_equal(flow.mode, FlowScript.MODE_HUB, "the hub")
	var keeper: Actor = _prop(&"runekeeper")
	var circle: Actor = _prop(&"rune_circle")
	var pit: Actor = _prop(&"fire_pit")
	check(keeper != null and circle != null and pit != null, "the Runekeeper, the circle and the fire pit stand in the hub")
	if keeper == null or circle == null or pit == null:
		return
	check_equal([_state(keeper), _state(circle), _state(pit)], [&"smoulder", HubRules.ASLEEP, &"unlit"], "all asleep at the landing")
	_bolt(keeper)
	_tick()
	check_equal(_state(keeper), &"pulse_1", "the first bolt sends the first pulse")
	_tick(AFTER_PULSE_1)
	check_equal(_state(keeper), &"stirred", "stirred as its pulse settles")
	check_equal([_state(circle), _state(pit)], [HubRules.ASLEEP, &"unlit"], "ring 1 leaves the circle and the campfire alone")
	_bolt(keeper)
	_tick()
	check_equal(_state(keeper), &"pulse_2", "the second bolt sends the second pulse")
	_tick(AFTER_PULSE_2)
	check_equal(_state(keeper), &"roused", "roused as its pulse settles")
	check_equal([_state(circle), _state(pit)], [HubRules.ASLEEP, &"unlit"], "ring 2 leaves them alone too")
	_bolt(keeper)
	_tick()
	check_equal(_state(keeper), &"pulse_3", "the third bolt sends the third pulse")
	var woke: int = -1
	var lit: int = -1
	for i in RING_3_TICKS:
		_tick()
		if woke < 0 and _state(circle) != HubRules.ASLEEP:
			woke = i
		if lit < 0 and _state(pit) == &"lit":
			lit = i
	check(woke >= 0, "ring 3's void wakes the circle")
	check_equal(_state(circle), HubRules.UNLIT, "awake, unlit (nobody stands in it)")
	check(lit >= 0, "ring 4's fire lights the campfire")
	check(woke >= 0 and lit >= 0 and woke <= lit, "the circle first, the campfire farther out (%d, %d)" % [woke, lit])
	check_equal(_state(keeper), &"awake", "the Runekeeper awake")


## The rings touch nothing else that matters, with every islet up too (meta progression MP7, the plan's
## "touches nothing" widened): three bolts wake the circle and light the campfire, and every other prop,
## every dummy and every islet is as it was (the islets stay up and laid, their floors walked).
func test_the_rings_touch_nothing_else_with_every_islet_up() -> void:
	var meta := RunMeta.new()
	for data: IsletBase in HubIslets.islets_of(root.get_node("Registry")):
		meta.add(RunMeta.ISLETS, data.id)
	frames.call(&"hold_meta", meta)
	_start()
	_tick()
	var keeper: Actor = _prop(&"runekeeper")
	var others: Dictionary = {}
	for node: Node in flow.room_props():
		var prop := node as Actor
		if prop != null and not [&"runekeeper", &"rune_circle", &"fire_pit"].has(prop.prop.id):
			others[prop] = _state(prop)
	var dummies: Dictionary = {}
	for node: Node in flow.dummies():
		var dummy := node as Actor
		dummies[dummy] = dummy.health.health
	var islets: HubIslets = flow.islets
	var laid: int = (flow.get(&"_layout") as Node).get_node(NodePath(HubIslets.HOLDER)).get_child_count()
	check_equal(laid, islets.islets().size(), "every islet laid")
	_bolt(keeper)
	_tick(AFTER_PULSE_1)
	_bolt(keeper)
	_tick(AFTER_PULSE_2)
	_bolt(keeper)
	_tick(RING_3_TICKS)
	check_equal([_state(_prop(&"rune_circle")), _state(_prop(&"fire_pit"))], [HubRules.UNLIT, &"lit"], "the circle woken and the campfire lit")
	check(not others.is_empty(), "the other props are found")
	for prop: Actor in others:
		check_equal(_state(prop), others[prop], "%s as it was" % prop.prop.id)
	for dummy: Actor in dummies:
		check_equal(dummy.health.health, dummies[dummy], "a dummy unhurt")
	var grid: RoomGrid = root.get_node("Projectiles").call(&"grid") as RoomGrid
	for data: IsletBase in islets.islets():
		check_equal(islets.stage_of(data, meta).x, IsletBase.Stage.UP, "%s still up" % data.id)
		check(not grid.is_hole(islets.origin_of(data) + data.place_at), "%s still walked" % data.id)
	check_equal((flow.get(&"_layout") as Node).get_node(NodePath(HubIslets.HOLDER)).get_child_count(), laid, "every islet still laid")
	frames.call(&"hold_meta", null)


## Ring 3's reach (its speed for its life, the staff compiled as the prop casts it) covers the
## island's farthest floor pixel from the Runekeeper, so the whole island wakes.
func test_ring_3_reaches_the_islands_farthest_floor() -> void:
	var held: StaffCards = KEEPER.staffs[2]
	var compiled: CompiledStaff = StaffKit.foes_staff(root.get_node("Spells"), held.cards, held.staff, KEEPER.stats.spell_scale)
	var spell: CompiledSpell = compiled.nodes[0]
	var reach: float = spell.speed * spell.lifetime
	var places: RoomPlaces = _room().places()
	var keeper: Vector2 = Vector2.INF
	for i in places.of_kind(PropBase):
		if (places.placed[i] as PropBase).id == &"runekeeper":
			keeper = places.placed_at[i]
	check(keeper.is_finite(), "the Runekeeper stands in the hub")
	var floor_sprite := (own(_room().scene.instantiate()) as Node).get_node("Floor") as Sprite2D
	var image: Image = floor_sprite.texture.get_image()
	var farthest: float = 0.0
	for y in range(0, image.get_height(), 4):
		for x in range(0, image.get_width(), 4):
			if image.get_pixel(x, y).a > 0.5:
				farthest = maxf(farthest, keeper.distance_to(Vector2(x + 2, y + 2)))
	check(farthest > 300.0, "the island's floor is found (%.0f)" % farthest)
	check(reach > farthest + 8.0, "ring 3's reach %.0f covers the farthest floor %.0f" % [reach, farthest])


## Ring 3's reach covers every islet's farthest floor from the Runekeeper too (meta progression MP8,
## the orchestrator's decision of 2026-12-16: the gameplay pulse reaches the islets raised, so props on
## them answer it as the main island's do): its reach is widened over the farthest islet the registry
## has, raised or not, so an islet raised later is reached with no change.
func test_ring_3_reaches_every_islets_farthest_floor() -> void:
	var held: StaffCards = KEEPER.staffs[2]
	var compiled: CompiledStaff = StaffKit.foes_staff(root.get_node("Spells"), held.cards, held.staff, KEEPER.stats.spell_scale)
	var spell: CompiledSpell = compiled.nodes[0]
	var reach: float = spell.speed * spell.lifetime
	var places: RoomPlaces = _room().places()
	var keeper: Vector2 = Vector2.INF
	for i in places.of_kind(PropBase):
		if (places.placed[i] as PropBase).id == &"runekeeper":
			keeper = places.placed_at[i]
	var islets := HubIslets.new()
	islets.begin(places, root.get_node("Registry"))
	check(not islets.islets().is_empty(), "the islets are found")
	var farthest: float = 0.0
	for data: IsletBase in islets.islets():
		var origin: Vector2 = islets.origin_of(data)
		for rect: Rect2 in data.floor_rects():
			for corner: Vector2 in [rect.position, rect.end, Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y)]:
				farthest = maxf(farthest, keeper.distance_to(origin + corner))
	check(reach > farthest + 8.0, "ring 3's reach %.0f covers the farthest islet floor %.0f" % [reach, farthest])
	# Ring 4 (fire) goes as far.
	var fire: StaffCards = KEEPER.staffs[3]
	var compiled_fire: CompiledStaff = StaffKit.foes_staff(root.get_node("Spells"), fire.cards, fire.staff, KEEPER.stats.spell_scale)
	check_equal(compiled_fire.nodes[0].speed * compiled_fire.nodes[0].lifetime, reach, "ring 4 as far as ring 3")


## A landing after a run is a new awakening: the Runekeeper asleep, the circle asleep and the fire pit
## unlit again (each prop's first state as the hub stands them).
func test_a_landing_after_a_run_starts_at_level_0_again() -> void:
	_start()
	var keeper: Actor = _prop(&"runekeeper")
	_bolt(keeper)
	_tick(AFTER_PULSE_1)
	_bolt(keeper)
	_tick(AFTER_PULSE_2)
	_bolt(keeper)
	_tick(RING_3_TICKS)
	check_equal(_state(keeper), &"awake", "awake before the run")
	# The run and the way home step Flow alone, as tests/gameplay/flow/test_flow_hub.gd does.
	var centre: Vector2 = HubRules.area_of(_room().places(), HubRules.ROLE_RUN_START).get_center()
	Actor.set_local_place_of(flow.get_wizard(0), centre)
	flow.step(DT)
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	events.call("apply_command", &"run_requested", [0])
	for i in Departure.ticks_to(Departure.To.RUN):
		flow.step(DT)
	check_equal(flow.mode, FlowScript.MODE_RUN, "the run started")
	var wizard := flow.get_wizard(0) as Actor
	wizard.health.take(wizard.health.max_health)
	check(flow.is_restarting(), "everyone down ends the run")
	flow.step(FlowScript.RESTART_DELAY)
	for i in Departure.TICKS:
		flow.step(DT)
	frames.call(&"begin_step", DT)
	check_equal(flow.mode, FlowScript.MODE_HUB, "back in the hub")
	check_equal([_state(_prop(&"runekeeper")), _state(_prop(&"rune_circle")), _state(_prop(&"fire_pit"))],
		[&"smoulder", HubRules.ASLEEP, &"unlit"], "a new landing, all asleep again")


# --- What the guide tells the view (hub awakening HA-N, "The Runekeeper": its speech) -----------


## Every `guide_near_changed`, `awakening_pulsed` and `awakening_level` heard, in order, as
## [name, value...].
var told: Array[Array] = []


func _hear_guide() -> void:
	told.clear()
	events.guide_near_changed.connect(_on_near)
	events.awakening_pulsed.connect(_on_pulsed)
	events.awakening_level.connect(_on_level)


func _unhear_guide() -> void:
	events.guide_near_changed.disconnect(_on_near)
	events.awakening_pulsed.disconnect(_on_pulsed)
	events.awakening_level.disconnect(_on_level)


func _on_near(seats: int) -> void:
	told.append([&"near", seats])


func _on_pulsed(level: int, origin: Vector2) -> void:
	told.append([&"pulsed", level, origin])


func _on_level(level: int) -> void:
	told.append([&"level", level])


func _told(kind: StringName) -> Array[Array]:
	var found: Array[Array] = []
	for row: Array in told:
		if row[0] == kind:
			found.append(row)
	return found


## Seat `seat`'s wizard `away` from the Runekeeper's feet, or beside it (within its reach).
func _stand(seat: int, keeper: Actor, near: bool) -> void:
	var offset: Vector2 = Vector2(-24.0 + 16.0 * seat, 24.0) if near else Vector2(0.0, 200.0 + 20.0 * seat)
	Actor.set_place_of(flow.get_wizard(seat) as Node2D, Actor.place_of(keeper) + offset)


func test_the_guide_is_placed_with_its_lines() -> void:
	var placed: Array = []
	var hear := func(guide: int, at: Vector2, lines: GuideLines) -> void: placed.append([guide, at, lines])
	events.guide_placed.connect(hear)
	_start()
	_tick()
	var keeper: Actor = _prop(&"runekeeper")
	check(not placed.is_empty(), "told")
	if not placed.is_empty() and keeper != null:
		check_equal(placed.back()[0], keeper.id, "the Runekeeper is the guide")
		check_equal(placed.back()[2], KEEPER.lines, "with its lines")
		var at: Vector2 = placed.back()[1]
		check(at.y < Actor.place_of(keeper).y and absf(at.x - Actor.place_of(keeper).x) < 1.0, "its box sits over its head (%s)" % at)
	flow.stop_run()
	check_equal(placed.back()[0], ActorsScript.NONE, "the hub left: no guide")
	events.guide_placed.disconnect(hear)


func test_seats_near_the_guide_are_told_as_they_come_and_go() -> void:
	for seat in 4:
		input.add_virtual_device(seat)
	_hear_guide()
	events.emit_signal("hub_requested", 0)
	var keeper: Actor = _prop(&"runekeeper")
	for seat in 4:
		check(flow.get_wizard(seat) != null, "seat %d's wizard in the hub" % seat)
	for seat in 4:
		_stand(seat, keeper, false)
	_tick()
	check_equal(_told(&"near").back(), [&"near", 0], "nobody near")
	var want: int = 0
	for seat in 4:
		_stand(seat, keeper, true)
		_tick()
		want |= 1 << seat
		check_equal(_told(&"near").back(), [&"near", want], "seat %d comes near" % seat)
	for seat in 4:
		_stand(seat, keeper, false)
		_tick()
		want &= ~(1 << seat)
		check_equal(_told(&"near").back(), [&"near", want], "seat %d walks off" % seat)
	var count: int = _told(&"near").size()
	_tick(5)
	check_equal(_told(&"near").size(), count, "told only as it changes")
	_unhear_guide()


func test_the_awakening_is_told_pulse_by_pulse() -> void:
	_hear_guide()
	_start()
	var keeper: Actor = _prop(&"runekeeper")
	_tick()
	check_equal(_told(&"level"), [[&"level", 0]] as Array[Array], "level 0 as the hub starts")
	var origin: Vector2 = Actor.place_of(keeper)
	_bolt(keeper)
	_tick(AFTER_PULSE_1)
	_bolt(keeper)
	_tick(AFTER_PULSE_2)
	_bolt(keeper)
	_tick(RING_3_TICKS)
	check_equal(_told(&"pulsed"), [[&"pulsed", 1, origin], [&"pulsed", 2, origin], [&"pulsed", 3, origin]] as Array[Array], "each pulse once, from the Runekeeper")
	check_equal(_told(&"level").size(), 1, "and no level but the start's")
	_unhear_guide()


## Regression (the owner's playtest, 2026-12-04): three bolts in one tick wake the Runekeeper, each
## pulse told in order from it and the dark lifted after the third, and ring 3 still wakes the circle.
func test_three_bolts_in_one_tick_are_told_pulse_by_pulse_and_wake_it() -> void:
	var heard: Array = []
	var on_dark := func(shown: bool) -> void: heard.append([&"dark", shown])
	_hear_guide()
	events.hub_dark_shown.connect(on_dark)
	_start()
	var keeper: Actor = _prop(&"runekeeper")
	var circle: Actor = _prop(&"rune_circle")
	_tick()
	var origin: Vector2 = Actor.place_of(keeper)
	for i in 3:
		_bolt(keeper)
	check_equal(_state(keeper), &"pulse_3", "the third pulse at once")
	_tick()
	check_equal(_told(&"pulsed"), [[&"pulsed", 1, origin], [&"pulsed", 2, origin], [&"pulsed", 3, origin]] as Array[Array], "each pulse told, in order, on the tick")
	check_equal(heard, [[&"dark", true], [&"dark", false]], "the dark lifted after them")
	_tick(RING_3_TICKS)
	check_equal(_state(keeper), &"awake", "awake")
	check_equal(_state(circle), HubRules.UNLIT, "ring 3 woke the circle")
	check_equal(_told(&"pulsed").size(), 3, "and nothing told again")
	events.hub_dark_shown.disconnect(on_dark)
	_unhear_guide()


func test_what_was_told_is_told_again_after_a_restore() -> void:
	_start()
	var keeper: Actor = _prop(&"runekeeper")
	_stand(0, keeper, true)
	_bolt(keeper)
	_tick(AFTER_PULSE_1)
	_hear_guide()
	# A snapshot puts the state back under a game that told something else (as test_flow_hub.gd's
	# stone): what was told is only drawn, so it is told again; a level reached is no pulse.
	flow.hub.set(&"_near_sent", 0)
	flow.hub.set(&"_level_sent", 0)
	_tick()
	check_equal(told, [[&"near", 1], [&"level", 1]] as Array[Array], "the seat near and the level, no ring")
	# A machine that never told anything (one joining) is told the same.
	told.clear()
	flow.hub.set(&"_near_sent", -1)
	flow.hub.set(&"_level_sent", -1)
	_tick()
	check_equal(told, [[&"near", 1], [&"level", 1]] as Array[Array], "told from nothing")
	_unhear_guide()


## The Runekeeper's look (`PropLook`).
func _look_of(keeper: Actor) -> PropLook:
	for child: Node in keeper.get_children():
		if child is PropLook:
			return child as PropLook
	return null


func test_talking_plays_its_frames_and_mumbles_and_changes_no_hash() -> void:
	_start()
	var keeper: Actor = _prop(&"runekeeper")
	_bolt(keeper)
	_tick(AFTER_PULSE_1)
	_bolt(keeper)
	_tick(AFTER_PULSE_2)
	_bolt(keeper)
	_tick(RING_3_TICKS)
	check_equal(_state(keeper), &"awake", "awake")
	var look: PropLook = _look_of(keeper)
	# Before talking, its awake frames have run on: talking starts them over from the first.
	look.call(&"_process", 0.7)
	var body := keeper.get_node(^"Sprite") as Sprite2D
	var awake: PropStateLook = KEEPER.look_of(&"awake")
	check(look != null and body.texture == awake.layers[0].texture, "its awake frames")
	var cues: Array[StringName] = []
	var hear := func(_actor: int, cue: StringName, _at: Vector2, _dir: Vector2, _size: float, _colour: Color, _flags: int) -> void: cues.append(cue)
	events.cue_shown.connect(hear)
	var before: int = SimHash.whole(SimHash.areas(tick.state_areas()))
	events.speech_changed.emit(keeper.id, "Mm? ...Again.")
	check_equal(body.texture, awake.talk.texture, "a box open on it: it talks")
	check_equal(body.frame, 0, "from its first talking frame, the awake look's first")
	check_equal(cues, [awake.talk_cue] as Array[StringName], "and mumbles the line")
	var frames: Array[int] = []
	for i in 12:
		look.call(&"_process", 1.0 / 30.0)
		frames.append(body.frame)
	check(frames.max() > frames.min(), "its talking frames play: %s" % [frames])
	events.speech_changed.emit(keeper.id, "Oh. Another one.")
	check_equal(body.texture, awake.talk.texture, "the next line: it talks on")
	check_equal(cues.size(), 2, "and mumbles it")
	events.speech_changed.emit(keeper.id + 1, "")
	check_equal(body.texture, awake.talk.texture, "another speaker's box shut: it still talks")
	events.speech_changed.emit(keeper.id, "")
	var settled: int = -1
	for i in 40:
		if body.texture == awake.layers[0].texture:
			settled = i
			break
		check_equal(body.texture, awake.talk.texture, "the box shut: its talking frames play on")
		look.call(&"_process", 1.0 / 30.0)
	check(settled >= 0, "then its awake frames again")
	check_equal(body.frame, 0, "from their first, where the talking frames end (Smooth)")
	check_equal(SimHash.whole(SimHash.areas(tick.state_areas())), before, "talking changed nothing in the game's hash")
	events.cue_shown.disconnect(hear)


## The hub's dark (hub awakening HA5): told shown as the hub starts and through pulses 1 and 2, not
## shown right after pulse 3's own message (so the view's reveal rides its ring), and not shown once
## the hub is left.
func test_the_dark_is_told_until_pulse_3_and_after_its_pulse() -> void:
	var heard: Array = []
	var on_dark := func(shown: bool) -> void: heard.append([&"dark", shown])
	var on_pulsed := func(level: int, _origin: Vector2) -> void: heard.append([&"pulsed", level])
	events.hub_dark_shown.connect(on_dark)
	events.awakening_pulsed.connect(on_pulsed)
	_start()
	var keeper: Actor = _prop(&"runekeeper")
	_tick()
	_bolt(keeper)
	_tick(AFTER_PULSE_1)
	_bolt(keeper)
	_tick(AFTER_PULSE_2)
	_bolt(keeper)
	_tick()
	check_equal(heard, [[&"dark", true], [&"pulsed", 1], [&"pulsed", 2], [&"pulsed", 3], [&"dark", false]], "dark until pulse 3, told after it")
	heard.clear()
	flow.stop_run()
	_tick()
	check(not heard.has([&"dark", true]), "never dark out of the hub")
	events.hub_dark_shown.disconnect(on_dark)
	events.awakening_pulsed.disconnect(on_pulsed)
