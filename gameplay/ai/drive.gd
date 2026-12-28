class_name AIDrive
extends RefCounted
## How a body that drives its target out of corners stands to it between its attacks (`AIProfile.drives_in`): on the
## side away from the middle of its room, so its blows come from the wall and the way out is the open floor. It goes round its
## target to there and never through it. It keeps nothing: a question of a brain (gameplay/ai/README.md, "Its place in
## its room").

## The places round its target it looks at.
const WAYS: int = 16
## How far round its target it looks ahead as it walks round it.
const STRIDE: float = deg_to_rad(40.0)
## What a half turn round its target counts against a place, beside how far on the wall side it lies (1 to -1): of two as
## good the nearer is taken, and it does not change its mind.
const TURN_COSTS: float = 0.35


## Where it walks now, in the world: a step on round its target towards its wall side, `AIProfile.stands_off` from it.
## Vector2.INF: it has no target, or no such place. `part` is where it may stand, and no higher than `north`.
static func way(brain: AIBrain, part: Rect2, north: float) -> Vector2:
	var actor: Actor = brain.actor
	var off: float = brain.profile.stands_off
	if brain.target == null or not is_instance_valid(brain.target) or not part.has_area():
		return Vector2.INF
	var about: Vector2 = Actor.place_of(brain.target)
	var from: Vector2 = actor.place() - about
	var out: Vector2 = (about - part.get_center()).normalized()
	var now: float = DMath.angle(from)
	var best: float = -INF
	var turn: float = 0.0
	for at in WAYS:
		var angle: float = TAU * at / WAYS
		var to: Vector2 = DMath.from_angle(angle)
		var spot: Vector2 = about + to * off
		# Half a pixel, or a place on the very edge would be in and out by turns.
		if spot.y < north - 0.5 or not part.grow(0.5).has_point(spot):
			continue
		var round_by: float = angle_difference(now, angle)
		var worth: float = to.dot(out) - TURN_COSTS * absf(round_by) / PI
		if worth > best and not _shut(actor, spot):
			best = worth
			turn = round_by
	if best == -INF:
		return Vector2.INF
	return about + DMath.from_angle(now + clampf(turn, -STRIDE, STRIDE)) * off


static func _shut(actor: Actor, spot: Vector2) -> bool:
	return actor.projectiles.grid().circle_blocked(spot, actor.wall_radius(), true, false, actor.hovers_on()) or actor.would_fall_at(spot, 0.0)
