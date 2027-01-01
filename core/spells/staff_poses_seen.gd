class_name StaffPosesSeen
extends StaffPoses
## The staff animations as the views read them while the runtime's view is detached (perf plan
## change 4, T4-10e: docs/milestones/perf-plan.md; core/spells/spells_view.gd): a second
## `StaffPoses` whose state is a copy of the runtime's, filled by `copy_from` at each hand-over and
## by nothing else, with the clock and the aims as they were then. So a frame's looks pass
## (`begin_looks`, `look_row`) and a staff's look (`staff_form`, `staff_land`, `staff_glow`) work
## out the same numbers by the same code, from arrays no step writes; its memos and its scratch
## (`_pose_out`, `look_rows`) are the frame's alone. It starts and ends no animation: only the
## questions a look asks are meant for it (its kit is null): the one of those that needs the kit, where
## a turning wind-up lands along the live aim (`staff_land_point`, the walls and the hand's place), is
## the runtime's answer at the hand-over, at the copy's clock and aims (`_lands`). A copy must not be taken while a
## frame's looks pass is open (`begin_looks` to `end_looks`): its rows were read from the state
## before (the hand-over and the frame are one thread today; perf plan T4-11).

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The packed state of a `StaffPoses` a copy takes (`_pose_keys` and `_pose_spell`, arrays of shared
## things that never change once compiled, are taken beside them). tests/core/test_spells_view.gd
## fails when `StaffPoses` has a state member that is in neither.
const PACKED: Array[StringName] = [&"_pose_start", &"_pose_wind", &"_pose_strike", &"_pose_tag", &"_pose_dir", &"_pose_lock", &"_pose_side", &"_pose_tint", &"_pose_from", &"_pose_land", &"_pose_within", &"_pose_turned", &"_pose_blow", &"_pose_lead"]
const SHARED: Array[StringName] = [&"_pose_keys", &"_pose_spell"]

## The runtime's clock and each actor's live aim, as the last copy held them.
var clock: float = 0.0
var aims: PackedVector2Array = PackedVector2Array()
## Which poses `_pose_keys` and `_pose_spell` were last taken from (its instance id) and at how many
## of its writes (`StaffPoses._pose_edits`): taken again only when either is another.
var _keys_of: int = 0
var _keys_at: int = -1
## Each actor's `staff_land_point` as the runtime answered it at the last copy (INF: it asked no
## walls then: no animation, a locked aim or one that never lands).
var _lands: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	super(null)
	aims.resize(SpellRuntime.ACTORS)
	aims.fill(Vector2.INF)
	_lands.resize(SpellRuntime.ACTORS)
	_lands.fill(Vector2.INF)


func _now() -> float:
	return clock


func _aim(actor: int) -> Vector2:
	return aims[actor]


## The next `copy_from` takes `_pose_keys` and `_pose_spell` whatever the count of writes says (the
## runtime's lists may be others: a run's start, a snapshot restored; `SpellsView.link`).
func forget_lists() -> void:
	_keys_at = -1


## Where each actor aims alone (after a laying: `SpellsView.hand_aims`).
func take_aims(aim_dirs: PackedVector2Array) -> void:
	aims.clear()
	aims.append_array(aim_dirs)


## Takes `from`'s animations as they are now, at the clock `now` with the aims `aim_dirs` (the
## runtime's `_aim_dir`): each array filled in place (`clear` and `append_array`), the two lists of
## each actor's pose and spell only when `from` wrote them since (`StaffPoses._pose_edits`, perf plan
## T4-11i2: they change as a pose begins, the rest as it runs). `from`'s memo of
## the animations that are over is taken too (true of this state at any later clock, and cleared by
## `from` wherever the state is written); what was worked out here is forgotten.
func copy_from(from: StaffPoses, now: float, aim_dirs: PackedVector2Array) -> void:
	# First, so the memo of the animations that are over it may fill is taken below.
	_lands.fill(Vector2.INF)
	for actor: int in from._begun:
		if _turns_to_land(from, actor):
			_lands[actor] = from.staff_land_point(actor)
	for name in PACKED:
		var mine: Variant = get(name)
		mine.clear()
		mine.append_array(from.get(name))
	if _keys_of != from.get_instance_id() or _keys_at != from._pose_edits:
		_keys_of = from.get_instance_id()
		_keys_at = from._pose_edits
		_pose_keys.assign(from._pose_keys)
		_pose_spell.assign(from._pose_spell)
	_pose_ended.clear()
	_pose_ended.append_array(from._pose_ended)
	take_aims(aim_dirs)
	clock = now
	_pose_out_actor = -1
	_pose_out_clock = -1.0
	# A frame's pass left open would answer from rows read before this copy.
	_looks_open = false


## Where `actor`'s staff lands (`StaffPoses.staff_land_point`): an animation that turns with the live
## aim lands where the runtime said at the copy (the copy's clock and aims are the runtime's then);
## the rest from the copied state, as the runtime works it out.
func staff_land_point(actor: int) -> Vector2:
	if actor >= 0 and actor < SpellRuntime.ACTORS and _turns_to_land(self, actor):
		return _lands[actor] if _pose_now(actor) else Vector2.INF
	return super(actor)


## Whether `poses`' animation of `actor` lands along the live aim, which asks the kit (the walls, the
## hand's place): one that plays (may), turns (no locked aim) and lands.
static func _turns_to_land(poses: StaffPoses, actor: int) -> bool:
	return poses.may_play(actor) and poses._pose_lock[actor] == 0 and poses._pose_land[actor].is_finite() and poses._pose_spell[actor] != null
