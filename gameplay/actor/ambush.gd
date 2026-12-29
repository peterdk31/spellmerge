class_name Ambush
extends ActorComponent
## A body that lies in wait (`AttackPlan.lies`, `LieInWait`). The actor adds it itself for a body whose attacks do
## (`AIProfile.lies_any`).
##
##     DOWN    it falls flat along `way`, toward the player who has trodden on it least. It can be hit as it stands.
##     LIES    it lies there: shots fly over it, and what is on the floor reaches it where it lies (`Hurtbox.lie`). Any
##             weight on it springs it: somebody's foot, whoever's, or a hard push. A while with none has it get up.
##     SPRUNG  its attack's staff winds up (its brain presses it, `AIBrain`). It still lies.
##             A blow broken off (a stagger), a daze, a phase or another driver has it get up, judged by nobody.
##     WHIPS   the blow has left (`cast_left`): whom it strikes is counted, and after `LieInWait.judged_after` it laughs, or is dazed
##             if that was nobody.
##     LAUGHS  it laughs.
##     UP      nothing came, or a phase called it off: it gets up.
##
## Its brain asks `holds` while there is nothing to cast, and `gave_up` for whether to end the attack. How it is drawn is
## its body's (`LyingPose`, by `BodyView`).

enum Stage { NONE, DOWN, LIES, SPRUNG, WHIPS, UP, LAUGHS }

const ActorsScript := preload("res://core/actors/actors.gd")
## The ways it looks for room to lie, from the one it aims at outward (degrees).
const TRIES: Array[float] = [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 135.0, -135.0, 180.0]
## Those between them, tried only when none of TRIES is free: a narrow lane may lie between two of them.
const TRIES_SHUT_IN: Array[float] = [15.0, -15.0, 45.0, -45.0, 75.0, -75.0, 105.0, -105.0, 120.0, -120.0, 150.0, -150.0, 165.0, -165.0]

## Sprung, it gets up again after so many seconds with no blow wound up (its attack was over).
const WAITS: float = 1.0

## Scratch: the ids of a step.
const DERIVED: Array[StringName] = [&"_ids"]

var stage: Stage = Stage.NONE
var lie: LieInWait = null
## Seconds into its stage, and which way it lies (one unit long).
var age: float = 0.0
var way: Vector2 = Vector2.RIGHT
## Whether its blow struck somebody, whether it got up with none made, and whether a push springs it.
var struck: bool = false
var gave_up: bool = false
var pressed: bool = false
## The staff its blow is cast with (its hand): no other cast of it, one that stands and pours on among them, is its blow.
var blow: int = 0
## Whom it lies in wait for (an actor id), and how often each actor (by id) sprung it with a foot.
var after: int = ActorsScript.NONE
var treads: PackedInt32Array = PackedInt32Array()

var _ids: PackedInt32Array = PackedInt32Array()


func attach() -> void:
	if actor.events != null and not actor.events.damage_dealt.is_connected(_on_damage_dealt):
		actor.events.damage_dealt.connect(_on_damage_dealt)
		actor.events.hit_landed.connect(_on_hit_landed)
		actor.events.body_pressed.connect(_on_body_pressed)
		actor.events.cast_left.connect(_on_cast_left)
		actor.events.cast_interrupted.connect(_on_cast_interrupted)


func detach() -> void:
	if actor.events != null and is_instance_valid(actor.events) and actor.events.damage_dealt.is_connected(_on_damage_dealt):
		actor.events.damage_dealt.disconnect(_on_damage_dealt)
		actor.events.hit_landed.disconnect(_on_hit_landed)
		actor.events.body_pressed.disconnect(_on_body_pressed)
		actor.events.cast_left.disconnect(_on_cast_left)
		actor.events.cast_interrupted.disconnect(_on_cast_interrupted)


func at_rest() -> bool:
	return stage == Stage.NONE and lie == null


## It falls flat by `asked`, toward the player who has trodden on it least (`toward`: with none about, that way), or the
## nearest way to that with room for it. Its blow is cast with the staff on `hand`.
func lie_down(asked: LieInWait, toward: Vector2, hand: int) -> void:
	lie = asked
	blow = hand
	struck = false
	gave_up = false
	pressed = false
	after = _least_trod()
	if after != ActorsScript.NONE:
		toward = actor.actors.places[after] - actor.place()
	way = _free_way(toward.normalized() if not toward.is_zero_approx() else Vector2.RIGHT)
	_enter(Stage.DOWN)


## Whether it is down or on its way there or back, with nothing to cast.
func holds() -> bool:
	return stage == Stage.DOWN or stage == Stage.LIES or stage == Stage.UP


## Whether it is flat on the floor.
func is_flat() -> bool:
	return stage == Stage.LIES or stage == Stage.SPRUNG


## Called off (a phase, a daze, another driver): it gets up from where it is, and a blow that has left is not judged.
func cancel() -> void:
	if stage == Stage.DOWN or is_flat():
		gave_up = true
		_enter(Stage.UP)
	elif stage == Stage.WHIPS or stage == Stage.LAUGHS:
		_enter(Stage.NONE)


## The way it goes as it lies, for its mover (at most 1 long; none unless it creeps).
func creep() -> Vector2:
	if stage != Stage.LIES or lie.creeps <= 0.0 or actor.mover == null:
		return Vector2.ZERO
	return way * minf(lie.creeps / maxf(actor.mover.speed, 1.0), 1.0)


func step(delta: float) -> void:
	if stage == Stage.NONE:
		return
	if actor.combat != null and actor.combat.own_dazed(actor, actor.id):
		cancel()
		return
	age += delta
	match stage:
		Stage.DOWN:
			if age >= lie.down_seconds:
				_enter(Stage.LIES)
				_tell(lie.flat_cue, way * lie.head_from)
		Stage.LIES:
			_turn_after(delta)
			if pressed or _trodden():
				_enter(Stage.SPRUNG)
				_tell(lie.tread_cue, way * lie.head_from)
			elif age >= lie.most_seconds:
				gave_up = true
				_enter(Stage.UP)
				_tell(lie.up_cue, Vector2.ZERO)
		Stage.SPRUNG:
			if age >= WAITS and (actor.caster == null or not actor.caster.is_casting()):
				cancel()
		Stage.WHIPS:
			if age >= lie.judged_after:
				_enter(Stage.LAUGHS if struck else Stage.NONE)
				if not struck and actor.combat != null:
					actor.combat.daze(actor, lie.miss_seconds, lie.miss_takes)
				_tell(lie.laugh_cue if struck else lie.miss_cue, Vector2.ZERO)
		Stage.LAUGHS:
			if age >= lie.laugh_seconds:
				_enter(Stage.NONE)
		Stage.UP:
			if age >= lie.up_seconds:
				_enter(Stage.NONE)


## Whether somebody of the other side stands near its head as it lies (`LieInWait.peeks_at`). For looks.
func is_neared() -> bool:
	if stage != Stage.LIES or lie.peeks_at <= 0.0 or actor.actors == null:
		return false
	var head: Vector2 = actor.place() + way * lie.head_from
	for at in actor.actors.open_ids(_ids):
		var id: int = _ids[at]
		if id != actor.id and actor.actors.team_of(id) != actor.team() and actor.actors.places[id].distance_squared_to(head) < lie.peeks_at * lie.peeks_at and _standing(id) != null:
			return true
	return false


## How far through its stage it is, 0 to 1. For looks.
func share() -> float:
	var whole: float = 0.0
	match stage:
		Stage.DOWN:
			whole = lie.down_seconds
		Stage.LIES:
			whole = lie.most_seconds
		Stage.WHIPS:
			whole = lie.judged_after
		Stage.LAUGHS:
			whole = lie.laugh_seconds
		Stage.UP:
			whole = lie.up_seconds
	return clampf(age / whole, 0.0, 1.0) if whole > 0.0 else 0.0


## It turns to whom it is after as it creeps, and is hit where it lies now.
func _turn_after(delta: float) -> void:
	if lie.creeps <= 0.0 or lie.turns <= 0.0 or after == ActorsScript.NONE or not actor.actors.is_open(after):
		return
	var off: Vector2 = actor.actors.places[after] - actor.place()
	if off.is_zero_approx():
		return
	var to: Vector2 = off.normalized()
	var most: float = deg_to_rad(lie.turns) * delta
	# (The sine of the angle to it is enough so near: no angle is asked for.)
	var turn: float = way.cross(to) if way.dot(to) > 0.0 else signf(way.cross(to) + 0.0001)
	way = DMath.rotated(way, clampf(turn, -most, most)).normalized()
	_lay_shape()


## Whether anybody that stands in play has a foot on it. A foe's is counted.
func _trodden() -> bool:
	if actor.actors == null:
		return false
	for at in actor.actors.open_ids(_ids):
		var id: int = _ids[at]
		if id == actor.id or not lie.holds(actor.actors.places[id] - actor.place(), way):
			continue
		var body: Actor = _standing(id)
		if body != null and not body.hovers():
			if treads.size() <= id:
				treads.resize(id + 1)
			treads[id] += 1
			return true
	return false


## The player of the other side who has trodden on it least, the nearest of those (NONE: none is about).
func _least_trod() -> int:
	if actor.actors == null:
		return ActorsScript.NONE
	var best: int = ActorsScript.NONE
	var fewest: int = 0
	var nearest: float = 0.0
	for at in actor.actors.open_ids(_ids):
		var id: int = _ids[at]
		if actor.actors.seat_of(id) == ActorsScript.NONE or actor.actors.team_of(id) == actor.team() or _standing(id) == null:
			continue
		var count: int = treads[id] if id < treads.size() else 0
		var far: float = actor.actors.places[id].distance_squared_to(actor.place())
		if best == ActorsScript.NONE or count < fewest or (count == fewest and far < nearest):
			best = id
			fewest = count
			nearest = far
	return best


## The body of actor `id`, if it stands in play (no prop's).
func _standing(id: int) -> Actor:
	var body := actor.actors.node_of(id) as Actor
	if body == null or body.prop != null or not body.is_present() or body.is_dying() or body.is_down() or body.is_out_of_reach():
		return null
	return body


## The first way of TRIES, then of TRIES_SHUT_IN, round `toward` with neither a wall, a pit nor a pillar within its
## reach, else the one with the most room before a wall or a pillar.
func _free_way(toward: Vector2) -> Vector2:
	if actor.projectiles == null:
		return toward
	var grid: RoomGrid = actor.projectiles.grid()
	var at: Vector2 = actor.place()
	var best: Vector2 = toward
	var most: float = -1.0
	for i in TRIES.size() + TRIES_SHUT_IN.size():
		var degrees: float = TRIES[i] if i < TRIES.size() else TRIES_SHUT_IN[i - TRIES.size()]
		var one: Vector2 = DMath.rotated(toward, deg_to_rad(degrees))
		var tip: Vector2 = at + one * lie.reach
		if grid.line_clear(at, tip) and grid.walk_clear(at, tip):
			return one
		var room: float = grid.clear_run(at, one, lie.reach)
		if room > most:
			most = room
			best = one
	return best


func _on_damage_dealt(caster: int, target: Node, _amount: float, _position: Vector2) -> void:
	# (What it threw itself never springs it.)
	if stage == Stage.LIES and target == actor and caster != actor.id:
		pressed = pressed or actor.combat.push_on(actor) >= lie.sprung_by


func _on_hit_landed(caster: int, target: Node, _amount: float, _position: Vector2, _kind: StringName, shot: int, card: StringName) -> void:
	if (stage == Stage.WHIPS or stage == Stage.SPRUNG) and is_blow(caster, shot, card):
		struck = struck or (target != actor and target is Actor and (target as Actor).prop == null)


## Whether a hit (`Events.hit_landed`) as it is sprung or whips up is its blow's: no shot of it in the air, no status.
func is_blow(caster: int, shot: int, card: StringName) -> bool:
	return caster == actor.id and shot < 0 and card != &""


func _on_body_pressed(body: int) -> void:
	pressed = pressed or (stage == Stage.LIES and body == actor.id)


func _on_cast_left(caster: int, staff: int) -> void:
	if stage == Stage.SPRUNG and caster == actor.id and staff == blow:
		_enter(Stage.WHIPS)


func _on_cast_interrupted(caster: int, staff: int, _tag: int) -> void:
	if stage == Stage.SPRUNG and caster == actor.id and staff == blow:
		cancel()


func _enter(next: Stage) -> void:
	var was_flat: bool = is_flat()
	if stage == Stage.LIES and actor.spells != null:
		# What it cast as it lay (`AIStands.lie`) is broken off, before its blow winds up or it gets up.
		actor.spells.interrupt_winds(actor.id)
	stage = next
	age = 0.0
	if actor.hurtbox == null:
		return
	if is_flat():
		_lay_shape()
	elif was_flat:
		actor.hurtbox.stand()


func _lay_shape() -> void:
	if actor.hurtbox != null:
		actor.hurtbox.lie(way * lie.hit_at, lie.hit_radius)


func _tell(cue: StringName, off: Vector2) -> void:
	if cue != &"" and actor.events != null:
		actor.events.cue_shown.emit(actor.id, cue, actor.place() + off, way, 0.0, Color.WHITE, 0)
