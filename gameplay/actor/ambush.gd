class_name Ambush
extends ActorComponent
## A body that lies in wait (`AttackPlan.lies`, `LieInWait`). The actor adds it itself for a body whose attacks do
## (`AIProfile.lies_any`).
##
##     DOWN    it falls flat along `way`. It can still be hit.
##     LIES    it lies there: shots pass over it (its hurtbox is off). A foe's foot on it springs it, and a while with
##             none has it get up.
##     SPRUNG  its attack's staff winds up (its brain presses it, `AIBrain`), and it can be hit again.
##     WHIPS   the blow has left: whom it strikes is counted, and after `LieInWait.judged_after` it is dazed if that
##             was nobody.
##     UP      nobody came, or a phase called it off: it gets up.
##
## Its brain asks `holds` while there is nothing to cast, and `gave_up` for whether to end the attack. How it is drawn is
## its body's (`LyingPose`, by `BodyView`).

enum Stage { NONE, DOWN, LIES, SPRUNG, WHIPS, UP }

const ActorsScript := preload("res://core/actors/actors.gd")
## The ways it looks for room to lie, from the one it aims at outward (degrees).
const TRIES: Array[float] = [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 135.0, -135.0, 180.0]

## Scratch: the ids of a step.
const DERIVED: Array[StringName] = [&"_ids"]

var stage: Stage = Stage.NONE
var lie: LieInWait = null
## Seconds into its stage, and which way it lies (one unit long).
var age: float = 0.0
var way: Vector2 = Vector2.RIGHT
## Whether its blow struck somebody, and whether it got up with none made.
var struck: bool = false
var gave_up: bool = false

var _ids: PackedInt32Array = PackedInt32Array()


func attach() -> void:
	if actor.events != null and not actor.events.damage_dealt.is_connected(_on_damage_dealt):
		actor.events.damage_dealt.connect(_on_damage_dealt)


func detach() -> void:
	if actor.events != null and is_instance_valid(actor.events) and actor.events.damage_dealt.is_connected(_on_damage_dealt):
		actor.events.damage_dealt.disconnect(_on_damage_dealt)


func at_rest() -> bool:
	return stage == Stage.NONE and lie == null


## It falls flat by `asked`, along `toward` or the nearest way to that with room for it.
func lie_down(asked: LieInWait, toward: Vector2) -> void:
	lie = asked
	struck = false
	gave_up = false
	way = _free_way(toward.normalized() if not toward.is_zero_approx() else Vector2.RIGHT)
	_enter(Stage.DOWN)


## Whether it is down or on its way there or back, with nothing to cast.
func holds() -> bool:
	return stage == Stage.DOWN or stage == Stage.LIES or stage == Stage.UP


## Whether it is flat on the floor.
func is_flat() -> bool:
	return stage == Stage.LIES or stage == Stage.SPRUNG


## The staff it was sprung for let its cast go.
func whip() -> void:
	if stage == Stage.SPRUNG:
		_enter(Stage.WHIPS)


## Called off (a phase begins): it gets up from where it is.
func cancel() -> void:
	if stage == Stage.DOWN or is_flat():
		gave_up = true
		_enter(Stage.UP)


## The way it goes as it lies, for its mover (at most 1 long; none unless it creeps).
func creep() -> Vector2:
	if stage != Stage.LIES or lie.creeps <= 0.0 or actor.mover == null:
		return Vector2.ZERO
	return way * minf(lie.creeps / maxf(actor.mover.speed, 1.0), 1.0)


## It turns to `at` as it creeps.
func turn_to(at: Vector2, delta: float) -> void:
	if stage != Stage.LIES or lie.turns <= 0.0 or at.is_equal_approx(actor.place()):
		return
	var most: float = deg_to_rad(lie.turns) * delta
	var to: Vector2 = (at - actor.place()).normalized()
	# (The sine of the angle to it is enough so near: no angle is asked for.)
	var off: float = way.cross(to) if way.dot(to) > 0.0 else signf(way.cross(to) + 0.0001)
	way = DMath.rotated(way, clampf(off, -most, most)).normalized()


func step(delta: float) -> void:
	if stage == Stage.NONE:
		return
	if actor.combat != null and actor.combat.own_dazed(actor, actor.id):
		if stage != Stage.WHIPS:
			cancel()
		return
	age += delta
	match stage:
		Stage.DOWN:
			if age >= lie.down_seconds:
				_enter(Stage.LIES)
				_tell(lie.flat_cue, way * lie.head_from)
		Stage.LIES:
			if _trodden():
				_enter(Stage.SPRUNG)
				_tell(lie.tread_cue, way * lie.head_from)
			elif age >= lie.most_seconds:
				gave_up = true
				_enter(Stage.UP)
				_tell(lie.up_cue, Vector2.ZERO)
		Stage.WHIPS:
			if age >= lie.judged_after:
				_enter(Stage.NONE)
				if not struck:
					if actor.combat != null:
						actor.combat.daze(actor, lie.miss_seconds, lie.miss_takes)
					_tell(lie.miss_cue, Vector2.ZERO)
		Stage.UP:
			if age >= lie.up_seconds:
				_enter(Stage.NONE)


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
		Stage.UP:
			whole = lie.up_seconds
	return clampf(age / whole, 0.0, 1.0) if whole > 0.0 else 0.0


## Whether a foe that stands in play has a foot on it.
func _trodden() -> bool:
	if actor.actors == null:
		return false
	var mine: int = actor.team()
	for at in actor.actors.open_ids(_ids):
		var id: int = _ids[at]
		if actor.actors.team_of(id) == mine or not lie.holds(actor.actors.places[id] - actor.place(), way):
			continue
		var foe := actor.actors.node_of(id) as Actor
		if foe != null and foe.prop == null and foe.is_present() and not foe.is_dying() and not foe.is_out_of_reach() and not foe.hovers():
			return true
	return false


## The first way of TRIES round `toward` with neither a wall, a pit nor a pillar within its reach, else the one with the
## farthest wall.
func _free_way(toward: Vector2) -> Vector2:
	if actor.projectiles == null:
		return toward
	var grid: RoomGrid = actor.projectiles.grid()
	var at: Vector2 = actor.place()
	var best: Vector2 = toward
	var most: float = -1.0
	for degrees: float in TRIES:
		var one: Vector2 = DMath.rotated(toward, deg_to_rad(degrees))
		var tip: Vector2 = at + one * lie.reach
		if grid.line_clear(at, tip) and grid.walk_clear(at, tip):
			return one
		var room: float = at.distance_to(grid.clip_to_walls(at, tip))
		if room > most:
			most = room
			best = one
	return best


func _on_damage_dealt(caster: int, target: Node, _amount: float, _position: Vector2) -> void:
	if stage == Stage.WHIPS or stage == Stage.SPRUNG:
		struck = struck or (caster == actor.id and target is Actor and (target as Actor).prop == null)


func _enter(next: Stage) -> void:
	stage = next
	age = 0.0
	if actor.hurtbox != null:
		actor.hurtbox.set_enabled(next != Stage.LIES)


func _tell(cue: StringName, off: Vector2) -> void:
	if cue != &"" and actor.events != null:
		actor.events.cue_shown.emit(actor.id, cue, actor.place() + off, way, 0.0, Color.WHITE, 0)
