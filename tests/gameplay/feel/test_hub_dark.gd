extends "res://tests/support/suite.gd"
## The hub's dark, hit 3's flash, shake and pull-out and the reveal in the real hub (hub awakening HA5,
## gameplay/feel/hub_dark.gd; docs/milestones/hub-awakening.md, "The dark, in Feel", "The wow, beat by
## beat"): dark until pulse 3 with the carried lights out and the eyes over it; the flash up over three
## frames and down over three; hit 2's kick and hit 3's shake in whole art pixels (none with the
## settings off); the rune's breath and the Runekeeper's blink by whole steps; the reveal riding ring
## 3's front by blocks, each through three steps; the pull-out after the coast and back after two
## seconds; nothing in the game's hash changed by any of it; what is told drawn again after a restore;
## and off under automation. A frame is a tick (`Tick.run`) and Feel's step, at 60 a second.
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const HubDarkScript := preload("res://gameplay/feel/hub_dark.gd")
const PartyCameraScript := preload("res://gameplay/feel/party_camera.gd")

const DT: float = 1.0 / 60.0
## Frames after a hit before the next, its pulse settled (0.7 s and 1.0 s, and the hit's stop).
const AFTER_PULSE_1: int = 48
const AFTER_PULSE_2: int = 66
## The most frames the reveal takes, ring 3 and the void past it.
const REVEAL_FRAMES: int = 240

var flow: FlowScript
var input: Node
var events: EventBus
var combat: Node
var tick: TickScript
var feel: Node
var dark: HubDarkScript


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	combat = root.get_node("Combat")
	tick = root.get_node("Tick") as TickScript
	feel = root.get_node("Feel")
	dark = feel.call(&"hub_dark") as HubDarkScript
	dark.enabled = true
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	dark.enabled = false
	feel.set(&"flash_enabled", true)
	feel.set(&"shake_enabled", true)
	flow.stop_run()
	_frames(1)
	flow.world_parent = null
	for index in 4:
		input.leave(index)
	await commands_applied()


func _start() -> Actor:
	input.add_virtual_device(0)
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


## A plain bolt's hit on the Runekeeper (no caster), heard at once.
func _bolt(keeper: Actor) -> void:
	combat.call("hit", ActorsScript.NONE, keeper, 1.0)


func _spectacle() -> Object:
	return feel.call(&"spectacle") as Object


## Wakes the Runekeeper to the moment of its third pulse (the frame after the third bolt).
func _to_pulse_3(keeper: Actor) -> void:
	_bolt(keeper)
	_frames(AFTER_PULSE_1)
	_bolt(keeper)
	_frames(AFTER_PULSE_2)
	_bolt(keeper)
	_frames(1)


func test_it_is_off_under_automation() -> void:
	var fresh := HubDarkScript.new()
	check_equal(fresh.enabled, not CommandLine.automated(), "on in play, off under automation")
	check(CommandLine.automated(), "tests are automated")
	fresh.free()
	dark.enabled = false
	_start()
	_frames(3)
	check(not dark.is_dark(), "off: the hub is not drawn dark")
	check(not bool(_spectacle().get(&"dark")), "nor its light")


func test_dark_until_pulse_3_then_full_light() -> void:
	var keeper: Actor = _start()
	_frames(3)
	var spectacle: Object = _spectacle()
	var carried: Object = spectacle.get(&"carried_lights")
	var motes: Object = spectacle.get(&"source_motes")
	check_equal(dark.mode, HubDarkScript.Mode.DARK, "dark as the staffs land")
	check(bool(spectacle.get(&"dark")), "the room's light nearly none")
	check(bool(carried.get(&"out")), "the carried lights out in the dark")
	check(bool(spectacle.get(&"air_hushed")), "the air hushed")
	check_equal(float(motes.get(&"lit_reach")), HubDarkScript.GUIDE_REACH, "the edge's motes hushed but round the guide")
	check_equal(dark.lifted_faces(), 1, "the wizard's eyes over the dark")
	var face: Face = (flow.call("get_wizard", 0) as Actor).face()
	check(face != null and face.eyes_lifted(), "its face's eye layer over the light")
	if face != null:
		check_equal((face.get(&"_eyes") as Sprite2D).modulate, face.glow, "plain white: no seat tint (the owner, 2026-12-04)")
	_bolt(keeper)
	_frames(AFTER_PULSE_1)
	check_equal(dark.mode, HubDarkScript.Mode.DARK, "still dark after pulse 1")
	_bolt(keeper)
	_frames(AFTER_PULSE_2)
	check_equal(dark.mode, HubDarkScript.Mode.DARK, "still dark after pulse 2")
	_bolt(keeper)
	_frames(1)
	check_equal(dark.mode, HubDarkScript.Mode.REVEAL, "pulse 3: the reveal")
	check(not bool(spectacle.get(&"dark")), "the light back, the dark now the reveal's veil")
	_frames(REVEAL_FRAMES)
	check_equal(dark.mode, HubDarkScript.Mode.LIT, "the hub in full light after the reveal")
	check(not bool(carried.get(&"out")), "the carried lights back")
	check(not bool(spectacle.get(&"air_hushed")), "the air back")
	check_equal(float(motes.get(&"lit_reach")), INF, "the edge's motes everywhere")
	check_equal(dark.lifted_faces(), 0, "the eyes back among their bodies")
	check_equal(dark.veil_at(keeper.global_position + Vector2(300.0, 200.0)), 0.0, "no veil anywhere")


func test_the_reveal_rides_ring_3_by_blocks_in_three_steps() -> void:
	var keeper: Actor = _start()
	_to_pulse_3(keeper)
	var origin: Vector2 = keeper.global_position
	var probe: Vector2 = origin + Vector2(203.0, 101.0)
	var twin: Vector2 = Vector2(floorf(probe.x / HubDarkScript.BLOCK) * HubDarkScript.BLOCK + 0.5, floorf(probe.y / HubDarkScript.BLOCK) * HubDarkScript.BLOCK + 7.5)
	var veils: Array[float] = []
	var rode: bool = true
	var last_front: float = 0.0
	for i in REVEAL_FRAMES:
		_frames(1)
		var ring: float = dark.rings().drawn_radius
		if ring > 0.0 and dark.mode == HubDarkScript.Mode.REVEAL and not is_equal_approx(dark.front, ring):
			rode = false
		check(dark.front >= last_front, "the front only goes out")
		check(is_equal_approx(fmod(dark.front, HubDarkScript.ART_PIXEL), 0.0), "by whole art pixels (%f)" % dark.front)
		last_front = dark.front
		veils.append(dark.veil_at(probe))
		_check_veil_told()
		check_equal(dark.veil_at(twin), dark.veil_at(probe), "a block is one: its corners alike")
	check(rode, "the front is ring 3's live radius while it lasts")
	var lit_from: int = veils.find(HubDarkScript.STEP_VEILS[0])
	check(lit_from > 0, "dark until the front passes: %s" % [veils.slice(0, 40)])
	if lit_from > 0:
		check_equal(veils.slice(lit_from - 1, lit_from + 5), [1.0, 0.75, 0.5, 0.25, 0.0, 0.0], "then through three steps, a frame each (Smooth)")


## The veil's shader is told what `veil_at` reads: the tests ask the one, the screen shows the other.
func _check_veil_told() -> void:
	var veil := dark.material as ShaderMaterial
	check_equal(veil.get_shader_parameter(&"origin"), dark.origin, "the shader's origin")
	check_equal(veil.get_shader_parameter(&"fronts"), Vector4(dark.front, dark._fronts[0], dark._fronts[1], dark._fronts[2]), "the shader's fronts")
	check_equal(veil.get_shader_parameter(&"block"), HubDarkScript.BLOCK, "its blocks")
	var steps: PackedFloat32Array = HubDarkScript.STEP_VEILS
	check_equal(veil.get_shader_parameter(&"steps"), Vector3(steps[0], steps[1], steps[2]), "its steps")


## A new dark is whole: nothing of the last reveal's front is left in the shader.
func test_the_next_dark_is_whole_black() -> void:
	var keeper: Actor = _start()
	_to_pulse_3(keeper)
	_frames(REVEAL_FRAMES)
	check(dark.front > 0.0, "the reveal went out")
	EventBus.of(root).emit_signal("hub_dark_shown", true)
	_frames(1)
	check_equal(dark.mode, HubDarkScript.Mode.DARK, "dark again")
	check_equal(dark.front, 0.0, "the front home")
	_check_veil_told()


## Regression (the owner's playtest, 2026-12-04: no cooldown): three fast hits, a few frames apart
## (ring 1 still going out as ring 3 starts) or all on one tick, play the full reveal in order: hit 2's
## kick and hit 3's flash, the front riding ring 3's own radius from its start (never the wider ring 1
## beside it), ring 1 drawn in its own look meanwhile, and the hub in full light at the end.
func test_three_fast_hits_play_the_full_reveal() -> void:
	_fast_reveal(6)


func test_three_hits_in_one_tick_play_the_full_reveal() -> void:
	_fast_reveal(0)


## Three hits `gap` frames apart (0: on one tick), and the reveal they play, checked frame by frame.
func _fast_reveal(gap: int) -> void:
	var keeper: Actor = _start()
	_frames(3)
	var flashed: bool = false
	var kicked: bool = false
	var both_drawn: bool = false
	var rode: bool = true
	var outward: bool = true
	var first_front: float = -1.0
	var second_front: float = -1.0
	var ring_1_then: float = 0.0
	var last_front: float = 0.0
	for i in REVEAL_FRAMES + 2 * gap:
		if i % maxi(gap, 1) == 0 and i <= 2 * gap:
			_bolt(keeper)
			if gap == 0:
				_bolt(keeper)
				_bolt(keeper)
		_frames(1)
		flashed = flashed or dark.flash > 0.0
		kicked = kicked or dark.shake != Vector2.ZERO
		var rings := dark.rings()
		if rings.radii[1] > 0.0 and rings.radii[3] > 0.0:
			both_drawn = true
		if rings.radii[3] > 0.0 and dark.mode == HubDarkScript.Mode.REVEAL:
			if first_front < 0.0:
				first_front = dark.front
				ring_1_then = rings.radii[1]
			elif second_front < 0.0:
				second_front = dark.front
			if not is_equal_approx(dark.front, rings.radii[3]):
				rode = false
		if dark.mode == HubDarkScript.Mode.REVEAL:
			outward = outward and dark.front >= last_front
			last_front = dark.front
	check(flashed, "gap %d: hit 3 flashes" % gap)
	check(kicked, "gap %d: and shakes" % gap)
	check(both_drawn, "gap %d: ring 1 drawn beside ring 3, each in its look" % gap)
	# One frame of ring 3's travel from its start (its first step, the widest as it slows: at most half
	# again its second), never ring 1's width: ring 3's speed is the Runekeeper's staff's, so this holds
	# whatever its Faster cards (meta progression MP8 gave it a sixth to reach the islets).
	var first_step: float = second_front - first_front
	if gap > 0:
		check(first_front < ring_1_then, "gap %d: the front inside ring 1 still going out (%s, ring 1 %s)" % [gap, first_front, ring_1_then])
	check(first_front >= 0.0 and second_front > first_front and first_front <= first_step * 1.5, "gap %d: the front starts at ring 3's start, a frame's travel out, not ring 1's width (%s, then %s)" % [gap, first_front, second_front])
	check(rode, "gap %d: the front is ring 3's own radius while it lasts" % gap)
	check(outward, "gap %d: the front only goes out" % gap)
	check_equal(dark.mode, HubDarkScript.Mode.LIT, "gap %d: the hub in full light after the reveal" % gap)
	check_equal(keeper.state_triggers.state_id(), &"awake", "gap %d: the Runekeeper awake" % gap)


func test_hit_3_flashes_up_over_three_frames_and_down_over_three() -> void:
	var keeper: Actor = _start()
	_bolt(keeper)
	_frames(AFTER_PULSE_1)
	_bolt(keeper)
	_frames(AFTER_PULSE_2)
	_bolt(keeper)
	var flashes: Array[float] = []
	for i in 12:
		_frames(1)
		if dark.flash > 0.0:
			flashes.append(snappedf(dark.flash / HubDarkScript.FLASH_PEAK * 4.0, 0.001))
	check_equal(flashes, [1.0, 2.0, 4.0, 3.0, 2.0, 1.0], "a step a frame, up and down")


func test_no_flash_with_flashes_off() -> void:
	feel.set(&"flash_enabled", false)
	var keeper: Actor = _start()
	_to_pulse_3(keeper)
	var most: float = 0.0
	for i in 12:
		_frames(1)
		most = maxf(most, dark.flash)
	check_equal(most, 0.0, "no flash")


func test_hit_2_kicks_and_hit_3_shakes_in_whole_art_pixels() -> void:
	var keeper: Actor = _start()
	_bolt(keeper)
	_frames(AFTER_PULSE_1)
	_bolt(keeper)
	var kicks: Array[Vector2] = []
	for i in 8:
		_frames(1)
		kicks.append(dark.shake)
	var kick := Vector2(0.0, -float(HubDarkScript.KICK_ART_PIXELS) * HubDarkScript.ART_PIXEL)
	check_equal(kicks.count(kick), HubDarkScript.KICK_FRAMES, "hit 2: a kick for its frames: %s" % [kicks])
	check_equal(kicks.count(Vector2.ZERO), kicks.size() - HubDarkScript.KICK_FRAMES, "and none after")
	_frames(AFTER_PULSE_2 - 8)
	_bolt(keeper)
	var shook: int = 0
	var most: float = 0.0
	for i in 60:
		_frames(1)
		var at: Vector2 = dark.shake
		check(is_equal_approx(fmod(absf(at.x), HubDarkScript.ART_PIXEL), 0.0) and is_equal_approx(fmod(absf(at.y), HubDarkScript.ART_PIXEL), 0.0), "whole art pixels: %s" % at)
		if at != Vector2.ZERO:
			shook += 1
		most = maxf(most, maxf(absf(at.x), absf(at.y)))
	check(shook > 6, "hit 3 shakes for a while (%d frames)" % shook)
	check(most <= float(HubDarkScript.SHAKE_ART_PIXELS) * HubDarkScript.ART_PIXEL, "at most its art pixels")
	check_equal(dark.shake, Vector2.ZERO, "then settles")


func test_no_kick_or_shake_with_shake_off() -> void:
	feel.set(&"shake_enabled", false)
	var keeper: Actor = _start()
	_bolt(keeper)
	_frames(AFTER_PULSE_1)
	_bolt(keeper)
	var moved: bool = false
	for i in AFTER_PULSE_2:
		_frames(1)
		moved = moved or dark.shake != Vector2.ZERO
	_bolt(keeper)
	for i in 60:
		_frames(1)
		moved = moved or dark.shake != Vector2.ZERO
	check(not moved, "no kick and no shake")
	check_equal(feel.get(&"shake_offset"), Vector2.ZERO, "the camera left alone")


func test_the_rune_breathes_and_the_eyes_blink_by_whole_steps() -> void:
	_start()
	var runes: Array[int] = []
	var eyes: Array[int] = []
	for i in 240:
		_frames(1)
		runes.append(dark.rune_step)
		eyes.append(dark.guide_eyes)
	var jumped: bool = false
	for i in range(1, runes.size()):
		jumped = jumped or absi(runes[i] - runes[i - 1]) > 1 or absi(eyes[i] - eyes[i - 1]) > 1
	check(not jumped, "a step at a time")
	check_equal([runes.min(), runes.max()], [0, HubDarkScript.RUNE_STEPS], "the rune breathes all its steps")
	check_equal([eyes.min(), eyes.max()], [0, HubDarkScript.EYE_OPEN], "the Runekeeper blinks: half shut, half, shut")


func test_the_view_pulls_out_after_the_coast_and_back_after_two_seconds() -> void:
	var keeper: Actor = _start()
	var camera: PartyCameraScript = feel.get(&"party_camera") as PartyCameraScript
	check_equal(camera.pull_zoom, PartyCameraScript.MAX_ZOOM, "no pull in the dark")
	_to_pulse_3(keeper)
	var at: int = -1
	for i in REVEAL_FRAMES:
		_frames(1)
		if dark.front >= HubDarkScript.COAST:
			at = i
			break
	check(at >= 0, "the front reached the coast")
	var hold: int = int(HubDarkScript.PULL_SECONDS * 60.0)
	var held: int = 0
	var lit_while_held: bool = false
	for i in hold - 3:
		_frames(1)
		if is_equal_approx(camera.pull_zoom, HubDarkScript.PULL_ZOOM):
			held += 1
		lit_while_held = lit_while_held or dark.mode == HubDarkScript.Mode.LIT
		check(camera.target_zoom >= PartyCameraScript.MIN_ZOOM, "never past the camera's floor")
	check_equal(held, hold - 3, "out to about 0.6 for its two seconds")
	check(lit_while_held, "outliving the reveal")
	_frames(6)
	check_equal(camera.pull_zoom, PartyCameraScript.MAX_ZOOM, "back after two seconds")


func test_leaving_the_hub_mid_reveal_leaves_the_dark_behind() -> void:
	var keeper: Actor = _start()
	_to_pulse_3(keeper)
	_frames(10)
	check_equal(dark.mode, HubDarkScript.Mode.REVEAL, "mid-reveal")
	flow.stop_run()
	_frames(2)
	check_equal(dark.mode, HubDarkScript.Mode.LIT, "the hub left: no dark, no reveal")
	check_equal((feel.get(&"party_camera") as PartyCameraScript).pull_zoom, PartyCameraScript.MAX_ZOOM, "and no pull")
	check(not bool((_spectacle().get(&"carried_lights") as Object).get(&"out")), "the carried lights back")


func test_nothing_in_the_games_hash_changes() -> void:
	var keeper: Actor = _start()
	var hashes: Array[int] = []
	for stage in 3:
		if stage == 1:
			_bolt(keeper)
			_frames(AFTER_PULSE_1)
			_bolt(keeper)
			_frames(1)
		elif stage == 2:
			_frames(AFTER_PULSE_2)
			_bolt(keeper)
			tick.run(DT)
		var before: int = SimHash.whole(SimHash.areas(tick.state_areas()))
		for i in 30:
			feel.call(&"step", DT)
		hashes.append(SimHash.whole(SimHash.areas(tick.state_areas())) - before)
	check_equal(hashes, [0, 0, 0], "the dark, the kick, the flash, the shake and the reveal change nothing in the game")


func test_a_restore_or_a_joiner_draws_the_level_told() -> void:
	var keeper: Actor = _start()
	_bolt(keeper)
	_frames(AFTER_PULSE_1)
	# One joining between pulses: its view lit, told the dark and level 1 with no ring.
	events.hub_dark_shown.emit(false)
	_frames(1)
	check_equal(dark.mode, HubDarkScript.Mode.LIT, "a view told lit")
	flow.hub.set(&"_dark_sent", -1)
	flow.hub.set(&"_level_sent", -1)
	_frames(1)
	check_equal(dark.mode, HubDarkScript.Mode.DARK, "told again: dark between pulses")
	check_equal(dark.rings().drawn_radius, 0.0, "and no ring replayed")
	_bolt(keeper)
	_frames(AFTER_PULSE_2)
	_bolt(keeper)
	_frames(REVEAL_FRAMES)
	check_equal(dark.mode, HubDarkScript.Mode.LIT, "the island revealed")
	# One joining after the reveal: its view dark, told level 3 and no dark: lit at once.
	events.hub_dark_shown.emit(true)
	_frames(1)
	check_equal(dark.mode, HubDarkScript.Mode.DARK, "a view told dark")
	flow.hub.set(&"_dark_sent", -1)
	flow.hub.set(&"_level_sent", -1)
	_frames(1)
	check_equal(dark.mode, HubDarkScript.Mode.LIT, "told again: lit at once, no reveal")
	check_equal(dark.flash, 0.0, "and no flash")
