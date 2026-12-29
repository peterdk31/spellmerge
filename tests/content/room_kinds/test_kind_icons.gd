extends "res://tests/support/suite.gd"
## The icons of the kinds of room (`RoomKind.icon`, tools/kind_icon_art.py; the owner, 2026-12-29: "No
## words. The icons have to do it alone.", and of the world run "Yes, the same icons"): every kind has one, a
## whole picture of the sheet, and two rooms share one only when the same thing waits in both. (That their
## shapes differ: tools/test_kind_icon_art.py.)

const RegistryScript := preload("res://core/registry/registry.gd")
const KindIconScript := preload("res://gameplay/feel/kind_icon.gd")

var _registry: RegistryScript = null


func before_each() -> void:
	_registry = root.get_node("Registry") as RegistryScript


## What waits in a room of `kind`, as an icon tells it.
static func _holds(kind: RoomKind) -> String:
	if not kind.special_fills().is_empty():
		return str(kind.special_fills())
	return kind.display_name if kind.fills_with_enemies() or kind.fill == RoomKind.FILL_NONE else String(kind.fill)


func test_every_kind_has_an_icon() -> void:
	var kinds: Array[Resource] = _registry.get_all(&"room_kinds")
	check(kinds.size() >= 27, "the kinds are found: %d" % kinds.size())
	var by_column: Dictionary[float, String] = {}
	for item: Resource in kinds:
		var kind := item as RoomKind
		var icon := kind.icon as AtlasTexture
		check(icon != null and icon.atlas == KindIconScript.SHEET, "%s has an icon on the sheet (tools/kind_icon_art.py)" % kind.id)
		if icon == null:
			continue
		var side: float = KindIconScript.SIDES[0]
		check(icon.region.size == Vector2(side, side) and fmod(icon.region.position.x, side) == 0.0 and icon.region.position.y == 0.0, "%s's is a whole picture: %s" % [kind.id, icon.region])
		check(icon.region.end.x <= KindIconScript.SHEET.get_width() - KindIconScript.MARK_ART - side, "%s's lies on the sheet, before the tick" % kind.id)
		check_equal(_holds(kind), by_column.get(icon.region.position.x, _holds(kind)), "%s shares its icon only with a room of the same" % kind.id)
		by_column[icon.region.position.x] = _holds(kind)
	check_equal(KindIconScript.region_of(null), Rect2(), "no kind: nothing told")
	check(not KindIconScript.region_of(RoomKind.new()).has_area(), "no icon: nothing told")


## A sign says with the mark that a fight comes first, but where its icon shows it or there is none.
func test_the_mark_of_a_fight_is_worn_where_the_icon_does_not_show_it() -> void:
	var worn: Dictionary[StringName, bool] = {
		&"rune_hollow": true, &"chamber_fire": true, &"fight": false, &"challenge": false, &"boss": false, &"lair": false,
		&"treasure": false, &"secret": false, &"rest": false,
	}
	for id: StringName in worn:
		check_equal(KindIconScript.wears_mark(_registry.get_resource(&"room_kinds", id) as RoomKind), worn[id], "%s's sign" % id)
	check(not KindIconScript.wears_mark(null), "no kind: no mark")


## A map at any scale shows an icon at a size no pixel of it is lost at, and never past its room.
func test_an_icon_is_drawn_whole() -> void:
	for room in range(12, 80):
		var side: float = KindIconScript.side_for(float(room))
		check(side <= float(room) and side in [12.0, 16.0, 24.0, 32.0, 64.0], "in %d: %s" % [room, side])
