extends Control
## A seat's end panel back in the hub (docs/milestones/run-loop.md, RL9, "The run's end"): how the
## run went for that player, over their own view: VICTORY or DEFEAT, which run and its time, the player's
## stats (`STAT_KEYS`: foes downed, damage dealt and taken, coins gathered and spent, cards picked
## up, merges, rooms cleared, times downed) and, while several played, the party's best of each beside
## them ("best: you" where the player holds it, else the best and whose; words, never colour alone).
## `hud/panels/panels.gd` makes one a seat (nodes Root/End1 to Root/End4), hands it its row of
## `run_summary_told` and opens it once the hub stands; that player's A (`take`, its glyph shown) closes
## it (and does what A does there as ever), B closes it and opens nothing, Start or Select close it
## under the menu they open, and anyone stepping
## on the teleporter closes every one. It takes no focus and stops nothing: the hub plays on under it,
## so the player walks, casts and leaves for the next run with it up.
##
## Display only, made of plain values. Smooth (docs/STYLE.md): it unrolls from its top a step a frame
## (OPEN_FRAMES steps of its height) as it opens and rolls up as it closes, by whole pixels (`step`,
## called by `panels.gd` each frame). It redraws only as it is handed a row (and as the text size
## changes). In the flat look (HUD redesign H5a): a glass card (`HudArt.glass`) with the seat's colour
## along its top and its seat mark and pips at its top left, hairlines, the thin face's roles (`UiText`:
## the title VICTORY or DEFEAT, the stats in the body role), a slim chip for A; measured from the Text
## size (its width and height laid out again on NOTIFICATION_THEME_CHANGED).
##
## **The meta line** (meta progression MP5, docs/milestones/meta-progression.md, "What the players
## see"): under the stats, one gold line of what the run did for the save, when it did anything: the
## Runedust taken ("Runedust +15", MP5b: the party's, kept whatever the run did), the blueprints kept
## ("Blueprints +2", MP9) and the deeds done ("Deed done: Beat the Old Broom"). Its row's `meta`
## (`panels.gd` adds it from `meta_told`: `runedust`, `heartwood` and `blueprints`, whole numbers, and `deeds`, the
## deeds' names), plain values too. Under it a line with its picture for each staff a boss's fall hung on the rack (its row's
## `staffs_home`: `staff`, `name`). No meta, or nothing
## in it: no line, the panel as before.

const InputManagerScript := preload("res://core/input/input_manager.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const StaffHeadScript := preload("res://hud/widgets/staff_head.gd")
const TickScript := preload("res://core/sim/tick.gd")

## Its words' roles in the thin face: the title, and everything else.
const TITLE_ROLE: UiText.Role = UiText.Role.SUB
const ROLE: UiText.Role = UiText.Role.BODY
const VICTORY_TEXT: String = "VICTORY"
const DEFEAT_TEXT: String = "DEFEAT"
## Under DEFEAT where the run's last boss fell and the one after it did not (its row's `last_foe`).
const LAST_FOE_TEXT: String = "The Favourite fell. The wizard did not."
const TIME_TEXT: String = "Time %d:%02d"
const CLOSE_TEXT: String = "Close"
## The button its glyph shows: the pickup key, A in play (`panels.gd` closes it on that seat's `take`).
const CLOSE_ACTION: StringName = &"take"
const BEST_YOU_TEXT: String = "best: you"
const BEST_TEXT: String = "best %d P%d"
## The meta line's words: the Runedust taken, and the deeds done (one, several), joined by SEPARATOR.
const RUNEDUST_TEXT: String = "Runedust +%d"
const HEARTWOOD_TEXT: String = "Heartwood +%d"
## The blueprints kept (MP9): one, several.
const BLUEPRINT_TEXT: String = "Blueprint +1"
const BLUEPRINTS_TEXT: String = "Blueprints +%d"
const DEED_TEXT: String = "Deed done: %s"
const DEEDS_TEXT: String = "Deeds done: %s"
const STAFF_HOME_TEXT: String = "%s hangs on your rack"
## The side of such a staff's picture.
const STAFF_ICON: float = 24.0
const SEPARATOR: String = " · "
## The stats it shows, in order: the keys of a summary row's `stats` (gameplay/run's `RunTally.KEYS`;
## the HUD names no gameplay script, `tests/hud/test_end_panel.gd` holds the two the same).
const STAT_KEYS: Array[StringName] = [&"foes", &"dealt", &"taken", &"coins_gathered", &"coins_spent", &"cards", &"merges", &"rooms", &"downed"]
## Each stat's words, by its key.
const STAT_WORDS: Dictionary = {
	&"foes": "Enemies killed",
	&"dealt": "Damage dealt",
	&"taken": "Damage taken",
	&"coins_gathered": "Coins gathered",
	&"coins_spent": "Coins spent",
	&"cards": "Cards picked up",
	&"merges": "Merges",
	&"rooms": "Rooms cleared",
	&"downed": "Times downed",
}
## Its least width, the air inside its glass, the air under each line, around a hairline, and between
## its columns (a stat's words, the player's number, the party's best).
const MIN_WIDTH: float = 140.0
const EDGE: float = 5.0
const LEADING: float = 2.0
const RULE_GAP: float = 3.0
const COLUMN_GAP: float = 8.0
## The widest the party's best runs ("best 9999 P4"), measured for its column.
const BEST_WIDEST: String = "best 99999 P4"
## Frames to unroll (or roll up).
const OPEN_FRAMES: int = 5
## How far under its room's top it sits.
const TOP_GAP: float = 4.0
const TEXT: Color = HudArt.TEXT
const QUIET: Color = HudArt.TEXT_MUTED
const GOLD: Color = HudArt.GOLD
const RED: Color = Color("#e0592f")
const HAIRLINE: Color = HudArt.EDGE_SIDE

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
var _input: InputManagerScript = null
## Measured from the text size (`_measure`): its width, its lines' heights, where the player's numbers
## end and where the party's best begins.
var _width: float = MIN_WIDTH
var _title_height: float = 0.0
var _line: float = 0.0
var _footer: float = 0.0
var _own_right: float = 0.0
var _best_left: float = 0.0
## The meta line's height (0: none shown).
var _meta_height: float = 0.0
## The height of each line of a staff hung on the rack.
var _staff_line: float = 0.0
## The height of the line under its title (0: none shown).
var _foe_height: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	visible = false
	_glyph = ActionGlyphScript.new()
	_glyph.name = "Close"
	_glyph.set_chip_size(ActionGlyphScript.Size.SLIM)
	add_child(_glyph)
	_measure()
	size = Vector2(_width, 0.0)


## Its measures at the text size now: the columns as wide as their widest words, the lines as tall as
## the roles' faces, A's chip on the close line.
func _measure() -> void:
	var font: Font = UiText.font()
	var body: int = UiText.size_of(ROLE)
	_title_height = ceilf(font.get_height(UiText.size_of(TITLE_ROLE))) + LEADING + 1.0
	_line = ceilf(font.get_height(body)) + LEADING
	_footer = maxf(ActionGlyphScript.slim_height(), _line) + RULE_GAP
	var words: float = 0.0
	for key: StringName in STAT_KEYS:
		words = maxf(words, font.get_string_size(String(STAT_WORDS.get(key, String(key))), HORIZONTAL_ALIGNMENT_LEFT, -1, body).x)
	var number: float = font.get_string_size("99999", HORIZONTAL_ALIGNMENT_LEFT, -1, body).x
	var best: float = font.get_string_size(BEST_WIDEST, HORIZONTAL_ALIGNMENT_LEFT, -1, body).x
	_own_right = ceilf(EDGE + words + COLUMN_GAP + number)
	_best_left = _own_right + COLUMN_GAP
	_width = maxf(MIN_WIDTH, ceilf(_best_left + best + EDGE))
	_width = maxf(_width, ceilf(EDGE * 2.0 + font.get_string_size(time_words(), HORIZONTAL_ALIGNMENT_LEFT, -1, body).x))
	var meta: String = meta_words()
	_meta_height = 0.0
	if meta != "":
		_meta_height = _line
		_width = maxf(_width, ceilf(EDGE * 2.0 + font.get_string_size(meta, HORIZONTAL_ALIGNMENT_LEFT, -1, body).x))
	_staff_line = maxf(_line, STAFF_ICON)
	for at in _staffs_home().size():
		_width = maxf(_width, ceilf(EDGE * 2.0 + STAFF_ICON + LEADING + font.get_string_size(staff_words(at), HORIZONTAL_ALIGNMENT_LEFT, -1, body).x))
	var foe: String = foe_words()
	_foe_height = _line if foe != "" else 0.0
	_width = maxf(_width, ceilf(EDGE * 2.0 + font.get_string_size(foe, HORIZONTAL_ALIGNMENT_LEFT, -1, body).x))
	_full_height = EDGE * 2.0 + _title_height + _foe_height + _line + RULE_GAP * 2.0 + float(STAT_KEYS.size()) * _line + _meta_height + _staff_line * float(_staffs_home().size()) + _footer
	_glyph.position = Vector2(EDGE, roundf(_full_height - EDGE - _footer + RULE_GAP + floorf((_footer - RULE_GAP - _glyph.glyph_height()) * 0.5)))


func _notification(what: int) -> void:
	# The text size changed: measured again, its height stepping to the new one (`step`).
	if what == NOTIFICATION_THEME_CHANGED and _glyph != null:
		_measure()
		if visible:
			_place()
			_apply_height()


## The input manager its A glyph follows (null: the "PlayerInput" autoload). A change of its seat's
## device draws it again, the "Close" after the glyph's new width.
func bind(input: InputManagerScript) -> void:
	_glyph.bind(input)
	var source: InputManagerScript = input
	if source == null and is_inside_tree():
		source = get_node_or_null(^"/root/PlayerInput") as InputManagerScript
	if _input != null and _input.glyph_kind_changed.is_connected(_on_kind_changed):
		_input.glyph_kind_changed.disconnect(_on_kind_changed)
	_input = source
	if _input != null:
		_input.glyph_kind_changed.connect(_on_kind_changed)


## Where its "Close" starts: after its glyph as wide as it is now (the seat's device now).
func close_words_x() -> float:
	return EDGE + _glyph.custom_minimum_size.x + 3.0


func _on_kind_changed(player: int) -> void:
	if player == index and visible:
		queue_redraw()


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
	_measure()
	_place()
	_glyph.show_action(index, CLOSE_ACTION)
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


## The line under its title: how far a lost run came (empty: nobody met the party after its last boss, or it was won).
func foe_words() -> String:
	return LAST_FOE_TEXT if not bool(_row.get("victory", false)) and StringName(_row.get("last_foe", &"")) != &"" else ""


## The words on stat `key`'s line: its name, the player's number and the party's best (for tests).
func line_words(key: StringName) -> PackedStringArray:
	var stats: Dictionary = _row.get("stats", {})
	return PackedStringArray([String(STAT_WORDS.get(key, String(key))), str(int(stats.get(key, 0))), _best_words(key)])


## The words of its meta line (empty: no line): the Runedust taken (MP5b), the Heartwood left (KS5), the blueprints kept (MP9)
## and the deeds done, from its row's `meta`.
func meta_words() -> String:
	var meta: Dictionary = _row.get("meta", {})
	var parts := PackedStringArray()
	var runedust: int = int(meta.get("runedust", 0))
	if runedust > 0:
		parts.append(RUNEDUST_TEXT % runedust)
	var heartwood: int = int(meta.get("heartwood", 0))
	if heartwood > 0:
		parts.append(HEARTWOOD_TEXT % heartwood)
	var blueprints: int = int(meta.get("blueprints", 0))
	if blueprints > 0:
		parts.append(BLUEPRINT_TEXT if blueprints == 1 else BLUEPRINTS_TEXT % blueprints)
	var deeds := PackedStringArray(meta.get("deeds", PackedStringArray()))
	if not deeds.is_empty():
		parts.append((DEED_TEXT if deeds.size() == 1 else DEEDS_TEXT) % ", ".join(deeds))
	return SEPARATOR.join(parts)


func _staffs_home() -> Array:
	return _row.get("staffs_home", [])


## The words of the line of the `at`th staff a boss's fall hung on the rack.
func staff_words(at: int) -> String:
	return STAFF_HOME_TEXT % String((_staffs_home()[at] as Dictionary).get("name", ""))


## The words under its title: the run played (its row's `run_name`, `panels.gd`'s; none: left out) and its
## time.
func time_words() -> String:
	var seconds: int = int(float(int(_row.get("ticks", 0))) * TickScript.DT)
	var time: String = TIME_TEXT % [seconds / 60, seconds % 60]
	var run_name: String = String(_row.get("run_name", ""))
	return time if run_name == "" else run_name + SEPARATOR + time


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
	var whole := Vector2(_width, _full_height)
	var x: float = space.get_center().x - whole.x * 0.5
	if space.size.x < view.x - 1.0:
		x = space.end.x - whole.x - TOP_GAP if space.get_center().x < view.x * 0.5 else space.position.x + TOP_GAP
	var at: Vector2 = Vector2(x, space.position.y + TOP_GAP).round()
	position = at.min(space.end - whole).max(space.position)


func _apply_height() -> void:
	size = Vector2(_width, roundf(_shown_height))
	queue_redraw()


func _draw() -> void:
	if _row.is_empty():
		return
	var seat: int = index % HudArt.PLAYERS.size()
	var ramp: PackedColorArray = HudArt.player_ramp(seat)
	# Shapes: the glass with the seat's colour along its top and its mark at the top left, a hairline
	# under the title and over the close line.
	HudArt.glass(self, Rect2(Vector2.ZERO, Vector2(_width, _full_height)), HudArt.GLASS_MENU, 0, ramp[HudArt.LIGHT])
	HudArt.seat_mark(self, Vector2(3.0, 4.0), Vector2.ONE, seat, ramp[HudArt.LIGHT])
	var y: float = EDGE + _title_height + _foe_height + _line
	HudArt.hairline(self, Vector2(EDGE, y + 1.0), _width - EDGE * 2.0, HAIRLINE)
	var close_y: float = y + RULE_GAP + float(STAT_KEYS.size()) * _line + _meta_height + _staff_line * float(_staffs_home().size())
	HudArt.hairline(self, Vector2(EDGE, close_y + 1.0), _width - EDGE * 2.0, HAIRLINE)
	# Text.
	var font: Font = UiText.font()
	var body: int = UiText.size_of(ROLE)
	var title_size: int = UiText.size_of(TITLE_ROLE)
	var won: bool = bool(_row.get("victory", false))
	var title: String = title_text()
	var title_x: float = floorf((_width - font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x) * 0.5)
	_words(font, Vector2(title_x, EDGE + font.get_ascent(title_size)), title, title_size, GOLD if won else RED)
	y = EDGE + _title_height
	if _foe_height > 0.0:
		var foe: String = foe_words()
		_words(font, Vector2(floorf((_width - font.get_string_size(foe, HORIZONTAL_ALIGNMENT_LEFT, -1, body).x) * 0.5), y + font.get_ascent(body)), foe, body, TEXT)
		y += _foe_height
	var time: String = time_words()
	var time_x: float = floorf((_width - font.get_string_size(time, HORIZONTAL_ALIGNMENT_LEFT, -1, body).x) * 0.5)
	_words(font, Vector2(time_x, y + font.get_ascent(body)), time, body, QUIET)
	y += _line + RULE_GAP
	var stats: Dictionary = _row.get("stats", {})
	var leads: Array = _row.get("leads", [])
	for key: StringName in STAT_KEYS:
		var base: float = y + font.get_ascent(body)
		_words(font, Vector2(EDGE, base), String(STAT_WORDS.get(key, String(key))), body, QUIET)
		var own: String = str(int(stats.get(key, 0)))
		var own_x: float = _own_right - font.get_string_size(own, HORIZONTAL_ALIGNMENT_LEFT, -1, body).x
		_words(font, Vector2(own_x, base), own, body, GOLD if leads.has(key) else TEXT)
		var best: String = _best_words(key)
		if best != "":
			_words(font, Vector2(_best_left, base), best, body, GOLD if leads.has(key) else HudArt.TEXT_DIM)
		y += _line
	var meta: String = meta_words()
	if meta != "":
		var meta_x: float = floorf((_width - font.get_string_size(meta, HORIZONTAL_ALIGNMENT_LEFT, -1, body).x) * 0.5)
		_words(font, Vector2(meta_x, y + font.get_ascent(body)), meta, body, GOLD)
	y += _meta_height
	var staffs: Array = _staffs_home()
	for at in staffs.size():
		var said: String = staff_words(at)
		var left: float = floorf((_width - STAFF_ICON - LEADING - font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, body).x) * 0.5)
		StaffHeadScript.draw(self, ((staffs[at] as Dictionary).get("staff") as StaffBase).still_head(), Rect2(left, y + floorf((_staff_line - STAFF_ICON) * 0.5), STAFF_ICON, STAFF_ICON), seat)
		_words(font, Vector2(left + STAFF_ICON + LEADING, y + floorf((_staff_line - font.get_height(body)) * 0.5) + font.get_ascent(body)), said, body, GOLD)
		y += _staff_line
	var close_base: float = _glyph.position.y + floorf((_glyph.glyph_height() - font.get_height(body)) * 0.5) + font.get_ascent(body)
	_words(font, Vector2(close_words_x(), close_base), CLOSE_TEXT, body, TEXT)


func _words(font: Font, at: Vector2, text: String, font_size: int, color: Color) -> void:
	draw_string(font, at.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
