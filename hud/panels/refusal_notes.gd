extends Control
## Why a press in play did nothing, said by each seat's corner panel (the owner's bug of 2026-12-29: a relic
## on a d-pad arm that did nothing and said nothing; node Root/RefusalNotes, made by `panels.gd`): the words of
## `inventory_refused` ("That is still recharging.") in a small glass under the seat's panel, over it for a
## panel at the picture's bottom. So is a relic taken with every relic slot full ("Relic slots full. Swap in
## Equipment."). Words told while the seat has a menu open wait for it to close (a relic picked in the reward
## menu), but for the Equipment panel, which says them in its own line; ones told before a menu opened go.
##
## Smooth (docs/STYLE.md): a note fades in, stays HOLD_SECONDS (from the last press refused so) and fades out;
## other words wait until the ones shown have faded out. Real time (`step`, every frame): drawing only. It
## reads no input and sends nothing.
##
##     notes.bind(events, panels)
##     notes.step(delta, menus, equipped, invited)    # every frame

const EventsScript := preload("res://core/events/events.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

const ROLE: UiText.Role = UiText.Role.BODY
const FADE_SECONDS: float = 0.12
const HOLD_SECONDS: float = 1.6
## The air inside its glass, between it and its panel, and between it and the picture's edge (layout pixels).
const PAD: Vector2 = Vector2(6.0, 3.0)
const GAP: float = 4.0
const EDGE: float = 4.0
## How much further from the panel it stands while the seat's boss invitation is there (`boss_join_prompts.gd`).
const PAST_INVITATION: float = 48.0


## One seat's note.
class Note:
	extends Control
	var words: String = ""
	## The words to show next, and the seconds they still hold.
	var wanted: String = ""
	var left: float = 0.0
	var shown: float = 0.0
	## Where it comes in, under its panel or over it and how much further, stays its side until it is gone: it
	## never jumps as an invitation comes or its panel changes corner.
	var under: bool = true
	var past: float = 0.0
	## A menu covered it at the last step.
	var covered: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _draw() -> void:
		HudArt.glass(self, Rect2(Vector2.ZERO, size), HudArt.GLASS_MENU)
		var font: Font = UiText.font()
		var at := Vector2(PAD.x, PAD.y + font.get_ascent(UiText.size_of(ROLE)))
		draw_string(font, at.round(), words, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(ROLE), HudArt.TEXT)


## By seat: its corner panel and its note.
var _panels: Array = []
var _notes: Array[Note] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(events: EventsScript, panels: Array) -> void:
	_panels = panels
	for _panel in panels:
		var note := Note.new()
		_notes.append(note)
		add_child(note)
	if events != null:
		ViewLater.hear(events.inventory_refused, _on_inventory_refused)


## What seat `seat`'s note says now ("" for nothing; for tests and screenshots).
func said(seat: int) -> String:
	return _notes[seat].words if _notes[seat].shown > 0.0 else ""


## Seat `seat`'s note (for tests).
func note_of(seat: int) -> Control:
	return _notes[seat]


## Nothing said any more (a run ended).
func clear() -> void:
	for note in _notes:
		note.left = 0.0
		note.shown = 0.0
		note.visible = false


func _on_inventory_refused(player: int, reason: String) -> void:
	if player >= 0 and player < _notes.size() and reason != "":
		_notes[player].wanted = reason
		_notes[player].left = HOLD_SECONDS


## A frame: by seat, whether a menu covers it (`menus`), and a bit each whether that is its Equipment panel
## (`equipped`) and whether its boss invitation shows (`invited`).
func step(delta: float, menus: Array[bool], equipped: int, invited: int) -> void:
	for seat in _notes.size():
		var note: Note = _notes[seat]
		if equipped & (1 << seat) != 0 or (menus[seat] and not note.covered):
			note.left = 0.0
		note.covered = menus[seat]
		if note.shown <= 0.0 and (note.left <= 0.0 or menus[seat]):
			continue
		if note.shown <= 0.0:
			note.words = note.wanted
			note.past = PAST_INVITATION if invited & (1 << seat) != 0 else 0.0
			var panel := _panels[seat] as Control
			note.under = panel.get_rect().get_center().y < panel.get_parent_area_size().y * 0.5
			note.queue_redraw()
		var stays: bool = note.left > 0.0 and note.words == note.wanted and not menus[seat]
		note.shown = move_toward(note.shown, 1.0 if stays else 0.0, delta / FADE_SECONDS)
		if stays:
			note.left -= delta
		note.visible = note.shown > 0.0
		note.modulate.a = note.shown
		_place(note, _panels[seat] as Control)


## `note` by `panel`: under it, or over one at the picture's bottom.
func _place(note: Note, panel: Control) -> void:
	var font: Font = UiText.font()
	var text_size: int = UiText.size_of(ROLE)
	var room := Vector2(font.get_string_size(note.words, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x, font.get_height(text_size))
	note.size = (room + PAD * 2.0).ceil()
	var rect: Rect2 = panel.get_rect()
	var view: Vector2 = panel.get_parent_area_size()
	var x: float = clampf(rect.get_center().x - note.size.x * 0.5, EDGE, maxf(view.x - note.size.x - EDGE, EDGE))
	var y: float = rect.end.y + GAP + note.past if note.under else rect.position.y - GAP - note.past - note.size.y
	note.position = Vector2(x, y).round()
