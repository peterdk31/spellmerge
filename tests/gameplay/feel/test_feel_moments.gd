extends "res://tests/support/suite.gd"
## The moments that were not moments yet (perf plan T4-11f, docs/milestones/perf-t4-11.md,
## "Moments"; gameplay/feel/README.md): what a kept call needs that a detached view cannot answer
## is handed as its event is sent.
##
## - A lane for a wind-up that ended in the tick it began (a cancel): how wide its body's pass
##   strikes and its landing are the event's (`FeelCasts._winding_moment`), so the lane laid at
##   the tick's end is the same attached and detached, where no staff winds it any more and the
##   view has no row for it.
## - A ring kept after its own cast left follows its move (`Lanes.left`, `SpellsView.carrier_goal`)
##   though its staff winds up another cast, and a tag that is not its staff's winding cast's has
##   no landing, attached as detached.
## - A cue takes its tag as handed and never reads it of its shot, and a cue of an event's moment
##   starts its stream at the moment's anchor and asks no view (tests/gameplay/feel/
##   test_feel_shot_view.gd holds the frame's own way).
##
## Mutation checks (each made by hand, 2026-12-02, and failing here): the pass not handed to
## `Lanes.play` (`_play_lane`); `Lanes.left` not called by `_on_cast_left`; the attached
## `carrier_landing` answering a tag that is not its staff's winding cast's; `play_stream_part`
## asking the view for a cue that is `sent`.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const LanesScript := preload("res://gameplay/feel/lanes.gd")
const STEP: float = 1.0 / 60.0
const FRAME: float = 0.016

var _arena: ArenaScript = null
var feel: FeelScript = null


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
	for player in 4:
		_arena.bus.player_joined.emit(player)
	_arena.bus.room_entered.emit(&"arena_01", 0)
	# The casters are the enemies' here: only their wind-ups are telegraphed.
	for player in 2:
		_arena.projectiles.actors._team[player] = ActorsScript.TEAM_ENEMIES


func after_each() -> void:
	ViewLater.holding = false
	if _arena != null:
		_arena.spells.attach_view()
		_arena.free_all()
		_arena = null


func _aim(player: int) -> void:
	_arena.spells.set_aim(player, _arena._casters[player] + Vector2(8.0, 0.0), Vector2.RIGHT, _arena._casters[player])


## Seat `player`'s staff 0 is pressed and its wind-up cancelled inside one tick, then the tick's
## end: the hand-over, the kept calls. What its lane shows, laid by its kept `cast_winding`.
func _cancelled_in_its_tick(player: int) -> Array:
	var spells: SpellRuntime = _arena.spells
	var lanes: LanesScript = feel.lanes()
	lanes.clear()
	# As the Tick: the views' calls are kept from the open to the steps' end.
	ViewLater.holding = true
	check(_arena.cast(player, 0), "seat %d's staff is pressed" % player)
	check(spells.is_winding(player, 0), "it winds up")
	spells.cancel_wind(player, 0)
	check(not spells.is_winding(player, 0), "and is cancelled in the same tick")
	spells.hand_views()
	check_equal(lanes.count, 0, "nothing is shown before the tick's end")
	ViewLater.run()
	var out: Array = [lanes.count]
	if lanes.count > 0:
		var sprite: Sprite2D = lanes._sprites[0]
		out.append_array([lanes._run[0], lanes._near[0], lanes._far[0], lanes._reach[0], lanes._ring[0], lanes._ring_at[0], sprite.region_rect, sprite.z_index, sprite.z_as_relative, sprite.visible, sprite.global_position])
	# The frames after it: it ends, as any cancelled lane.
	var frames: int = 0
	while lanes.count > 0 and frames < 120:
		feel.lanes().step(FRAME)
		frames += 1
	out.append(frames)
	return out


func test_a_dash_cancelled_in_its_tick_lays_the_same_lane_attached_and_detached() -> void:
	var spells: SpellRuntime = _arena.spells
	_arena.place_caster(1, Vector2(0.0, 80.0))
	_arena.install_cards(1, 0, ["charge", "dash"])
	_aim(1)
	var wide: float = spells.carrier_pass(spells.current_tag(1, 0), 1)
	check(wide > 0.0, "a dash strikes as wide as its body all along its way (%s)" % wide)
	var attached: Array = _cancelled_in_its_tick(1)
	check_equal(attached[0], 1, "attached, the cancelled wind-up's lane is laid at the tick's end")
	check_equal(attached[2], minf(wide, LanesScript.LANE_MOST), "as wide as its body's pass")
	check(int(attached.back()) >= 1, "and it goes in the frames after (it never opened: %s)" % [attached.back()])
	spells.detach_view()
	spells.hand_views()
	check_equal(spells.view.carrier_pass(spells.current_tag(1, 0), 1), 0.0, "detached, the view has no row for a cast no staff winds")
	var detached: Array = _cancelled_in_its_tick(1)
	check_equal(detached, attached, "detached, the lane is the same: its pass was handed as its wind-up was sent")


func test_a_leap_cancelled_in_its_tick_shows_the_same_attached_and_detached() -> void:
	var spells: SpellRuntime = _arena.spells
	_arena.install_cards(0, 0, ["charge", "leap"])
	_aim(0)
	var attached: Array = _cancelled_in_its_tick(0)
	spells.detach_view()
	spells.hand_views()
	var detached: Array = _cancelled_in_its_tick(0)
	check_equal(detached, attached, "detached, a cancelled leap's ring is as attached: %s" % [attached])
	check(float(attached[5]) > 0.0 if attached.size() > 5 else false, "its ring was laid from the landing its wind-up's event handed (%s)" % [attached])


## A leap pressed and stepped until it has left its staff and its caster is in the air. Its tag.
func _leap_in_the_air() -> int:
	var spells: SpellRuntime = _arena.spells
	_arena.install_cards(0, 0, ["charge", "leap", "charge", "bolt"])
	_aim(0)
	var tag: int = spells.current_tag(0, 0)
	check(_arena.cast(0, 0), "the leap is pressed")
	feel.lanes().step(FRAME)
	check(feel.lanes().ring_of(0).z > 0.0 or feel.lanes().feet_ring_of(0).z > 0.0, "its ring is shown while it winds up")
	for n in 240:
		_arena.run(STEP)
		feel.lanes().step(FRAME)
		if not spells.is_winding(0, 0):
			break
	check(not spells.is_winding(0, 0) and spells.carrier_landing(tag, 0).z > 0.0, "it left: its ring is on its move's goal")
	return tag


## The staff of row `index` winds up its next cast, by hand (in a game a staff's next press is
## refused while its caster is in the air: the view and the lanes must be right whatever winds).
func _wind_by_hand(index: int) -> void:
	var spells: SpellRuntime = _arena.spells
	spells._wind_due[index] = spells._clock + 5.0
	spells._winding += 1


func test_a_tag_that_is_not_its_staffs_winding_casts_has_no_landing_either_way() -> void:
	var spells: SpellRuntime = _arena.spells
	var view: SpellsView = spells.view
	var tag: int = _leap_in_the_air()
	var goal: Vector3 = spells.carrier_landing(tag, 0)
	check_equal(view.carrier_goal(tag, 0), goal, "attached, the ring's goal is its move's")
	_wind_by_hand(0)
	check(spells.is_winding(0, 0) and spells._job_casts.winding_tag(0) != tag, "its staff winds up another cast")
	check_equal(view.carrier_landing(tag, 0), Vector3.ZERO, "attached, the leap's tag is not the winding cast's: no landing")
	check_equal(view.carrier_goal(tag, 0), goal, "and its goal is still its move's")
	spells.detach_view()
	spells.hand_views()
	check_equal(view.carrier_landing(tag, 0), Vector3.ZERO, "detached, the same: no row for its tag")
	check_equal(view.carrier_goal(tag, 0), goal, "and the same goal")


func test_a_ring_whose_cast_left_follows_its_move_through_its_staffs_next_wind_up() -> void:
	var spells: SpellRuntime = _arena.spells
	var lanes: LanesScript = feel.lanes()
	for detached: bool in [false, true]:
		var way: String = "detached" if detached else "attached"
		_arena.place_caster(0, Vector2.ZERO)
		var tag: int = _leap_in_the_air()
		var goal: Vector3 = spells.carrier_landing(tag, 0)
		if detached:
			spells.detach_view()
			spells.hand_views()
		lanes.step(FRAME)
		check_equal(lanes.ring_of(0).z, goal.z, "%s: the leap's ring stays while its caster is in the air" % way)
		check_equal(lanes._left[lanes._at_of(0)], 1, "%s: its own cast has left (its `cast_left`)" % way)
		_wind_by_hand(0)
		spells.hand_views()
		for n in 6:
			lanes.step(FRAME)
		check_equal(lanes.ring_of(0).z, goal.z, "%s: it stays through its staff's next wind-up, on its move's goal" % way)
		check_equal(lanes.feet_ring_of(0).z, 0.0, "%s: and is no ring round its feet" % way)
		var material: ShaderMaterial = lanes.sprite_of(0).material as ShaderMaterial
		check_equal(material.get_shader_parameter(&"telegraph_progress"), 1.0, "%s: whole, not the next wind-up's progress" % way)
		spells.attach_view()
		spells.clear()
		lanes.clear()


func test_a_cue_of_a_moment_starts_its_stream_at_the_moments_anchor_and_asks_no_view() -> void:
	var shots: Node = _arena.projectiles
	var streams: Object = feel.spectacle().streams
	var part: Object = streams.get_script().prepare({"part": &"stream", "kind": &"dash_path", "rate": 120.0, "side": 0.0, "ahead": 0.0})
	var contexts: Array = feel._job_cues._cue_contexts
	var at := Vector2(40.0, 40.0)
	shots.set_anchor(0, at)
	shots.call(&"detach_shot_view")
	shots.shot_view.copy_from(shots)
	# The caster moves on in the steps; the view holds the last hand-over.
	shots.set_anchor(0, at + Vector2(90.0, 0.0))
	feel._job_cues.begin_moment(0, 0, Vector2.INF, at + Vector2(90.0, 0.0))
	feel.play_cue(&"blast", 0, at, Vector2.RIGHT, 10.0)
	check(contexts[0].sent, "a cue played in its caster's moment is of that event")
	feel.spectacle().play_stream_part(part, contexts[0])
	check_equal(streams._last[0], at + Vector2(90.0, 0.0), "its stream starts where its caster was as the event was sent, not where the view holds it")
	streams.clear()
	# A caster with no anchor as its event was sent starts no stream: the view is not asked.
	feel._job_cues.begin_moment(0, 0, Vector2.INF, Vector2.INF)
	feel.play_cue(&"blast", 0, at, Vector2.RIGHT, 10.0)
	feel.spectacle().play_stream_part(part, contexts[0])
	check(not streams.is_streaming(0), "with no anchor in its moment a cue starts no stream")
	feel._job_cues.end_moment()
	# The frame's own cue (no event): the view, as it holds it.
	feel.play_cue(&"blast", 0, at, Vector2.RIGHT, 10.0)
	check(not contexts[0].sent, "a cue played outside every moment is the frame's own")
	feel.spectacle().play_stream_part(part, contexts[0])
	check_equal(streams._last[0], at, "its stream starts at its caster's anchor as the view holds it")
	shots.call(&"attach_shot_view")


func test_a_seats_cast_moment_ends_with_its_cue() -> void:
	var body := Node2D.new()
	body.position = Vector2(50.0, 50.0)
	root.add_child(body)
	var cast_at := Vector2(50.0, 50.0)
	feel._job_casts._on_spell_cast(0, &"blast", cast_at, Vector2.RIGHT, 0, Color.WHITE, 0, body.get_instance_id(), cast_at, cast_at)
	check_equal(feel._moment_caster, ActorsScript.NONE, "the cast's moment is over once its cue is played")
	# The body walks on; a cue of the same actor played outside a moment reads where it is now.
	body.position = Vector2(90.0, 50.0)
	check(not feel._moment_place.is_finite(), "no place of the cast is kept")
	check(feel._place_now(body) != cast_at, "a flash following the body sits from where it is, not where it cast")
	feel.play_cue(&"blast", 0, body.position, Vector2.RIGHT, 10.0)
	check(not feel._job_cues._cue_contexts[0].sent, "a cue played after the cast outside a moment is the frame's own")
	body.free()
