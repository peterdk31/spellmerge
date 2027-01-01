extends Control
## The codex's toast (meta progression MP12; docs/milestones/meta-progression.md, "The codex"): a short
## line at the picture's top middle as the party first finds something ("New in the codex: Shatter"),
## or reaches a page's milestone, then with its Runedust ("+10" and the Runedust icon). The codex keeper
## (`codex_keeper.gd`) tells it (`tell`), and of each boss beaten with its Heartwood (kept staffs KS5); lines told while one shows wait their turn, in order.
##
## Smooth (docs/STYLE.md): a line slides down from above the picture's edge while it fades in
## (IN_SECONDS, eased), holds (HOLD_SECONDS) and fades out (OUT_SECONDS); never a jump. In the flat
## look of the HUD's glass (`HudArt.glass`), its words in the thin face's body role, the Runedust in
## gold. Real time (`step`, called by its keeper each frame): drawing only.

const HudArt := preload("res://hud/widgets/hud_art.gd")
const RunedustLook := preload("res://hud/widgets/runedust_look.gd")

const TEXT_ROLE: UiText.Role = UiText.Role.BODY
const IN_SECONDS: float = 0.25
const HOLD_SECONDS: float = 2.6
const OUT_SECONDS: float = 0.35
## The air inside its glass, its place under the picture's top, and how far above it a line starts.
const PAD: Vector2 = Vector2(6.0, 4.0)
const TOP: float = 6.0
const RISE: float = 10.0
## The Runedust icon's size and the air round it.
const DUST_ICON: float = 9.0
const DUST_GAP: float = 2.0
## The most lines waiting (older ones are dropped past it).
const MOST_WAITING: int = 6

## The line's top edge.
var top: float = TOP
## How long a line stays (a line of its own kind may stay longer).
var hold_seconds: float = HOLD_SECONDS
## The line showing ("" for none), its Runedust or other gain (0: none) with its icon, and its age in seconds.
var _words: String = ""
var _dust: int = 0
var _icon: Texture2D = null
var _age: float = 0.0
var _waiting: Array[String] = []
var _waiting_dust: PackedInt32Array = PackedInt32Array()
var _waiting_icons: Array[Texture2D] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Show `words` (with `amount` of Runedust gained, or of what `icon` shows; 0: none), now or after the lines before it.
func tell(words: String, amount: int = 0, icon: Texture2D = RunedustLook.ICON) -> void:
	if _words == "":
		_show(words, amount, icon)
		return
	if _waiting.size() >= MOST_WAITING:
		_waiting.pop_front()
		_waiting_dust.remove_at(0)
		_waiting_icons.pop_front()
	_waiting.append(words)
	_waiting_dust.append(amount)
	_waiting_icons.append(icon)


## The line showing ("" for none) and how many wait (for tests and screenshots).
func showing() -> String:
	return _words


func waiting() -> int:
	return _waiting.size()


## Nothing shows or waits any more.
func drop() -> void:
	_waiting.clear()
	_waiting_dust.clear()
	_waiting_icons.clear()
	_words = ""
	visible = false


## True while a line shows and is still coming in (for screenshots: wait until it has landed).
func is_moving() -> bool:
	return _words != "" and _age < IN_SECONDS


## One frame of `delta` seconds.
func step(delta: float) -> void:
	if _words == "":
		return
	_age += delta
	if _age >= IN_SECONDS + hold_seconds + OUT_SECONDS:
		if _waiting.is_empty():
			_words = ""
			visible = false
			return
		var words: String = _waiting.pop_front()
		var dust: int = _waiting_dust[0]
		_waiting_dust.remove_at(0)
		_show(words, dust, _waiting_icons.pop_front())
		return
	_lay()
	queue_redraw()


func _show(words: String, amount: int, icon: Texture2D) -> void:
	_words = words
	_dust = amount
	_icon = icon
	_age = 0.0
	visible = true
	_lay()
	queue_redraw()


## How far in it is now (0 to 1: out of sight to landed; back to 0 as it fades out).
func _shown() -> float:
	if _age < IN_SECONDS:
		return ease(_age / IN_SECONDS, 0.4)
	var out: float = _age - IN_SECONDS - hold_seconds
	return 1.0 - clampf(out / OUT_SECONDS, 0.0, 1.0) if out > 0.0 else 1.0


func _dust_text() -> String:
	return "+%d" % _dust


func _lay() -> void:
	var font: Font = UiText.font()
	var text_size: int = UiText.size_of(TEXT_ROLE)
	var width: float = font.get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	if _dust > 0:
		width += DUST_GAP * 3.0 + font.get_string_size(_dust_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(UiText.Role.NUMBER)).x + DUST_ICON
	var high: float = maxf(ceilf(font.get_height(text_size)), DUST_ICON)
	size = (Vector2(width, high) + PAD * 2.0).ceil()
	var view: Vector2 = PictureGrid.layout_of(get_viewport() if is_inside_tree() else null)
	var shown: float = _shown()
	# Slides in from above; while fading out it stays where it landed.
	var rise: float = RISE * (1.0 - shown) if _age < IN_SECONDS else 0.0
	position = Vector2(roundf((view.x - size.x) * 0.5), roundf(top - rise))
	modulate.a = shown


func _draw() -> void:
	if _words == "":
		return
	HudArt.glass(self, Rect2(Vector2.ZERO, size), HudArt.GLASS_MENU, 0, HudArt.GOLD, size.x)
	var font: Font = UiText.font()
	var text_size: int = UiText.size_of(TEXT_ROLE)
	var base: float = PAD.y + floorf((size.y - PAD.y * 2.0 - font.get_height(text_size)) * 0.5) + font.get_ascent(text_size)
	draw_string(font, Vector2(PAD.x, base).round(), _words, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, HudArt.TEXT)
	if _dust <= 0:
		return
	var number_size: int = UiText.size_of(UiText.Role.NUMBER)
	var icon_at := Vector2(size.x - PAD.x - DUST_ICON, floorf((size.y - DUST_ICON) * 0.5))
	draw_texture_rect(_icon, Rect2(icon_at, Vector2(DUST_ICON, DUST_ICON)), false)
	var number_width: float = font.get_string_size(_dust_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, number_size).x
	draw_string(font, Vector2(icon_at.x - DUST_GAP - number_width, base).round(), _dust_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, number_size, HudArt.GOLD)
