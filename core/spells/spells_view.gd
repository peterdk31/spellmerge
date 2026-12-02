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
##   (`beams`, a `BeamView`; `swings`, a `SwingView`), the Pulse's rings (`pulses`, a `PulseView`),
##   the open portals (`portals`, a `PortalView`) and the swings and slams no staff holds
##   (`stand_ins`, a `StandInView`).
## - **The staffs' numbers**, by actor and staff, under the runtime's own names: `is_winding`,
##   `cooldown_left`, `cast_index`, `firing_cast`, `staff_of`; an actor's aim, `aim_origin_of` and
##   `aim_of`; and the body a seat's HUD is about, `shown_of_seat` (the actor table's view's).
## - **The staff animations**, `poses` (a `StaffPoses`: a look's `look_row`, a staff's hammer).
## - **A spell by its tag**, `profile` and `cards_of` (what a hit's motes, marks and colours read),
##   and what a telegraph's lane asks of it alone: `carrier_reach`, `carrier_radius`,
##   `carrier_lane`, `carrier_pass_length` (perf plan T4-10f), `carrier_lands_on_target`.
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
## What it does not answer is asked of the runtime still, and
## tests/core/test_view_reads_spells.gd holds each by file: what never changes (a card's name, icon
## and look, `look_of`, `component_*`, `staff_view`: content), the moments (read in the steps, as
## an event is sent), and what a telegraph's lane asks of its caster's body (`carrier_pass`, a
## dash's width; `carrier_landing`, a leap's ring: the body's anchor, its move's goal and the room's
## walls), left with T4-10g.
##
## A view with no runtime (`SpellsView.new()`, a test's stand-in for Spells) holds what the test
## puts in its typed views and answers the staffs' questions with "nothing".

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The runtime's arrays by actor and staff, and by actor, that the views read, by the runtime's names.
const SIM: Array[StringName] = [&"_cooldown", &"_wind_due", &"_cursor", &"_installed", &"_aim_origin", &"_aim_dir", &"_aim_seen"]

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
## The spells by tag (`SpellRuntime._profiles`): the runtime's own dictionary attached, a copy
## detached, taken again when the runtime's count of its writes is not `_profiles_at`.
var _profiles: Dictionary
var _profiles_at: int = -1
var _beams: BeamView = BeamView.new()
var _swings: SwingView = SwingView.new()
var _pulses: PulseView = PulseView.new()
var _portals: PortalView = PortalView.new()
var _stand_ins: StandInView = StandInView.new()
## The carriers read, found once (`link`): the runtime keeps the same ones for good.
var _beam_rows: CarrierBeam = null
var _swing_rows: CarrierSwing = null
var _pulse_rows: CarrierPulse = null
var _portal_rows: CarrierPortal = null
## The copy `poses` is while detached (made once).
var _poses_seen: StaffPosesSeen = null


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


## Attached: every array is the runtime's own again (after the runtime's were set anew: a snapshot
## restored, a run's start) and `poses` the runtime's. Nothing for a detached view, which holds its
## copies.
func link() -> void:
	if _rt == null:
		return
	_beam_rows = CarrierBeam.of(_rt)
	_swing_rows = CarrierSwing.of(_rt)
	_pulse_rows = CarrierPulse.of(_rt)
	_portal_rows = CarrierPortal.of(_rt)
	# What the runtime holds may be other arrays and another dictionary now: the next hand-over
	# copies the spells by tag whatever its count says.
	_profiles_at = -1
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
		# A new array of the runtime's type, emptied: `duplicate()` alone shares its buffer until a write.
		var own: Variant = _rt.get(name).duplicate()
		own.resize(0)
		set(name, own)
	_profiles = {}
	_profiles_at = -1
	_beams.hold_own()
	_swings.hold_own()
	if _poses_seen == null:
		_poses_seen = StaffPosesSeen.new()
	poses = _poses_seen
	hand()


## Attached again: the runtime's own arrays (tests; the game never goes back).
func attach() -> void:
	if _rt == null:
		return
	detached = false
	link()


## A detached view takes the runtime as it is now (the tick's end, `SpellRuntime.hand_views`): each
## array filled in place. Nothing for an attached view, which is the runtime's.
func hand() -> void:
	if not detached or _rt == null:
		return
	_cooldown.clear()
	_cooldown.append_array(_rt._cooldown)
	_wind_due.clear()
	_wind_due.append_array(_rt._wind_due)
	_cursor.clear()
	_cursor.append_array(_rt._cursor)
	_installed.assign(_rt._installed)
	_aim_origin.clear()
	_aim_origin.append_array(_rt._aim_origin)
	_aim_dir.clear()
	_aim_dir.append_array(_rt._aim_dir)
	_aim_seen.clear()
	_aim_seen.append_array(_rt._aim_seen)
	if _profiles_at != _rt._profile_edits:
		_profiles_at = _rt._profile_edits
		_profiles.clear()
		_profiles.merge(_rt._profiles)
	if _beam_rows != null:
		_beam_rows.read_view(_beams, true)
	if _swing_rows != null:
		_swing_rows.read_view(_swings, true)
	if _pulse_rows != null:
		_pulse_rows.read_view(_pulses)
	if _portal_rows != null:
		_portal_rows.read_view(_portals)
	_rt.read_stand_ins(_stand_ins)
	_poses_seen.copy_from(_rt.poses(), _rt._clock, _rt._aim_dir)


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
	return _rt._carrier_of(spell).reach_of(spell) if spell != null and _rt != null else 0.0


func carrier_radius(tag: int) -> float:
	var spell: CompiledSpell = _profiles.get(tag)
	return spell.radius if spell != null else 0.0


func carrier_lane(tag: int) -> float:
	var spell: CompiledSpell = _profiles.get(tag)
	return _rt._carrier_of(spell).lane_radius(spell) if spell != null and _rt != null else 0.0


func carrier_pass_length(tag: int) -> float:
	var spell: CompiledSpell = _profiles.get(tag)
	return _rt._carrier_of(spell).pass_length(spell) if spell != null and _rt != null else 0.0


## True when the cast under `tag` sets its caster down where only its leaving picks
## (`Carrier.lands_on_target`: a homing leap): a telegraph's ring marks no landing while it winds up
## (`lanes.gd`). Its carrier's answer about the compiled spell alone, as those above.
func carrier_lands_on_target(tag: int) -> bool:
	var spell: CompiledSpell = _profiles.get(tag)
	return _rt._carrier_of(spell).lands_on_target(spell) if spell != null and _rt != null else false


## `SpellRuntime.aim_origin_of` and `aim_of`.
func aim_origin_of(actor: int) -> Vector2:
	return _aim_origin[actor] if actor >= 0 and actor < _aim_seen.size() and _aim_seen[actor] != 0 else Vector2.INF


func aim_of(actor: int) -> Vector2:
	return _aim_dir[actor] if actor >= 0 and actor < _aim_seen.size() and _aim_seen[actor] != 0 else Vector2.INF


## `SpellRuntime.shown_of_seat`: the body seat `seat`'s HUD is about, asked of the actor table's
## view (core/actors/actors_view.gd) as it is asked, never kept here (the table hands its own view
## over after this one).
func shown_of_seat(seat: int) -> int:
	var table: SpellRuntime.ActorsScript = _rt._actor_table() if _rt != null else null
	return table.view.shown_of_seat(seat) if table != null else SpellRuntime.ActorsScript.NONE


## True for a staff this view holds a row of (none with no runtime).
func _in_range(actor: int, staff: int) -> bool:
	return staff >= 0 and staff < SpellLimits.STAFFS and actor >= 0 and actor * SpellLimits.STAFFS < _cooldown.size()
