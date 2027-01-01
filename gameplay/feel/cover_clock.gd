extends RefCounted
## The ground cover's clock (Feel's: the wind, the trampled cells' times, the flat looks' fire and
## shimmer; the `cover_view_time` of `cover.gdshader`, `cover_flat.gdshader`, `ground_fire.gdshader` and
## `gameplay/actor/prop_fire.gdshader`) as one global uniform
## (project.godot, `[shader_globals]`; the performance pass of 2026-12-14): set once a frame by the
## cover's rooms (`cover_rooms.gd`), for every view's batches and flat looks and every split screen view's
## copy at once, where each material was handed it before.
##
## View only.

## The global uniform's name.
const UNIFORM: StringName = &"cover_view_time"

## The clock last set (NAN: none yet).
static var _set_to: float = NAN


## The cover's clock is Feel's `now` from this frame on (nothing when it is already).
static func hand(now: float) -> void:
	if now == _set_to:
		return
	_set_to = now
	RenderingServer.global_shader_parameter_set(UNIFORM, now)


## The cover's clock is `now` unless it is later already: a view shown again in the frame hands the
## clock it last stepped at (`Cover._on_visibility_changed`), which never takes back the frame's (the
## review's, 2026-12-14: one view's older clock would rewind every view's wind and flat looks).
static func hand_forward(now: float) -> void:
	if is_nan(_set_to) or now > _set_to:
		hand(now)


## The clock as last set (for tests; NAN before any).
static func now() -> float:
	return _set_to
