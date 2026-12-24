class_name StaffFlame
extends ActorLook
## A flame a body carries that shows how ready its staff is (the Grave Lantern,
## content/enemies/grave_lantern/): whole with a full pool of mana, down to `low` with none, so its
## foes see when it has just cast and how soon it casts again. It lights as its body has spawned in
## and goes out as the body falls into a hole.
##
## It draws with two nodes of the scene, either left out: `flame`, a strip of `frames` side by side
## under the body's `Sprite` or a loose part of it (a `Sprite2D` it rides), and `lamp`, the light it throws
## on the world round it (`BodyLamp`). For a body of one staff: it reads the mana of the staff on show
## (`BodyView.mana`), whichever that is on an elite with more.
##
## Smooth (docs/STYLE.md): its level only ever eases, over EASE_SECONDS for a whole change. Nothing
## here allocates per frame, and the frame is set only as it changes.

const EASE_SECONDS: float = 0.35

@export var flame: Sprite2D = null
@export var lamp: BodyLamp = null
@export_range(1, 32) var frames: int = 1
@export_range(0.0, 30.0, 0.5) var fps: float = 8.0
## How much of it is left with no mana.
@export_range(0.0, 1.0) var low: float = 0.25

## How much of it burns now (0 to 1).
var level: float = 0.0

var _clock: float = 0.0
var _body_sprite: Sprite2D = null


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	if flame != null:
		# On the bodies' shared page, so it breaks no run of them.
		flame.texture = TexturePage.shared_of(flame.texture)
		flame.hframes = frames
		_body_sprite = flame.get_parent() as Sprite2D
	_show()


## A body given back by a snapshot shows its flame as it stands.
func sync() -> void:
	level = _wanted()
	_show()


func step(delta: float) -> void:
	_clock += delta
	level = move_toward(level, _wanted(), delta / EASE_SECONDS)
	_show()


## How much of it should burn: its staff's mana, from `low` up.
func _wanted() -> float:
	if seen == null or seen.is_spawning():
		return 0.0
	var share: float = clampf(seen.mana / seen.max_mana, 0.0, 1.0) if seen.max_mana > 0.0 else 1.0
	return lerpf(low, 1.0, share) * (1.0 - seen.fall_share())


func _show() -> void:
	if lamp != null:
		lamp.level = level
	if flame == null:
		return
	flame.self_modulate.a = level
	if _body_sprite != null and flame.position != _body_sprite.offset:
		flame.position = _body_sprite.offset
	var frame: int = int(_clock * fps) % frames
	if flame.frame != frame:
		flame.frame = frame
