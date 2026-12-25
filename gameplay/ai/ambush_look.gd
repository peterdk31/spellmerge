class_name AmbushLook
extends ActorLook
## What is seen round a body that lies in wait (`Ambush`), besides the body itself (`LyingPose`):
##
## - **A shot that passes over it** as it lies stirs the grass that hides it (`grass`) and rustles (`rustle_cue`): it was
##   not hit, and that is seen.
## - **Whom its blow struck** sees stars for a while. A look only: nothing is taken from them.
##
## Drawn only.

## The most slots of shots looked through a frame, and those struck at once.
const LOOKED: int = 160
const MOST: int = 4
const STARS: int = 4
## The stars go round so far over a head (px), so wide and so deep, so often a second.
const OVER: float = 40.0
const ROUND: Vector2 = Vector2(15.0, 5.0)
const RATE: float = 1.1
const COLOURS: Array[Color] = [Color(0.95, 0.76, 0.19), Color(1.0, 0.953, 0.651)]

@export var grass: Array[LyingPart] = []
## Where a shot is over it: so far along the way it lies, so near (px).
@export var over_at: float = 76.0
@export var over_near: float = 50.0
@export var rustle_cue: StringName = &""
@export var rustle_every: float = 0.12
## How long whom it struck sees stars (s).
@export var stars_for: float = 1.6

var _struck: Array[Actor] = []
var _left: PackedFloat32Array = PackedFloat32Array()
var _time: float = 0.0
var _quiet: float = 0.0
var _slot: int = 0


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	top_level = true
	z_as_relative = false
	z_index = RoomBase.LIT_Z
	if actor.events != null and not ViewLater.hears(actor.events.damage_dealt, _on_struck):
		ViewLater.hear_at(actor.events.damage_dealt, _on_struck, _struck_moment)


func step(delta: float) -> void:
	_time += delta
	_quiet -= delta
	if seen.ambush_stage() == Ambush.Stage.LIES:
		_look_over()
	var had: bool = not _struck.is_empty()
	for n in range(_struck.size() - 1, -1, -1):
		_left[n] -= delta
		if _left[n] <= 0.0 or not is_instance_valid(_struck[n]):
			_struck.remove_at(n)
			_left.remove_at(n)
	if had:
		queue_redraw()


## How many see stars now.
func dizzy() -> int:
	return _struck.size()


## Whom its blow strikes (a prop sees no stars): null leaves the event.
func _struck_moment(sent: Array) -> Variant:
	if actor == null or sent[0] != actor.id or actor.ambush == null or not (actor.ambush.stage in [Ambush.Stage.SPRUNG, Ambush.Stage.WHIPS]):
		return null
	var who := sent[1] as Actor
	return [who.get_instance_id()] if who != null and who != actor and who.prop == null else null


func _on_struck(_caster: int, _target: Node, _amount: float, _position: Vector2, who: int) -> void:
	var body := instance_from_id(who) as Actor
	if body == null:
		return
	var at: int = _struck.find(body)
	if at < 0:
		if _struck.size() >= MOST:
			return
		_struck.append(body)
		_left.append(0.0)
		at = _struck.size() - 1
	_left[at] = stars_for


## Looks through the shots, so many a frame, for one over it.
func _look_over() -> void:
	var shots: ShotView = actor.projectiles.shot_view if actor.projectiles != null else null
	if shots == null or shots.slot_high() <= 0 or _quiet > 0.0:
		return
	var middle: Vector2 = BodyView.drawn_of(actor) + seen.ambush_way() * over_at
	var high: int = shots.slot_high()
	for n in mini(LOOKED, high):
		_slot = (_slot + 1) % high
		if shots.is_alive(_slot) and shots.get_position_of(_slot).distance_squared_to(middle) < over_near * over_near:
			_quiet = rustle_every
			var at: Vector2 = shots.get_position_of(_slot)
			LookCues.ask(rustle_cue, actor.id, at)
			for part in grass:
				part.stir(at)
			return


func _draw() -> void:
	for n in _struck.size():
		if not is_instance_valid(_struck[n]):
			continue
		var there: float = smoothstep(0.0, 0.25, _left[n]) * (1.0 - smoothstep(stars_for - 0.15, stars_for, _left[n]))
		var middle: Vector2 = BodyView.drawn_of(_struck[n]) - Vector2(0.0, OVER)
		for k in STARS:
			var turn: float = TAU * (_time * RATE + float(k) / STARS)
			var near: float = 0.5 + 0.5 * sin(turn)
			var size: float = roundf(lerpf(2.0, 3.5, near) * there * 2.0) * 0.5
			var at: Vector2 = ((middle + Vector2(cos(turn), sin(turn)) * ROUND) * 2.0).round() * 0.5
			var colour: Color = Color(COLOURS[k % 2], there)
			draw_rect(Rect2(at - Vector2(size, 0.5), Vector2(size * 2.0, 1.0)), colour)
			draw_rect(Rect2(at - Vector2(0.5, size), Vector2(1.0, size * 2.0)), colour)
			draw_rect(Rect2(at - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), colour)
