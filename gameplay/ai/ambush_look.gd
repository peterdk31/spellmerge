class_name AmbushLook
extends ActorLook
## What is seen round a body that lies in wait (`Ambush`), besides the body itself (`LyingPose`):
##
## - **A shot that passes over it** as it lies stirs the grass that hides it (`grass`) and rustles (`rustle_cue`): it was
##   not hit, and that is seen.
## - **Whom its blow struck** sees stars for a while. A look only: nothing is taken from them.
##
## Drawn only.

## The most slots of shots looked through a frame.
const LOOKED: int = 160
@export var grass: Array[LyingPart] = []
## Where a shot is over it: so far along the way it lies, so near (px).
@export var over_at: float = 76.0
@export var over_near: float = 50.0
@export var rustle_cue: StringName = &""
@export var rustle_every: float = 0.12
## How long whom it struck sees stars (s).
@export var stars_for: float = 1.6

var _stars: DizzyStars = null
var _quiet: float = 0.0
var _slot: int = 0


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	if _stars == null:
		_stars = DizzyStars.new()
		add_child(_stars)
	if actor.events != null and not ViewLater.hears(actor.events.hit_landed, _on_struck):
		ViewLater.hear_at(actor.events.hit_landed, _on_struck, _struck_moment)


func step(delta: float) -> void:
	_quiet -= delta
	if seen.ambush_stage() == Ambush.Stage.LIES:
		_look_over()
	if _stars != null:
		_stars.step(delta)


## The stars on their own from here on (its body dies): whoever takes them steps and frees them. Null once taken.
func hand_over() -> DizzyStars:
	var going: DizzyStars = _stars
	_stars = null
	if going != null:
		remove_child(going)
	return going


## How many see stars now.
func dizzy() -> int:
	return _stars.count() if _stars != null else 0


## Whom it strikes (a prop sees no stars): null leaves the event.
func _struck_moment(sent: Array) -> Variant:
	if actor == null or actor.ambush == null or not actor.ambush.is_blow(sent[0], sent[5], sent[6]):
		return null
	var who := sent[1] as Actor
	return [who.get_instance_id()] if who != null and who != actor and who.prop == null else null


func _on_struck(_caster: int, _target: Node, _amount: float, _position: Vector2, _kind: StringName, _shot: int, _card: StringName, who: int) -> void:
	var body := instance_from_id(who) as Actor
	if body != null and _stars != null and seen.ambush_stage() in [Ambush.Stage.SPRUNG, Ambush.Stage.WHIPS]:
		_stars.over(body, stars_for)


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
