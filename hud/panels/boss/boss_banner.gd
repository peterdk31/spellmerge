extends VBoxContainer
## The entrance banner (boss plan OB16, docs/milestones/boss-old-broom.md, "HUD: the boss bar and
## the entrance"): as a boss enters play (`boss_shown`) its name and its lore line show over play in
## the upper middle of the view for a few seconds, fading in and out; where a boss is drawn there
## (`boss_drawn`), in the lower middle, so its words never lie across its face; should it move there while
## they show, they fade over to the clearer place. It stops nothing and takes no
## input; nobody waits for it, it goes as soon as its boss winds up its first cast (its words never lie over a blow), and it waits while the game is paused (the panels do not step it).
## A second boss shown meanwhile takes its place; the panels clear it with the rest (`clear`). Its sound is the `boss_intro` cue, Feel's.
##
## A boss with an intro (`boss_shown`'s `has_intro`, docs/milestones/boss-intro.md, rule 5) has the
## overlay for its entrance, not the banner: it is kept back until it is released (`release`, the
## panels' `BossIntroWait`), and shows then only when no intro played (the run's rule off, a boss a
## phase called).
##
##     banner.show_boss(actor, "The Old Broom", "Its lore line.", marks)
##     banner.step(delta)    # called every frame by the HUD

const EventsScript := preload("res://core/events/events.gd")

const NAME_SIZE: int = 16
const LORE_SIZE: int = 8
const OUTLINE: int = 4
## Seconds it fades in, holds and fades out.
const FADE_IN: float = 0.3
const HOLD: float = 4.5
const FADE_OUT: float = 0.6
## How far down the view its top stands, as a share of the view's height.
const DROP: float = 0.22
## The same for its lower place, and the box its words take at either (shares of the view).
const DROP_LOW: float = 0.64
const WORDS: Rect2 = Rect2(0.24, -0.01, 0.52, 0.13)
## How fast it fades over to its other place (shares a second), and how much less of its words a boss must cover there.
const FADES_OVER: float = 6.0
const CLEARER: float = 0.5
## Seconds it takes to go once its boss attacks: less than any boss's first wind-up.
const GIVES_WAY: float = 0.35

var _name: Label = null
var _lore: Label = null
## Seconds since it began showing; negative while it shows nothing.
var _time: float = -1.0
## The bosses told of since it began showing, and how far it has given way to an attack of one (0 to 1; it began: above 0).
var _told: PackedInt32Array = PackedInt32Array()
var _gave_way: float = 0.0
## The bosses with an intro kept back, by actor id: [name, lore].
var _kept: Dictionary = {}
## How much of it is seen in the place it stands in: none as it goes over to the other.
var _seen: float = 0.0
## It stands in its lower place.
var _low: bool = false
## Where each body with a bar was last drawn (shares of the view), by actor id.
var _drawn: Dictionary[int, Rect2] = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override(&"separation", 2)
	_name = _line("Name", NAME_SIZE)
	_lore = _line("Lore", LORE_SIZE)
	visible = false


func _ready() -> void:
	# The view's width, its top DROP down the view, growing down as its lines need.
	anchor_left = 0.0
	anchor_right = 1.0
	offset_left = 0.0
	offset_right = 0.0
	offset_top = 0.0
	offset_bottom = 0.0
	grow_vertical = Control.GROW_DIRECTION_END
	_stand(false)


func _stand(low: bool) -> void:
	_low = low
	anchor_top = DROP_LOW if low else DROP
	anchor_bottom = anchor_top


## The bosses drawn now leave its other place much clearer.
func _is_in_the_way() -> bool:
	return _covered(DROP if _low else DROP_LOW) < _covered(DROP_LOW if _low else DROP) * CLEARER


func _covered(drop: float) -> float:
	var words := Rect2(WORDS.position + Vector2(0.0, drop), WORDS.size)
	var covered: float = 0.0
	for actor in _drawn:
		covered += words.intersection(_drawn[actor]).get_area()
	return covered


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.boss_shown, show_boss)
		ViewLater.hear(events.boss_hidden, forget)
		ViewLater.hear(events.boss_drawn, _on_boss_drawn)
		ViewLater.hear(events.cast_winding, _on_cast_winding)


func _on_boss_drawn(actor: int, box: Rect2) -> void:
	_drawn[actor] = box


## A boss it told of winds up a cast: it gives way.
func _on_cast_winding(caster: int, _staff: int, _card: StringName, _origin: Vector2, _direction: Vector2, _seconds: float, _tint: Color, _look: int, _tag: int, _cue: StringName, _look_cards: Array[StringName], _look_seconds: PackedFloat32Array) -> void:
	if is_showing() and _told.has(caster) and _gave_way == 0.0:
		_gave_way = 0.001


## Show the banner of the boss that entered play (`boss_shown`); one with an intro is kept back.
func show_boss(actor: int, boss_name: String, lore: String, _marks: PackedFloat32Array, has_intro: bool = false) -> void:
	if has_intro:
		_kept[actor] = [boss_name, lore]
		return
	_show(actor, boss_name, lore)


## The boss `actor` kept back is released: its banner shows only when no intro `played`.
func release(actor: int, played: bool) -> void:
	var row: Array = _kept.get(actor, []) as Array
	_kept.erase(actor)
	if not played and row.size() == 2:
		_show(actor, row[0] as String, row[1] as String)


## The boss `actor` left play (`boss_hidden`): nothing kept back of it shows.
func forget(actor: int) -> void:
	_kept.erase(actor)
	_drawn.erase(actor)


func _show(actor: int, boss_name: String, lore: String) -> void:
	_told.append(actor)
	_gave_way = 0.0
	_name.text = boss_name
	_lore.text = lore
	_lore.visible = lore != ""
	_time = 0.0
	_seen = 0.0
	_stand(false)
	modulate.a = 0.0
	visible = true


## Move it on by `delta` seconds (the HUD's frame): in, held, out, then hidden.
func step(delta: float) -> void:
	if _time < 0.0:
		return
	_time += delta
	var goes: bool = _is_in_the_way()
	if goes and _seen == 0.0:
		_stand(not _low)
		goes = false
	_seen = move_toward(_seen, 0.0 if goes else 1.0, delta * FADES_OVER)
	if _gave_way > 0.0:
		_gave_way = move_toward(_gave_way, 1.0, delta / GIVES_WAY)
	modulate.a = alpha_at(_time) * _seen * (1.0 - _gave_way)
	if _gave_way >= 1.0 or _time >= FADE_IN + HOLD + FADE_OUT:
		_hide()


## Hide it at once (a run starts or ends).
func clear() -> void:
	_kept.clear()
	_drawn.clear()
	_hide()


func _hide() -> void:
	_time = -1.0
	_told.clear()
	modulate.a = 0.0
	visible = false


## It stands in its lower place (for tests).
func is_low() -> bool:
	return _low


## True while it shows.
func is_showing() -> bool:
	return _time >= 0.0


## The name and the lore line it shows.
func shown_name() -> String:
	return _name.text


func shown_lore() -> String:
	return _lore.text


## How opaque it is `time` seconds after it began.
static func alpha_at(time: float) -> float:
	if time < 0.0:
		return 0.0
	if time < FADE_IN:
		return time / FADE_IN
	if time < FADE_IN + HOLD:
		return 1.0
	return clampf(1.0 - (time - FADE_IN - HOLD) / FADE_OUT, 0.0, 1.0)


func _line(node_name: String, font_size: int) -> Label:
	var label := Label.new()
	label.name = node_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_constant_override(&"outline_size", OUTLINE)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	add_child(label)
	return label
