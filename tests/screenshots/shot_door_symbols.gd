extends "res://tests/support/screenshot.gd"
## Every kind of room a chamber run's door may lead to, its symbol side by side with its name
## (docs/milestones/chamber-runs.md, CH2): large, and at the size a doorway draws it (`door_symbols`).
const KindSymbolLook := preload("res://gameplay/feel/kind_symbol.gd")
const OWN_ROOMS: Array[StringName] = [&"shop", &"spellmerger", &"rest", &"challenge", &"rune_hollow", &"boss"]
const COLUMNS: int = 5
const CELL := Vector2(240.0, 210.0)
const LARGE: int = 12
const DOORWAY: int = 3


func take() -> void:
	if not need(["Registry"]):
		return
	var kinds: Array[RoomKind] = []
	for kind: RoomKind in root.get_node("Registry").call(&"get_all", &"room_kinds"):
		if String(kind.id).begins_with("chamber_") or OWN_ROOMS.has(kind.id):
			kinds.append(kind)
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	var back := ColorRect.new()
	back.color = Palette.shades_of(&"stone")[0]
	back.size = Vector2(1280.0, 720.0)
	layer.add_child(back)
	var sheet := Node2D.new()
	layer.add_child(sheet)
	sheet.draw.connect(_draw_kinds.bind(sheet, kinds))
	for at in kinds.size():
		var label := Label.new()
		var kind: RoomKind = kinds[at]
		label.text = kind.display_name
		label.position = _corner(at) + Vector2(0.0, LARGE * RoomKind.SYMBOL_SIDE + 8.0)
		layer.add_child(label)
	await settle()
	await shot("door_symbols")


func _corner(at: int) -> Vector2:
	return Vector2(50.0, 40.0) + Vector2(at % COLUMNS, floori(float(at) / COLUMNS)) * CELL


func _draw_kinds(sheet: Node2D, kinds: Array[RoomKind]) -> void:
	for at in kinds.size():
		var pixels: PackedByteArray = kinds[at].symbol_pixels()
		var shades: PackedColorArray = Palette.shades_of(kinds[at].light)
		KindSymbolLook.draw(sheet, pixels, shades, _corner(at), RoomKind.SYMBOL_SIDE, LARGE)
		KindSymbolLook.draw(sheet, pixels, shades, _corner(at) + Vector2(110.0, 60.0), RoomKind.SYMBOL_SIDE, DOORWAY)
