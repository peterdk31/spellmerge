extends "res://tests/support/suite.gd"
## The castle's dark hall to try (CS1, docs/milestones/wizards-castle.md; content/rooms/castle/castle_trial),
## on the real autoloads: the developer menu's trial run stands with its candles, all of them out but the one by
## the door, until somebody walks up to one; its candles are state (a snapshot plays on the same); and what Feel draws over the dark
## (gameplay/feel/dark_halls.gd): every foe's eyes, and every foe's lane though "Enemy attack warnings" is off.
## How dark it is is checked by eye (tests/screenshots/shot_castle.gd): no test says how bright a room is.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const DarkHallsScript := preload("res://gameplay/feel/dark_halls.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const LanesScript := preload("res://gameplay/feel/lanes.gd")
const LightBlockersScript := preload("res://gameplay/feel/light_blockers.gd")
const ThreadErrors := preload("res://tests/support/thread_errors.gd")
const Spawning := preload("res://tests/support/spawning.gd")
const AudioScript := preload("res://core/audio/audio.gd")
const DT: float = 1.0 / 60.0
const TRIAL: StringName = &"castle_trial"


## Room 0 is entered in Flow's step.
class EnteredInAStep extends RoomAnswers:
	var wizards: Array[Node2D] = []

	func step(_delta: float, bodies: Array[Node], _calls: PropCalls = null) -> void:
		RoomAnswers.came_in(0, bodies, wizards)


var flow: FlowScript
var tick: TickScript
var input: Node
var feel: Node
var events: EventBus
var _light_was: bool = false


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	feel = root.get_node("Feel")
	events = EventBus.of(root)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	_light_was = feel.get("_spectacle").light != null
	feel.call(&"set_spell_light", true)
	input.add_virtual_device(0)
	events.hub_requested.emit(0)
	flow.step(DT)


func after_each() -> void:
	feel.call(&"set_spell_light", _light_was)
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	input.leave(0)
	await commands_applied()
	tick.begin_run()


func _enter(run: StringName = TRIAL, room: StringName = TRIAL) -> void:
	events.apply_command(&"dev_run_requested", [0, run])
	for i in 900:
		if flow.mode == FlowScript.MODE_RUN and flow.state == FlowScript.State.RUNNING:
			break
		flow.step(DT)
		await physics_frame
	check(flow.biome.map != null and flow.biome.map.room_templates[0] == room, "in the hall")
	(flow.get_wizard(0) as Actor).health.invincible = true


func _halls() -> DarkHallsScript:
	return feel.get("_dark_halls") as DarkHallsScript


func _candles() -> Array[Actor]:
	var found: Array[Actor] = []
	for body: Node in flow.contents.bodies:
		if body is Actor and (body as Actor).prop != null and (body as Actor).prop.states != null and (body as Actor).prop.states.on_cleared == &"lit":
			found.append(body as Actor)
	return found


func _lit() -> int:
	return _candles().filter(func(candle: Actor) -> bool: return candle.state_triggers.state_id() == &"lit").size()


## The foes the room places itself, and those its fight called.
func _foes() -> Array[Actor]:
	var found: Array[Actor] = []
	for body: Variant in (flow.contents.bodies as Array) + (flow.get("_enemies") as Array):
		if is_instance_valid(body) and body is Actor and not found.has(body) and (body as Actor).data != null and (body as Actor).data.id != &"training_dummy":
			found.append(body as Actor)
	return found


func test_it_starts_with_the_candle_by_the_door_lit_and_no_other() -> void:
	await _enter()
	for i in 30:
		tick.run(DT)
	check_equal(_candles().size(), 12, "its candles")
	check_equal(_lit(), 1, "one of them lit")
	var wizard := flow.get_wizard(0) as Actor
	var by_how_near: Array[Actor] = _candles()
	by_how_near.sort_custom(func(one: Actor, other: Actor) -> bool: return Actor.place_of(one).distance_to(Actor.place_of(wizard)) < Actor.place_of(other).distance_to(Actor.place_of(wizard)))
	check_equal(by_how_near[0].state_triggers.state_id(), &"lit", "the nearest to where the party came in")
	wizard.set_place(Actor.place_of(by_how_near[1]) + Vector2(20.0, 4.0))
	for i in 10:
		tick.run(DT)
	check_equal(by_how_near[1].state_triggers.state_id(), &"lit", "walking up to the next lights it")
	var room := root.get_node("Registry").call("get_resource", &"rooms", TRIAL) as RoomBase
	var thrown: Array[StringName] = []
	for item: Resource in room.places().placed_of(StaffItem):
		check_equal((item as StaffItem).problems(), PackedStringArray(), "%s is sound" % (item as StaffItem).display_name)
		thrown.append_array((item as StaffItem).cards)
	for element: StringName in [&"fire", &"frost", &"water", &"void"] as Array[StringName]:
		check(thrown.has(element), "a staff of %s lies there" % element)
	check(room.places().holes.is_empty(), "no pit in the dark")


## What Feel tells of it (CS10): the music how many of its candles burn, and the room's noises that nobody fights.
func test_its_music_follows_its_candles() -> void:
	await _enter()
	for i in 30:
		tick.run(DT)
		feel.call(&"step", DT)
	var audio := root.get_node("Audio") as AudioScript
	check(absf(audio.music.light - 1.0 / 12.0) < 0.001, "one of twelve burns (%s)" % audio.music.light)
	for candle: Actor in _candles():
		candle.state_triggers.enter(&"lit")
	for i in 30:
		tick.run(DT)
		feel.call(&"step", DT)
	check_equal(audio.music.light, 1.0, "all of them do")
	for asks: String in ["_passers", "_room_creatures", "_last_door"]:
		check((feel.get(asks).get(&"say") as Callable).is_valid(), "%s can be heard" % asks)
	check(feel.get("_room_noises").get(&"audio") == audio, "on the game's own Audio")


func test_every_candle_lights_as_the_room_is_won_and_a_snapshot_in_the_middle_plays_on_the_same() -> void:
	await _enter(&"wax_trial", &"castle_wax")
	# Its foes come as its fight calls them.
	for at in 600:
		if flow.life.fights[0].queue.is_done():
			break
		tick.run(DT)
	check(_foes().size() > 1, "foes stand in it")
	for foe: Actor in _foes():
		check(not flow.room_answers.since.has(0.0), "not won while one stands")
		Spawning.land_bodies([foe])
		root.get_node("Combat").call("hit", 0, foe, 100000.0)
	tick.run(DT)
	check(flow.room_answers.since[0] >= 0.0, "won with the last of them")
	var before: int = _lit()
	for i in 20:
		tick.run(DT)
	check(_lit() > before and _lit() < _candles().size(), "one after the other: %d, then %d" % [before, _lit()])
	var snapshot := Snapshot.take(tick.state_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "it is taken whole")
	var first: Array[int] = _hashes(60)
	check_equal(_lit(), _candles().size(), "every candle burns")
	check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "and written back whole")
	check_equal(_hashes(60), first, "the same game, tick for tick")


## The training dummy of the first hall never falls, and keeps nobody from winning it.
func test_a_hall_with_a_body_to_practise_on_is_won_without_it() -> void:
	await _enter()
	check(flow.contents.bodies.any(func(body: Variant) -> bool: return body is Actor and (body as Actor).data is EnemyBase and ((body as Actor).data as EnemyBase).for_practice), "one stands in it")
	var shots: Node = root.get_node("Projectiles")
	var last: int = -1
	for foe: Actor in _foes():
		last = shots.spawn(foe.id, foe.place(), Vector2(8.0, 0.0), 5.0, 3.0, shots.LAYER_POST, 0, root.get_node("Spells").current_tag(foe.id, 0))
		check(not flow.room_answers.since.has(0.0), "not won while a foe stands")
		Spawning.land_bodies([foe])
		root.get_node("Combat").call("hit", 0, foe, 100000.0)
	check(flow.room_answers.since.has(0.0), "won with the last of them")
	check(last >= 0 and not shots.is_alive(last), "and what they shot is gone with them (`ClearedAir`)")


## The game steps on the tick's own thread, where the engine refuses to put a node of the tree into a container typed
## by a script: nothing would light, and only an error would say so.
func test_the_candles_light_on_the_ticks_own_thread() -> void:
	if not TickThread.available():
		return
	await _enter(&"wax_trial", &"castle_wax")
	var errors := ThreadErrors.new()
	tick.waited = true
	tick.waited_checked = true
	OS.add_logger(errors)
	tick.run(DT)
	check(tick.thread != null and tick.thread.checked, "stepped there, the engine's checks on")
	for candle: Actor in _candles():
		candle.state_triggers.enter(candle.state_triggers.states.list[0].state_id)
	check_equal(_lit(), 0, "all of them out")
	var entered := EnteredInAStep.new()
	entered.wizards = [flow.get_wizard(0)]
	flow.room_answers = entered
	tick.run(DT)
	flow.room_answers = RoomAnswers.new()
	check_equal(_lit(), 1, "the one by the door, for a room entered in a step")
	flow.room_answers.won(0, Vector2.ZERO)
	for i in 70:
		tick.run(DT)
	OS.remove_logger(errors)
	tick.waited = false
	tick.waited_checked = false
	check_equal(_lit(), _candles().size(), "and every one as it is won")
	check_equal(errors.refused, {} as Dictionary[String, int], "nothing refused")


func test_every_foes_eyes_show_over_the_dark() -> void:
	check(not _halls().any and _halls().lifted == 0, "the hub is no such hall: nothing is done there")
	await _enter()
	for i in 5:
		await process_frame
	check(_halls().any and _halls().holds(Actor.place_of(flow.get_wizard(0) as Actor)), "the hall is")
	check(_foes().size() > 5, "foes stand in it")
	for foe in _foes():
		check(foe.face() != null and foe.face().eyes_lifted(), "%s has eyes, over the dark" % foe.data.id)
	check((flow.get_wizard(0) as Actor).face().eyes_lifted(), "a wizard's too")
	var first: Actor = _foes()[0]
	first.face().lay_eyes_over(DarkHallsScript.EYES_Z, 0.4)
	check(not first.face().eyes_lifted() and is_equal_approx(first.face().eyes_over(), 0.4), "at an edge on its body, and over the dark as far as it is dark")
	first.face().lift_eyes(DarkHallsScript.EYES_Z, Color.WHITE)
	check(first.face().eyes_over() == 0.0, "one pair in the hall")
	var pillar := Vector4(-1000.0, 290.0, 5000.0, 310.0)
	check(DarkHallsScript._is_behind(Vector2(100.0, 280.0), 285.0, _blocker(pillar)), "eyes behind something that stands in front of the body are hidden")
	check(not DarkHallsScript._is_behind(Vector2(100.0, 280.0), 330.0, _blocker(pillar)), "a body before it hides nothing")
	# Another body under the id of one whose eyes are lifted, with no face to lift: the first's lie on it again.
	var halls: DarkHallsScript = _halls()
	var table: ActorsView = feel.call(&"_actor_view")
	var bare := NearBodiesScript.new()
	halls._from[first.id] = 1
	halls._lift_eyes(DT, table, null, bare)
	check(not first.face().eyes_lifted() and halls._face[first.id] == 0, "an id another body has by now lets the first's eyes go")
	# One far from every view is left as it is.
	first.face().lift_eyes(DarkHallsScript.EYES_Z, Color.WHITE)
	halls._lift_eyes(DT, table, null, bare)
	check(first.face().eyes_lifted(), "a body near no view is not looked at")
	await process_frame
	await process_frame
	feel.call(&"set_spell_light", false)
	await process_frame
	await process_frame
	check(not first.face().eyes_lifted(), "each body's are its own again")
	check(_halls().lifted == 0 and not _foes()[0].face().eyes_lifted(), "no light drawn, no dark: they lie on the body again")


## Blockers of one box, drawn from 100 px above its base.
func _blocker(box: Vector4) -> LightBlockersScript:
	var blockers := LightBlockersScript.new()
	blockers.boxes[0] = box
	blockers.bodies[0] = Vector4(box.x, box.y - 100.0, box.z, 1.0)
	blockers.count = 1
	return blockers


## How often `halls` is drawn in four frames.
func _ring_draws(halls: DarkHallsScript) -> int:
	var drawn: Array[int] = [0]
	var count: Callable = func() -> void: drawn[0] += 1
	await process_frame
	halls.draw.connect(count)
	for n in 4:
		await process_frame
	halls.draw.disconnect(count)
	return drawn[0]


func test_the_players_ring_comes_over_the_dark_and_goes_again() -> void:
	var halls: DarkHallsScript = _halls()
	await _enter()
	await process_frame
	await process_frame
	var table: ActorsView = feel.call(&"_actor_view")
	check(halls._ring_at[0].distance_to(BodyView.drawn_of(flow.get_wizard(0) as Actor)) < 2.0, "a ring at the feet of seat 0's wizard")
	check_equal(Color(halls._ring_colour[0], 1.0), Color(DarkHallsScript.ProjectileManagerScript.ramp_light(table.ramp_of(table.home_of_seat(0))), 1.0), "in its colour")
	check(not halls._ring_at[1].is_finite(), "none for an empty seat")
	check(await _ring_draws(halls) >= 3, "drawn every frame while there is one")
	for look: StringName in [&"_lob_looks", &"_hover_end_look"] as Array[StringName]:
		check(feel.get(look).get("dark_halls") == halls, "%s asks it where its warnings lie" % look)
	flow.stop_run()
	events.hub_requested.emit(0)
	for i in 10:
		flow.step(DT)
		await physics_frame
	check(not halls.any and halls.lifted == 0, "back in the hub nothing is lifted")
	check(not halls._ring_at[0].is_finite(), "nor any ring laid")
	check_equal(await _ring_draws(halls), 0, "nor drawn again")


func test_the_dim_setting_lightens_the_hall_step_by_step() -> void:
	await _enter()
	var spectacle: Object = feel.get("_spectacle")
	var dark: float = spectacle.call(&"ambient_now")
	events.dark_halls_dim_changed.emit(true)
	await process_frame
	await process_frame
	var on_the_way: float = spectacle.call(&"ambient_now")
	for i in 200:
		await process_frame
	var dim: float = spectacle.call(&"ambient_now")
	check(dark < on_the_way and on_the_way < dim, "it eases from the dark to dim (%.3f, %.3f, %.3f)" % [dark, on_the_way, dim])
	events.dark_halls_dim_changed.emit(false)
	for i in 200:
		await process_frame
	check_equal(spectacle.call(&"ambient_now"), dark, "and back")


func test_a_small_foes_lane_shows_there_with_the_setting_off() -> void:
	await _enter()
	var lanes := feel.get("_lanes") as LanesScript
	check(not lanes.show_enemies, "the setting is off, as it is by default")
	(flow.get_wizard(0) as Actor).set_place(Vector2(690.0, 340.0))
	for i in 600:
		if lanes.count > 0:
			break
		await physics_frame
	check(lanes.count > 0, "a foe's wind-up shows its lane")
	for i in lanes.count:
		check(lanes._over_dark[i] == 1 and lanes._sprites[i].z_as_relative, "over the dark, not on the floor under it")
	feel.call(&"set_enemy_telegraphs", false)
	check(lanes.count > 0 and lanes._end[0] <= 0.0, "turning the setting off ends none of them")


func test_a_snapshot_with_candles_lit_and_smoking_plays_on_the_same() -> void:
	await _enter()
	(flow.get_wizard(0) as Actor).set_place(Vector2(520.0, 390.0))
	_candles()[3].state_triggers.enter(&"lit")
	_candles()[5].state_triggers.enter(&"snuffed")
	for i in 60:
		tick.run(DT)
	var snapshot := Snapshot.take(tick.state_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "it is taken whole")
	var first: Array[int] = _hashes(180)
	check_equal(_candles()[5].state_triggers.state_id(), &"unlit", "the smoking one went out meanwhile")
	check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "and written back whole")
	check_equal(_candles()[5].state_triggers.state_id(), &"snuffed", "it smokes again")
	check_equal(_hashes(180), first, "the same game, tick for tick")


## The whole state's hash after each tenth of `ticks` ticks.
func _hashes(ticks: int) -> Array[int]:
	var found: Array[int] = []
	for i in ticks:
		tick.run(DT)
		if i % 10 == 9:
			var walk := StateWalk.new()
			walk.with_paths = false
			found.append(SimHash.whole(SimHash.areas(tick.state_areas(), walk)))
	return found
