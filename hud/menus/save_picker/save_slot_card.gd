extends Button
## One save slot's card in the save picker (`save_picker.gd`): "Slot 1", and under it what the save
## holds (`SaveSlotSummary`, worded by `words_of`: runs, wins, best, playtime, the day last played;
## "Unlocked" by its number for a fully unlocked save; with a run in progress where that goes on, `SavedRun`) or "New game" for an empty slot; and the bar of a
## hold to delete (`fill`), along its foot.
##
## At most LINES lines, each its own (none ever wraps), and every card is as high as that many and as wide as
## the longest need, whatever it holds, at either text size: a card emptied or filled moves nothing.
##
## **Smooth** (docs/STYLE.md, "Smooth", the owner, 2026-12-04): nothing changes its look in one
## jump. The bar follows the hold as it fills, and eases back down when the hold is let go early
## (EMPTY_SPEED); a new summary (`show_summary` with `animate`) cross-fades from the old words to
## the new over FADE seconds, and a full bar fades out with them.

## Seconds a change of words takes to cross-fade.
const FADE: float = 0.3
## How fast a bar let go of empties (its share a second).
const EMPTY_SPEED: float = 4.0
## The bar's height and colour (layout pixels).
const BAR_HEIGHT: float = 3.0
const BAR_COLOR: Color = Color(0.86, 0.33, 0.27)
## The most lines a card has.
const LINES: int = 3
## The card's width, in sizes of its text, and what is left free about its words (layout pixels).
const WIDTH_IN_TEXT: int = 21
const LEFT: float = 10.0
const RIGHT: float = 8.0
const ABOVE: float = 7.0
## The tag of a fully unlocked save's card (`SaveSlotSummary.unlocked`), after its number.
const UNLOCKED_TAG: String = "Unlocked"
## A run in progress this version cannot go on with.
const CANNOT_GO_ON: String = "Its run can't go on in this version"
## The month names a played date is worded with.
const MONTHS: PackedStringArray = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

## The slot this card shows, and what it held when last shown.
var slot: int = SaveSlots.NONE
var summary: SaveSlotSummary = null
## The slot's run in progress (null: none).
var saved: SavedRun = null

var _words: Label = null
var _next_words: Label = null
var _bar: ColorRect = null
## The bar's share wanted (the hold's) and shown, 0 to 1.
var _fill: float = 0.0
var _shown_fill: float = 0.0
## The cross-fade's progress, 0 to 1 (1: none running).
var _fade: float = 1.0


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	_words = _make_words()
	_next_words = _make_words()
	_next_words.modulate.a = 0.0
	_fit()
	_bar = ColorRect.new()
	_bar.name = "Bar"
	_bar.color = BAR_COLOR
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)
	set_process(false)


func _make_words() -> Label:
	var label: Label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.offset_left = LEFT
	label.offset_top = ABOVE
	label.offset_right = -RIGHT
	label.offset_bottom = -BAR_HEIGHT
	# (From the top, so the slot's number stands still as a card of three lines fades into one of two.)
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.theme_type_variation = &"ThinSub"
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(label)
	return label


## As high as LINES lines and as wide as the longest need, at the text size now.
func _fit() -> void:
	var text: int = UiText.size_of(UiText.Role.SUB)
	var line: float = UiText.font().get_height(text) + _words.get_theme_constant(&"line_spacing")
	custom_minimum_size = Vector2(WIDTH_IN_TEXT * text, ceilf(ABOVE + line * LINES + BAR_HEIGHT))


## Show `shown`, with the run in progress `run` (null: none): at once, or (`animate`) cross-faded from what the card
## says now.
func show_summary(shown: SaveSlotSummary, run: SavedRun = null, animate: bool = false) -> void:
	summary = shown
	saved = run
	slot = shown.slot
	var text: String = words_of(shown, run)
	if not animate or not is_inside_tree():
		_words.text = text
		_words.modulate.a = 1.0
		_next_words.modulate.a = 0.0
		_fade = 1.0
		_lay_bar()
		return
	if _fade < 1.0 and _fade >= 0.5:
		# A fade already past half: the words mostly shown become the ones fading out.
		_words.text = _next_words.text
	_words.modulate.a = 1.0
	_next_words.text = text
	_next_words.modulate.a = 0.0
	_fade = 0.0
	set_process(true)


## The words of a slot's card: its number (and UNLOCKED_TAG for a fully unlocked save), then
## "New game", or the save's runs and best, and under them how long and when it was played. With the run in progress `run`: where it goes on (or that it
## cannot) by the number, then its kind and players in place of the runs behind it.
static func words_of(shown: SaveSlotSummary, run: SavedRun = null) -> String:
	var title: String = "Slot %d" % (shown.slot + 1)
	if not shown.used:
		return "%s\nNew game" % title
	if shown.unlocked:
		title = "%s · %s" % [title, UNLOCKED_TAG]
	var parts: PackedStringArray = []
	if run != null and run.problem == "":
		title = "%s · Continue: %s" % [title, run.where()]
		var players: int = run.players()
		parts.append(run.kind())
		parts.append("%d player%s" % [players, "" if players == 1 else "s"])
		return "%s\n%s" % [title, " · ".join(parts + _times_of(shown))]
	if run != null:
		title = "%s · %s" % [title, CANNOT_GO_ON]
	if shown.runs == 0:
		parts.append("No runs yet")
	else:
		parts.append("%d run%s" % [shown.runs, "" if shown.runs == 1 else "s"])
		if shown.wins > 0:
			parts.append("%d win%s" % [shown.wins, "" if shown.wins == 1 else "s"])
		if shown.best_place != "":
			parts.append("best: %s, %d room%s" % [shown.best_place, shown.best_rooms, "" if shown.best_rooms == 1 else "s"])
	var lines: PackedStringArray = [title, " · ".join(parts)]
	var times: PackedStringArray = _times_of(shown)
	if not times.is_empty():
		lines.append(" · ".join(times))
	return "\n".join(lines)


## How long the save was played, and when last.
static func _times_of(shown: SaveSlotSummary) -> PackedStringArray:
	var parts := PackedStringArray()
	if shown.playtime >= 60.0:
		parts.append(time_of(shown.playtime))
	if shown.played_at > 0:
		parts.append("played %s" % day_of(shown.played_at))
	return parts


## A playtime in words: "3h 20m", or "45m" under an hour.
static func time_of(seconds: float) -> String:
	var minutes: int = int(seconds / 60.0)
	if minutes < 60:
		return "%dm" % minutes
	return "%dh %dm" % [minutes / 60, minutes % 60]


## A day in words, this machine's local day ("4 Dec").
static func day_of(unix: int) -> String:
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var day: Dictionary = Time.get_datetime_dict_from_unix_time(unix + bias)
	return "%d %s" % [int(day["day"]), MONTHS[clampi(int(day["month"]) - 1, 0, 11)]]


## The hold to delete's share done, 0 to 1: the bar follows it up at once and eases down.
func set_fill(share: float) -> void:
	_fill = clampf(share, 0.0, 1.0)
	if _fill >= _shown_fill:
		_shown_fill = _fill
		_bar.modulate.a = 1.0
	_lay_bar()
	set_process(true)


## The bar's share shown now (0 to 1).
func shown_fill() -> float:
	return _shown_fill


## True while the words cross-fade.
func fading() -> bool:
	return _fade < 1.0


func _process(delta: float) -> void:
	if _shown_fill > _fill:
		_shown_fill = maxf(_fill, _shown_fill - EMPTY_SPEED * delta)
	if _fade < 1.0:
		_fade = minf(1.0, _fade + delta / FADE)
		_words.modulate.a = 1.0 - _fade
		_next_words.modulate.a = _fade
		# A deleted slot's full bar fades out with its old words.
		_bar.modulate.a = minf(_bar.modulate.a, 1.0 - _fade)
		if _fade >= 1.0:
			_words.text = _next_words.text
			_words.modulate.a = 1.0
			_next_words.modulate.a = 0.0
			_shown_fill = _fill
			_bar.modulate.a = 1.0
	_lay_bar()
	if _fade >= 1.0 and is_equal_approx(_shown_fill, _fill):
		set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_lay_bar()
	elif what == NOTIFICATION_THEME_CHANGED and _words != null:
		_fit()


func _lay_bar() -> void:
	if _bar == null:
		return
	_bar.position = Vector2(0, size.y - BAR_HEIGHT)
	_bar.size = Vector2(size.x * _shown_fill, BAR_HEIGHT)
	_bar.visible = _shown_fill > 0.0
