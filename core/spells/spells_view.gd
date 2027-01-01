class_name SpellsView
extends RefCounted
## What the views read of the spell runtime's live state (perf plan change 4, T4-10e:
## docs/milestones/perf-plan.md; the owner's decision of 2026-12-01, a copy by object). Feel, the
## HUD and the bodies' looks ask it, never the runtime, its carriers or its jobs, so a tick on a
## thread of its own can write the runtime while a frame is drawn. The runtime holds its one view
## (`SpellRuntime.view`); the simulation keeps reading the runtime.
##
## What it answers:
##
## - **The carriers a view draws**, each one typed thing: the beams' and the swings' rows
##   (`beams`, a `BeamView`; `swings`, a `SwingView`), the claws' rakes as swing trails (`rakes`, a
##   `SwingView` of their own, `CarrierClaws.read_view`) and the flurries' cuts (`cuts`,
##   `CarrierFlurry.read_view`), the Pulse's rings (`pulses`, a `PulseView`),
##   the lobs in the air (`lobs`, a `LobView`), the thunderbolts (`bolts`, a `ThunderboltView`), the bells (`bells`, a `BellView`), the saw discs rolling (`saws`, a `SawView`), the ropes a weaving whip has out (`ropes`, a `RopeView`), the balls smashes have out (`smashes`, a `SmashView`),
##   the wisps (`wisps`, a `WispView`), the arcs between fenced shots (`fences`, a `FenceView`),
##   the open portals (`portals`, a `PortalView`) and the swings and slams no staff holds
##   (`stand_ins`, a `StandInView`).
## - **The staffs' numbers**, by actor and staff, under the runtime's own names: `is_winding`,
##   `cooldown_left`, `cast_index`, `firing_cast`, `staff_of`; an actor's aim, `aim_origin_of` and
##   `aim_of`; and the body a seat's HUD is about, `shown_of_seat` (the actor table's view's).
## - **The staff animations**, `poses` (a `StaffPoses`: a look's `look_row`, a staff's form).
## - **A spell by its tag**, `profile` and `cards_of` (what a hit's motes, marks and colours read),
##   and what a telegraph's lane asks of it alone: `carrier_reach`, `carrier_radius`,
##   `carrier_lane`, `carrier_pass_length` (perf plan T4-10f), `carrier_lands_on_target`; and of
##   its caster's body too, `carrier_pass` (a dash's width) and `carrier_landing` (a leap's ring),
##   which the runtime works out for the casts winding up as it hands over (T4-10g: "The lanes'
##   body" below).
##
## Two ways:
##
##     attached  (today, and the web for good) every answer is the runtime's as it is asked: the
##               staffs' arrays and the beams' and swings' columns ARE the runtime's own (shared,
##               nothing copied), the rings, the portals and the stand-ins are read into their view
##               as a frame asks (as they were), and `poses` is the runtime's. A cast made outside
##               a tick shows at once.
##     detached  (`SpellRuntime.detach_view`; for the tick's thread, perf plan T4-11) every array
##               is this view's own, the three typed views hold what they were last filled with and
##               `poses` is a second `StaffPoses` (`StaffPosesSeen`), all filled by `hand` and by
##               nothing else: a frame reads what the last hand-over held, whatever the runtime's
##               steps wrote since.
##
## `hand` is the hand-over: the Tick calls it at each tick's end (`SimArea.hands_views`), and the
## runtime where its state changes outside the steps (`clear`, a run's start, a snapshot restored).
## It fills each array in place (`clear` and `append_array`: `duplicate()` would share its buffer
## until a write; each gives back and takes one buffer a copy, which only a native copy would not,
## perf plan T4-11). A spell, a compiled staff and an animation's keys are shared, not copied: they
## never change once compiled. The spells by tag (a dictionary the steps write) are copied only
## after the runtime wrote them (a build begun or erased: `SpellRuntime._profile_edits`), so a
## tick that builds nothing copies none.
##
## **The lanes' body** (T4-10g). A telegraph's lane asks three things of its caster's body: how wide
## a dash's pass strikes (`carrier_pass`: the body's reach) and where a leap sets it down
## (`carrier_landing`: its anchor, its aim, the room's walls, then its move's goal). Attached both
## are the runtime's answers as asked. Detached the runtime's are taken at the hand-over, for what
## the runtime itself knows is winding up (never a list the frame wrote): a row for each staff
## winding a cast with a pass or a landing (`_wound`, by its tag: few, and none while nothing
## winds), and the moves' goals (`CasterMoves.move_goal`) for a leap that has left. So a lane's
## `is_winding` and its landing are of one hand-over. A tag that is not its staff's winding cast's
## (a lane kept through another cast's wind-up of its staff) has no row: no pass, no landing.
##
## What it does not answer is asked of the runtime still, and
## tests/core/test_view_reads_spells.gd holds each by file: what never changes (a card's name, icon
## and look, `look_of`, `component_*`, `staff_view`: content) and the moments (read in the steps,
## as an event is sent).
##
## A view with no runtime (`SpellsView.new()`, a test's stand-in for Spells) holds what the test
## puts in its typed views and answers the staffs' questions with "nothing".

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The runtime's arrays by actor and staff, and by actor, that the views read, by the runtime's names.
const SIM: Array[StringName] = [&"_cooldown", &"_wind_due", &"_cursor", &"_installed", &"_aim_origin", &"_aim_dir", &"_aim_seen", &"_ray_most", &"_cast_count", &"_stands"]

## True while this view holds copies of its own (see the class doc).
var detached: bool = false
## The staff animations as the views read them: the runtime's (attached) or this view's copy
## (detached). A plain member, since a look reads it for every body every frame.
var poses: StaffPoses = null

var _rt: SpellRuntime = null
var _cooldown: PackedFloat32Array
var _wind_due: PackedFloat64Array
var _cursor: PackedInt32Array
var _installed: Array[CompiledStaff]
var _aim_origin: PackedVector2Array
var _aim_dir: PackedVector2Array
var _aim_seen: PackedByteArray
var _ray_most: PackedFloat64Array
var _stands: Dictionary[int, Vector4]
var _cast_count: PackedInt32Array
## The spells by tag (`SpellRuntime._profiles`): the runtime's own dictionary attached, a copy
## detached, taken again when the runtime's count of its writes is not `_profiles_at`.
var _profiles: Dictionary
var _profiles_at: int = -1
var _beams: BeamView = BeamView.new()
var _swings: SwingView = SwingView.new()
var _rakes: SwingView = SwingView.new()
var _cuts: SwingView = SwingView.new()
var _pulses: PulseView = PulseView.new()
var _portals: PortalView = PortalView.new()
var _lobs: LobView = LobView.new()
var _bolts: ThunderboltView = ThunderboltView.new()
var _bells: BellView = BellView.new()
var _saws: SawView = SawView.new()
var _ropes: RopeView = RopeView.new()
var _smashes: SmashView = SmashView.new()
var _wisps: WispView = WispView.new()
var _fences: FenceView = FenceView.new()
var _stand_ins: StandInView = StandInView.new()
## Detached, the staffs winding a cast with a pass or a landing as the last hand-over found them
## (the first `_wound` of each list): the cast's tag, its landing (`SpellRuntime.carrier_landing`),
## and its pass (`carrier_pass`). The lists only grow.
var _wound: int = 0
var _wound_tag: PackedInt64Array = PackedInt64Array()
var _wound_landing: PackedVector3Array = PackedVector3Array()
var _wound_pass: PackedFloat32Array = PackedFloat32Array()
## Detached, where each actor's move under way goes (`CasterMoves.move_goal`).
var _move_goal: PackedVector2Array = PackedVector2Array()
## The carriers read, found once (`link`): the runtime keeps the same ones for good.
var _beam_rows: CarrierBeam = null
var _swing_rows: CarrierSwing = null
var _claw_rows: CarrierClaws = null
var _flurry_rows: CarrierFlurry = null
var _pulse_rows: CarrierPulse = null
var _portal_rows: CarrierPortal = null
var _lob_rows: CarrierLob = null
var _bolt_rows: CarrierThunderbolt = null
var _bell_rows: CarrierBell = null
var _saw_rows: CarrierSaw = null
var _rope_rows: CarrierWhipWaves = null
var _smash_rows: CarrierSmash = null
var _wisp_rows: CarrierWisps = null
## The copy `poses` is while detached (made once).
var _poses_seen: StaffPosesSeen = null
## The back view (perf plan T4-11l, the Tick's threaded mode): a detached view of the same runtime that
## the tick's thread fills at its steps' end (`hand_back`), whose members this one trades with at the
## close (`trade`). Readers keep this object; only what it holds changes. Made at its first use.
var _back: SpellsView = null


func _init(runtime: SpellRuntime = null) -> void:
	_rt = runtime
	if runtime == null:
		# A test's stand-in: nothing winds, nothing aims.
		detached = true
		return
	link()


## The view of `spells` (what a view area holds as its Spells): a runtime's own, or the one a test's
## stand-in keeps in a member `view`; null for none.
static func of(spells: Object) -> SpellsView:
	var runtime: SpellRuntime = spells as SpellRuntime
	if runtime != null:
		return runtime.view
	return spells.get(&"view") as SpellsView if spells != null else null


## What answers the staffs' questions (`is_winding`, `cooldown_left`, `aim_of`...) for a view area
## that holds `spells`: a runtime's view, else `spells` itself (a test's stand-in, which answers
## them by the same names); null for none.
static func seen_of(spells: Object) -> Object:
	var runtime: SpellRuntime = spells as SpellRuntime
	return runtime.view if runtime != null else spells


## Where `actor`'s staff `staff` casts from and which way (`cast_origin_of`, `cast_way_of`), asked of what `seen_of`
## gave; a stand-in that knows no staff that stands apart answers with its caster's staff tip and aim.
static func cast_from(seen: Object, actor: int, staff: int) -> Vector2:
	return seen.call(&"cast_origin_of", actor, staff) if seen.has_method(&"cast_origin_of") else seen.call(&"aim_origin_of", actor)


static func cast_along(seen: Object, actor: int, staff: int) -> Vector2:
	return seen.call(&"cast_way_of", actor, staff) if seen.has_method(&"cast_way_of") else seen.call(&"aim_of", actor)


## Attached: every array is the runtime's own again (after the runtime's were set anew: a snapshot
## restored, a run's start) and `poses` the runtime's. Nothing for a detached view, which holds its
## copies.
func link() -> void:
	if _rt == null:
		return
	_beam_rows = CarrierBeam.of(_rt)
	_swing_rows = CarrierSwing.of(_rt)
	_claw_rows = CarrierClaws.of(_rt)
	_flurry_rows = CarrierFlurry.of(_rt)
	_pulse_rows = CarrierPulse.of(_rt)
	_portal_rows = CarrierPortal.of(_rt)
	_lob_rows = CarrierLob.of(_rt)
	_bolt_rows = CarrierThunderbolt.of(_rt)
	_bell_rows = CarrierBell.of(_rt)
	_saw_rows = CarrierSaw.of(_rt)
	_rope_rows = CarrierWhipWaves.of(_rt)
	_smash_rows = CarrierSmash.of(_rt)
	_wisp_rows = CarrierWisps.of(_rt)
	# What the runtime holds may be other arrays and another dictionary now: the next hand-over
	# copies the spells by tag whatever its count says, and the animations' lists whatever theirs.
	_profiles_at = -1
	if _poses_seen != null:
		_poses_seen.forget_lists()
	if _back != null:
		_back.link()
	if detached:
		return
	for name in SIM:
		set(name, _rt.get(name))
	_profiles = _rt._profiles
	poses = _rt.poses()


## Detached from now on: arrays of its own, holding the runtime as it is.
func detach() -> void:
	if detached or _rt == null:
		return
	detached = true
	for name in SIM:
		# A new array (or dictionary) of the runtime's type, emptied: `duplicate()` alone shares its buffer until a write.
		var own: Variant = _rt.get(name).duplicate()
		own.clear()
		set(name, own)
	_profiles = {}
	_profiles_at = -1
	_move_goal = PackedVector2Array()
	_wound = 0
	_beams.hold_own()
	_swings.hold_own()
	_rakes.hold_own()
	_cuts.hold_own()
	if _poses_seen == null:
		_poses_seen = StaffPosesSeen.new()
	poses = _poses_seen
	hand()


## Attached again: the runtime's own arrays (tests; the game never goes back).
func attach() -> void:
	if _rt == null:
		return
	detached = false
	_back = null
	link()


## A detached view takes the runtime as it is now (the tick's end, `SpellRuntime.hand_views`): each
## array filled in place. Nothing for an attached view, which is the runtime's.
func hand() -> void:
	assert(not SimDoors.watched or SimDoors.handed(&"SpellsView.hand"))
	if not detached or _rt == null:
		return
	_cooldown.clear()
	_cooldown.append_array(_rt._cooldown)
	_wind_due.clear()
	_wind_due.append_array(_rt._wind_due)
	_cursor.clear()
	_cursor.append_array(_rt._cursor)
	_installed.assign(_rt._installed)
	_take_aims()
	_ray_most.clear()
	_ray_most.append_array(_rt._ray_most)
	_cast_count.clear()
	_cast_count.append_array(_rt._cast_count)
	if _profiles_at != _rt._profile_edits:
		_profiles_at = _rt._profile_edits
		_profiles.clear()
		_profiles.merge(_rt._profiles)
	if _beam_rows != null:
		_beam_rows.read_view(_beams, true)
	if _swing_rows != null:
		_swing_rows.read_view(_swings, true)
	if _claw_rows != null:
		_claw_rows.read_view(_rakes)
	if _flurry_rows != null:
		_flurry_rows.read_view(_cuts)
	if _pulse_rows != null:
		_pulse_rows.read_view(_pulses)
	if _portal_rows != null:
		_portal_rows.read_view(_portals)
	if _lob_rows != null:
		_lob_rows.read_view(_lobs)
	if _bolt_rows != null:
		_bolt_rows.read_view(_bolts)
	if _bell_rows != null:
		_bell_rows.read_view(_bells)
	if _saw_rows != null:
		_saw_rows.read_view(_saws)
	if _rope_rows != null:
		_rope_rows.read_view(_ropes)
	if _smash_rows != null:
		_smash_rows.read_view(_smashes)
	if _wisp_rows != null:
		_wisp_rows.read_view(_wisps)
	_rt._fences.read_view(_fences)
	_rt.read_stand_ins(_stand_ins)
	_poses_seen.copy_from(_rt.poses(), _rt._clock, _rt._aim_dir)
	_move_goal.clear()
	_move_goal.append_array(_rt._moves.move_goal)
	_hand_wound()


## After a laying (`SpellRuntime.hand_laid`): only where each actor aims, which a prop that took an actor id
## or gave one back changed.
func hand_aims() -> void:
	if detached and _rt != null:
		_take_aims()
		_poses_seen.take_aims(_rt._aim_dir)


func _take_aims() -> void:
	_aim_origin.clear()
	_aim_origin.append_array(_rt._aim_origin)
	_aim_dir.clear()
	_aim_dir.append_array(_rt._aim_dir)
	_aim_seen.clear()
	_aim_seen.append_array(_rt._aim_seen)
	if not _stands.is_empty() or not _rt._stands.is_empty():
		_stands.clear()
		_stands.merge(_rt._stands)


## The back view takes the runtime as it is now (perf plan T4-11l: the tick's thread, at its steps'
## end; `SpellRuntime.hand_back_views`): `hand`, into the back view, made detached at its first use.
## Nothing for an attached view.
func hand_back() -> void:
	if not detached or _rt == null:
		return
	if _back == null:
		_back = SpellsView.new(_rt)
		_back.detach()
	else:
		_back.hand()


## The back view written by `hand_back` is put in front (the close, on the main thread with the
## tick's thread parked): every member the hand-over fills trades places with the back view's, so
## this object holds the new tick and the back one the last (which its next `hand` overwrites, its
## spells by tag and its animations' lists by their own counters). Nothing is copied. With no back
## view yet, a hand-over.
func trade() -> void:
	if _back == null or not detached:
		hand()
		return
	var b: SpellsView = _back
	var held_poses: StaffPoses = poses
	poses = b.poses
	b.poses = held_poses
	var cooldown: PackedFloat32Array = _cooldown
	_cooldown = b._cooldown
	b._cooldown = cooldown
	var wind_due: PackedFloat64Array = _wind_due
	_wind_due = b._wind_due
	b._wind_due = wind_due
	var cursor: PackedInt32Array = _cursor
	_cursor = b._cursor
	b._cursor = cursor
	var installed: Array[CompiledStaff] = _installed
	_installed = b._installed
	b._installed = installed
	var ray_most: PackedFloat64Array = _ray_most
	_ray_most = b._ray_most
	b._ray_most = ray_most
	var aim_origin: PackedVector2Array = _aim_origin
	_aim_origin = b._aim_origin
	b._aim_origin = aim_origin
	var aim_dir: PackedVector2Array = _aim_dir
	_aim_dir = b._aim_dir
	b._aim_dir = aim_dir
	var aim_seen: PackedByteArray = _aim_seen
	_aim_seen = b._aim_seen
	b._aim_seen = aim_seen
	var stands: Dictionary[int, Vector4] = _stands
	_stands = b._stands
	b._stands = stands
	var cast_count: PackedInt32Array = _cast_count
	_cast_count = b._cast_count
	b._cast_count = cast_count
	var profiles: Dictionary = _profiles
	_profiles = b._profiles
	b._profiles = profiles
	var profiles_at: int = _profiles_at
	_profiles_at = b._profiles_at
	b._profiles_at = profiles_at
	var beams: BeamView = _beams
	_beams = b._beams
	b._beams = beams
	var swings: SwingView = _swings
	_swings = b._swings
	b._swings = swings
	var rakes: SwingView = _rakes
	_rakes = b._rakes
	b._rakes = rakes
	var cuts: SwingView = _cuts
	_cuts = b._cuts
	b._cuts = cuts
	var pulses: PulseView = _pulses
	_pulses = b._pulses
	b._pulses = pulses
	var portals: PortalView = _portals
	_portals = b._portals
	b._portals = portals
	var lobs: LobView = _lobs
	_lobs = b._lobs
	b._lobs = lobs
	var bolts: ThunderboltView = _bolts
	_bolts = b._bolts
	b._bolts = bolts
	var bells: BellView = _bells
	_bells = b._bells
	b._bells = bells
	var saws: SawView = _saws
	_saws = b._saws
	b._saws = saws
	var ropes_out: RopeView = _ropes
	_ropes = b._ropes
	b._ropes = ropes_out
	var smashes_out: SmashView = _smashes
	_smashes = b._smashes
	b._smashes = smashes_out
	var wisps: WispView = _wisps
	_wisps = b._wisps
	b._wisps = wisps
	var fences: FenceView = _fences
	_fences = b._fences
	b._fences = fences
	var stand_ins: StandInView = _stand_ins
	_stand_ins = b._stand_ins
	b._stand_ins = stand_ins
	var wound: int = _wound
	_wound = b._wound
	b._wound = wound
	var wound_tag: PackedInt64Array = _wound_tag
	_wound_tag = b._wound_tag
	b._wound_tag = wound_tag
	var wound_landing: PackedVector3Array = _wound_landing
	_wound_landing = b._wound_landing
	b._wound_landing = wound_landing
	var wound_pass: PackedFloat32Array = _wound_pass
	_wound_pass = b._wound_pass
	b._wound_pass = wound_pass
	var move_goal: PackedVector2Array = _move_goal
	_move_goal = b._move_goal
	b._move_goal = move_goal
	var poses_seen: StaffPosesSeen = _poses_seen
	_poses_seen = b._poses_seen
	b._poses_seen = poses_seen


## The lanes' body (see the class doc): a row for each staff winding a cast that has a pass or a
## landing, as the runtime answers now. Nothing is looked at while nothing winds.
func _hand_wound() -> void:
	_wound = 0
	if _rt._winding <= 0:
		return
	# The wind-ups as just copied (`hand`), read here rather than through the runtime row by row.
	var due: PackedFloat64Array = _wind_due
	var casts: SpellCasts = _rt._job_casts
	for index in _rt._cooldown_rows:
		if due[index] == INF:
			continue
		var tag: int = casts.winding_tag(index)
		if tag < 0:
			continue
		@warning_ignore("integer_division")
		var actor: int = index / SpellLimits.STAFFS
		var marks: Vector4 = _rt.carrier_wound(tag, actor)
		var landing := Vector3(marks.x, marks.y, marks.z)
		var wide: float = marks.w
		if landing.z <= 0.0 and wide <= 0.0:
			continue
		if _wound >= _wound_tag.size():
			_wound_tag.resize(_wound + 8)
			_wound_landing.resize(_wound + 8)
			_wound_pass.resize(_wound + 8)
		_wound_tag[_wound] = tag
		_wound_landing[_wound] = landing
		_wound_pass[_wound] = wide
		_wound += 1


# --- The carriers a view draws ---------------------------------------------------------

## The beams' rows now (attached: the carrier's own columns, taken as asked) or as the last
## hand-over held them (detached). Read it when asked; it changes with the next ask or hand-over.
func beams() -> BeamView:
	if not detached and _beam_rows != null:
		_beam_rows.read_view(_beams, false)
	return _beams


## The swings' rows, as `beams`.
func swings() -> SwingView:
	if not detached and _swing_rows != null:
		_swing_rows.read_view(_swings, false)
	return _swings


## The claws' rakes, a swing trail each (`CarrierClaws.read_view`): read now (attached), or as the
## last hand-over held them.
func rakes() -> SwingView:
	if not detached and _claw_rows != null:
		_claw_rows.read_view(_rakes)
	return _rakes


## The flurries' cuts, a swing trail each (`CarrierFlurry.read_view`), as `rakes`.
func cuts() -> SwingView:
	if not detached and _flurry_rows != null:
		_flurry_rows.read_view(_cuts)
	return _cuts


## The Pulse's live rings: read now (attached), or as the last hand-over held them.
func pulses() -> PulseView:
	if not detached and _pulse_rows != null:
		_pulse_rows.read_view(_pulses)
	return _pulses


## The open portals and their gates: read now (attached), or as the last hand-over held them.
func portals() -> PortalView:
	if not detached and _portal_rows != null:
		_portal_rows.read_view(_portals)
	return _portals


## The lobs in the air: read now (attached), or as the last hand-over held them.
func lobs() -> LobView:
	if not detached and _lob_rows != null:
		_lob_rows.read_view(_lobs)
	return _lobs


## The thunderbolts: read now (attached), or as the last hand-over held them.
func bolts() -> ThunderboltView:
	if not detached and _bolt_rows != null:
		_bolt_rows.read_view(_bolts)
	return _bolts


## The bells: read now (attached), or as the last hand-over held them.
func bells() -> BellView:
	if not detached and _bell_rows != null:
		_bell_rows.read_view(_bells)
	return _bells


## The saw discs rolling: read now (attached), or as the last hand-over held them.
func saws() -> SawView:
	if not detached and _saw_rows != null:
		_saw_rows.read_view(_saws)
	return _saws


## The ropes a weaving whip has out: read now (attached), or as the last hand-over held them.
func ropes() -> RopeView:
	if not detached and _rope_rows != null:
		_rope_rows.read_view(_ropes)
	return _ropes


## The balls smashes have out: read now (attached), or as the last hand-over held them.
func smashes() -> SmashView:
	if not detached and _smash_rows != null:
		_smash_rows.read_view(_smashes)
	return _smashes
## The wisps: read now (attached), or as the last hand-over held them.
func wisps() -> WispView:
	if not detached and _wisp_rows != null:
		_wisp_rows.read_view(_wisps)
	return _wisps


## The arcs between fenced shots: read now (attached), or as the last hand-over held them.
func fences() -> FenceView:
	if not detached and _rt != null:
		_rt._fences.read_view(_fences)
	return _fences


## The swings and slams no staff holds (`SpellRuntime.read_stand_ins`): read now (attached), or as
## the last hand-over held them.
func stand_ins() -> StandInView:
	if not detached:
		_rt.read_stand_ins(_stand_ins)
	return _stand_ins


# --- The staffs' numbers ------------------------------------------------------------------

## `SpellRuntime.is_winding`.
func is_winding(actor: int, staff: int) -> bool:
	return _in_range(actor, staff) and _wind_due[actor * SpellLimits.STAFFS + staff] != INF


## `SpellRuntime.cooldown_left`.
func cooldown_left(actor: int, staff: int) -> float:
	return _cooldown[actor * SpellLimits.STAFFS + staff] if _in_range(actor, staff) else 0.0


## The seconds staff `staff` still rests after the last cast of its row (0: it does not): its cooldown while it stands
## at its first cast again and winds none up.
func rest_left(actor: int, staff: int) -> float:
	return cooldown_left(actor, staff) if cast_index(actor, staff) == 0 and not is_winding(actor, staff) else 0.0


## `SpellRuntime.cast_index`.
func cast_index(actor: int, staff: int) -> int:
	return _cursor[actor * SpellLimits.STAFFS + staff] if _in_range(actor, staff) else 0


## `SpellRuntime.firing_cast`: worked out here from the staff and its cursor as this view holds
## them, with the mana the HUD has now.
func firing_cast(actor: int, staff: int, mana: float) -> int:
	if not _in_range(actor, staff):
		return -1
	var index: int = actor * SpellLimits.STAFFS + staff
	return SpellCasts.firing_of(_installed[index], _cursor[index], mana)


## `SpellRuntime.staff_of`.
func staff_of(actor: int, staff: int) -> StaffBase:
	if not _in_range(actor, staff):
		return null
	var compiled: CompiledStaff = _installed[actor * SpellLimits.STAFFS + staff]
	return compiled.staff if compiled != null else null


## `SpellRuntime.profile`: the spell registered under `tag`, or null when its generation is gone.
func profile(tag: int) -> CompiledSpell:
	return _profiles.get(tag)


## `SpellRuntime.cards_of`. A new array each call.
func cards_of(tag: int) -> Array[StringName]:
	return SpellViews.cards_in(_profiles.get(tag))


## What a telegraph's lane asks of the spell under `tag` (`SpellRuntime.carrier_reach`,
## `carrier_radius`, `carrier_lane`, `carrier_pass_length`; perf plan T4-10f): how far it reaches,
## how wide it strikes, how wide at its far end, and how far it moves its caster. Each is its
## carrier's answer about the compiled spell alone (a carrier is the runtime's for good, and a
## compiled spell never changes), so nothing of the live state is read.
func carrier_reach(tag: int) -> float:
	var spell: CompiledSpell = _profiles.get(tag)
	if spell == null or _rt == null:
		return 0.0
	var reach: float = _rt._carrier_of(spell).reach_of(spell)
	# What its caster lets its beams reach (`Spells.set_ray_most`).
	var caster: int = SpellTag.caster_of(tag)
	return minf(reach, _ray_most[caster]) if spell.carrier == &"beam" and caster >= 0 and caster < _ray_most.size() else reach


func carrier_radius(tag: int) -> float:
	var spell: CompiledSpell = _profiles.get(tag)
	return _rt._carrier_of(spell).hit_radius(spell) if spell != null and _rt != null else 0.0


func carrier_lane(tag: int) -> float:
	var spell: CompiledSpell = _profiles.get(tag)
	return _rt._carrier_of(spell).lane_radius(spell) if spell != null and _rt != null else 0.0


func carrier_pass_length(tag: int) -> float:
	var spell: CompiledSpell = _profiles.get(tag)
	return _rt._carrier_of(spell).pass_length(spell) if spell != null and _rt != null else 0.0


## True when the cast under `tag` comes down from the sky (`CarrierTraits.SKY`: a thunderbolt, a bell): its
## telegraph's ring gathers a cloud's shadow (`lanes.gd`). Of the compiled spell alone.
func carrier_from_sky(tag: int) -> bool:
	var spell: CompiledSpell = _profiles.get(tag)
	return spell != null and spell.has_trait(CarrierTraits.SKY)


## True when the caster of the cast under `tag` strikes with itself and shows its own landing (`StaffBase.lands_itself`):
## its telegraph's lane is gone as that comes down (`lanes.gd`). Of the compiled spell alone.
func carrier_lands_itself(tag: int) -> bool:
	var spell: CompiledSpell = _profiles.get(tag)
	return spell != null and spell.lands_itself


## True when the cast under `tag` sets its caster down where only its leaving picks
## (`Carrier.lands_on_target`: a homing leap): a telegraph's ring marks no landing while it winds up
## (`lanes.gd`). Its carrier's answer about the compiled spell alone, as those above.
func carrier_lands_on_target(tag: int) -> bool:
	var spell: CompiledSpell = _profiles.get(tag)
	return _rt._carrier_of(spell).lands_on_target(spell) if spell != null and _rt != null else false


## How wide the cast `tag` of `actor`'s body strikes either side of its way when that is its body's
## width (`SpellRuntime.carrier_pass`: a dash's pass); 0 for any other. Detached, of a cast its
## staff winds up (a lane starts with its wind-up); see the class doc, "The lanes' body".
func carrier_pass(tag: int, actor: int) -> float:
	if _rt == null:
		return 0.0
	if not detached:
		return _rt.carrier_pass(tag, actor)
	var row: int = _wound_row(tag)
	return _wound_pass[row] if row >= 0 and SpellTag.caster_of(tag) == actor else 0.0


## The ring a telegraph shows where the cast `tag` sets the body of `actor` down
## (`SpellRuntime.carrier_landing`: the point, and how wide it strikes round it in z; z 0 for
## none): while it winds up, where it would land (round its feet for a landing picked only as it
## leaves); once it has left, where its move goes, until the body lands. Detached, as the last
## hand-over found it, as `is_winding` is. While its staff winds up, only the winding cast's own
## tag has a landing, attached and detached alike (perf plan T4-11f): another tag of that staff (a
## ring kept from its last cast) answers none here, and asks `carrier_goal` once its cast left.
func carrier_landing(tag: int, actor: int) -> Vector3:
	if _rt == null:
		return Vector3.ZERO
	var staff: int = SpellTag.staff_of(tag)
	if not detached:
		# A tag that is not its staff's winding cast's has no landing while that staff winds, as
		# detached (the class doc, "The lanes' body": no row), so both ways show one picture.
		if _in_range(actor, staff) and is_winding(actor, staff) and _rt._job_casts.winding_tag(actor * SpellLimits.STAFFS + staff) != tag:
			return Vector3.ZERO
		return _rt.carrier_landing(tag, actor)
	if not is_winding(actor, staff):
		return carrier_goal(tag, actor)
	var row: int = _wound_row(tag)
	return _wound_landing[row] if row >= 0 and SpellTag.caster_of(tag) == actor and _landing_wide(tag, actor) > 0.0 else Vector3.ZERO


## How many lanes tell where the copies of the cast `tag` start, when it is a beam that circles its
## caster (`Orbit.lanes_of`); 0 for any other cast. Of the compiled spell alone.
func carrier_lanes(tag: int) -> int:
	var spell: CompiledSpell = _profiles.get(tag)
	return Orbit.lanes_of(spell, _rt._carrier_of(spell)) if spell != null and _rt != null else 0


## Radians off its caster's aim lane `n` of those points, for the staff's next cast: the one it winds up.
func carrier_lane_turn(tag: int, n: int) -> float:
	var spell: CompiledSpell = _profiles.get(tag)
	if spell == null:
		return 0.0
	var staff: StaffBase = staff_of(SpellTag.caster_of(tag), SpellTag.staff_of(tag))
	return Orbit.lane_turn(spell, n, _casts_made(tag), staff.ring_turn if staff != null else SpellLimits.RING_STEP)


## Which way that cast's copies will go round: 1, or -1 for a cast that turns back (`Orbit.turns_back`).
func carrier_lane_way(tag: int) -> float:
	return -1.0 if Orbit.turns_back(staff_of(SpellTag.caster_of(tag), SpellTag.staff_of(tag)), _casts_made(tag)) else 1.0


## How many casts the staff of the cast `tag` has made: the number of the one it winds up.
func _casts_made(tag: int) -> int:
	var actor: int = SpellTag.caster_of(tag)
	var staff: int = SpellTag.staff_of(tag)
	return _cast_count[actor * SpellLimits.STAFFS + staff] if _in_range(actor, staff) else 0


## The ring of the cast `tag` once it has left its staff: where the move of `actor`'s body goes
## (`CasterMoves.move_goal`: a homing one's target) and how wide it strikes round it (z), until the
## body lands; z 0 for none. What a telegraph's ring asks once its own cast left (`Lanes.left`),
## whatever its staff winds up since (perf plan T4-11f: `carrier_landing` answers a winding staff
## for its winding cast alone). Detached, as the last hand-over found it.
func carrier_goal(tag: int, actor: int) -> Vector3:
	var wide: float = _landing_wide(tag, actor)
	if wide <= 0.0:
		return Vector3.ZERO
	if detached and actor >= _move_goal.size():
		return Vector3.ZERO
	var goal: Vector2 = _move_goal[actor] if detached else _rt._moves.move_goal[actor]
	return Vector3(goal.x, goal.y, wide) if goal.is_finite() else Vector3.ZERO


## The behaviours with which nothing tells where a shot will end (a curl is reckoned: `ShotView.end_of`).
const BENDS: Array[int] = [ModifierBase.Behaviour.SPIRAL, ModifierBase.Behaviour.RETURN, ModifierBase.Behaviour.SECOND_LOOK, ModifierBase.Behaviour.BOUNCE, ModifierBase.Behaviour.GHOST, ModifierBase.Behaviour.ORBIT]
## What `end_strike` answers with.
var _end_strike: EndStrike = EndStrike.new()


## What the spell of `tag` sets off strikes on the floor, for the mark that warns of it (`StrikeRings`): at each beat of
## its timer, else where its shot or its caster's run ends (its `on expire` spell, and its `on wall` one if it ends on a
## wall, `walled`). Of the compiled spell alone. The one answer is filled anew at each call.
func end_strike(tag: int, walled: bool) -> EndStrike:
	_end_strike.clear()
	var spell: CompiledSpell = _profiles.get(tag)
	if spell == null or spell.triggers.is_empty() or _rt == null:
		return _end_strike
	var moves: bool = spell.has_trait(CarrierTraits.MOVEMENT)
	if not moves:
		for trigger in spell.triggers:
			if trigger.event == TriggerBase.Event.TIMER and trigger.payload != null:
				# (The tick was its payload's wind-up: only what its blow winds up on its own is left.)
				for held in trigger.payload.spells:
					_end_strike.widen(held, _rt._carrier_of(held), StaffPoses.stand_in_wind(held))
				if _end_strike.wide > 0.0:
					_end_strike.every = trigger.interval
					_end_strike.falls = _end_strike.from_sky and _goes_straight(spell)
					return _end_strike
	if _bends(spell):
		return _end_strike
	for trigger in spell.triggers:
		if trigger.payload != null and (trigger.event == TriggerBase.Event.EXPIRE or (walled and trigger.event == TriggerBase.Event.WALL)):
			for held in trigger.payload.spells:
				_end_strike.widen(held, _rt._carrier_of(held), trigger.payload.wind_up)
	if moves and _end_strike.wide > 0.0:
		_end_strike.run = _rt._carrier_of(spell).pass_length(spell)
		_end_strike.run_takes = CasterMoves.move_seconds(spell.ray_length, spell.speed, spell.lifetime)
	return _end_strike


## Whether nothing tells where a shot of `spell` will end (`BENDS`, or it homes).
static func _bends(spell: CompiledSpell) -> bool:
	if spell.homing_range > 0.0:
		return true
	for bend in BENDS:
		if spell.behaviour(bend) != 0.0:
			return true
	return false


## Whether a shot of `spell` flies the way it points, with no stop: where it is at any time is known before.
static func _goes_straight(spell: CompiledSpell) -> bool:
	return not _bends(spell) and spell.behaviour(ModifierBase.Behaviour.CURL) == 0.0 and spell.behaviour(ModifierBase.Behaviour.LINGER) == 0.0


## How wide the cast `tag` strikes where it sets `actor`'s body down (`Carrier.landing_radius`), 0
## for none: its carrier's answer about the compiled spell alone.
func _landing_wide(tag: int, actor: int) -> float:
	if _rt == null or _rt.projectiles == null or actor < 0 or actor >= SpellRuntime.ACTORS:
		return 0.0
	var spell: CompiledSpell = _profiles.get(tag)
	return _rt._carrier_of(spell).landing_radius(spell) if spell != null else 0.0


## The row of `_wound` for the winding cast `tag`, -1 for none.
func _wound_row(tag: int) -> int:
	for row in _wound:
		if _wound_tag[row] == tag:
			return row
	return -1


## `SpellRuntime.aim_origin_of` and `aim_of`.
func aim_origin_of(actor: int) -> Vector2:
	return _aim_origin[actor] if actor >= 0 and actor < _aim_seen.size() and _aim_seen[actor] != 0 else Vector2.INF


func aim_of(actor: int) -> Vector2:
	return _aim_dir[actor] if actor >= 0 and actor < _aim_seen.size() and _aim_seen[actor] != 0 else Vector2.INF


## `SpellRuntime.is_standing`, `cast_origin_of` and `cast_way_of`: a staff that stands apart from its caster casts
## from there.
func is_standing(actor: int, staff: int) -> bool:
	return _stands.has(actor * SpellLimits.STAFFS + staff)


func cast_origin_of(actor: int, staff: int) -> Vector2:
	var stand: Vector4 = _stands.get(actor * SpellLimits.STAFFS + staff, Vector4.INF)
	return Vector2(stand.x, stand.y) if stand.is_finite() else aim_origin_of(actor)


func cast_way_of(actor: int, staff: int) -> Vector2:
	var stand: Vector4 = _stands.get(actor * SpellLimits.STAFFS + staff, Vector4.INF)
	return Vector2(stand.z, stand.w) if stand.is_finite() else aim_of(actor)


## `SpellRuntime.shown_of_seat`: the body seat `seat`'s HUD is about, asked of the actor table's
## view (core/actors/actors_view.gd) as it is asked, never kept here (the table hands its own view
## over after this one).
func shown_of_seat(seat: int) -> int:
	var table: SpellRuntime.ActorsScript = _rt._actor_table() if _rt != null else null
	return table.view.shown_of_seat(seat) if table != null else SpellRuntime.ActorsScript.NONE


## True for a staff this view holds a row of (none with no runtime).
func _in_range(actor: int, staff: int) -> bool:
	return staff >= 0 and staff < SpellLimits.STAFFS and actor >= 0 and actor * SpellLimits.STAFFS < _cooldown.size()
