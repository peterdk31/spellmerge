class_name DummyLook
extends ActorLook
## What the training dummy shows (staffs B7, docs/milestones/M2-staffs.md; a look since actors G6): the training dummy (content/enemies/training_dummy) is an
## actor with Health (its data's billion), a Hurtbox, the enemy AI like every enemy (an
## `AIController` and the `post` profile; it holds no staff and has no Mover, so it never moves:
## knockback, a swap or a pull leave it where it is) and no build takes it down; the hub stands
## it (content/rooms/hub). Enemies never target it: its AI is on their team.
##
## What it shows, all about its actor, with the scene's labels `%Dps` and `%Status` (its damage
## numbers are every actor's, `DamageNumbers`, props W5):
## - **Damage per second** over the last DPS_WINDOW seconds, in DPS_BUCKETS buckets, read from
##   the drop of its health in Combat each step, so burn ticks (which send no `damage_dealt` on a
##   target that lives) count too; while a streak is younger than the window it is divided by the
##   streak's age (at least one second), so a short burst reads true. A streak ends when no damage
##   came for a whole window.
## - **Statuses** on it (Combat's `has_status`), and the last **reaction** for REACTION_TIME
##   seconds (`reaction_triggered` at its body, `Actor.body_offset`).
## - **The hit itself**: the wizard stuffed with straw jolts back, his hat hops and he sways out to rest (the
##   strip's frames HIT_FROM to HIT_TO, HIT_FPS a second; hit again before it is over he starts at the
##   jolt again). Left alone, every PEEK_EVERY seconds or so one stitched eye opens and has a look round.
## The labels change every REFRESH seconds at most; nothing is allocated per step. The actor
## steps it (`step`), so tests drive it with fixed deltas through the actor's step.

const CombatScript := preload("res://gameplay/combat/combat.gd")

## Seconds of damage the damage per second covers, and its buckets.
const DPS_WINDOW: float = 5.0
const DPS_BUCKETS: int = 20
## Seconds between label updates.
const REFRESH: float = 0.25
## Seconds a reaction's name stays on the status line.
const REACTION_TIME: float = 2.0
## How near to the body a `reaction_triggered` must be to count as on this dummy, in pixels.
const REACTION_REACH: float = 2.0
## The statuses the status line names, in this order.
const STATUSES: Array[StringName] = [
	CombatScript.BURN, CombatScript.CHILL, CombatScript.FREEZE, CombatScript.GUST,
	CombatScript.HEX, CombatScript.STATIC, CombatScript.SOAK,
]

## The strip's frames (tools/hub_art.py, `DUMMY_FRAMES`): 0 at rest, then a hit's, then an eye half open
## and open; how fast a hit plays, and when and how long he peeks.
const HIT_FROM: int = 1
const HIT_TO: int = 6
const HIT_FPS: float = 14.0
## Frames of a hit played before the next may begin another: he sways back near rest first, never a snap.
const HIT_SETTLED: float = 5.0
const PEEK_HALF: int = 7
const PEEK_OPEN: int = 8
const PEEK_EVERY: float = 8.0
const PEEK_SECONDS: float = 1.4
const PEEK_BLINK: float = 0.12

## Damage taken since this dummy stood up.
var total_damage: float = 0.0

var _buckets: PackedFloat64Array = PackedFloat64Array()
var _bucket: int = 0
## Health in Combat at the last step (-1 for not known yet).
var _health: float = -1.0
var _bucket_left: float = 0.0
## Seconds since the first hit of the streak, or -1 with no streak.
var _streak: float = -1.0
## Seconds since the last hit.
var _quiet: float = 0.0
var _refresh_left: float = 0.0
var _reaction: String = ""
var _reaction_left: float = 0.0
## Seconds since the jolt he plays (-1: none), and into his wait for a peek.
var _jolt: float = -1.0
var _alone: float = 0.0
var _body: Sprite2D = null

@onready var _dps_label: Label = %Dps
@onready var _status_label: Label = %Status


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	# Its body at its art's size in the world (a body drawn at 2x detail at half: ArtDetail), as
	# CreatureLook fits a creature's.
	var body := actor.get_node_or_null(^"Sprite") as Sprite2D
	if body != null:
		# From the hub's shared page, so the dummies batch with what stands beside them.
		body.texture = TexturePage.shared_of(body.texture, page_place())
		ArtDetail.fit(body)
	_body = body
	# Each his own time, so the three never look round together.
	_alone = fmod(float(actor.id) * 2.7, PEEK_EVERY)
	_buckets.resize(DPS_BUCKETS)
	_buckets.fill(0.0)
	_bucket_left = DPS_WINDOW / float(DPS_BUCKETS)
	# Combat registers the actor with its full health once it is in the tree (the Hurtbox).
	_health = actor.health.max_health if actor.health != null else -1.0
	if actor.events != null:
		ViewLater.hear_at(actor.events.reaction_triggered, _on_reaction_triggered, _reaction_moment)
	_show()


## Move time on by `delta` seconds: the damage window and the labels.
func step(delta: float) -> void:
	_take_health()
	_bucket_left -= delta
	while _bucket_left <= 0.0:
		_bucket_left += DPS_WINDOW / float(DPS_BUCKETS)
		_bucket = (_bucket + 1) % DPS_BUCKETS
		_buckets[_bucket] = 0
	if _streak >= 0.0:
		_streak += delta
		_quiet += delta
		if _quiet >= DPS_WINDOW:
			_streak = -1.0
	_step_body(delta)
	_reaction_left = maxf(_reaction_left - delta, 0.0)
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = REFRESH
		_show()


## The frame of his strip shown now: the jolt's, a peek's or his rest.
func body_frame() -> int:
	if _jolt >= 0.0:
		return mini(HIT_FROM + int(_jolt * HIT_FPS), HIT_TO)
	var peeked: float = _alone - PEEK_EVERY
	if peeked < 0.0:
		return 0
	return PEEK_HALF if peeked < PEEK_BLINK or peeked > PEEK_SECONDS - PEEK_BLINK else PEEK_OPEN


func _step_body(delta: float) -> void:
	if _jolt >= 0.0:
		_jolt += delta
		_alone = 0.0
		if _jolt * HIT_FPS >= float(HIT_TO):
			_jolt = -1.0
	else:
		_alone += delta
		if _alone > PEEK_EVERY + PEEK_SECONDS:
			_alone = 0.0
	if _body != null and _body.frame != body_frame():
		_body.frame = body_frame()


## Damage per second over the last DPS_WINDOW seconds (see the top).
func dps() -> float:
	if _streak < 0.0:
		return 0.0
	var sum: float = 0.0
	for amount: float in _buckets:
		sum += amount
	return sum / clampf(_streak, 1.0, DPS_WINDOW)


## The status line: the statuses on the dummy and the last reaction, or "" for none.
func status_text() -> String:
	var words: PackedStringArray = PackedStringArray()
	if actor.combat != null:
		for status: StringName in STATUSES:
			if actor.combat.view.has_status(actor, status):
				words.append(String(status).capitalize())
	if _reaction_left > 0.0:
		words.append(_reaction + "!")
	return " ".join(words)


func _show() -> void:
	_dps_label.text = "DPS %d" % roundi(dps())
	_status_label.text = status_text()


## Count what Combat took off since the last look.
func _take_health() -> void:
	if actor.combat == null:
		return
	var health: float = actor.combat.view.health_of(actor)
	if health < 0.0:
		return
	var taken: float = _health - health if _health >= 0.0 else 0.0
	_health = health
	if taken <= 0.0:
		return
	total_damage += taken
	if _jolt < 0.0 or _jolt * HIT_FPS >= HIT_SETTLED:
		_jolt = 0.0
	_buckets[_bucket] += taken
	if _streak < 0.0:
		_streak = 0.0
	_quiet = 0.0


## The moment of a `reaction_triggered` (`ViewLater.hear_at`, read as it is sent, where the dummy
## stands then): one out of the dummy's reach is not its own, so it is left (null).
func _reaction_moment(args: Array) -> Variant:
	var body: Vector2 = Actor.place_of(actor) + actor.body_offset
	return null if (args[2] as Vector2).distance_to(body) > REACTION_REACH else ViewLater.NOTHING


func _on_reaction_triggered(_caster: int, reaction_id: StringName, _position: Vector2, _shot: int) -> void:
	_reaction = String(reaction_id).capitalize()
	_reaction_left = REACTION_TIME
	_show()
