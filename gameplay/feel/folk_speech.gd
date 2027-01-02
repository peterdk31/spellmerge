class_name FolkSpeech
extends RefCounted
## A folk's line drawn over it in the world (meta progression MP8: the rescued line in its beam, the
## waiting line at the coast, the line at its place): small words in Bone's light with the outline's
## colour round them, centred over `at` (world pixels), faded by `alpha` (Smooth: shown and hidden over
## frames by the caller). View only.

## How far apart the outline is drawn round the words (world pixels).
const OUTLINE: float = 1.0


static func draw(canvas: CanvasItem, line: String, at: Vector2, alpha: float, font_size: int, tint: Color = Palette.shades_of(&"bone")[2]) -> void:
	if line == "" or alpha <= 0.0:
		return
	var font: Font = ThemeDB.fallback_font
	var width: float = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var spot: Vector2 = Vector2(at.x - width * 0.5, at.y).round()
	var dark := Color(Palette.OUTLINE, alpha)
	for offset: Vector2 in [Vector2(-OUTLINE, 0), Vector2(OUTLINE, 0), Vector2(0, -OUTLINE), Vector2(0, OUTLINE)]:
		canvas.draw_string(font, spot + offset, line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, dark)
	canvas.draw_string(font, spot, line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(tint, alpha))
