extends "res://tests/bots/elite_fights.gd".Reading
## A player who keeps far away: a fighter (bench/bots/bot.gd) that holds its attack staff down all the time, aimed at the
## boss, and walks by what it reads in the air (tests/support/threat_reader.gd): as far from the boss as the picture lets
## both be seen, round it one way and then the other, and out of the way of what comes.

const ThreatReader := preload("res://tests/support/threat_reader.gd")
## Ticks it goes round one way.
const TURNS: int = 150
## The hand of its attack staff (strong_builds.gd), and how much of the way its aim leads a boss that walks.
const HAND: int = 1
const LEADS: float = 0.7

var _foe_was: Vector2 = Vector2.INF


func fill_frame(frame: InputFrame, delta: float) -> void:
	if reader != null:
		@warning_ignore("integer_division")
		(reader as ThreatReader).side = 1.0 if (ticks / TURNS + player) % 2 == 0 else -1.0
	super.fill_frame(frame, delta)
	if not is_instance_valid(foe) or not is_instance_valid(wizard) or foe.is_dying() or wizard.is_down():
		_foe_was = Vector2.INF
		return
	var sense: CastSense = wizard.caster.next_cast_sense(HAND)
	var at: Vector2 = foe.place() + foe.body_offset
	var way: Vector2 = at - wizard.place() - wizard.body_offset
	if _foe_was.is_finite() and sense != null and sense.speed > 0.0:
		way += (at - _foe_was).limit_length(4.0) / delta * way.length() / sense.speed * LEADS
	_foe_was = at
	frame.set_aim(way.normalized())
	frame.held_bits |= 1 << HAND
