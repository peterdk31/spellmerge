extends "res://tests/support/suite.gd"
## The awakening's rings as Feel draws them (hub awakening HA5, gameplay/feel/awakening_rings.gd): the
## drawn ring follows the live pulse's radius every frame, by whole art pixels, in its level's look;
## four seats hitting at once make one awakening, three pulses told in order; fast hits' rings overlap,
## each drawn in its own pulse's look; and ring 3's burst, with every other mote source of the hub, stays
## within the motes' pool at its peak. A frame is a tick and Feel's step.
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const HubDarkScript := preload("res://gameplay/feel/hub_dark.gd")
const AwakeningRingsScript := preload("res://gameplay/feel/awakening_rings.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")

const DT: float = 1.0 / 60.0
const AFTER_PULSE_1: int = 48
const AFTER_PULSE_2: int = 66
const RING_3_FRAMES: int = 90

var flow: FlowScript
var input: Node
var events: EventBus
var combat: Node
var tick: TickScript
var feel: Node
var rings: AwakeningRingsScript


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	combat = root.get_node("Combat")
	tick = root.get_node("Tick") as TickScript
	feel = root.get_node("Feel")
	rings = (feel.call(&"hub_dark") as HubDarkScript).rings()
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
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


## The widest live ring the guide cast, as the shots' view has it now (0: none).
func _live(keeper: Actor) -> float:
	var view: PulseView = SpellsView.of(root.get_node("Spells")).pulses()
	var widest: float = 0.0
	for r in view.rings:
		if view.caster[r] == keeper.id:
			widest = maxf(widest, view.radius[r])
	return widest


func test_the_drawn_ring_follows_the_live_pulse_every_frame() -> void:
	var keeper: Actor = _start()
	var seen: int = 0
	var followed: bool = true
	for pulse in 3:
		combat.call("hit", ActorsScript.NONE, keeper, 1.0)
		for i in [AFTER_PULSE_1, AFTER_PULSE_2, RING_3_FRAMES][pulse]:
			_frames(1)
			var live: float = snappedf(_live(keeper), AwakeningRingsScript.ART_PIXEL)
			if not is_equal_approx(rings.drawn_radius, live):
				followed = false
			if live > 0.0:
				seen += 1
				check_equal(rings.drawn_level, pulse + 1, "in its pulse's look")
				check(rings.drawn_centre.distance_to(keeper.global_position) < 32.0, "round the Runekeeper: %s" % rings.drawn_centre)
	check(followed, "drawn at the live radius every frame, by whole art pixels")
	check(seen > 30, "the three rings drawn (%d frames)" % seen)
	check_equal(rings.drawn_radius, 0.0, "and gone with them")


func test_four_seats_hitting_at_once_make_one_awakening() -> void:
	var keeper: Actor = _start(4)
	var pulsed: Array[int] = []
	var hear := func(level: int, _origin: Vector2) -> void: pulsed.append(level)
	events.awakening_pulsed.connect(hear)
	for seat in 4:
		combat.call("hit", ActorsScript.NONE, keeper, 1.0)
	_frames(4)
	for seat in 4:
		combat.call("hit", ActorsScript.NONE, keeper, 1.0)
	_frames(RING_3_FRAMES)
	events.awakening_pulsed.disconnect(hear)
	check_equal(pulsed, [1, 2, 3] as Array[int], "three pulses in order, one awakening, whoever hits and however fast")


## Fast hits (the owner, 2026-12-04: no cooldown): ring 1 still going out as rings 2 and 3 start; each
## is drawn at its own live radius in its own pulse's look, ring 3's (with ring 4 beside it) the band.
func test_overlapping_rings_are_each_drawn_in_their_own_look() -> void:
	var keeper: Actor = _start()
	var all_three: bool = false
	var ring_1_under_3: bool = true
	for i in RING_3_FRAMES:
		if i == 0 or i == 4 or i == 8:
			combat.call("hit", ActorsScript.NONE, keeper, 1.0)
		_frames(1)
		if rings.radii[1] > 0.0 and rings.radii[2] > 0.0 and rings.radii[3] > 0.0:
			all_three = true
			check_equal(rings.drawn_level, 3, "the strongest is ring 3")
			if rings.radii[1] <= 0.0:
				ring_1_under_3 = false
	check(all_three, "rings 1, 2 and 3 out together, each drawn")
	check(ring_1_under_3, "ring 1 kept in its own look")
	check_equal([rings.radii[1], rings.radii[2], rings.radii[3]], [0.0, 0.0, 0.0], "and all gone with their pulses")


func test_ring_3s_burst_stays_within_the_motes_pool_at_its_peak() -> void:
	var keeper: Actor = _start(4)
	var pool: Object = (feel.call(&"spectacle") as Object).get(&"pool")
	if pool == null:
		check(false, "the motes' pool is made")
		return
	combat.call("hit", ActorsScript.NONE, keeper, 1.0)
	_frames(AFTER_PULSE_1)
	combat.call("hit", ActorsScript.NONE, keeper, 1.0)
	_frames(AFTER_PULSE_2)
	var thrown_before: int = rings.thrown
	var away_before: int = rings.turned_away
	rings.most_a_frame = 0
	combat.call("hit", ActorsScript.NONE, keeper, 1.0)
	_frames(RING_3_FRAMES)
	var burst: int = rings.thrown - thrown_before
	check(burst > 100, "ring 3 throws its burst (%d)" % burst)
	check(rings.most_a_frame <= ceili(AwakeningRingsScript.BURST_PER_SECOND / 60.0) + 1, "a few a frame (%d)" % rings.most_a_frame)
	check(rings.most_a_frame * 8 <= MotesScript.FRAME_ROWS, "a small share of the pool's rows a frame, the particle limit, beside every other source of the hub")
	check(float(rings.turned_away - away_before) <= float(burst) * 0.1, "and the pool takes nearly all of it at the peak (%d of %d turned away)" % [rings.turned_away - away_before, burst])
