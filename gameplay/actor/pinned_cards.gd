class_name PinnedCards
extends BodyPart
## The cards of the spell this body copied last (`Caster.shown_copy`, a staff with Copycat), pinned to it as small
## cards: what it is about to do with somebody's own spell can be read off it from across the room. New ones fly to it
## one by one from whoever it took them from (`BodyPose.copied_from`), each with a tail of light, and are pinned on; the
## old ones let go and drop. Drawn only, as every part; its own art is none.

const RegistryScript := preload("res://core/registry/registry.gd")
## At most this many are shown, the last of the spell (its carrier is always one).
const MOST: int = 5
## A card and its icon (px of the game), how far two stand apart, and how the row sags at its middle.
const CARD := Vector2(21.0, 25.0)
const ICON: float = 18.0
const APART: float = 22.0
const SAGS: float = 6.0
## Seconds one is pinned on, how long after the one before, and how long an old one falls.
const PINS_FOR: float = 0.24
## Seconds one flies there, how high its way bends (a share of it), and how long its tail is (a share too).
const FLIES_FOR: float = 0.42
const BENDS: float = 0.22
const TAIL: float = 0.3
const PINS_AFTER: float = 0.09
const DROPS_FOR: float = 0.5
const DROPS: float = 46.0

## The cues as new ones are taken, from whom (once a spell), and as each is pinned on (empty: none).
@export var takes_cue: StringName = &""
@export var pins_cue: StringName = &""

var _paper: Color = Palette.shades_of(&"bone")[2]
var _pin: Color = Palette.shades_of(&"spark")[1]

var _held: Array[StringName] = []
var _icons: Array[Texture2D] = []
var _old: Array[Texture2D] = []
var _since: float = 0.0
var _from: Vector2 = Vector2.INF
var _clock: float = 0.0
## How many of them are pinned on.
var _pinned: int = 0


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	if body.copied != _held:
		_take(body.copied, body.time)
		_from = body.copied_from
		if _from.is_finite() and not _icons.is_empty():
			LookCues.ask(takes_cue, -1, _from, Vector2.UP)
	if _icons.is_empty() and _old.is_empty():
		return
	_clock = body.time
	while _pinned < _icons.size() and _clock - _since >= _pins_at(_pinned):
		LookCues.ask(pins_cue, -1, to_global(_place(_pinned, _icons.size())), Vector2.UP)
		_pinned += 1
	if not _old.is_empty() and _clock - _since > DROPS_FOR:
		_old = []
	queue_redraw()


## How many cards it shows.
func shown() -> int:
	return _icons.size()


## Whether some of them are still on their way to it.
func flying() -> bool:
	return _from.is_finite() and not _icons.is_empty() and _clock - _since < FLIES_FOR + (_icons.size() - 1) * PINS_AFTER


## Seconds after they were taken that card `k` starts to be pinned on.
func _pins_at(k: int) -> float:
	return k * PINS_AFTER + (FLIES_FOR if _from.is_finite() else DROPS_FOR * 0.4)


func _take(cards: Array[StringName], now: float) -> void:
	_held = cards
	_old = _icons
	_icons = []
	_pinned = 0
	_since = now
	var registry: RegistryScript = get_node_or_null(^"/root/Registry") as RegistryScript if is_inside_tree() else null
	for id: StringName in cards.slice(maxi(cards.size() - MOST, 0)):
		var card: SpellComponent = ItemKinds.content(ItemKinds.CARD, id, registry) as SpellComponent if registry != null else null
		_icons.append(card.icon if card != null else null)


func _draw() -> void:
	var into: float = _clock - _since
	var fell: float = clampf(into / DROPS_FOR, 0.0, 1.0)
	for k in _old.size():
		_card(_old[k], _place(k, _old.size()) + Vector2(0.0, DROPS * fell * fell), (k - 1.0) * 0.5 * fell, 1.0, 1.0 - fell)
	for k in _icons.size():
		var pin: Vector2 = _place(k, _icons.size())
		if _from.is_finite():
			var way: float = (into - k * PINS_AFTER) / FLIES_FOR
			if way > 0.0 and way < 1.0:
				_fly(_icons[k], pin, way)
		var on: float = clampf((into - _pins_at(k)) / PINS_FOR, 0.0, 1.0)
		if on > 0.0:
			_card(_icons[k], pin, 0.09 * sin(_clock * 2.6 + k * 1.7), lerpf(1.9, 1.0, on * (2.0 - on)), on)


## One card on its way from whom it was taken, `way` (0 to 1) there.
func _fly(icon: Texture2D, pin: Vector2, way: float) -> void:
	var from: Vector2 = to_local(_from)
	var up: Vector2 = Vector2(0.0, -from.distance_to(pin) * BENDS)
	var last: Vector2 = _along(from, pin, up, maxf(way - TAIL, 0.0))
	for n in 6:
		var next: Vector2 = _along(from, pin, up, lerpf(maxf(way - TAIL, 0.0), way, (n + 1) / 6.0))
		draw_line(last, next, Color(_pin, 0.15 + 0.13 * n), 1.0 + n * 0.6)
		last = next
	_card(icon, last, (1.0 - way) * 5.0, lerpf(0.7, 1.9, way), 1.0)


static func _along(from: Vector2, to: Vector2, up: Vector2, way: float) -> Vector2:
	var eased: float = way * way * (3.0 - 2.0 * way)
	return from.lerp(to, eased) + up * sin(eased * PI)


func _place(k: int, of: int) -> Vector2:
	var side: float = k - (of - 1) * 0.5
	return Vector2(side * APART, SAGS * (1.0 - absf(side) / maxf(of * 0.5, 1.0)))


## One card hanging from its pin at `pin`.
func _card(icon: Texture2D, pin: Vector2, turn: float, size: float, there: float) -> void:
	draw_set_transform(pin, turn, Vector2.ONE * size)
	var paper := Rect2(Vector2(CARD.x * -0.5, -1.0), CARD)
	draw_rect(paper.grow(0.5), Color(Palette.OUTLINE, there))
	draw_rect(paper, Color(_paper, there))
	var face := Rect2(Vector2(ICON * -0.5, (CARD.y - ICON) * 0.5 - 0.5), Vector2(ICON, ICON))
	draw_rect(face.grow(0.5), Color(Palette.OUTLINE, there))
	if icon != null:
		draw_texture_rect(icon, face, false, Color(1.0, 1.0, 1.0, there))
	draw_rect(Rect2(Vector2(-1.5, -1.5), Vector2(3.0, 3.0)), Color(Palette.OUTLINE, there))
	draw_rect(Rect2(Vector2(-1.0, -1.0), Vector2(2.0, 2.0)), Color(_pin, there))
	draw_set_transform(Vector2.ZERO)
