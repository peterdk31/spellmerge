class_name CoverTemplates
extends RefCounted
## Each template's ground cover worked out once (open-world OW10c): a biome builds every piece of a
## template alike (`BiomeWorld` builds it with no sim), so a piece's cover is its template's
## (`CoverLayout.of_template`) placed where the piece stands (`CoverLayout.at_piece`), which is
## `CoverLayout.of_piece` byte for byte (tests/core/test_cover_templates.gd). The cover area and
## Feel's views each keep one, so a world's many pieces, and a piece laid again round the players,
## only place their template's.
##
## Only a piece a biome laid (its layout carries `PieceShape.GROUND_MIRROR_META`) is kept: any other
## layout (the row run's room, built by the run's chance) is worked out whole each time.

## By template id: [its `RoomBase`, its cover before it is placed]; kept for `_kinds`.
var _kept: Dictionary = {}
var _kinds: Array[CoverKind] = []


## The cover of `layout_root` (the piece `room_id` laid, `room` its template) at its place, with
## `kinds`: `CoverLayout.of_piece`'s, its template's kept.
func cover_of(room_id: StringName, room: RoomBase, layout_root: Node, kinds: Array[CoverKind]) -> CoverLayout:
	if layout_root == null or not layout_root.has_meta(PieceShape.GROUND_MIRROR_META):
		return CoverLayout.of_piece(layout_root, room, kinds)
	return _template(room_id, room, layout_root, kinds).at_piece(layout_root)


## The cover of a piece of template `room_id` (`room`) a biome laid at `place`, mirrored by `mirror`
## (`PieceShape.MIRROR_X`, `MIRROR_Y`), with `kinds`, as `cover_of` works it out from its layout: a
## template not kept is worked out from a layout of its own built for it (`RoomBase.build` with no sim,
## as a biome builds it), so a caller needs no piece's node (Feel's views, laid later). An empty cover
## when there is no room or it builds nothing.
func cover_at(room_id: StringName, room: RoomBase, place: Vector2, mirror: int, kinds: Array[CoverKind]) -> CoverLayout:
	var template: CoverLayout = _template(room_id, room, null, kinds)
	return template.at(place, mirror) if template != null else CoverLayout.new()


## Template `room_id`'s cover before it is placed (`CoverLayout.of_template`): kept, else worked out
## from `layout_root` (a piece of it), or from a layout built for it when that is null (null when
## none can be built).
func _template(room_id: StringName, room: RoomBase, layout_root: Node, kinds: Array[CoverKind]) -> CoverLayout:
	if kinds != _kinds:
		# Other kinds (a test's): every template worked out again.
		_kept.clear()
		_kinds = kinds.duplicate()
	var kept: Array = _kept.get(room_id, [])
	if not kept.is_empty() and kept[0] == room:
		return kept[1] as CoverLayout
	var built: Node = null
	if layout_root == null:
		built = room.build() if room != null else null
		if built == null:
			return null
	var made: CoverLayout = CoverLayout.of_template(layout_root if layout_root != null else built, room, kinds)
	if built != null:
		built.free()
	_kept[room_id] = [room, made]
	return made


## How many templates are kept.
func count() -> int:
	return _kept.size()


## Every template forgotten.
func clear() -> void:
	_kept.clear()
	_kinds.clear()
