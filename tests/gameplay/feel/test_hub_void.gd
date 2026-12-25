extends "res://tests/support/suite.gd"
## The hub's deep void, alive (hub awakening HA6, gameplay/feel/hub_void.gd): taken with the hub as its
## guide stands; its colossal rings' glyphs turning a step at a time, by whole art pixels; its debris
## drifting by whole art pixels; hidden in the dark (the light, the veil, its motes hushed) and kindled by
## the reveal, its motes kindling outward behind ring 3's front once it passes the coast, only in the
## void; and at ring 3's peak the void's motes with every other source of the hub within the motes pool's
## rows a frame (`MotesScript.FRAME_ROWS`; the plan's `Feel.PARTICLE_LIMIT` is not in the code, HA5).
## A frame is a tick and Feel's step.
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const HubDarkScript := preload("res://gameplay/feel/hub_dark.gd")
const HubVoidScript := preload("res://gameplay/feel/hub_void.gd")
const AwakeningRingsScript := preload("res://gameplay/feel/awakening_rings.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")

const DT: float = 1.0 / 60.0
const AFTER_PULSE_1: int = 48
const AFTER_PULSE_2: int = 66
const REVEAL_FRAMES: int = 240
## A point of the void far from the island (the room's north-west corner), and the island's middle.
const IN_VOID: Vector2 = Vector2(40.0, 40.0)
const ISLAND: Vector2 = Vector2(800.0, 548.0)

var flow: FlowScript
var input: Node
var events: EventBus
var combat: Node
var tick: TickScript
var feel: Node
var dark: HubDarkScript
var deep: HubVoidScript


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	combat = root.get_node("Combat")
	tick = root.get_node("Tick") as TickScript
	feel = root.get_node("Feel")
	dark = feel.call(&"hub_dark") as HubDarkScript
	deep = dark.deep_void()
	dark.enabled = true
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	dark.enabled = false
	flow.stop_run()
	_frames(1)
	flow.world_parent = null
	for index in 4:
		input.leave(index)
	await commands_applied()


func _start(seats: int = 1) -> Actor:
	for seat in seats:
		input.add_virtual_device(seat)
	events.emit_signal("hub_requested", 0)
	_frames(2)
	for node: Node in flow.room_props():
		var prop := node as Actor
		if prop != null and prop.prop.id == &"runekeeper":
			return prop
	return null


func _frames(count: int) -> void:
	for i in count:
		tick.run(DT)
		feel.call(&"step", DT)


func _bolt(keeper: Actor) -> void:
	combat.call("hit", ActorsScript.NONE, keeper, 1.0)


func _spectacle() -> Object:
	return feel.call(&"spectacle") as Object


## To the frame after the third bolt (the reveal's start).
func _to_pulse_3(keeper: Actor) -> void:
	_bolt(keeper)
	_frames(AFTER_PULSE_1)
	_bolt(keeper)
	_frames(AFTER_PULSE_2)
	_bolt(keeper)
	_frames(1)


func test_the_void_is_taken_with_the_hub_and_let_go_after() -> void:
	_start()
	check_equal(deep.ring_count(), 2, "the two colossal rings")
	check(deep.slab_count() >= 20, "the far debris (%d slabs)" % deep.slab_count())
	check(deep.in_void(IN_VOID), "the void's motes leave from the void")
	check(not deep.in_void(ISLAND), "never from the island")
	flow.stop_run()
	_frames(2)
	check_equal(deep.ring_count(), 0, "the hub left: nothing of it kept")
	check(not deep.in_void(IN_VOID), "nor its mask")


func test_the_rings_turn_a_step_at_a_time_by_whole_art_pixels() -> void:
	_start()
	var last: Vector2 = deep.glyph_place(0, 0)
	var last_step: int = deep.step
	var steps: int = 0
	var whole: bool = true
	var held: bool = true
	var small: bool = true
	var other_way: Vector2 = deep.glyph_place(1, 0)
	for i in 200:
		_frames(1)
		var now: Vector2 = deep.glyph_place(0, 0)
		whole = whole and is_equal_approx(fposmod(now.x, HubVoidScript.ART_PIXEL), 0.0) and is_equal_approx(fposmod(now.y, HubVoidScript.ART_PIXEL), 0.0)
		if deep.step == last_step:
			held = held and now == last
		else:
			steps += 1
			small = small and now.distance_to(last) <= HubVoidScript.STEP_ARC * 1.5
		last = now
		last_step = deep.step
	check(steps >= 2, "it turned (%d steps in 200 frames)" % steps)
	check(held, "still between its steps")
	check(small, "a step is a short move along the ring")
	check(whole, "by whole art pixels")
	check(deep.glyph_place(1, 0) != other_way, "the other ring turns too")


func test_the_debris_drifts_by_whole_art_pixels() -> void:
	_start()
	var slabs: Array[Node] = root.get_tree().get_nodes_in_group(HubVoidScript.SLAB_GROUP)
	check(not slabs.is_empty(), "the slabs")
	var last: Array[Vector2] = []
	for slab: Node in slabs:
		last.append((slab as Sprite2D).offset)
	var moved: int = 0
	var whole: bool = true
	var smooth: bool = true
	for i in 240:
		_frames(1)
		for k in slabs.size():
			var now: Vector2 = (slabs[k] as Sprite2D).offset
			whole = whole and now == now.round()
			smooth = smooth and absf(now.x - last[k].x) <= 1.0 and absf(now.y - last[k].y) <= 1.0
			if now != last[k]:
				moved += 1
			last[k] = now
	check(moved > slabs.size(), "they drift (%d moves)" % moved)
	check(whole, "by whole art pixels (a texture pixel of a 2x picture)")
	check(smooth, "an art pixel at a time")


func test_hidden_in_the_dark_and_kindled_by_the_reveal() -> void:
	var keeper: Actor = _start()
	_frames(3)
	var motes: Object = _spectacle().get(&"source_motes")
	check(dark.is_dark() and bool(_spectacle().get(&"dark")), "the dark: the room's light out, the void's layers under it")
	check_equal(dark.veil_at(IN_VOID), 1.0, "and the veil over the void, with the spell light off")
	check(float(motes.get(&"lit_reach")) <= HubDarkScript.GUIDE_REACH, "the void's motes hushed but round the guide")
	check_equal(deep.kindled, 0, "none kindled")
	_to_pulse_3(keeper)
	for i in REVEAL_FRAMES:
		_frames(1)
		if not dark.is_dark():
			break
	check(not dark.is_dark() and not bool(_spectacle().get(&"dark")), "after the reveal the hub is lit")
	check_equal(dark.veil_at(IN_VOID), 0.0, "the void too")
	check_equal(float(motes.get(&"lit_reach")), INF, "its motes given everywhere")
	check(deep.kindled > 0, "its motes kindled with the reveal (%d)" % deep.kindled)


func test_the_void_answers_the_reveal_outward_past_the_coast() -> void:
	var keeper: Actor = _start()
	_to_pulse_3(keeper)
	var first_front: float = -1.0
	var all_void: bool = true
	var behind: bool = true
	var before: int = deep.kindled
	var outward: Array[float] = []
	for i in REVEAL_FRAMES:
		_frames(1)
		if deep.kindled > before:
			if first_front < 0.0:
				first_front = dark.front
			var d: float = deep.last_kindled.distance_to(dark.origin)
			all_void = all_void and deep.in_void(deep.last_kindled)
			behind = behind and d <= dark.front + HubVoidScript.ART_PIXEL and d >= dark.front - HubVoidScript.KINDLE_BAND - HubVoidScript.ART_PIXEL
			outward.append(d)
			before = deep.kindled
		if not dark.is_dark():
			break
	check(first_front >= _nearest_void(dark.origin), "the void kindles only once the front reaches the coast (first at %.0f, the void from %.0f)" % [first_front, _nearest_void(dark.origin)])
	check(all_void, "only in the void, never over the island")
	check(behind, "just behind the front")
	check(outward.size() > 20 and outward[-1] > outward[0] + 200.0, "outward with it (%s ... %s)" % [outward.slice(0, 1), outward.slice(-1)])
	check(deep.most_a_frame <= HubVoidScript.KINDLE_MOST, "at most %d a frame (%d)" % [HubVoidScript.KINDLE_MOST, deep.most_a_frame])


## How far from `origin` the void's motes may first leave (the coast, grown by the mask's margin).
func _nearest_void(origin: Vector2) -> float:
	for r in range(0, 1200, 4):
		for k in 180:
			if deep.in_void(origin + Vector2.from_angle(TAU * float(k) / 180.0) * float(r)):
				return float(r)
	return INF


func test_ring_3s_peak_with_the_voids_motes_stays_within_the_motes_pool() -> void:
	var keeper: Actor = _start(4)
	var spectacle: Object = _spectacle()
	var pool: Object = spectacle.get(&"pool")
	var motes: Object = spectacle.get(&"source_motes")
	var rings: AwakeningRingsScript = dark.rings()
	if pool == null:
		check(false, "the motes' pool is made")
		return
	_to_pulse_3(keeper)
	var away_before: int = rings.turned_away + deep.turned_away
	var bursts_before: int = rings.thrown + deep.kindled
	var most: int = 0
	var given_last: int = int(motes.get(&"given"))
	var rings_last: int = rings.thrown
	var void_last: int = deep.kindled
	var asked: int = 0
	for i in REVEAL_FRAMES:
		_frames(1)
		var given: int = int(motes.get(&"given"))
		var frame: int = (given - given_last) + (rings.thrown - rings_last) + (deep.kindled - void_last)
		asked += frame
		most = maxi(most, frame)
		given_last = given
		rings_last = rings.thrown
		void_last = deep.kindled
		if not dark.is_dark():
			break
	check(deep.kindled > 0, "the void kindled")
	check(most * 4 <= MotesScript.FRAME_ROWS, "the most a frame (%d), ring 3's burst, the void's and every mote source of the hub, a small share of the pool's %d rows a frame" % [most, MotesScript.FRAME_ROWS])
	var away: int = rings.turned_away + deep.turned_away - away_before
	var bursts: int = rings.thrown + deep.kindled - bursts_before
	check(float(away) <= float(bursts) * 0.1, "and the pool takes nearly all of ring 3's and the void's (%d of %d turned away)" % [away, bursts])
