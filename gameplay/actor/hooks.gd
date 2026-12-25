class_name Hooks
extends ActorComponent
## The hooks a body has out (`AttackPlan.hooks`, `HookLine`): what its lashes struck, and what comes of it. The actor
## adds it itself for a body whose attacks hook (`AIProfile.hooks_any`).
##
## - **Somebody** whom the lash's own cards draw in (Reel: `CombatReels`) is on the hook for as long as they do; its
##   body dazed, or gone, lets go of them. One they do not draw in (nothing touched them) is not: the hook comes back.
## - **Something that cannot move** (a prop) holds the hook: its body is dazed, and lets go of everybody.
## - **Nothing**, or a wall: the hook lies there a moment and comes back.
##
## A hook is a row; how it is drawn is its body's (`BodyView.hook_state`, `LineLook`).

enum State { NONE, TOWS, STUCK, BACK }

const ActorsScript := preload("res://core/actors/actors.gd")
## The most hooks out at once.
const MOST: int = 2
## Seconds a hook takes to come back.
const BACK_SECONDS: float = 0.4

## Whose it is now: the attack's under way (null: its lashes hook nothing).
var line: HookLine = null
var states: PackedByteArray = PackedByteArray()
## Whom each holds (`NONE`: nobody).
var who: PackedInt32Array = PackedInt32Array()
var ages: PackedFloat32Array = PackedFloat32Array()
## Where each hook is, and how high over the floor.
var at: PackedVector2Array = PackedVector2Array()
var high: PackedFloat32Array = PackedFloat32Array()


func _init() -> void:
	states.resize(MOST)
	who.resize(MOST)
	who.fill(ActorsScript.NONE)
	ages.resize(MOST)
	at.resize(MOST)
	high.resize(MOST)


func attach() -> void:
	if actor.events != null and not actor.events.lash_struck.is_connected(_on_lash_struck):
		actor.events.lash_struck.connect(_on_lash_struck)


func detach() -> void:
	for row in MOST:
		_release(row)
	if actor.events != null and is_instance_valid(actor.events) and actor.events.lash_struck.is_connected(_on_lash_struck):
		actor.events.lash_struck.disconnect(_on_lash_struck)


## Whether somebody is on a hook, or one is stuck.
func is_busy() -> bool:
	return states.has(State.TOWS) or states.has(State.STUCK)


func at_rest() -> bool:
	return line == null and states.count(State.NONE) == MOST


func _on_lash_struck(caster: int, struck: Node, point: Vector2) -> void:
	if line == null or caster != actor.id or actor.is_dying():
		return
	# (Its first hook, unless that is out still.)
	var row: int = maxi(states.find(State.NONE), 0)
	at[row] = point
	high[row] = -actor.hand_offset.y
	ages[row] = 0.0
	who[row] = ActorsScript.NONE
	var body := struck as Actor
	if body == null or body.is_dying():
		states[row] = State.BACK
		_tell(line.miss_cue, row)
	elif body.is_still():
		who[row] = body.id
		_stick(row)
	else:
		# (Who is at its feet already is bitten, and has no way to come.)
		var comes: bool = _draws(body)
		states[row] = State.TOWS if comes else State.BACK
		who[row] = body.id if comes else ActorsScript.NONE
		_tell(line.bite_cue, row)


## The hook of `row` is stuck: it can do nothing till that is over, and nobody else is towed.
func _stick(row: int) -> void:
	for other in MOST:
		if states[other] == State.TOWS:
			_back(other)
	states[row] = State.STUCK
	if actor.combat != null:
		actor.combat.daze(actor, line.stuck_seconds, line.stuck_takes)
	_tell(line.stuck_cue, row)


func step(delta: float) -> void:
	for row in MOST:
		if states[row] == State.NONE:
			continue
		ages[row] += delta
		match states[row]:
			State.TOWS:
				_tow(row)
			State.STUCK:
				if not _is_dazed():
					_back(row)
					_tell(line.loose_cue if line != null else &"", row)
			State.BACK:
				if ages[row] >= BACK_SECONDS:
					states[row] = State.NONE


func _tow(row: int) -> void:
	var body := actor.actors.node_of(who[row]) as Actor if actor.actors != null else null
	if body == null or _is_dazed() or not _draws(body):
		_back(row)
		return
	at[row] = body.place() + body.body_offset
	high[row] = -body.body_offset.y


## Whether a card of its body draws `body` in now.
func _draws(body: Actor) -> bool:
	return actor.combat != null and actor.combat.draws_in(actor.id, body)


func _back(row: int) -> void:
	_release(row)
	states[row] = State.BACK
	who[row] = ActorsScript.NONE
	ages[row] = 0.0


## Whoever is on the hook of `row` is let go, and stands still at once.
func _release(row: int) -> void:
	if states[row] != State.TOWS or actor.actors == null or actor.combat == null:
		return
	var body := actor.actors.node_of(who[row]) as Actor
	if body != null and not body.is_dying():
		actor.combat.stop_drawing(actor.id, body)


func _is_dazed() -> bool:
	return actor.combat != null and actor.combat.own_dazed(actor, actor.id)


func _tell(cue: StringName, row: int) -> void:
	if cue != &"" and actor.events != null:
		actor.events.cue_shown.emit(actor.id, cue, at[row], (at[row] - actor.place()).normalized(), 0.0, Color.WHITE, 0)
