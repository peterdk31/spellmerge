extends Control
## The map's legend and the pick's A "Teleport" tag (the owner, 2026-11-20: "The map's legend shows a
## D-pad glyph with 'Move teleport target' (and A 'Teleport')"; 2026-12-08: a tap opens the large map,
## its pick with an A "Teleport" hint, in the flat look). One strip and one tag a seat, node
## Root/MapLegend, made by `panels.gd`. Drawn in the flat look: `HudArt.glass`, the slim chips
## (`ActionGlyph`, `Size.SLIM`) and the thin face (`UiText`, its body role).
##
## - **The strip**, along the inside of the frame's lower edge while a seat's frame is fully open
##   (`map_frame_shown`, Feel's `party_map_view.gd`), says what the buttons do there:
##   - on the held peek: the `map` button's glyph with PEEK_WORDS (a tap opens the large map), but
##     none where a tap of it does something else (on a pad at an altar Y steps its action:
##     `step`'s `tap_spent`);
##   - on the large map with a room to pick (`map_picker.gd`): the whole d-pad's glyph
##     (`InputGlyphs.DPAD_MOVE`: WASD on the keyboard; the stick steps it too) with MOVE_WORDS, and
##     B's (`back`; E) with CLOSE_WORDS;
##   - on the large map with nowhere to go (Flow tells no room): one short muted line saying why, as
##     Flow tells it (`teleport_reason_shown`: WHY_WORDS, in a fight, down, driving another body, a chamber run;
##     EMPTY_WORDS otherwise), and B's with CLOSE_WORDS.
## - **The tag**, by the pick on the large map once its outline is whole (`map_pick_shown`): A's glyph
##   (`take`; F) with TELEPORT_WORDS on a small glass, inside the picked room's foot when it is
##   FOOT_ROWS tags tall (the rooms almost wall to wall, the owner 2026-12-08: under it, it would cover
##   the next room), else under it past its arrows, or over it where it would reach the strip, or
##   inside its foot where neither fits.
##
## **Smooth** (docs/STYLE.md): the strip rises from the frame's lower edge by STAGES heights at FPS and
## sinks back the same way; one showing other words sinks first and rises with the new ones. The tag
## unrolls from its top the same way. A frame or pick that moves takes them along.
##
## **Work only on change** (the HUD's performance pass of 2026-12-14, Audit B): while every strip and
## tag is down and was put away (`_all_down`), a frame lays nothing out; one rising lays them out every
## frame again, as the frame or pick it follows may move. `every_frame` lays them out every frame, as
## before (the twin `tests/hud/test_hud_on_change.gd` compares it with).
##
## Display only: it reads no input (`panels.gd` says which seats are on the large map and pick) and
## sends nothing.

const InputManagerScript := preload("res://core/input/input_manager.gd")
const GlyphsScript := preload("res://core/input/input_glyphs.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

const SEATS: int = 4
const PEEK_WORDS: String = "Tap for the large map"
const MOVE_WORDS: String = "Move"
const CLOSE_WORDS: String = "Close"
const EMPTY_WORDS: String = "No room to teleport to"
## The line by Flow's reason (`MapTeleport.WHY_*`); any other: EMPTY_WORDS.
const WHY_WORDS: Dictionary = {
	&"fight": "No teleport during a fight",
	&"down": "No teleport while down",
	&"driving": "No teleport while driving another body",
	&"doors": "No teleport in the chambers",
}
const TELEPORT_WORDS: String = "Teleport"
## The buttons: the map's (a tap opens the large map), A (teleports), B (closes).
const MAP_ACTION: StringName = &"map"
const TAKE_ACTION: StringName = &"take"
const BACK_ACTION: StringName = &"back"
## What a strip says: nothing, the peek's words, the large map's with a pick, without one.
enum Say { NONE, PEEK, PICK, EMPTY }
## The strip's and the tag's height, the stages they rise by and how fast they step.
const HEIGHT: int = 12
const STAGES: int = 4
const FPS: float = 12.0
## HUD pixels between a glyph and its words, between two pairs, inside the tag's glass, and between
## the pick's box and the tag (past its arrows).
const GAP: int = 3
const PAIR_GAP: int = 8
const TAG_PAD: int = 3
const TAG_GAP: int = 7
## A pick at least this many tags tall takes its tag inside its foot (`_place_tag`).
const FOOT_ROWS: int = 4
## The words' role in the thin face.
const ROLE: UiText.Role = UiText.Role.BODY

## By seat: its frame (HUD pixels) and whether it is fully open, as told; the pick's box (HUD pixels,
## empty: none), as told; what its strip says and its stage (0 hidden ... STAGES risen); its tag's
## stage; its strip and tag.
var _frame: Array[Rect2i] = [Rect2i(), Rect2i(), Rect2i(), Rect2i()]
var _open: Array[bool] = [false, false, false, false]
var _box: Array[Rect2i] = [Rect2i(), Rect2i(), Rect2i(), Rect2i()]
var _say: PackedInt32Array = PackedInt32Array([Say.NONE, Say.NONE, Say.NONE, Say.NONE])
## By seat: why it may not teleport, as Flow told it, and as its strip's line says it now.
var _why: Array[StringName] = [&"", &"", &"", &""]
var _why_said: Array[StringName] = [&"", &"", &"", &""]
var _stage: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _tag_stage: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _strips: Array[Strip] = []
var _tags: Array[Strip] = []
var _clock: float = 0.0
## Every strip and tag down and hidden at the last frame's lay-out: until one rises, a frame lays none.
var _all_down: bool = false
## Off by default: every frame lays every strip and tag out (the tests' twin).
var every_frame: bool = false
## How many frames laid nothing out (for tests).
var skips: int = 0


## One seat's strip or tag: a Control that clips, its row of up to two glyphs and their words inside.
class Strip extends Control:
	var first: ActionGlyphScript = null
	var second: ActionGlyphScript = null
	## The row's full height drawn from the strip's top (it rises: its top rows show first).
	var row: Row = null

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		visible = false
		row = Row.new()
		add_child(row)
		first = ActionGlyphScript.new()
		second = ActionGlyphScript.new()
		for glyph: ActionGlyphScript in [first, second]:
			glyph.set_chip_size(ActionGlyphScript.Size.SLIM)
			row.add_child(glyph)


## A strip's row: its glass and its words.
class Row extends Control:
	## Its words and where each starts (row pixels), and the first's colour.
	var words: PackedStringArray = PackedStringArray(["", ""])
	var words_at: PackedInt32Array = PackedInt32Array([0, 0])
	var first_colour: Color = HudArt.TEXT
	## Its glass's open sides (`HudArt.OPEN_*`).
	var open: int = 0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		HudArt.glass(self, Rect2(Vector2.ZERO, size), HudArt.GLASS_MENU, open)
		var font: Font = UiText.font()
		var font_size: int = UiText.size_of(ROLE)
		var base: float = roundf((float(HEIGHT) - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size))
		for at in 2:
			if words[at] != "":
				draw_string(font, Vector2(words_at[at], base), words[at], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, first_colour if at == 0 else HudArt.TEXT)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_THEME_CHANGED:
			queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for seat in SEATS:
		var strip := Strip.new()
		strip.name = "Legend%d" % (seat + 1)
		strip.row.open = HudArt.OPEN_LEFT | HudArt.OPEN_RIGHT | HudArt.OPEN_BOTTOM
		add_child(strip)
		_strips.append(strip)
		var tag := Strip.new()
		tag.name = "Tag%d" % (seat + 1)
		add_child(tag)
		_tags.append(tag)


## Use this input manager for the glyphs (null: the "PlayerInput" autoload) and hear the frames and
## the picks.
func bind(events: EventBus, input: InputManagerScript) -> void:
	for seat in SEATS:
		for strip: Strip in [_strips[seat], _tags[seat]]:
			strip.first.bind(input)
			strip.second.bind(input)
		_tags[seat].first.show_action(seat, TAKE_ACTION)
		_tags[seat].second.visible = false
		_set_words(_tags[seat], TELEPORT_WORDS, "", HudArt.TEXT)
	if events != null:
		ViewLater.hear(events.map_frame_shown, _on_map_frame_shown)
		ViewLater.hear(events.map_pick_shown, _on_map_pick_shown)
		ViewLater.hear(events.teleport_reason_shown, _on_teleport_reason_shown)


## Seat `seat`'s strip's stage (0 hidden ... STAGES risen) and what it says (a Say; for tests).
func stage_of(seat: int) -> int:
	return _stage[seat] if seat >= 0 and seat < SEATS else 0


func says(seat: int) -> int:
	return _say[seat] if seat >= 0 and seat < SEATS else Say.NONE


## Seat `seat`'s tag's stage (0 hidden ... STAGES unrolled; for tests).
func tag_stage_of(seat: int) -> int:
	return _tag_stage[seat] if seat >= 0 and seat < SEATS else 0


## Seat `seat`'s strip and tag (for tests and screenshots).
func strip_of(seat: int) -> Control:
	return _strips[seat]


func tag_of(seat: int) -> Control:
	return _tags[seat]


## A frame of `delta` real seconds: `full` and `picking` say, a bit a seat, which seats have their
## large map open and which may pick a room on it now, `tap_spent` which seats' tap of the map's button
## does something else now (no peek hint); `to_hud` turns screen pixels into this layer's.
func step(delta: float, full: int, picking: int, to_hud: Transform2D, tap_spent: int = 0) -> void:
	_clock += delta
	var moving: bool = false
	for seat in SEATS:
		if _stage[seat] != _wanted(seat, full, picking, tap_spent) or _tag_stage[seat] != _tag_wanted(seat, full, picking):
			moving = true
	if not moving:
		_clock = 0.0
	while _clock >= 1.0 / FPS:
		_clock -= 1.0 / FPS
		for seat in SEATS:
			if _stage[seat] == 0:
				_say_now(seat, _saying(seat, full, picking, tap_spent))
			_stage[seat] += signi(_wanted(seat, full, picking, tap_spent) - _stage[seat])
			_tag_stage[seat] += signi(_tag_wanted(seat, full, picking) - _tag_stage[seat])
	var down: bool = true
	for seat in SEATS:
		down = down and _stage[seat] <= 0 and _tag_stage[seat] <= 0
	if down and _all_down and not every_frame:
		skips += 1
		return
	for seat in SEATS:
		_place(seat, to_hud)
		_place_tag(seat, to_hud)
	_all_down = down


## What seat `seat`'s strip should say now (a Say).
func _saying(seat: int, full: int, picking: int, tap_spent: int) -> int:
	if not _open[seat] or _frame[seat].size == Vector2i.ZERO:
		return Say.NONE
	if full & (1 << seat) == 0:
		return Say.PEEK if tap_spent & (1 << seat) == 0 else Say.NONE
	return Say.PICK if picking & (1 << seat) != 0 else Say.EMPTY


## Risen while it says what it should; sunk first to say something else (another line of why too).
func _wanted(seat: int, full: int, picking: int, tap_spent: int) -> int:
	var saying: int = _saying(seat, full, picking, tap_spent)
	if saying == Say.NONE:
		return 0
	var same: bool = saying == _say[seat] and (saying != Say.EMPTY or _why_said[seat] == _why[seat])
	return STAGES if same or _stage[seat] == 0 else 0


func _tag_wanted(seat: int, full: int, picking: int) -> int:
	var shown: bool = _open[seat] and full & (1 << seat) != 0 and picking & (1 << seat) != 0 and _box[seat].size != Vector2i.ZERO
	return STAGES if shown else 0


## Seat `seat`'s strip says `say` from now (its glyphs and words; only while it is sunk).
func _say_now(seat: int, say: int) -> void:
	if say == _say[seat] and (say != Say.EMPTY or _why_said[seat] == _why[seat]):
		return
	_say[seat] = say
	_why_said[seat] = _why[seat]
	var strip: Strip = _strips[seat]
	match say:
		Say.PEEK:
			strip.first.show_action(seat, MAP_ACTION)
			_set_words(strip, PEEK_WORDS, "", HudArt.TEXT)
		Say.PICK:
			strip.first.show_action(seat, GlyphsScript.DPAD_MOVE)
			strip.second.show_action(seat, BACK_ACTION)
			_set_words(strip, MOVE_WORDS, CLOSE_WORDS, HudArt.TEXT)
		Say.EMPTY:
			strip.second.show_action(seat, BACK_ACTION)
			_set_words(strip, String(WHY_WORDS.get(_why[seat], EMPTY_WORDS)), CLOSE_WORDS, HudArt.TEXT_MUTED)
	strip.first.visible = say == Say.PEEK or say == Say.PICK
	strip.second.visible = say == Say.PICK or say == Say.EMPTY


func _set_words(strip: Strip, first: String, second: String, colour: Color) -> void:
	strip.row.words[0] = first
	strip.row.words[1] = second
	strip.row.first_colour = colour
	strip.row.queue_redraw()


## The strip of seat `seat` along the inside of its frame's lower edge, as tall as its stage.
func _place(seat: int, to_hud: Transform2D) -> void:
	var strip: Strip = _strips[seat]
	if _stage[seat] <= 0 or _frame[seat].size == Vector2i.ZERO:
		strip.visible = false
		return
	var corner: Vector2 = (to_hud * Vector2(_frame[seat].position)).round()
	var end: Vector2 = (to_hud * Vector2(_frame[seat].end)).round()
	var tall: int = (HEIGHT * _stage[seat]) / STAGES
	strip.position = Vector2(corner.x, end.y - tall)
	strip.size = Vector2(end.x - corner.x, tall)
	strip.row.position = Vector2.ZERO
	strip.row.size = Vector2(strip.size.x, HEIGHT)
	_lay_row(strip, (int(strip.size.x) - _row_width(strip)) / 2)
	strip.visible = true


## The tag of seat `seat` by its pick's box, unrolled as far as its stage, inside the frame.
func _place_tag(seat: int, to_hud: Transform2D) -> void:
	var tag: Strip = _tags[seat]
	if _tag_stage[seat] <= 0 or _frame[seat].size == Vector2i.ZERO:
		tag.visible = false
		return
	var frame := Rect2((to_hud * Vector2(_frame[seat].position)).round(), Vector2.ZERO)
	frame.end = (to_hud * Vector2(_frame[seat].end)).round()
	if _box[seat].size != Vector2i.ZERO:
		var box := Rect2((to_hud * Vector2(_box[seat].position)).round(), Vector2.ZERO)
		box.end = (to_hud * Vector2(_box[seat].end)).round()
		var wide: float = float(_row_width(tag) + TAG_PAD * 2)
		# Inside the foot of a pick tall enough (FOOT_ROWS tags), under its symbol: the rooms stand almost
		# wall to wall (the owner, 2026-12-08), so under it the tag would cover the next room. Else under
		# the pick past its arrow, else over it, else (a pick as tall as the frame) inside its foot.
		var at := Vector2(roundf(box.get_center().x - wide * 0.5), box.end.y + TAG_GAP)
		if box.size.y >= float(HEIGHT * FOOT_ROWS):
			at.y = box.end.y - TAG_GAP - HEIGHT
		elif at.y + HEIGHT > frame.end.y - HEIGHT:
			at.y = box.position.y - TAG_GAP - HEIGHT
			if at.y < frame.position.y + 2.0:
				at.y = minf(box.end.y, frame.end.y - HEIGHT) - TAG_GAP - HEIGHT
		at.x = clampf(at.x, frame.position.x + 2.0, maxf(frame.end.x - wide - 2.0, frame.position.x + 2.0))
		at.y = clampf(at.y, frame.position.y + 2.0, maxf(frame.end.y - HEIGHT * 2.0, frame.position.y + 2.0))
		tag.position = at
		tag.row.size = Vector2(wide, HEIGHT)
	# Unrolled from its top (its glass's shadow under it, inside the clip).
	tag.size = Vector2(tag.row.size.x, float((HEIGHT * _tag_stage[seat]) / STAGES) + HudArt.REACH)
	tag.row.position = Vector2.ZERO
	_lay_row(tag, TAG_PAD)
	tag.visible = true


## How wide `strip`'s glyphs and words are together (HUD pixels).
func _row_width(strip: Strip) -> int:
	var total: int = 0
	for at in 2:
		var glyph: ActionGlyphScript = strip.first if at == 0 else strip.second
		var words: String = strip.row.words[at]
		var part: int = 0
		if glyph.visible:
			part += int(glyph.custom_minimum_size.x) + (GAP if words != "" else 0)
		if words != "":
			part += _words_width(words)
		if part > 0:
			total += part + (PAIR_GAP if total > 0 else 0)
	return total


func _words_width(words: String) -> int:
	return ceili(UiText.font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(ROLE)).x)


## `strip`'s glyphs and words in its row from `left` (row pixels).
func _lay_row(strip: Strip, left: int) -> void:
	var x: int = maxi(left, 2)
	var top: int = (HEIGHT - int(ActionGlyphScript.slim_height())) / 2
	for at in 2:
		var glyph: ActionGlyphScript = strip.first if at == 0 else strip.second
		var words: String = strip.row.words[at]
		if not glyph.visible and words == "":
			continue
		if glyph.visible:
			glyph.position = Vector2(x, top)
			glyph.size = glyph.custom_minimum_size
			x += int(glyph.custom_minimum_size.x) + GAP
		if strip.row.words_at[at] != x:
			strip.row.words_at[at] = x
			strip.row.queue_redraw()
		x += (_words_width(words) if words != "" else -GAP) + PAIR_GAP


func _on_map_frame_shown(seat: int, frame: Rect2i, open: bool) -> void:
	if seat < 0 or seat >= SEATS:
		return
	if frame.size != Vector2i.ZERO:
		_frame[seat] = frame
	_open[seat] = open and frame.size != Vector2i.ZERO


func _on_teleport_reason_shown(seat: int, why: StringName) -> void:
	if seat >= 0 and seat < SEATS:
		_why[seat] = why


func _on_map_pick_shown(seat: int, box: Rect2i) -> void:
	if seat >= 0 and seat < SEATS:
		# An empty box keeps the last place, so the tag rolls up where it stood.
		if box.size != Vector2i.ZERO:
			_box[seat] = box
		else:
			_box[seat] = Rect2i(_box[seat].position, Vector2i.ZERO)
