extends Control
## A row of what a thing's buttons do, with as few words as may be (the owner, 2026-12-07: "So as
## little text as possible for the actions"): each entry the button's glyph (`action_glyph.gd`), then
## its words or a small icon, and after the icon, as asked, another button's glyph (the hand a staff
## is compared with):
##
##     [A] Take   [X] ⇄ [RB]   [Y] →
##
## An entry is a Dictionary of `action_row_layer.gd`'s `ENTRY_*` keys (`entry` makes one): the glyph's
## action (`&""`: words alone, a note), its lead words, a name after them in its tint, an icon (`Icon`:
## SWITCH, two arrows, "switch the one compared"; NEXT, one arrow, "the next action") and an action
## whose glyph follows the icon. The icons are HUD pixel art at the art's detail (`PixelShape`, baked
## once, as the glyphs' bodies are).
##
## **Smooth** (docs/STYLE.md): new entries cross-fade in over FADE_FRAMES frames (`step`, a frame
## each) while the old fade out, the row's width easing from the old to the new (`width_now`), never in
## one jump; a row that showed nothing shows its first entries at once (its owner brings itself in
## with its own look). Display only: no input, no focus. It allocates only as its entries change,
## never per frame. In the flat look: slim chips and the thin face's body role; it follows the Text
## size, laid out again (and its width and `height` with it) on NOTIFICATION_THEME_CHANGED, and its
## player's device, laid out again as that changes (the input manager's `glyph_kind_changed`: Space
## and A are not one width), its width easing to the new one as for a text size (`refit`).
##
##     row.bind(input)
##     row.show_entries(player, [ActionRow.entry(&"take", "Take"), ActionRow.entry(&"alternate", "", ActionRow.Icon.SWITCH, &"staff_2")])
##     row.step()   # each frame while `is_moving()`

const InputManagerScript := preload("res://core/input/input_manager.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const LayerScript := preload("res://hud/widgets/action_row_layer.gd")

const Icon = LayerScript.Icon
## Frames a change cross-fades over.
const FADE_FRAMES: int = 4

## True while its words are drawn red (its owner's refused shake).
var refused: bool = false:
	set(value):
		if refused != value:
			refused = value
			for layer: LayerScript in [_front, _back]:
				layer.refused = value
				layer.queue_redraw()

var _player: int = 0
## The layer showing the entries now and the one fading out; how far the fade is (FADE_FRAMES: done).
var _front: LayerScript = null
var _back: LayerScript = null
var _fade: int = FADE_FRAMES
## The width eased from and to.
var _width_from: float = 0.0
var _width_to: float = 0.0
## A settled row's width easing to a new text size's, frames taken of FADE_FRAMES (no cross-fade).
var _resize: int = FADE_FRAMES
## A change that came while it was still cross-fading, shown once that fade is done (so a fading
## layer never loses its look in one jump); `_pending_set` false: none.
var _pending: Array[Dictionary] = []
var _pending_set: bool = false
## Its input manager, and a hidden layer for `measure` (made the first time it is asked).
var _input: InputManagerScript = null
## The input manager heard for its player's device changes (`bind`).
var _heard: InputManagerScript = null
var _scratch: LayerScript = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back = LayerScript.new()
	_back.name = "LayerA"
	add_child(_back)
	_front = LayerScript.new()
	_front.name = "LayerB"
	add_child(_front)
	size = Vector2(0.0, height())


## A row's height at the text size now (a slim chip's, or its words' line when that is more).
static func height() -> float:
	return LayerScript.height()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		refit()


## Both looks laid out again (the text size or the player's device changed), the width eased to the
## new one from where it stands.
func refit() -> void:
	var shown: float = width_now()
	_front.refit()
	_back.refit()
	if _fade >= FADE_FRAMES:
		# Settled: its width eases over FADE_FRAMES frames, its words as they are.
		_width_from = shown
		_resize = 0
	else:
		# Mid-fade: the ease goes on from the width shown now to the new one.
		var t: float = shown_share()
		_width_from = (shown - _front.width * t) / (1.0 - t)
	_width_to = _front.width
	if _scratch != null:
		_scratch.refit()
	_apply()


## An entry: `action`'s glyph, then `lead` words, `icon` (`Icon`) and `after`'s glyph; `named` words
## after the lead in `tint`.
static func entry(action: StringName, lead: String = "", icon: int = Icon.NONE, after: StringName = &"", named: String = "", tint: Color = LayerScript.TEXT) -> Dictionary:
	var made: Dictionary = {LayerScript.ENTRY_ACTION: action}
	if lead != "":
		made[LayerScript.ENTRY_LEAD] = lead
	if named != "":
		made[LayerScript.ENTRY_NAME] = named
		made[LayerScript.ENTRY_TINT] = tint
	if icon != Icon.NONE:
		made[LayerScript.ENTRY_ICON] = icon
	if after != &"":
		made[LayerScript.ENTRY_AFTER] = after
	return made


## Use this input manager for its glyphs (null: the "PlayerInput" autoload).
func bind(input: InputManagerScript) -> void:
	if _heard != null and _heard.glyph_kind_changed.is_connected(_on_kind_changed):
		_heard.glyph_kind_changed.disconnect(_on_kind_changed)
	_input = input
	# The manager whose devices its glyphs draw: the one given, else the autoload they fall back to.
	_heard = input
	if _heard == null and is_inside_tree():
		_heard = get_node_or_null(^"/root/PlayerInput") as InputManagerScript
	if _heard != null:
		_heard.glyph_kind_changed.connect(_on_kind_changed)
	_front.bind(input)
	_back.bind(input)


func _on_kind_changed(player: int) -> void:
	if player == _player and not (_front.entries.is_empty() and _back.entries.is_empty()):
		refit()


## Show `entries` for `player`'s buttons; the same entries again change nothing. With entries shown,
## the new ones cross-fade in over FADE_FRAMES frames; with none shown before (or `fade` false), at once.
func show_entries(player: int, entries: Array[Dictionary], fade: bool = true) -> void:
	if fade and _fade < FADE_FRAMES and player == _player and not _front.entries.is_empty():
		# Mid-fade: it follows once this fade is done (`step`); the latest change wins.
		_pending = entries.duplicate()
		_pending_set = _pending != _front.entries
		return
	_pending_set = false
	if player == _player and _front.entries == entries:
		return
	_player = player
	_resize = FADE_FRAMES
	var instant: bool = not fade or _front.entries.is_empty()
	var was_width: float = width_now()
	# The old front fades out; the other layer takes the new entries.
	var old: LayerScript = _front
	_front = _back
	_back = old
	move_child(_front, -1)
	_front.set_entries(player, entries)
	_fade = FADE_FRAMES if instant else 0
	_width_from = _front.width if instant else was_width
	_width_to = _front.width
	if instant:
		_back.set_entries(player, [])
	_apply()


## The entries shown now, or the ones waiting for the fade to end (for tests).
func entries() -> Array[Dictionary]:
	return _pending if _pending_set else _front.entries


## The actions of its entries, in order (for tests).
func actions() -> Array[StringName]:
	var out: Array[StringName] = []
	for shown: Dictionary in entries():
		out.append(StringName(shown.get(LayerScript.ENTRY_ACTION, &"")))
	return out


## The entry of `action` shown now (empty: none; for tests).
func entry_of(action: StringName) -> Dictionary:
	for shown: Dictionary in entries():
		if StringName(shown.get(LayerScript.ENTRY_ACTION, &"")) == action:
			return shown
	return {}


## The words of its first entry, its lead and name ("Take", "Buy (14)"; for tests).
func words() -> String:
	var shown: Array[Dictionary] = entries()
	if shown.is_empty():
		return ""
	var first: Dictionary = shown[0]
	return String(first.get(LayerScript.ENTRY_LEAD, "")) + String(first.get(LayerScript.ENTRY_NAME, ""))


## The width it takes now, eased between the old entries' and the new while it cross-fades.
func width_now() -> float:
	if _fade >= FADE_FRAMES:
		if _resize < FADE_FRAMES:
			return roundf(lerpf(_width_from, _width_to, float(_resize) / float(FADE_FRAMES)))
		return _width_to
	return roundf(lerpf(_width_from, _width_to, float(_fade) / float(FADE_FRAMES)))


## True while it cross-fades (or a change waits for it to end).
func is_moving() -> bool:
	return _fade < FADE_FRAMES or _pending_set or _resize < FADE_FRAMES


## How far the new entries have faded in, 0 to 1 (for tests).
func shown_share() -> float:
	return float(_fade) / float(FADE_FRAMES)


## A frame of its cross-fade.
func step() -> void:
	if _resize < FADE_FRAMES:
		_resize += 1
		_apply()
	if _fade >= FADE_FRAMES:
		if _pending_set:
			_pending_set = false
			show_entries(_player, _pending)
		return
	_fade += 1
	if _fade >= FADE_FRAMES:
		_back.set_entries(_player, [])
	_apply()


## How wide `entries` would be for `player`'s buttons now (laid out on a hidden layer kept for it:
## for a layout's room, never per frame).
func measure(player: int, entries: Array[Dictionary]) -> float:
	if _scratch == null:
		_scratch = LayerScript.new()
		_scratch.name = "Measure"
		_scratch.visible = false
		add_child(_scratch)
		_scratch.bind(_input)
	_scratch.set_entries(player, entries)
	return _scratch.width


## The glyph of `action` among the entries shown (null: none; for tests).
func glyph_of(action: StringName) -> ActionGlyphScript:
	return _front.glyph_of(action)


func _apply() -> void:
	var share: float = shown_share()
	_front.modulate = Color(1.0, 1.0, 1.0, share)
	_back.modulate = Color(1.0, 1.0, 1.0, 1.0 - share)
	# The front was the back before a swap, maybe hidden then.
	_front.visible = true
	_back.visible = share < 1.0 and not _back.entries.is_empty()
	size = Vector2(width_now(), height())
