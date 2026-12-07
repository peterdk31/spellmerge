extends VBoxContainer
## The boss bar (boss plan OB16, docs/milestones/boss-old-broom.md, "HUD: the boss bar and the
## entrance"): one bar at the top middle for everyone while a boss is in play: its name, its health
## and a mark at each phase's health share. It shows what the bus says and nothing else:
## `boss_shown` (a boss entered play), `boss_health_changed` and `boss_hidden` (it died or left);
## in play each boss's own `boss_hidden` takes it away as its body leaves, and the panels clear it
## with the rest (`clear`: a run starting or ending, the main menu). With more than one boss in play
## it shows the first shown that is still in play. Display only: it takes no input.
##
## The bar is drawn as the HUD's lines are (ART4, `HudArt.meter`): a sunken trough with a hard shadow
## and no frame, the health in it on the Fire ramp; the theme's HealthBar draws nothing of its own.
##
## Marks are drawn on the bar as notches (a shape, so a phase is never shown by colour alone); a
## mark the health has fallen past is drawn dim.
##
## A boss with an intro (`boss_shown`'s `has_intro`, docs/milestones/boss-intro.md, rule 5) is kept
## but not shown until it is released (`release`: its intro closed, or none opened for it; the panels'
## `BossIntroWait` says when), and then the bar fades in over FADE_IN (`step`, the HUD's frame). Its
## health is followed meanwhile, so it shows the right share as it comes.
##
## Under the health, a thin stagger line (the owner's decision of 2026-12-07, gameplay/combat/README.md,
## "Stagger"): the boss's meter in Gold as `stagger_changed` tells it, with a notch where its next
## wind-up breaks; its fill and notch ease to what was told (`step`: docs/STYLE.md, "Smooth"). A full
## meter dazes the boss (its daze is drawn on its body, `StaggerBars`).

const EventsScript := preload("res://core/events/events.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

const FONT_SIZE: int = 8
const OUTLINE: int = 3
## The bar's size in view pixels: it fits between the top corner panels at 640x360.
const BAR_SIZE: Vector2 = Vector2(200.0, 6.0)
## How far a mark's notch stands out above and below the bar, and its colours (ahead, passed).
const MARK_OUT: float = 2.0
const MARK_COLOR: Color = Color(0.96, 0.92, 0.85, 1.0)
const MARK_PASSED: Color = Color(0.96, 0.92, 0.85, 0.35)
## Seconds the bar fades in over once a boss's intro is over.
const FADE_IN: float = 0.3
## The stagger line's size (as wide as the bar), its colours, and how fast it eases (a share of the
## way a second).
const STAGGER_SIZE: Vector2 = Vector2(200.0, 2.0)
const STAGGER_COLOR: Color = Color("f2c230")
const STAGGER_SHADE: Color = Color("a8781f")
const STAGGER_RATE: float = 12.0

## The bosses in play, in the order they were shown (actor ids), and what was told of each:
## id -> [name, marks, health, max_health].
var _order: PackedInt32Array = PackedInt32Array()
var _told: Dictionary = {}
var _name: Label = null
var _bar: ProgressBar = null
var _marks: Control = null
## The marks of the boss shown, for drawing.
var _shown_marks: PackedFloat32Array = PackedFloat32Array()
## The bosses kept but not shown yet: their intro is not over (actor ids).
var _held: PackedInt32Array = PackedInt32Array()
## The stagger line, each boss's meter as told (id -> Vector3(share, mark share, dazed 0 or 1)), and
## the share and notch drawn now.
var _stagger: Control = null
var _staggers: Dictionary[int, Vector3] = {}
var _stagger_shown: Vector2 = Vector2(0.0, 1.0)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 1)
	_name = Label.new()
	_name.name = "Name"
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_name.add_theme_constant_override(&"outline_size", OUTLINE)
	_name.add_theme_color_override(&"font_outline_color", Color.BLACK)
	add_child(_name)
	_bar = ProgressBar.new()
	_bar.name = "Health"
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.theme_type_variation = &"HealthBar"
	_bar.show_percentage = false
	_bar.custom_minimum_size = BAR_SIZE
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.step = 0.0
	add_child(_bar)
	_marks = Control.new()
	_marks.name = "Marks"
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks.draw.connect(_draw_marks)
	_bar.add_child(_marks)
	_stagger = Control.new()
	_stagger.name = "Stagger"
	_stagger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stagger.custom_minimum_size = STAGGER_SIZE
	_stagger.draw.connect(_draw_stagger)
	add_child(_stagger)
	visible = false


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


## Move the fade in on by `delta` seconds (the HUD's frame).
func step(delta: float) -> void:
	if modulate.a < 1.0:
		modulate.a = minf(modulate.a + delta / FADE_IN, 1.0)
	# The stagger line eases to the shown boss's meter.
	var told: Vector3 = _staggers.get(shown_boss(), Vector3(0.0, 1.0, 0.0))
	var goal := Vector2(told.x, told.y)
	if not _stagger_shown.is_equal_approx(goal):
		var was: Vector2 = _stagger_shown
		_stagger_shown = _stagger_shown.lerp(goal, minf(delta * STAGGER_RATE, 1.0))
		if _stagger_shown.distance_to(goal) < 0.002:
			_stagger_shown = goal
		if _stagger_shown != was:
			_stagger.queue_redraw()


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
	return _bar.value if visible else 0.0


## The name shown.
func shown_name() -> String:
	return _name.text


## The marks of the boss shown.
func shown_marks() -> PackedFloat32Array:
	return _shown_marks


## True when the boss shown has `mark` (a share) behind it: its notch is drawn dim.
func is_passed(mark: float) -> bool:
	return visible and _bar.value <= mark


func _refresh() -> void:
	var actor: int = shown_boss()
	visible = actor >= 0
	if not visible:
		_name.text = ""
		_shown_marks = PackedFloat32Array()
		_marks.queue_redraw()
		return
	var row: Array = _told[actor] as Array
	_name.text = row[0] as String
	var most: float = row[3] as float
	_bar.value = clampf((row[2] as float) / most, 0.0, 1.0) if most > 0.0 else 0.0
	_shown_marks = row[1] as PackedFloat32Array
	_marks.queue_redraw()


func _draw_marks() -> void:
	var size: Vector2 = _marks.size
	if visible:
		HudArt.meter(_marks, Rect2(Vector2.ZERO, size), _bar.value, HudArt.FIRE[HudArt.BASE], HudArt.FIRE[HudArt.SHADOW])
	for mark in _shown_marks:
		var x: float = roundf(size.x * mark)
		var color: Color = MARK_PASSED if is_passed(mark) else MARK_COLOR
		_marks.draw_rect(Rect2(x, -MARK_OUT, 1.0, size.y + MARK_OUT * 2.0), color)


func _draw_stagger() -> void:
	if not visible:
		return
	var size: Vector2 = _stagger.size
	HudArt.meter(_stagger, Rect2(Vector2.ZERO, size), _stagger_shown.x, STAGGER_COLOR, STAGGER_SHADE)
	if _stagger_shown.y < 1.0:
		_stagger.draw_rect(Rect2(roundf(size.x * _stagger_shown.y), -1.0, 1.0, size.y + 2.0), MARK_COLOR)
