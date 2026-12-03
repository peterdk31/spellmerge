extends Control
## A seat's end panel back in the hub (docs/milestones/run-loop.md, RL9, "The run's end"): how the
## run went for that player, over their own view: VICTORY or DEFEAT, the run's time, the player's
## stats (`STAT_KEYS`: foes downed, damage dealt and taken, coins gathered and spent, cards picked
## up, merges, rooms cleared, times downed) and, while several played, the party's best of each beside
## them ("best: you" where the player holds it, else the best and whose; words, never colour alone).
## `hud/panels/panels.gd` makes one a seat (nodes Root/End1 to Root/End4), hands it its row of
## `run_summary_told` and opens it once the hub stands; that player's A closes it, and anyone stepping
## on the teleporter closes every one. It takes no focus and stops nothing: the hub plays on under it,
## so the player walks, casts and leaves for the next run with it up.
##
## Display only, made of plain values. Smooth (docs/STYLE.md): it unrolls from its top a step a frame
## (OPEN_FRAMES steps of its height) as it opens and rolls up as it closes, by whole pixels (`step`,
## called by `panels.gd` each frame). It redraws only as it is handed a row.

const InputManagerScript := preload("res://core/input/input_manager.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const TickScript := preload("res://core/sim/tick.gd")

const FONT_SIZE: int = 8
const TITLE_SIZE: int = 10
const OUTLINE_SIZE: int = 2
const VICTORY_TEXT: String = "VICTORY"
const DEFEAT_TEXT: String = "DEFEAT"
const TIME_TEXT: String = "Time %d:%02d"
const CLOSE_TEXT: String = "Close"
const BEST_YOU_TEXT: String = "best: you"
const BEST_TEXT: String = "best %d P%d"
## The stats it shows, in order: the keys of a summary row's `stats` (gameplay/run's `RunTally.KEYS`;
## the HUD names no gameplay script, `tests/hud/test_end_panel.gd` holds the two the same).
const STAT_KEYS: Array[StringName] = [&"foes", &"dealt", &"taken", &"coins_gathered", &"coins_spent", &"cards", &"merges", &"rooms", &"downed"]
## Each stat's words, by its key.
const STAT_WORDS: Dictionary = {
	&"foes": "Foes downed",
	&"dealt": "Damage dealt",
	&"taken": "Damage taken",
	&"coins_gathered": "Coins gathered",
	&"coins_spent": "Coins spent",
	&"cards": "Cards picked up",
	&"merges": "Merges",
	&"rooms": "Rooms cleared",
	&"downed": "Times downed",
}
const WIDTH: float = 156.0
const EDGE: float = 4.0
const TITLE_HEIGHT: float = 13.0
const LINE_HEIGHT: float = 9.0
const RULE_GAP: float = 3.0
const FOOTER_HEIGHT: float = 12.0
## Where the stats' numbers end (the player's), and where the party's best begins.
const OWN_RIGHT: float = 92.0
const BEST_LEFT: float = 98.0
## Frames to unroll (or roll up).
const OPEN_FRAMES: int = 5
## How far outside its top-left corner the player's corner mark starts.
const MARK_OUT: float = 3.0
## How far under its room's top it sits.
const TOP_GAP: float = 4.0
const OUTLINE: Color = Color("#14121f")
const FIELD: Color = Color(0.078, 0.071, 0.122, 0.82)
const TEXT: Color = Color("#e8e4f4")
const QUIET: Color = Color("#a49fbd")
const GOLD: Color = Color("#f2c230")
const RED: Color = Color("#e0592f")

## The seat it belongs to (0-3), set before it enters the tree.
var index: int = 0
## The room it sits in (view pixels; `panels.gd` sets it before opening it). With no area, the
## viewport's.
var room: Rect2 = Rect2()

var _row: Dictionary = {}
var _open: bool = false
var _full_height: float = 0.0
var _shown_height: float = 0.0
var _glyph: ActionGlyphScript = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	visible = false
	_glyph = ActionGlyphScript.new()
	_glyph.name = "Close"
	add_child(_glyph)
	_full_height = EDGE * 2.0 + TITLE_HEIGHT + LINE_HEIGHT + RULE_GAP * 2.0 + float(STAT_KEYS.size()) * LINE_HEIGHT + FOOTER_HEIGHT
	size = Vector2(WIDTH, 0.0)
	_glyph.position = Vector2(EDGE, _full_height - EDGE - FOOTER_HEIGHT + 2.0)


## The input manager its A glyph follows (null: the "PlayerInput" autoload).
func bind(input: InputManagerScript) -> void:
	_glyph.bind(input)


func is_open() -> bool:
	return _open


## Its row (`run_summary_told`'s for its seat), for tests and screenshots.
func row() -> Dictionary:
	return _row


## Open it on `summary` (its seat's row), unrolling in its room. False for an empty row.
func open_panel(summary: Dictionary) -> bool:
	if summary.is_empty():
		return false
	_row = summary.duplicate(true)
	_open = true
	visible = true
	_shown_height = 0.0
	_place()
	_glyph.show_action(index, &"accept")
	_apply_height()
	return true


## Close it if it is open; it rolls up over OPEN_FRAMES frames.
func close_panel() -> bool:
	if not _open:
		return false
	_open = false
	return true


## One frame of its looks: unrolling or rolling up (`panels.gd` calls it every frame; tests call it).
func step() -> void:
	if not visible:
		return
	var target: float = _full_height if _open else 0.0
	if _shown_height != target:
		var stride: float = maxf(ceilf(_full_height / float(OPEN_FRAMES)), 1.0)
		_shown_height = minf(_shown_height + stride, target) if target > _shown_height else maxf(_shown_height - stride, target)
		_apply_height()
	if not _open and _shown_height <= 0.0:
		visible = false


## True while it is still unrolling or rolling up (for tests and screenshots).
func is_moving() -> bool:
	return visible and _shown_height != (_full_height if _open else 0.0)


## Its room moved to `next` (its seat's quarter sliding): while shown it moves with it by as much.
func move_room(next: Rect2) -> void:
	if visible and room.has_area():
		position += next.position - room.position
	room = next


## The words of its title (for tests).
func title_text() -> String:
	return VICTORY_TEXT if bool(_row.get("victory", false)) else DEFEAT_TEXT


## The words on stat `key`'s line: its name, the player's number and the party's best (for tests).
func line_words(key: StringName) -> PackedStringArray:
	var stats: Dictionary = _row.get("stats", {})
	return PackedStringArray([String(STAT_WORDS.get(key, String(key))), str(int(stats.get(key, 0))), _best_words(key)])


func _best_words(key: StringName) -> String:
	if int(_row.get("players", 1)) <= 1:
		return ""
	var leads: Array = _row.get("leads", [])
	if leads.has(key):
		return BEST_YOU_TEXT
	return BEST_TEXT % [int((_row.get("best", {}) as Dictionary).get(key, 0)), int((_row.get("best_seat", {}) as Dictionary).get(key, 0)) + 1]


## At its room's top: in the middle of a room as wide as the view, else against the room's side
## toward the view's middle line (clear of its corner panel's staff rows), kept inside it.
func _place() -> void:
	var view: Vector2 = PictureGrid.layout_of(get_viewport() if is_inside_tree() else null)
	var space: Rect2 = room
	if not space.has_area():
		space = Rect2(Vector2.ZERO, view)
	var whole := Vector2(WIDTH, _full_height)
	var x: float = space.get_center().x - whole.x * 0.5
	if space.size.x < view.x - 1.0:
		x = space.end.x - whole.x - TOP_GAP if space.get_center().x < view.x * 0.5 else space.position.x + TOP_GAP
	var at: Vector2 = Vector2(x, space.position.y + TOP_GAP).round()
	position = at.min(space.end - whole).max(space.position)


func _apply_height() -> void:
	size = Vector2(WIDTH, roundf(_shown_height))
	queue_redraw()


func _draw() -> void:
	if _row.is_empty():
		return
	var ramp: PackedColorArray = HudArt.player_ramp(index % HudArt.PLAYERS.size())
	# A dark field under the words (the boss's dialog box's way, ART4), the player's corner mark at
	# its top left, a rule under the title and above the close line.
	draw_rect(Rect2(Vector2.ZERO, Vector2(WIDTH, _full_height)), FIELD)
	HudArt.corner_mark(self, Vector2(-MARK_OUT, -MARK_OUT) + Vector2(1.0, 1.0), ramp)
	var font: Font = get_theme_default_font()
	var won: bool = bool(_row.get("victory", false))
	var title: String = title_text()
	var title_x: float = floorf((WIDTH - font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x) * 0.5)
	_words(font, Vector2(title_x, EDGE - 1.0 + font.get_ascent(TITLE_SIZE)), title, TITLE_SIZE, GOLD if won else RED)
	var y: float = EDGE + TITLE_HEIGHT
	var seconds: int = int(float(int(_row.get("ticks", 0))) * TickScript.DT)
	var time: String = TIME_TEXT % [seconds / 60, seconds % 60]
	var time_x: float = floorf((WIDTH - font.get_string_size(time, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x) * 0.5)
	_words(font, Vector2(time_x, y + font.get_ascent(FONT_SIZE)), time, FONT_SIZE, ramp[HudArt.LIGHT])
	y += LINE_HEIGHT
	HudArt.rule(self, Vector2(EDGE, y + 1.0), WIDTH - EDGE * 2.0, ramp[HudArt.BASE])
	y += RULE_GAP
	var stats: Dictionary = _row.get("stats", {})
	var leads: Array = _row.get("leads", [])
	for key: StringName in STAT_KEYS:
		var base: float = y + font.get_ascent(FONT_SIZE)
		_words(font, Vector2(EDGE, base), String(STAT_WORDS.get(key, String(key))), FONT_SIZE, TEXT)
		var own: String = str(int(stats.get(key, 0)))
		var own_x: float = OWN_RIGHT - font.get_string_size(own, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		_words(font, Vector2(own_x, base), own, FONT_SIZE, GOLD if leads.has(key) else TEXT)
		var best: String = _best_words(key)
		if best != "":
			_words(font, Vector2(BEST_LEFT, base), best, FONT_SIZE, GOLD if leads.has(key) else QUIET)
		y += LINE_HEIGHT
	HudArt.rule(self, Vector2(EDGE, y + 1.0), WIDTH - EDGE * 2.0, ramp[HudArt.BASE])
	_words(font, Vector2(EDGE + _glyph.size.x + 3.0, _glyph.position.y + font.get_ascent(FONT_SIZE)), CLOSE_TEXT, FONT_SIZE, TEXT)


func _words(font: Font, at: Vector2, text: String, font_size: int, color: Color) -> void:
	var baseline: Vector2 = at.round()
	draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, OUTLINE_SIZE, OUTLINE)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
