extends RefCounted
## A prop's long shade (`PropStateLook.casts`): one `CastShade` at its feet, kept across its looks. Its height
## eases from what it was to each look's over the look's `fade`, or with none (and wherever a shape grows) as long as the
## look's strips take to come to rest (a stone falling, a rod getting up), and comes up as the prop spawns. A look that throws another shape
## (`casts_shape`) puts another in its place: Feel fades the one into the other (gameplay/feel/lit_shades.gd). View only.

## Drawn only: none of it is state.
const VIEW_ONLY: bool = true
## The least time a change of height takes when its look says none (s).
const EASE_LEAST: float = 0.3
## Two looks whose shapes begin before the foot by this much of their height apart have one: their px are rounded.
const SAME_BELOW: float = 0.01

var node: CastShade = null
var _from: float = 0.0
var _to: float = 0.0
## Its height now, before how far the prop has come.
var _now: float = 0.0
var _clock: float = 0.0
var _seconds: float = 0.0


## From here on the shade of `look`, a prop's on `ground` (from its feet) whose drawings are those of `place`: at
## once (`at_rest`), else eased from what it is now. `holder`: what the node is put under, at the prop's feet.
func show_look(holder: Node, look: PropStateLook, ground: Rect2, place: Vector2, at_rest: bool) -> void:
	if node == null and look.casts <= 0.0:
		return
	_from = _now
	_to = look.casts
	_clock = 0.0
	_seconds = 0.0 if at_rest else (look.fade if look.fade > 0.0 else maxf(look.settle_seconds(), EASE_LEAST))
	if not at_rest and look.casts_shape and _to > _from:
		# What gets up throws the shape it comes to rest in: that grows as long as the getting up takes.
		_seconds = maxf(_seconds, look.settle_seconds())
	# What casts none any more shrinks as it was.
	if _to > 0.0:
		_put(holder, look, ground, place)


## It casts none, at once.
func none() -> void:
	_from = 0.0
	_to = 0.0
	_now = 0.0
	_seconds = 0.0
	if node != null:
		node.height = 0.0


## `delta` on, the prop `come` of the way in (1: it stands).
func step(delta: float, come: float) -> void:
	if node == null:
		return
	_clock += delta
	_now = lerpf(_from, _to, 1.0 if _seconds <= 0.0 else smoothstep(0.0, _seconds, _clock))
	node.height = _now * come


## Whether its height is still on its way.
func eases() -> bool:
	return node != null and _clock < _seconds


## The node that throws `look`'s shape: the one there is when that is its shape already.
func _put(holder: Node, look: PropStateLook, ground: Rect2, place: Vector2) -> void:
	var art: Texture2D = null
	var region := Rect2i()
	var at := Vector2.ZERO
	if look.casts_shape:
		var body: PropLayer = look.layers[0] if not look.layers.is_empty() else null
		art = PropLayer.pick_at(look.casts_art, look.casts_others, place)
		if art == null and body != null:
			art = body.drawing_at(place)
			region = Rect2i(Vector2i(body.rest_frame() * body.frame_px().x, 0), body.frame_px())
			at = body.offset
	var below: float = look.casts_below / look.casts
	if node != null and node.art == art and node.region == region and node.position == at and absf(node.below - below) < SAME_BELOW:
		return
	var replaces: bool = node != null
	if replaces:
		holder.remove_child(node)
		node.queue_free()
	node = CastShade.new()
	node.name = "CastShade"
	node.replaces = replaces
	node.art = art
	node.region = region
	node.below = below
	node.position = at
	node.ground = Rect2(ground.position - at, ground.size)
	holder.add_child(node)
