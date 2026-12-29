extends "res://tests/support/suite.gd"
## The icons of the kinds of room (`RoomKind.icon`, tools/kind_icon_art.py; the owner, 2026-12-29: "No
## words. The icons have to do it alone."): every kind a chamber run can lay has one, a whole picture of the sheet, and no
## two rooms a player tells apart share one. (That their shapes differ: tools/test_kind_icon_art.py.)

const RegistryScript := preload("res://core/registry/registry.gd")
const KindIconScript := preload("res://gameplay/feel/kind_icon.gd")

var _registry: RegistryScript = null


func before_each() -> void:
	_registry = root.get_node("Registry") as RegistryScript


## Every kind some chamber run can lay, by row.
func _laid() -> Array[StringName]:
	var out: Array[StringName] = []
	for item: Resource in _registry.get_all(&"runs"):
		for level: ChamberRules in (item as RunDefinition).chambers:
			var kinds: Array[StringName] = [level.rules.start_kind, level.mini_boss_kind]
			for rule: KindRule in level.rules.kinds:
				kinds.append(rule.kind)
			for breather: BreatherRow in level.breather_rows:
				kinds.append_array(breather.kinds)
			for kind: StringName in kinds:
				if kind != &"" and not out.has(kind):
					out.append(kind)
	return out


func test_every_kind_a_chamber_run_lays_has_an_icon() -> void:
	var laid: Array[StringName] = _laid()
	check(laid.size() >= 18, "the kinds are found: %s" % [laid])
	var by_column: Dictionary[float, String] = {}
	for id: StringName in laid:
		var kind := _registry.get_resource(&"room_kinds", id) as RoomKind
		var icon := kind.icon as AtlasTexture
		check(icon != null and icon.atlas == KindIconScript.SHEET, "%s has an icon on the sheet (tools/kind_icon_art.py)" % id)
		if icon == null:
			continue
		var side: float = KindIconScript.SIDES[0]
		check(icon.region.size == Vector2(side, side) and fmod(icon.region.position.x, side) == 0.0 and icon.region.position.y == 0.0, "%s's is a whole picture: %s" % [id, icon.region])
		check(icon.region.end.x <= KindIconScript.SHEET.get_width() - KindIconScript.MARK_ART, "%s's lies on the sheet" % id)
		var shared: String = by_column.get(icon.region.position.x, kind.display_name)
		check_equal(kind.display_name, shared, "%s shares its icon only with a room of its name" % id)
		by_column[icon.region.position.x] = kind.display_name


## A map at any scale shows an icon at a size no pixel of it is lost at, and never past its room.
func test_an_icon_is_drawn_whole() -> void:
	for room in range(8, 80):
		var side: float = KindIconScript.side_for(float(room))
		check(side <= float(room) and side in [8.0, 16.0, 32.0, 64.0], "in %d: %s" % [room, side])
