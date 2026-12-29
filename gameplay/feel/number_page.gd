extends SubViewport
## The picture the damage numbers' glyphs are drawn on: the sets of a few font sizes (`number_glyphs.gd`) one under
## the other, so numbers of all those sizes are regions of one texture and share a draw call (a page a size until
## 2026-12-29: a plain, a weak and a resisted hit at once were three).
##
## Drawn once: the page asks for the one render as it draws (`UPDATE_ONCE`, so one made after a
## frame's drawing, or out of the tree, renders once its page has drawn), and `ready_now` says when
## its texture holds the glyphs (a frame drawn after that), from when it renders no more
## (`UPDATE_DISABLED`). View only; nothing is allocated after it is made.

const VIEW_ONLY: bool = true

const NumberGlyphsScript := preload("res://gameplay/feel/number_glyphs.gd")

## Its sets, a size each, in the order asked for.
var sets: Array[NumberGlyphsScript] = []
## The drawn frame it drew in (-1: not yet).
var _drawn_frame: int = -1


func _init(font: Font, sizes: PackedInt32Array, outline: int, glyphs: PackedStringArray) -> void:
	var room := Vector2i.ZERO
	for size_of_font: int in sizes:
		var one := NumberGlyphsScript.new(font, size_of_font, outline, glyphs, room.y)
		sets.append(one)
		room = Vector2i(maxi(room.x, one.size.x), room.y + one.size.y)
	size = room
	transparent_bg = true
	disable_3d = true
	gui_disable_input = true
	canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var page := Node2D.new()
	page.name = "Page"
	page.scale = Vector2(NumberGlyphsScript.DETAIL, NumberGlyphsScript.DETAIL)
	page.draw.connect(_draw_page.bind(page))
	add_child(page)


## Whether the texture holds the glyphs (a frame has been drawn since its page drew).
func ready_now() -> bool:
	if _drawn_frame < 0 or Engine.get_frames_drawn() <= _drawn_frame:
		return false
	if render_target_update_mode != SubViewport.UPDATE_DISABLED:
		render_target_update_mode = SubViewport.UPDATE_DISABLED
	return true


func _draw_page(page: Node2D) -> void:
	# The one render, asked for as the page draws (again if it is ever drawn again).
	_drawn_frame = Engine.get_frames_drawn()
	render_target_update_mode = SubViewport.UPDATE_ONCE
	for one: NumberGlyphsScript in sets:
		one.draw_on(page)
