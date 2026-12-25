extends "res://tests/support/suite.gd"
## The drawn frame reads the actor table's view, never the table (perf plan T4-10c,
## core/actors/actors_view.gd). With the view detached (as it will be with the tick on a thread of
## its own) what Feel, its passes and the frame's looks pass show comes from the last hand-over:
## the table is changed with none (ids closed and opened again for another team and ramp, rows
## moved, a seat's driver swapped) and they still show the first state, then the second once it is
## handed over. And the table here counts every question it is asked: a frame asks it none.
## (It counts its functions' calls; a column read in place, as a body's row through `Actor.place_of`,
## is told by the first test's places and by tests/core/test_view_reads_actors.gd's scan.)

const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const TickScript := preload("res://core/sim/tick.gd")
const MarkersScript := preload("res://gameplay/feel/teammate_markers.gd")
const AwayBarsScript := preload("res://gameplay/feel/away_bars.gd")
const GatherDoorsScript := preload("res://gameplay/feel/gather_door_looks.gd")
const FollowedBodiesScript := preload("res://gameplay/feel/followed_bodies.gd")
const ScreenViewsScript := preload("res://core/display/screen_views.gd")

const FRAME: float = 0.001
const PICTURE: Rect2 = Rect2(0.0, 0.0, 640.0, 360.0)


## An actor table that counts the questions it is asked, by name: what a view asks its view, the
## table never hears.
class Counting:
	extends "res://core/actors/actors.gd"
	var asked: Dictionary[StringName, int] = {}
	var counts: bool = false

	func _tally(what: StringName) -> void:
		if counts:
			asked[what] = int(asked.get(what, 0)) + 1

	func is_open(id: int) -> bool:
		_tally(&"is_open")
		return super(id)

	func open_count() -> int:
		_tally(&"open_count")
		return super()

	func open_ids(out: PackedInt32Array) -> int:
		_tally(&"open_ids")
		return super(out)

	func team_of(id: int) -> int:
		_tally(&"team_of")
		return super(id)

	func teams() -> PackedInt32Array:
		_tally(&"teams")
		return super()

	func ramp_of(id: int) -> int:
		_tally(&"ramp_of")
		return super(id)

	func seat_of(id: int) -> int:
		_tally(&"seat_of")
		return super(id)

	func actor_of_seat(seat: int) -> int:
		_tally(&"actor_of_seat")
		return super(seat)

	func home_of_seat(seat: int) -> int:
		_tally(&"home_of_seat")
		return super(seat)

	func shown_of_seat(seat: int) -> int:
		_tally(&"shown_of_seat")
		return super(seat)

	func budget_of(id: int) -> int:
		_tally(&"budget_of")
		return super(id)

	func key_of(id: int) -> int:
		_tally(&"key_of")
		return super(id)

	func nodes() -> PackedInt64Array:
		_tally(&"nodes")
		return super()

	func node_of(id: int) -> Node:
		_tally(&"node_of")
		return super(id)

	func place_of(node: Node2D) -> Vector2:
		_tally(&"place_of")
		return super(node)


var registry: RegistryScript
var bus: EventsScript
var feel: FeelScript
var mgr: ManagerScript
var actors: Counting
var markers: MarkersScript
var bars: AwayBarsScript
var doors: GatherDoorsScript
var _ids: PackedInt32Array = PackedInt32Array()


func before_each() -> void:
	registry = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	bus = own(EventsScript.new()) as EventsScript
	mgr = own(ManagerScript.new()) as ManagerScript
	mgr.events = bus
	mgr.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	actors = own(Counting.new()) as Counting
	mgr.actors = actors
	feel = own(FeelScript.new()) as FeelScript
	var preset := FeelPresetScript.new()
	preset.hit_sound = &""
	feel.events = bus
	feel.registry = registry
	feel.actors = actors
	feel.drive_engine = false
	feel.preset = preset
	feel.projectiles = mgr
	root.add_child(feel)
	markers = own(MarkersScript.new()) as MarkersScript
	root.add_child(markers)
	bars = own(AwayBarsScript.new()) as AwayBarsScript
	root.add_child(bars)
	doors = own(GatherDoorsScript.new()) as GatherDoorsScript
	root.add_child(doors)


## A body of the table at `at`: its own id, opened as it enters the tree.
func _body(at: Vector2, ramp: int) -> Actor:
	var body := Actor.new()
	own(body)
	body.actors = actors
	body.ramp = ramp
	body.position = at
	root.add_child(body)
	return body


## Seat `seat`'s own wizard at `at`, in its hat's ramp.
func _wizard(at: Vector2, seat: int) -> Actor:
	var body: Actor = _body(at, seat)
	actors.set_driver(body.id, ActorsScript.TEAM_WIZARDS, seat)
	actors.set_home(body.id, seat)
	return body


## One picture showing PICTURE.
static func _one() -> ScreenViewsScript:
	var views := ScreenViewsScript.new()
	views.set_single(PICTURE.size, Transform2D.IDENTITY, 0b0001)
	return views


## What the moved readers show of the table now, as one comparable value: Feel's ramps and budgets
## (its flashes' and beams' colours and shares), where its flashes that follow a body sit
## (`_place_seen`), the teammates' markers, the away bars, the gather doors' standing wizards, the
## party's box (the camera) and the ids the frame's looks pass steps.
func _shown(bodies: Array[Actor]) -> Array:
	var shown: Array = []
	for id in 5:
		shown.append([feel._ramp_of(id), feel._budget_of(id), feel._hat_ramp_of_id(id)])
	for body in bodies:
		shown.append(feel._place_seen(body) if is_instance_valid(body) else Vector2.INF)
	markers.step(actors, 0b0100, _one(), 0.0)
	var marked: Array = []
	for at in markers.count:
		marked.append([markers.seat_of(at), markers.position_of(at), markers._colour[at]])
	shown.append(marked)
	bars.step(actors)
	var away: Array = []
	for at in bars.count:
		away.append([bars.seat_of(at), bars.position_of(at)])
	shown.append(away)
	doors.see(actors)
	shown.append([doors._seen, doors._standing_ramps.slice(0, doors._seen), doors._standing_at.slice(0, doors._seen)])
	shown.append(FollowedBodiesScript.new().box(actors, 0, true))
	shown.append(FollowedBodiesScript.new().box(actors, 0b0010, true))
	var view: ActorsView = actors.view
	var n: int = view.open_ids(_ids)
	shown.append(_ids.slice(0, n))
	return shown


func test_detached_the_views_show_the_last_hand_over_whatever_the_table_writes() -> void:
	# The first state: an enemy (id 0) below the picture, seat 0's wizard (id 1) in the picture,
	# seat 1's (id 2) far out of it, an enemy (id 3) in it. Each row a step from its node, so a
	# place read from the row is told from one read from the node.
	var foe: Actor = _body(Vector2(100.0, 900.0), ActorsScript.RAMP_ENEMY)
	var first_wizard: Actor = _wizard(Vector2(320.0, 180.0), 0)
	var second_wizard: Actor = _wizard(Vector2(2000.0, 180.0), 1)
	var other: Actor = _body(Vector2(400.0, 300.0), ActorsScript.RAMP_ENEMY)
	var bodies: Array[Actor] = [foe, first_wizard, second_wizard, other]
	for id in 4:
		actors.places[id] += Vector2.ONE
	var attached: Array = _shown(bodies)
	actors.detach_view()
	var first: Array = _shown(bodies)
	check_equal(first, attached, "detaching changes nothing shown")
	# The second state, with no hand-over: seat 1 drives the enemy at id 3 (a possession, its wizard
	# left standing), seat 0's wizard is gone (its id closed, and opened again as an enemy of ramp 3
	# with no node), the enemy at id 0 is seat 0's own body and seat 2 drives it, a new enemy has
	# id 4, and every row moved.
	actors.set_driver(other.id, ActorsScript.TEAM_WIZARDS, 1)
	actors.close(first_wizard.id)
	var again: int = actors.open(ActorsScript.TEAM_ENEMIES, 3)
	check_equal(again, first_wizard.id, "the closed id is handed out again")
	actors.set_home(foe.id, 0)
	actors.set_driver(foe.id, ActorsScript.TEAM_WIZARDS, 2)
	check_equal(actors.open(ActorsScript.TEAM_ENEMIES, ActorsScript.RAMP_ENEMY), 4, "a new enemy at id 4")
	for id in 4:
		actors.places[id] = Vector2(-50.0 - float(id), -60.0)
	check_equal(_shown(bodies), first, "the table changed with no hand-over: every view still shows the first state")
	actors.hand_view()
	var second: Array = _shown(bodies)
	for at in first.size():
		check(second[at] != first[at], "what is shown at %d changed with the hand-over (%s, was %s)" % [at, str(second[at]), str(first[at])])
	# The second state is what an attached view shows of the table as it is.
	actors.view.attach()
	check_equal(_shown(bodies), second, "and it is the table's own")


func test_a_drawn_frame_asks_the_table_nothing() -> void:
	_body(Vector2(100.0, 100.0), ActorsScript.RAMP_ENEMY)
	_wizard(Vector2(320.0, 180.0), 0)
	_wizard(Vector2(2000.0, 180.0), 1)
	var tick := own(TickScript.new()) as TickScript
	tick.actors = actors
	root.add_child(tick)
	tick.set_physics_process(false)
	actors.detach_view()
	feel._process(FRAME)
	actors.asked.clear()
	actors.counts = true
	# Feel's frame (every pass it steps), the frame's looks pass and the passes stepped by hand.
	feel._process(FRAME)
	tick._process(FRAME)
	markers.step(actors, 0b0001, _one(), 0.0)
	bars.step(actors)
	doors.see(actors)
	FollowedBodiesScript.new().box(actors, 0, true)
	feel._ramp_of(1)
	feel._budget_of(1)
	actors.counts = false
	check(actors.asked.is_empty(), "a drawn frame asked the actor table itself, not its view (perf plan T4-10c): %s" % str(actors.asked))
