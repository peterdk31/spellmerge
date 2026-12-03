extends RefCounted
## The HUD's small pictures of the wards (run loop RL7b, docs/milestones/run-loop.md, "Relics"): a
## ward's shield (the corner panel's icon of a ward held, `ward_icons.gd`; the self and team wards' too,
## RL7c) and an element's warning
## sign (the builder's mark on a staff whose cast can hit its own caster, struck through when a ward
## covers it). Each element has its own mark inside (a flame, a crystal, a bolt), so neither is told by
## colour alone, and is drawn in its element's palette shades (Fire, Ice, Arc) inside the palette's
## Outline, a picture pixel a layout pixel. Pictures, a row a string: `d` the shadow, `m` the base, `l`
## the light, `.` nothing.

## The elements a ward is of, in `RelicBase.WARD_ELEMENTS`' order, and each one's palette material;
## then the passes (`RelicBase.PASSES`, run loop RL7c: the self and team wards), Mana and Bone.
const MATERIALS: Dictionary[StringName, StringName] = {&"fire": &"fire", &"frost": &"ice", &"lightning": &"arc", &"self": &"mana", &"team": &"bone"}
## A ward's shield, by element (7 × 8); a self ward's has a hole through it (its spells pass through
## its holder), a team ward's two figures joined.
const SHIELDS: Dictionary[StringName, PackedStringArray] = {
	&"fire": ["mmmmmmm", "mddlddm", "mdllddm", "mdllldm", ".mlllm.", ".mdldm.", "..mdm..", "...m..."],
	&"frost": ["mmmmmmm", "mddlddm", "mdllldm", "mlllllm", ".mlllm.", ".mdldm.", "..mdm..", "...m..."],
	&"lightning": ["mmmmmmm", "mdddldm", "mddlddm", "mdllldm", ".mdldm.", ".mlddm.", "..mdm..", "...m..."],
	&"self": ["mmmmmmm", "mlllldm", "mll.ldm", "ml...dm", ".ml.dm.", ".mlldm.", "..mdm..", "...m..."],
	&"team": ["mmmmmmm", "mdddddm", "mdldldm", "mdldldm", ".mlllm.", ".mdddm.", "..mdm..", "...m..."],
}
## An element's warning sign, by element (9 × 8): a triangle with the element's mark in it.
const WARNINGS: Dictionary[StringName, PackedStringArray] = {
	&"fire": ["....m....", "...mdm...", "...mlm...", "..mdldm..", "..mlllm..", ".mdllldm.", ".mddlddm.", "mmmmmmmmm"],
	&"frost": ["....m....", "...mdm...", "...mlm...", "..mlllm..", ".mlllllm.", ".mddlddm.", ".mdddddm.", "mmmmmmmmm"],
	&"lightning": ["....m....", "...mdm...", "...mlm...", "..mdldm..", ".mdllldm.", ".mddlddm.", ".mdldddm.", "mmmmmmmmm"],
}
## The size of each kind of picture, in layout pixels.
const SHIELD_SIZE: Vector2i = Vector2i(7, 8)
const WARNING_SIZE: Vector2i = Vector2i(9, 8)
## The palette's Outline, drawn round every picture and as a struck sign's line.
const OUTLINE: Color = Color("#14121f")
## A struck sign's line (the palette's Bone light), over its outline.
const STRIKE: Color = Color("#f4f1ea")


## The pictures' characters, as code points (read with `unicode_at`: no string a pixel).
const DOT: int = 46
const DARK: int = 100
const LIGHT: int = 108

## Each element's shades, read once (view only).
static var _shades: Dictionary[StringName, PackedColorArray] = {}


## The shades of `element`'s material (shadow, base, light; empty for an element no ward is of), read
## from the palette once.
static func shades_of(element: StringName) -> PackedColorArray:
	if not _shades.has(element):
		_shades[element] = Palette.shades_of(StringName(MATERIALS.get(element, &"")))
	return _shades[element]


## Draw `picture` onto `canvas` with its top left at `at` (whole layout pixels) in `shades`, a pixel
## outline round it first; only its rows from `from_row` down (a picture rising from its foot, Smooth).
## Allocates nothing.
static func draw_picture(canvas: CanvasItem, picture: PackedStringArray, at: Vector2, shades: PackedColorArray, from_row: int = 0) -> void:
	if shades.size() != 3:
		return
	for y in range(from_row, picture.size()):
		var row: String = picture[y]
		for x in row.length():
			if row.unicode_at(x) != DOT:
				canvas.draw_rect(Rect2(at + Vector2(x - 1, y - 1), Vector2(3.0, 3.0)), OUTLINE)
	for y in range(from_row, picture.size()):
		var row: String = picture[y]
		for x in row.length():
			var c: int = row.unicode_at(x)
			if c == DOT:
				continue
			var shade: Color = shades[0] if c == DARK else (shades[2] if c == LIGHT else shades[1])
			canvas.draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), shade)


## Draw the warning sign of `element` at `at`, `struck` through (a ward covers it): a line from its
## bottom left to its top right, in its outline. Only its rows from `from_row` down (rising); the line
## once it is whole.
static func draw_warning(canvas: CanvasItem, element: StringName, at: Vector2, struck: bool, from_row: int = 0) -> void:
	draw_picture(canvas, WARNINGS.get(element, PackedStringArray()), at, shades_of(element), from_row)
	if not struck or from_row > 0:
		return
	var steps: int = WARNING_SIZE.x
	for i in steps:
		var y: int = WARNING_SIZE.y - 1 - floori(float(i * WARNING_SIZE.y) / float(steps))
		canvas.draw_rect(Rect2(at + Vector2(i - 1, y - 1), Vector2(3.0, 2.0)), OUTLINE)
	for i in steps:
		var y: int = WARNING_SIZE.y - 1 - floori(float(i * WARNING_SIZE.y) / float(steps))
		canvas.draw_rect(Rect2(at + Vector2(i, y), Vector2.ONE), STRIKE)
