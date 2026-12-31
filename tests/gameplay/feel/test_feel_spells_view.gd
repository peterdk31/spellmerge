extends "res://tests/support/suite.gd"
## Feel, the HUD and a body's look read the spell runtime's view, never the runtime (perf plan
## change 4, T4-10e: docs/milestones/perf-plan.md; core/spells/spells_view.gd).
##
## Detached is the test that matters (attached, the view is the runtime's own arrays, so a read of
## the runtime shows the same and hides a missed reader): a small game with a held beam, a swing
## winding up under a lane, a Pulse's ring, an open portal, a Penta slam's stand-ins and staffs in
## the middle of their cycles is handed over once; then the runtime goes on with no hand-over (the
## beam's caster moves, the swing sweeps, the ring grows, delays run, a staff is built anew) and
## every reader must still show the first state; a hand-over, and each shows the new one.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const NO_SAVE: String = "user://test_feel_spells_view_none.json"
const STEP: float = 1.0 / 60.0
const FRAME: float = 0.016
## What `_shown` tells, in order.
const PARTS: Array[String] = ["Feel's beams", "the swing's trail", "the wind-up's lane", "the Pulse's ring", "the portal's gates", "the stand-ins", "the HUD's staff rows", "a look's pose", "a staff's hammer"]

var _arena: ArenaScript = null
var feel: FeelScript = null
var _hud: HudScript = null
var _body: Actor = null
var _look: ActorLook = null


func before_each() -> void:
	_arena = ArenaScript.new(root)
	feel = own(FeelScript.new()) as FeelScript
	var preset := FeelPresetScript.new()
	preset.hit_sound = &""
	feel.events = _arena.bus
	feel.registry = _arena.registry
	feel.actors = _arena.projectiles.actors
	feel.drive_engine = false
	feel.preset = preset
	feel.projectiles = _arena.projectiles
	feel.spells = _arena.spells
	root.add_child(feel)
	# These test the lanes, which the enemies' setting hides by default.
	feel.set_enemy_telegraphs(true)
	_hud = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	_hud.events = _arena.bus
	_hud.settings = SettingsFile.new(NO_SAVE)
	_hud.ui_focus = own(UIFocusScript.new()) as UIFocusScript
	_hud.spells = _arena.spells
	root.add_child(_hud)
	own(_hud)
	for player in 4:
		_arena.bus.player_joined.emit(player)
	_arena.bus.room_entered.emit(&"arena_01", 0)
	# A body of its own id (4, past the four seats) with a look, for the staff animations.
	_body = Actor.new()
	own(_body)
	_body.actors = _arena.projectiles.actors
	_body.spells = _arena.spells
	_body.position = Vector2(60.0, 120.0)
	root.add_child(_body)
	_look = ActorLook.new()
	own(_look)
	_look.setup(_body)


func after_each() -> void:
	if _arena != null:
		_arena.spells.attach_view()
		_arena.free_all()
		_arena = null


## Builds `cards` into seat `player`'s staff `staff` and tells the HUD, as the player does.
func _build(player: int, staff: int, cards: Array) -> void:
	var compiled: CompiledStaff = _arena.install_cards(player, staff, cards)
	var row: Array[StringName] = []
	row.assign(compiled.cards)
	_arena.bus.staff_changed.emit(player, staff, _arena.spells.staff_view(row, ArenaScript.plain_staff(row.size())))


## The small game (see the file's doc): a Penta slam pressed first, then the rest, stepped until a
## swing sweeps while the slams' stand-ins stand, and a charged bolt pressed last, still winding up.
func _play() -> void:
	var spells: SpellRuntime = _arena.spells
	_arena.place_caster(0, Vector2(0.0, 0.0))
	_arena.place_caster(1, Vector2(0.0, 60.0))
	_arena.place_caster(2, Vector2(200.0, 100.0))
	_arena.place_caster(3, Vector2(300.0, -60.0))
	_build(0, 0, ["hold", "beam"])
	_build(0, 1, ["portal"])
	# (A foe's katana, the arc: a wizard's is a storm of cuts.)
	_arena.install_cards(1, 0, ["katana"], 0.0, true)
	_build(1, 1, ["bolt", "bolt", "bolt"])
	_build(2, 0, ["pulse"])
	_build(2, 2, ["charge", "bolt"])
	_build(3, 0, ["penta", "hammer"])
	spells.install_staff(_body.id, 0, spells.compile_staff([&"hammer"] as Array[StringName], ArenaScript.plain_staff(1)))
	for player in 4:
		_aim(player)
	check(_arena.cast(3, 0), "the Penta slam is pressed")
	var stand_ins := StandInView.new()
	var ready: bool = false
	for n in 120:
		if n == 10:
			check(_arena.cast(0, 0), "the beam is cast")
			check(_arena.cast(0, 1), "the portal is cast")
			check(_arena.cast(1, 0), "the swing is pressed")
			check(_arena.cast(1, 1), "a bolt is cast")
			check(_arena.cast(2, 0), "the pulse is cast")
			_arena.projectiles.set_anchor(_body.id, _body.position)
			spells.set_aim(_body.id, _body.position + Vector2(8.0, 0.0), Vector2.RIGHT, _body.position)
			check(spells.press_staff(_body.id, 0, _body.position, Vector2.RIGHT, 100.0) != SpellRuntime.REFUSED, "the body slams")
		_arena.run(STEP)
		spells.read_stand_ins(stand_ins)
		if CarrierSwing.of(spells).swing_count() > 0 and stand_ins.count > 0:
			ready = true
			break
	check(ready, "a swing sweeps while the slams' stand-ins stand")
	check(_arena.cast(2, 2), "the charged bolt is pressed")
	_arena.run(STEP)
	check(spells.is_winding(2, 2), "and winds up")
	# Its wind-up shows a lane, as its `cast_winding` cue would.
	feel.lanes().spells = spells
	feel.lanes().play(2, spells.current_tag(2, 2), spells.cooldown_left(2, 2) + STEP, Color.WHITE, 1.0)


## Seat `player`'s wizard aims right from where it stands.
func _aim(player: int) -> void:
	_arena.spells.set_aim(player, _arena._casters[player] + Vector2(8.0, 0.0), Vector2.RIGHT, _arena._casters[player])


## The runtime goes on for a third of a second or more with no hand-over: the beam's caster moves, the
## portal closes, the slams end, a second swing sweeps, the ring grows, the wind-up leaves, delays run and a
## staff is built anew.
func _go_on() -> void:
	_arena.place_caster(0, Vector2(0.0, -40.0))
	_aim(0)
	CarrierPortal.of(_arena.spells).end_actor(0)
	_build(1, 1, ["bolt", "spray", "bolt"])
	_arena.place_caster(1, Vector2(0.0, 90.0))
	_aim(1)
	# The swing staff swings again as soon as it may: a new swing, a new trail.
	var pressed: bool = false
	for n in 120:
		pressed = pressed or (n >= 12 and _arena.cast(1, 0))
		_arena.run(STEP)
		if pressed and CarrierSwing.of(_arena.spells).swing_count() > 0:
			break
	check(CarrierSwing.of(_arena.spells).swing_count() > 0, "a second swing sweeps")


## What the moved readers show now, as comparable values by part (PARTS): a frame of Feel, the HUD's
## staff rows and the look.
func _shown() -> Array:
	feel.step(FRAME)
	_hud.step_staffs()
	var shown: Array = []
	var beams: Array = []
	for shader: Shader in feel._job_beams._beam_unions:
		var union: BeamUnion = feel._job_beams._beam_unions[shader]
		for at in union.beams:
			beams.append([union.starts[at], union.ends[at], union.lengths[at], union.path_of(at)])
	shown.append(beams)
	var trails: Array = []
	trails.append(feel.swing_trails().live())
	for slot in feel.swing_trails()._born.size():
		if feel.swing_trails()._born[slot] >= 0:
			# Its key is its born and its view (`SwingTrails._key`).
			var key: int = feel.swing_trails()._born[slot]
			trails.append([key, feel.swing_trails()._turned[slot], feel.swing_trails().trail_of(key / 2, key % 2).get(&"origin")])
	shown.append(trails)
	var lane: Sprite2D = feel.lanes().sprite_of(2)
	shown.append([feel.lanes().count, lane.global_position if lane != null else Vector2.INF, (lane.material as ShaderMaterial).get_shader_parameter(&"telegraph_progress") if lane != null else -1.0])
	shown.append([feel._pulse_rings._last_count, feel._pulse_rings._last_radius.slice(0, feel._pulse_rings._last_count)])
	shown.append([feel._portal_look.gates_drawn if feel._portal_look != null else -1])
	var ins: Array = [feel.stand_ins().shown()]
	for n in feel.stand_ins().view().count:
		ins.append(feel.stand_ins().place_of(feel.stand_ins().view().id[n]))
	shown.append(ins)
	var rows: Array = []
	for pair: Array in [[0, 0], [1, 1], [2, 2]]:
		var row: Control = _hud.get_panel(pair[0]).staff_row(pair[1])
		rows.append([row.next_cast(), row.cooldown_fill(), row.is_winding()])
	shown.append(rows)
	var dir: Vector2 = _look.pose_dir()
	shown.append([dir, _look.pose_turn() if not dir.is_zero_approx() else 0.0])
	var poses: StaffPoses = _arena.spells.view.poses
	shown.append([poses.staff_form(_body.id), poses.staff_land(_body.id), poses.staff_glow(_body.id)])
	return shown


func test_detached_every_reader_shows_the_last_hand_over_whatever_the_runtime_writes() -> void:
	_play()
	var first: Array = _shown()
	check(not (first[0] as Array).is_empty(), "Feel draws the beam")
	check_equal((first[1] as Array)[0], 1, "one swing's trail")
	check((first[2] as Array)[1] != Vector2.INF, "the wind-up's lane")
	check_equal((first[3] as Array)[0], 1, "the Pulse's ring")
	check_equal((first[4] as Array)[0], 2, "the portal's two gates")
	check_equal((first[5] as Array)[0], 5, "the five slams' stand-ins")
	check_equal(((first[6] as Array)[1] as Array)[0], 1, "the HUD shows the bolt staff's second cast next")
	check(((first[6] as Array)[2] as Array)[2], "and the charged staff winding up")
	check(not ((first[7] as Array)[0] as Vector2).is_zero_approx(), "the look plays its slam's animation")
	check(float((first[8] as Array)[0]) > 0.0, "and its staff is a hammer")
	_arena.spells.detach_view()
	var held: Array = _shown()
	for at in PARTS.size():
		check(held[at] == first[at], "detached, %s show what they showed attached: %s, not %s" % [PARTS[at], first[at], held[at]])
	_go_on()
	var still: Array = _shown()
	for at in PARTS.size():
		check(still[at] == first[at], "with no hand-over, %s still show the first state (a read of the runtime itself shows the new one): %s, not %s" % [PARTS[at], first[at], still[at]])
	_arena.spells.hand_views()
	var then: Array = _shown()
	for at in PARTS.size():
		check(then[at] != first[at], "after a hand-over, %s show the new state: %s" % [PARTS[at], then[at]])
	_arena.spells.attach_view()
	var again: Array = _shown()
	for at in PARTS.size():
		check(again[at] == then[at], "attached again, %s show the runtime as it is: %s, not %s" % [PARTS[at], then[at], again[at]])


func test_attached_a_cast_outside_a_tick_shows_at_once() -> void:
	_build(0, 0, ["hold", "beam"])
	_build(2, 2, ["charge", "bolt"])
	_aim(0)
	_aim(2)
	check(_arena.cast(0, 0), "the beam is cast")
	check(_arena.cast(2, 2), "the charged bolt is pressed")
	# No step, no hand-over: the hub, a test.
	var shown: Array = _shown()
	check(not (shown[0] as Array).is_empty(), "the beam is drawn in the frame it was cast in")
	check(((shown[6] as Array)[2] as Array)[2], "and the HUD shows the wind-up")
