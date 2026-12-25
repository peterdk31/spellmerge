extends Node2D
## Props an add woke from (`EnemyAdds.At.PROPS`, graveyard GY11): the prop is gone from the game at once
## (`Events.prop_woken`) and the add spawns in its place, so what is left to see of the prop is a look
## Feel leaves there: its art (its `Sprite`, as it was drawn then) fading out, eased, over FADE_TIME,
## while the add's spawn mark opens under it, so nothing goes in one jump.
##
## View only: nothing in the game reads it; it runs on Feel's clock. A pool that grows only when more
## fade at once than ever before.

const SwallowedPropsScript := preload("res://gameplay/feel/swallowed_props.gd")

## The seconds a prop fades out over: gone as the add in its place shows (`SpawnStyle.mark_end`).
const FADE_TIME: float = 0.32

var _sprites: Array[Sprite2D] = []
## Each piece's alpha as it was, and Feel's seconds since it woke (below 0: a free piece).
var _alpha: PackedFloat32Array = PackedFloat32Array()
var _age: PackedFloat32Array = PackedFloat32Array()


## `prop_woken` (heard through ViewLater, after the steps, while the prop's node is still there): its
## art stays where it was and fades. Nothing for a body with no art.
func on_woken(_actor: int, prop: Node) -> void:
	if not is_instance_valid(prop):
		return
	var art := prop.get_node_or_null("Sprite") as Sprite2D
	if art == null or art.texture == null or not art.visible:
		return
	var at: int = _take()
	var sprite: Sprite2D = _sprites[at]
	SwallowedPropsScript.copy_art(art, sprite)
	sprite.global_transform = art.global_transform
	sprite.modulate = art.modulate
	sprite.visible = true
	_alpha[at] = art.modulate.a
	_age[at] = 0.0


## The pieces fade on by Feel's `delta`; one all clear is gone.
func step(delta: float) -> void:
	for i in _sprites.size():
		if _age[i] < 0.0:
			continue
		_age[i] += delta
		_sprites[i].modulate.a = _alpha[i] * fade_of(_age[i])
		if _age[i] >= FADE_TIME:
			_age[i] = -1.0
			_sprites[i].visible = false


## How much of a piece shows `age` seconds after it woke.
static func fade_of(age: float) -> float:
	return 1.0 - smoothstep(0.0, FADE_TIME, age)


## Every piece gone at once (a new room).
func clear() -> void:
	for i in _sprites.size():
		_age[i] = -1.0
		_sprites[i].visible = false


## How many props are fading out now (for tests).
func count() -> int:
	var many: int = 0
	for age: float in _age:
		if age >= 0.0:
			many += 1
	return many


## A free piece, a new one when none is.
func _take() -> int:
	for i in _sprites.size():
		if _age[i] < 0.0:
			return i
	var sprite := Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	_sprites.append(sprite)
	_alpha.append(1.0)
	_age.append(-1.0)
	return _sprites.size() - 1
