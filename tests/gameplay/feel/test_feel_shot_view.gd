extends "res://tests/support/suite.gd"
## Feel reads single shots through the manager's view (`ShotView`, core/projectiles/shot_view.gd;
## perf plan T4-10f), never the manager: detached (as it will be with the tick on a thread of its
## own), the manager plays on with no copy and each reader still shows the copied game; copied
## again, the game as it is now. Played through Feel, as the game does.

const BarriersScript := preload("res://gameplay/feel/barriers.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const SpellsScript := preload("res://core/spells/spells.gd")

const STEP: float = 1.0 / 60.0
const AT: Vector2 = Vector2(100.0, 60.0)
const BOUNDS: Rect2 = Rect2(0.0, 0.0, 320.0, 180.0)

var _bus: EventsScript
var _feel: FeelScript
var _shots: ProjectilesScript


func before_each() -> void:
	var registry: RegistryScript = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	_bus = own(EventsScript.new()) as EventsScript
	_feel = own(FeelScript.new()) as FeelScript
	var preset := FeelPresetScript.new()
	preset.hit_sound = &""
	_feel.events = _bus
	_feel.registry = registry
	_feel.actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	_shots = own(ProjectilesScript.new()) as ProjectilesScript
	_feel.projectiles = _shots
	_feel.drive_engine = false
	_feel.preset = preset
	root.add_child(_feel)
	_shots.events = _bus
	_shots.actors = _feel.actors
	_shots.set_bounds(BOUNDS)
	# Seat 0's actor has no body here: what follows it follows its anchor.
	_shots.set_anchor(0, AT)


func _barriers() -> BarriersScript:
	return _feel.spectacle().barriers


## Feel's frames alone: the manager is not stepped.
func _frames(count: int) -> void:
	for i in count:
		_feel.step(STEP)


## How many of the shells' motes, as written last frame, lie `radius` px from the row from
## `at - half` to `at + half` (a point with no `half`).
func _motes_round(at: Vector2, radius: float, half: Vector2 = Vector2.ZERO) -> int:
	var found: int = 0
	for row in _barriers().rows_written:
		var data: PackedFloat32Array = _barriers().row_data(row)
		var p := Vector2(data[MotesScript.ROW_X], data[MotesScript.ROW_Y])
		if absf(p.distance_to(Geometry2D.get_closest_point_to_segment(p, at - half, at + half)) - radius) <= 2.0:
			found += 1
	return found


## The shields' shells (gameplay/feel/barriers.gd): a flying shielded shot's, a shielded wall's
## capsule and a barrier's on an actor with only an anchor.
func test_the_shells_follow_the_copy_of_the_shots() -> void:
	var bolt: int = _shots.spawn(0, AT + Vector2(0.0, 60.0), Vector2(60.0, 0.0), 5.0, 3.0, ProjectilesScript.LAYER_ENEMY, 0, 0)
	_shots.set_shield(bolt, 2)
	var wall: int = _shots.spawn(0, AT + Vector2(120.0, 0.0), Vector2.ZERO, 5.0, 3.0, ProjectilesScript.LAYER_ENEMY, 0, 0, ProjectilesScript.MOTION_STILL)
	_shots.set_shield(wall, 1)
	check(_shots.set_solid(wall, Vector2.UP, 5, 6.0), "a wall of five stones")
	_bus.barrier_changed.emit(0, 1, 9.0, 0, Vector2.ZERO, 8.0)
	for i in 12:
		_shots.step(STEP)
		_feel.step(STEP)
	_shots.detach_shot_view()
	_frames(2)
	var radius: float = BarriersScript.shell_radius(3.0)
	var body_radius: float = BarriersScript.shell_radius(8.0)
	var bolt_at: Vector2 = _shots.get_position_of(bolt)
	var half: Vector2 = _shots.get_solid_half_of(wall)
	var bolt_motes: int = _barriers().motes_of_shot(bolt)
	var wall_motes: int = _barriers().motes_of_shot(wall)
	check_equal(_barriers().shown, 3, "three shells: the bolt's, the wall's, the actor's")
	check(bolt_motes > 0 and wall_motes > bolt_motes / 2 and half.length() > 5.0, "the bolt's and the wall's shells have motes (%d, %d)" % [bolt_motes, wall_motes])
	check(_motes_round(bolt_at, radius) >= bolt_motes and _motes_round(AT + Vector2(120.0, 0.0), radius, half) >= wall_motes and _motes_round(AT, body_radius) > 0, "each round what it guards")
	# The manager plays on, nothing copied: the bolt flies and gains charges, the wall ends and its
	# slot is another shot's with a shield, the anchor moves.
	_shots.set_shield(bolt, 5)
	_shots._kill(wall)
	var other: int = _shots.spawn(1, Vector2(20.0, 20.0), Vector2.ZERO, 5.0, 9.0, ProjectilesScript.LAYER_ENEMY, 0, 0, ProjectilesScript.MOTION_STILL)
	_shots.set_shield(other, 3)
	check_equal(other, wall, "the wall's slot is another shot's")
	_shots.set_anchor(0, AT + Vector2(-70.0, 30.0))
	for i in 10:
		_shots.step(STEP)
	check(_shots.get_position_of(bolt).distance_to(bolt_at) > 8.0, "the bolt flew on")
	_frames(3)
	check_equal(_barriers().shown, 3, "with no copy, the same three shells")
	check_equal(_barriers().motes_of_shot(bolt), bolt_motes, "the bolt's shell has the copy's charges")
	check_equal(_barriers().motes_of_shot(wall), wall_motes, "the wall's shell is still its own")
	check(_motes_round(bolt_at, radius) >= bolt_motes and _motes_round(AT + Vector2(120.0, 0.0), radius, half) >= wall_motes and _motes_round(AT, body_radius) > 0, "each where the copy holds what it guards")
	check_equal(_motes_round(AT + Vector2(-70.0, 30.0), body_radius), 0, "none round the anchor's new place")
	# The next copy: the game as it is now.
	_shots.shot_view.copy_from(_shots)
	_frames(12)
	check(_barriers().motes_of_shot(bolt) > bolt_motes, "copied, the bolt's shell takes its new charges up")
	check(_motes_round(_shots.get_position_of(bolt), radius) >= bolt_motes, "round the bolt where it flies now")
	check(_motes_round(AT + Vector2(-70.0, 30.0), body_radius) > 0, "the actor's shell round its anchor's new place")
	check(_motes_round(Vector2(20.0, 20.0), BarriersScript.shell_radius(9.0)) > 0, "and a shell round the shot that took the wall's slot")


## A cue's tag is the one it is handed, never read of its shot (perf plan T4-11f: whoever plays a
## shot's cue hands the tag its event had; the slot may be another shot's by now), and the stream
## of a cue the frame plays of itself starts at its caster's anchor as the copy holds it
## (`Spectacle.play_stream_part`; a cue of an event's moment: test_feel_moments.gd).
func test_a_cue_takes_the_tag_it_is_handed_and_its_casters_anchor_from_the_copy() -> void:
	var slot: int = _shots.spawn(0, AT, Vector2(40.0, 0.0), 5.0, 3.0, ProjectilesScript.LAYER_ENEMY, 0, 4242)
	_shots.detach_shot_view()
	_shots._kill(slot)
	check_equal(_shots.spawn(1, AT, Vector2.ZERO, 5.0, 3.0, ProjectilesScript.LAYER_ENEMY, 0, 777), slot, "the slot is another shot's in the manager")
	_shots.set_anchor(0, AT + Vector2(90.0, 0.0))
	var contexts: Array = _feel._job_cues._cue_contexts
	_feel.play_cue(&"blast", 0, AT, Vector2.RIGHT, 10.0, Color.WHITE, 0, ActorSeats.ActorsScript.NONE, slot)
	check_equal(contexts[0].tag, 0, "a cue handed no tag has none: its shot's slot is not read, in the copy or the manager")
	_feel.play_cue(&"blast", 0, AT, Vector2.RIGHT, 10.0, Color.WHITE, 0, ActorSeats.ActorsScript.NONE, slot, -1, 55)
	check_equal(contexts[0].tag, 55, "a tag told is kept")
	var streams: Object = _feel.spectacle().streams
	var part: Object = streams.get_script().prepare({"part": &"stream", "kind": &"dash_path", "rate": 120.0, "side": 0.0, "ahead": 0.0})
	check(not contexts[0].sent, "played outside every moment, the cue is the frame's own")
	_feel.spectacle().play_stream_part(part, contexts[0])
	check_equal(streams._last[0], AT, "a stream starts at its caster's anchor as the copy holds it")
	_shots.shot_view.copy_from(_shots)
	_feel.play_cue(&"blast", 0, AT, Vector2.RIGHT, 10.0, Color.WHITE, 0, ActorSeats.ActorsScript.NONE, slot)
	check_equal(contexts[0].tag, 0, "copied, still none: the shot there now is another's")


## The room's bounds (the split screen's void, the void's backdrop): the copy's.
func test_the_void_is_laid_round_the_copys_bounds() -> void:
	_shots.grid().add_place(BOUNDS)
	_frames(1)
	check_equal(_feel.split_screen.void_bounds, BOUNDS, "the split screen's void is the room's bounds")
	var backdrop: Rect2 = _feel._void._rect
	check(backdrop.encloses(BOUNDS), "and the backdrop lies round them")
	_shots.detach_shot_view()
	# The manager's bounds change alone (its grid and the places stand), nothing copied.
	_shots._bounds = BOUNDS.grow(500.0)
	_frames(2)
	check(_feel.split_screen.void_bounds == BOUNDS and _feel._void._rect == backdrop, "with no copy, both still the copy's bounds")
	_shots.shot_view.copy_from(_shots)
	_frames(1)
	check(_feel.split_screen.void_bounds == BOUNDS.grow(500.0) and _feel._void._rect.encloses(BOUNDS.grow(500.0)), "copied, the bounds as they are now")


## Feel with a spell runtime that has numbered no card body yet.
func _spells() -> SpellRuntime:
	var spells := own(SpellsScript.new()) as SpellRuntime
	spells.registry = _feel.registry
	spells.projectiles = _shots
	_feel.spectacle().attach(_shots, spells)
	return spells


## The still cards' bodies whose shots give off motes (gameplay/feel/still_motes.gd) are found and
## watched by the view's bodies, in the frame that finds the view's batches grown: a body numbered
## in the manager is watched from the frame after, and detached, from the frame after the copy.
func test_a_card_body_numbered_later_is_watched_once_the_view_holds_it() -> void:
	var spells: SpellRuntime = _spells()
	var still: Object = _feel.spectacle().still_motes
	var shader: Shader = spells.look_of(spells.still_mote_cards()[0], Carrier.LOOK_STILL).shader
	check(shader != null and _shots.body_of(shader) == 0 and _shots.shot_view.body_of(shader) == 0, "a still card's body, not numbered yet")
	_frames(1)
	spells.register_bodies()
	var body: int = _shots.body_of(shader)
	check(body > 0 and _shots.shot_view.body_of(shader) == body and not still.watches(body), "numbered: the view knows it at once (attached), nobody watches it yet")
	_frames(1)
	check(still.watches(body) and _shots.shot_view.body_watched(body), "the next frame finds the batches grown and watches it")
	# Detached: a body the copy does not hold is not found, and nothing of the manager is asked.
	_shots.detach_shot_view()
	var late := Shader.new()
	late.code = "shader_type canvas_item;\n// a still card numbered late\n"
	var late_body: int = _shots.register_body(late, ProjectilesScript.MESH_QUAD)
	var batches: int = _shots.shot_view.batch_count()
	_frames(2)
	check(_shots.shot_view.body_of(late) == 0 and _shots.shot_view.batch_count() == batches and _shots.batch_count() == batches + 2, "numbered in the manager, with no copy the view does not hold it")
	_shots.shot_view.watch_body(late_body, true)
	check(not _shots.shot_view.body_watched(late_body), "nor can the frame watch a body the copy does not hold")
	_shots.shot_view.copy_from(_shots)
	check(_shots.shot_view.body_of(late) == late_body and still.watches(body), "copied, the view holds it, and the bodies watched before still are")
	_shots.shot_view.watch_body(late_body, true)
	check(_shots.shot_view.body_watched(late_body), "and the frame can watch it")
	_frames(1)
	check_equal(_feel.spectacle()._batches_watched, batches + 2, "the next frame finds the batches grown and looks the still cards' bodies up again")


## The shots' art is the view's (this machine's look): Feel sets its preset's where none is set,
## and the batch nodes take it at once.
func test_the_shots_art_is_the_views() -> void:
	check(_shots.shot_view.texture == _feel.preset.bolt_texture and not ("texture" in _shots), "Feel's preset's bolt, held by the view")
	var art := PlaceholderTexture2D.new()
	root.add_child(_shots)
	check(_shots._draw_node.texture == _feel.preset.bolt_texture, "the batch nodes made after take the art set before")
	_shots.shot_view.texture = art
	check(_shots._draw_node.texture == art and _shots._still_node.texture == art, "the batch nodes take the art as it is set")
	_shots.detach_shot_view()
	_shots.shot_view.copy_from(_shots)
	check(_shots.shot_view.texture == art, "a detach and a copy leave it: it is the frame's")
