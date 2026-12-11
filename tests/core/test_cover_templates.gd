extends "res://tests/support/suite.gd"
## Each template's ground cover worked out once (core/base/cover_templates.gd, open-world OW10c): a
## piece's cover from its template's kept cover (`cover_of`, and `cover_at` with no node of the piece)
## is `CoverLayout.of_piece` of the piece, field for field, for every room of the game in every
## mirroring at a place in the world; a second piece of a template works nothing out again; other
## kinds, or another resource of the template, are worked out afresh; and a layout that is no piece a
## biome laid (no mirror meta: the row run's room) is `of_piece`'s own, never kept.
# unit-test-heavy
const RegistryScript := preload("res://core/registry/registry.gd")
const GRASS: CoverKind = preload("res://tests/core/fixtures/cover_content/cover/test_grass/test_grass.tres")

const MIRRORS: Array[int] = [0, PieceShape.MIRROR_X, PieceShape.MIRROR_Y, PieceShape.MIRROR_X | PieceShape.MIRROR_Y]
## Where the pieces stand in the world (off the origin, on the 32 px grid).
const PLACE := Vector2(1952.0, -640.0)

var _registry: RegistryScript


func before_each() -> void:
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


func _rooms() -> Array[RoomBase]:
	var found: Array[RoomBase] = []
	for item: Resource in _registry.get_all(&"rooms"):
		if item is RoomBase and (item as RoomBase).scene != null:
			found.append(item as RoomBase)
	return found


## The test grass made to fill `biome` (so every room has cover to compare).
func _grass(biome: StringName) -> Array[CoverKind]:
	var kind := GRASS.duplicate() as CoverKind
	kind.biomes = [biome] as Array[StringName]
	kind.fill_density = 0.08
	return [kind] as Array[CoverKind]


## `room`'s layout as a biome lays it: built with no sim, at `place`, mirrored as `mirror` says.
func _piece(room: RoomBase, place: Vector2, mirror: int) -> Node:
	var layout: Node = own(room.build()) as Node
	layout.set_meta(PieceShape.GROUND_MIRROR_META, Vector2i(1 if (mirror & PieceShape.MIRROR_X) != 0 else 0, 1 if (mirror & PieceShape.MIRROR_Y) != 0 else 0))
	(layout as Node2D).position = place
	return layout


func _same(a: CoverLayout, b: CoverLayout, what: String) -> void:
	check_equal([a.room_key, a.origin, a.size, a.columns, a.rows], [b.room_key, b.origin, b.size, b.columns, b.rows], "%s: the same grid" % what)
	check_equal(a.kinds, b.kinds, "%s: the same kinds" % what)
	check(a.cells == b.cells, "%s: the same cells" % what)
	check(a.blocked == b.blocked, "%s: the same blocking" % what)
	check_equal(a.problems(), b.problems(), "%s: the same problems" % what)


func test_a_template_kept_places_every_piece_as_of_piece_does() -> void:
	var rooms: Array[RoomBase] = _rooms()
	check(rooms.size() > 10, "the game's rooms are read")
	for room in rooms:
		var kinds: Array[CoverKind] = _grass(room.biome)
		var kept := CoverTemplates.new()
		var by_node := CoverTemplates.new()
		for mirror: int in MIRRORS:
			var piece: Node = _piece(room, PLACE, mirror)
			var fresh: CoverLayout = CoverLayout.of_piece(piece, room, kinds)
			# The way `of_piece` worked it out before templates: `of`, then placed within its shape.
			var extent: Vector2 = PieceShape.of(piece).size
			var before: CoverLayout = CoverLayout.of(piece, room, kinds)
			_same(fresh, before.placed(PLACE, mirror, extent if extent.x > 0.0 and extent.y > 0.0 else before.size), "%s mirrored %d (as before)" % [room.id, mirror])
			var what: String = "%s mirrored %d" % [room.id, mirror]
			# `cover_at` first: its template is worked out from a layout of its own.
			_same(kept.cover_at(room.id, room, PLACE, mirror, kinds), fresh, what + " (no node)")
			_same(kept.cover_of(room.id, room, piece, kinds), fresh, what + " (kept)")
			_same(by_node.cover_of(room.id, room, piece, kinds), fresh, what + " (from its node)")
		check_equal(kept.count(), 1, "%s: its template worked out once for every piece" % room.id)


func test_other_kinds_or_another_resource_are_worked_out_afresh() -> void:
	var room: RoomBase = _registry.get_resource(&"rooms", &"arena_04") as RoomBase
	check(room != null, "the room is known")
	var kept := CoverTemplates.new()
	var piece: Node = _piece(room, PLACE, PieceShape.MIRROR_X)
	var some: Array[CoverKind] = _grass(room.biome)
	var none: Array[CoverKind] = []
	check(kept.cover_of(room.id, room, piece, some).count() > 0, "with grass it has cover")
	_same(kept.cover_of(room.id, room, piece, none), CoverLayout.of_piece(piece, room, none), "with no kinds")
	check_equal(kept.cover_of(room.id, room, piece, none).count(), 0, "and none lies")
	var other := room.duplicate() as RoomBase
	other.cover_fill = false
	_same(kept.cover_of(room.id, other, piece, some), CoverLayout.of_piece(piece, other, some), "another resource of the template")
	kept.clear()
	check_equal(kept.count(), 0, "cleared, nothing is kept")


func test_a_layout_no_biome_laid_is_never_kept() -> void:
	var room: RoomBase = _registry.get_resource(&"rooms", &"arena_04") as RoomBase
	var kinds: Array[CoverKind] = _grass(room.biome)
	var kept := CoverTemplates.new()
	var layout: Node = own(room.build()) as Node
	_same(kept.cover_of(room.id, room, layout, kinds), CoverLayout.of(layout, room, kinds), "the row run's room")
	check_equal(kept.count(), 0, "and nothing is kept")
	check_equal(kept.cover_at(&"missing", null, PLACE, 0, kinds).count(), 0, "no room: an empty cover")
