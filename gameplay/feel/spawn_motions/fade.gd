extends "res://gameplay/feel/spawn_motions/spawn_motion.gd"
## The motion `fade` (the owner, 2026-12-04: animation may be smooth, docs/STYLE.md, "Smooth"): the
## body is clear through the mark, then fades in, eased, until it is whole as it lands. A continuous
## motion (`continuous`): it is not drawn in stepped frames, and the style's check asks only that it
## animates and never pops. Drawn from the share alone (a fresh look draws it the same). View only.

## The bodies faded (by instance id): their alpha at the last cut, in thousandths.
var _drawn: Dictionary[int, int] = {}


func continuous() -> bool:
	return true


## The alpha of a body at `share` of its spawn as `style` times it: 0 through the mark, then eased
## (smoothstep) up to 1 at the end.
static func alpha(share: float, style: SpawnStyle) -> float:
	if share <= style.mark_end:
		return 0.0
	return smoothstep(0.0, 1.0, clampf((share - style.mark_end) / (1.0 - style.mark_end), 0.0, 1.0))


func apply(body: Actor, share: float, style: SpawnStyle) -> void:
	var a: float = alpha(share, style)
	_drawn[body.get_instance_id()] = roundi(a * 1000.0)
	RenderingServer.canvas_item_set_modulate(body.get_canvas_item(), Color(1.0, 1.0, 1.0, a))


func put_back(key: int, body: Actor) -> void:
	if body != null:
		RenderingServer.canvas_item_set_modulate(body.get_canvas_item(), Color.WHITE)
	_drawn.erase(key)
	forget(key)


## Its alpha at its last cut, in thousandths (empty: not drawn; tests).
func look_of(body: Actor) -> PackedInt32Array:
	var key: int = body.get_instance_id()
	if not _drawn.has(key):
		return PackedInt32Array()
	return PackedInt32Array([_drawn[key]])
