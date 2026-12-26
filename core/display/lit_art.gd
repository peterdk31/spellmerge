class_name LitArt
extends RefCounted
## The art the spells light (gameplay/feel/lit_bodies.gd; the owner, 2026-12-26): a body's own sprites drawn
## through one of a few shared materials, so lighting them takes no second sprite and no draw call. Only the
## renderer is told: the node's `material` stays null, so whoever asks whether a sprite wears a material of its
## own (the shared texture pages, a body's glow, its cut at the floor) is answered as before.
##
## Whoever gives a sprite a material for a while and takes it off again (`material = null`) calls `again`, or the
## sprite would be left out of the light until it is found anew. The paints belong to whoever lights the bodies:
## here are only their RIDs, and with none laid out (spell light off, a headless test) nothing is done.

## On a sprite that is lit: which paint it wears.
const META: StringName = &"lit_art"

static var _paints: Array[RID] = []


## The paints' materials, by number (none: no body is lit).
static func lay_out(paints: Array[RID]) -> void:
	_paints = paints


## `item` drawn through paint `number` from now on, unless it draws with a material of its own.
static func wear(item: CanvasItem, number: int) -> void:
	item.set_meta(META, number)
	again(item)


## The paint `item` wore put on again (its own material was taken off).
static func again(item: CanvasItem) -> void:
	if item.material != null or not item.has_meta(META):
		return
	var number: int = item.get_meta(META)
	if number < _paints.size():
		RenderingServer.canvas_item_set_material(item.get_canvas_item(), _paints[number])


## `item` lit no more.
static func take_off(item: CanvasItem) -> void:
	if not item.has_meta(META):
		return
	item.remove_meta(META)
	if item.material == null:
		RenderingServer.canvas_item_set_material(item.get_canvas_item(), RID())
