extends Control
## The boss bar (boss plan OB16, docs/milestones/boss-old-broom.md, "HUD: the boss bar and the
## entrance"): one bar for everyone while a boss is in play: its name, its health and its phases. It
## shows what the bus says and nothing else: `boss_shown` (a boss entered play), `boss_health_changed`
## and `boss_hidden` (it died or left); in play each boss's own `boss_hidden` takes it away as its body
## leaves, and the panels clear it with the rest (`clear`: a run starting or ending, the main menu).
## With more than one boss in play it shows the first shown that is still in play. Display only: it
## takes no input.
##
## **Docked** (HUD redesign H3, the owner's B "Dock" of 2026-12-07): it hangs from the screen's top
## edge at the middle, a glass panel open on top (`HudArt.glass`, `GLASS_CORNER`) with the boss's colour
## along that edge, as the corner panels are docked in theirs. In it, in the thin face (`UiText`, so it
## follows the Text size setting): a small "BOSS" label on the left, the boss's name in the middle at
## the sub-title size, its health in percent on the right; under them the health bar (`HudArt.gapped_meter`
## on the Fire ramp) broken by a gap at each phase's mark (a shape, so a phase is never told by colour
## alone), and under that the thin stagger line.
##
## A boss with an intro (`boss_shown`'s `has_intro`, docs/milestones/boss-intro.md, rule 5) is kept
## but not shown until it is released (`release`: its intro closed, or none opened for it; the panels'
## `BossIntroWait` says when), and then the bar fades in over FADE_IN (`step`, the HUD's frame). Its
## health is followed meanwhile, so it shows the right share as it comes.
##
## Under the health, a thin stagger line (the owner's decision of 2026-12-07, gameplay/combat/README.md,
## "Stagger"): the boss's meter in Gold as `stagger_changed` tells it, with a notch where its next
## wind-up breaks; its fill and notch ease to what was told (`step`: docs/STYLE.md, "Smooth"), as the
## health bar's fill does. A full meter dazes the boss (its daze is drawn on its body, `StaggerBars`).

const EventsScript := preload("res://core/events/events.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

## The panel's width in layout pixels: it fits between the top corner panels at 640x360.
const WIDTH: float = 260.0
## Room inside the glass: on the sides, over the words and under the stagger line.
const PAD_SIDE: float = 7.0
const PAD_TOP: float = 3.0
const PAD_BOTTOM: float = 3.0
## The health bar's height, the gaps over and under it, and the stagger line's height.
const BAR_HEIGHT: float = 4.0
const BAR_GAP: float = 2.0
const STAGGER_GAP: float = 1.0
const STAGGER_HEIGHT: float = 2.0
## How far the stagger line's notch stands out above and below the line, and its colour.
const MARK_OUT: float = 1.0
const MARK_COLOR: Color = Color(0.96, 0.92, 0.85, 1.0)
## The boss's colour along the top edge, the bar's track, the label's word.
const BAND: Color = Color("#ffa23c")
const TRACK: Color = Color("#2b2840")
const LABEL_TEXT: String = "BOSS"
## Seconds the bar fades in over once a boss's intro is over.
const FADE_IN: float = 0.3
## The stagger line's colours, and how fast it and the health ease (a share of the way a second).
const STAGGER_COLOR: Color = Color("f2c230")
const STAGGER_SHADE: Color = Color("a8781f")
const STAGGER_RATE: float = 12.0
const HEALTH_RATE: float = 12.0

## The bosses in play, in the order they were shown (actor ids), and what was told of each:
## id -> [name, marks, health, max_health].
var _order: PackedInt32Array = PackedInt32Array()
var _told: Dictionary = {}
## The name, the health share and the marks of the boss shown; the share drawn (eased toward it) and
## its percentage's words, set as it changes.
var _name: String = ""
var _share: float = 0.0
var _shown_marks: PackedFloat32Array = PackedFloat32Array()
var _drawn_share: float = -1.0
var _drawn_actor: int = -1
var _percent: String = ""
## The bosses kept but not shown yet: their intro is not over (actor ids).
var _held: PackedInt32Array = PackedInt32Array()
## Each boss's stagger meter as told (id -> Vector3(share, mark share, dazed 0 or 1)), and the share and
## notch drawn now.
var _staggers: Dictionary[int, Vector3] = {}
var _stagger_shown: Vector2 = Vector2(0.0, 1.0)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false


func _notification(what: int) -> void:
	# The text size changed: the words' row grows, and the panel with it.
	if what == NOTIFICATION_THEME_CHANGED:
		update_minimum_size()
		queue_redraw()


func _get_minimum_size() -> Vector2:
	return Vector2(WIDTH, _bar_top() + BAR_HEIGHT + STAGGER_GAP + STAGGER_HEIGHT + MARK_OUT + PAD_BOTTOM)


## The health bar's top, under the words' row (layout pixels).
func _bar_top() -> float:
	return PAD_TOP + ceilf(UiText.font().get_height(UiText.size_of(UiText.Role.SUB))) + BAR_GAP


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.boss_shown, show_boss)
		ViewLater.hear(events.stagger_changed, set_stagger)
		ViewLater.hear(events.boss_health_changed, set_health)
		ViewLater.hear(events.boss_hidden, hide_boss)


## The boss `actor` entered play (`boss_shown`); with an intro it is held until `release`.
func show_boss(actor: int, boss_name: String, _lore: String, marks: PackedFloat32Array, has_intro: bool = false) -> void:
	if not _order.has(actor):
		_order.append(actor)
	if has_intro and not _held.has(actor):
		_held.append(actor)
	var health: float = 1.0
	var most: float = 1.0
	if _told.has(actor):
		health = (_told[actor] as Array)[2] as float
		most = (_told[actor] as Array)[3] as float
	_told[actor] = [boss_name, marks.duplicate(), health, most]
	_refresh()


## The boss `actor` has `health` of `max_health` (`boss_health_changed`); a boss not shown is ignored.
func set_health(actor: int, health: float, max_health: float) -> void:
	if not _told.has(actor):
		return
	var row: Array = _told[actor] as Array
	row[2] = health
	row[3] = max_health
	_refresh()


## The stagger meter of the actor `actor` (`stagger_changed`): kept for a boss, shown for the one shown.
func set_stagger(actor: int, share: float, mark_share: float, dazed: bool) -> void:
	if not _told.has(actor):
		return
	_staggers[actor] = Vector3(share, mark_share, 1.0 if dazed else 0.0)


## The stagger line's share and notch drawn now (for tests and screenshots).
func shown_stagger() -> Vector2:
	return _stagger_shown


## The boss `actor`'s intro is over (or none opened): the bar shows it, fading in.
func release(actor: int, _played: bool = true) -> void:
	var at: int = _held.find(actor)
	if at < 0:
		return
	_held.remove_at(at)
	var before: bool = visible
	_refresh()
	if visible and not before:
		modulate.a = 0.0


## Move the fade in, the health bar and the stagger line on by `delta` seconds (the HUD's frame).
func step(delta: float) -> void:
	if modulate.a < 1.0:
		modulate.a = minf(modulate.a + delta / FADE_IN, 1.0)
	if visible:
		_ease_health(delta)
	# The stagger line eases to the shown boss's meter.
	var told: Vector3 = _staggers.get(shown_boss(), Vector3(0.0, 1.0, 0.0))
	var goal := Vector2(told.x, told.y)
	if not _stagger_shown.is_equal_approx(goal):
		var was: Vector2 = _stagger_shown
		_stagger_shown = _stagger_shown.lerp(goal, minf(delta * STAGGER_RATE, 1.0))
		if _stagger_shown.distance_to(goal) < 0.002:
			_stagger_shown = goal
		if _stagger_shown != was:
			queue_redraw()


## The health bar's fill eased toward what was told (a boss shown starts where it stands).
func _ease_health(delta: float) -> void:
	if _drawn_share < 0.0:
		_drawn_share = _share
	elif not is_equal_approx(_drawn_share, _share):
		_drawn_share = lerpf(_drawn_share, _share, minf(delta * HEALTH_RATE, 1.0))
		if absf(_drawn_share - _share) < 0.002:
			_drawn_share = _share
	else:
		return
	queue_redraw()


## True while the boss `actor` is kept but not shown (its intro is not over).
func is_held(actor: int) -> bool:
	return _held.has(actor)


## The boss `actor` is out of play (`boss_hidden`).
func hide_boss(actor: int) -> void:
	var at: int = _order.find(actor)
	if at >= 0:
		_order.remove_at(at)
	at = _held.find(actor)
	if at >= 0:
		_held.remove_at(at)
	_told.erase(actor)
	_staggers.erase(actor)
	_refresh()


## No boss (a run starts or ends).
func clear() -> void:
	_order.clear()
	_told.clear()
	_held.clear()
	_staggers.clear()
	_stagger_shown = Vector2(0.0, 1.0)
	modulate.a = 1.0
	_refresh()


## The actor id of the boss shown (the first shown that is not held), or -1 for none.
func shown_boss() -> int:
	for actor in _order:
		if not _held.has(actor):
			return actor
	return -1


## The share of its most health the boss shown has (0 to 1; 0 for none).
func shown_share() -> float:
	return _share if visible else 0.0


## The share the bar draws now, easing toward `shown_share` (for tests and screenshots).
func drawn_share() -> float:
	return maxf(_drawn_share, 0.0)


## The percentage written beside the name ("" while no boss shows).
func shown_percent() -> String:
	return _percent if visible else ""


## The name shown.
func shown_name() -> String:
	return _name


## The marks of the boss shown.
func shown_marks() -> PackedFloat32Array:
	return _shown_marks


## True when the boss shown has `mark` (a share) behind it: its gap lies in the bar's empty track, where
## it shows faint (a phase ahead breaks the bright fill).
func is_passed(mark: float) -> bool:
	return visible and _share <= mark


func _refresh() -> void:
	var actor: int = shown_boss()
	if actor != _drawn_actor:
		# Another boss (or none): its bar starts where it stands.
		_drawn_actor = actor
		_drawn_share = -1.0
	visible = actor >= 0
	if not visible:
		_name = ""
		_share = 0.0
		_shown_marks = PackedFloat32Array()
		_percent = ""
		return
	var row: Array = _told[actor] as Array
	_name = row[0] as String
	var most: float = row[3] as float
	_share = clampf((row[2] as float) / most, 0.0, 1.0) if most > 0.0 else 0.0
	_shown_marks = row[1] as PackedFloat32Array
	_percent = "%d%%" % ceili(_share * 100.0 - 0.0001)
	queue_redraw()


## The glass hanging from the top edge, the boss's band along it; then the bars (shapes), then the
## words (the README, "Draw calls and glyphs").
func _draw() -> void:
	if not visible:
		return
	var whole := Rect2(Vector2.ZERO, size)
	HudArt.glass(self, whole, HudArt.GLASS_CORNER, HudArt.OPEN_TOP)
	draw_rect(Rect2(0.0, 0.0, size.x, HudArt.OWNER_BAND), BAND)
	var top: float = _bar_top()
	var bar := Rect2(PAD_SIDE, top, size.x - 2.0 * PAD_SIDE, BAR_HEIGHT)
	HudArt.gapped_meter(self, bar, maxf(_drawn_share, 0.0), HudArt.FIRE[HudArt.BASE], HudArt.FIRE[HudArt.SHADOW], _shown_marks, TRACK)
	var line := Rect2(bar.position.x, bar.end.y + STAGGER_GAP, bar.size.x, STAGGER_HEIGHT)
	HudArt.meter(self, line, _stagger_shown.x, STAGGER_COLOR, STAGGER_SHADE, TRACK)
	if _stagger_shown.y < 1.0:
		draw_rect(Rect2(line.position.x + roundf(line.size.x * _stagger_shown.y), line.position.y - MARK_OUT, 1.0, line.size.y + 2.0 * MARK_OUT), MARK_COLOR)
	var font: Font = UiText.font()
	var sub: int = UiText.size_of(UiText.Role.SUB)
	var baseline: float = PAD_TOP + font.get_ascent(sub)
	var wide: float = font.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, sub).x
	draw_string(font, _snap(Vector2((size.x - wide) * 0.5, baseline)), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, sub, HudArt.TEXT)
	var label: int = UiText.size_of(UiText.Role.LABEL)
	draw_string(font, _snap(Vector2(PAD_SIDE, baseline)), LABEL_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, label, HudArt.TEXT_DIM)
	var number: int = UiText.size_of(UiText.Role.NUMBER)
	var number_wide: float = font.get_string_size(_percent, HORIZONTAL_ALIGNMENT_LEFT, -1, number).x
	draw_string(font, _snap(Vector2(size.x - PAD_SIDE - number_wide, baseline)), _percent, HORIZONTAL_ALIGNMENT_LEFT, -1, number, HudArt.TEXT)


## `at` on the picture's pixels (half a layout pixel), where the thin face's strokes fall.
static func _snap(at: Vector2) -> Vector2:
	return (at / HudArt.A).round() * HudArt.A
