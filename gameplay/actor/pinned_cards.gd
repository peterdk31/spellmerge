class_name PinnedCards
extends BodyPart
## The cards of the spell this body copied last (`Caster.shown_copy`, a staff with Copycat), pinned to it as small
## cards: what it is about to do with somebody's own spell can be read off it. New ones are pinned on one by one;
## the old ones let go and drop. Drawn only, as every part; its own art is none.

const RegistryScript := preload("res://core/registry/registry.gd")
## At most this many are shown, the last of the spell (its carrier is always one).
const MOST: int = 5
## A card and its icon (px of the game), how far two stand apart, and how the row sags at its middle.
const CARD := Vector2(13.0, 16.0)
const ICON: float = 11.0
const APART: float = 14.0
const SAGS: float = 5.0
## Seconds one is pinned on, how long after the one before, and how long an old one falls.
const PINS_FOR: float = 0.24
const PINS_AFTER: float = 0.09
const DROPS_FOR: float = 0.5
const DROPS: float = 46.0

static var _paper: Color = Palette.shades_of(&"bone")[2]
static var _pin: Color = Palette.shades_of(&"spark")[1]

var _held: Array[StringName] = []
var _icons: Array[Texture2D] = []
var _old: Array[Texture2D] = []
var _since: float = 0.0
var _clock: float = 0.0


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	if body.copied != _held:
		_take(body.copied, body.time)
	if _icons.is_empty() and _old.is_empty():
		return
	_clock = body.time
	if not _old.is_empty() and _clock - _since > DROPS_FOR:
		_old = []
	queue_redraw()


## How many cards it shows.
func shown() -> int:
	return _icons.size()


func _take(cards: Array[StringName], now: float) -> void:
	_held = cards
	_old = _icons
	_icons = []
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
		var on: float = clampf((into - DROPS_FOR * 0.4 - k * PINS_AFTER) / PINS_FOR, 0.0, 1.0)
		if on > 0.0:
			_card(_icons[k], _place(k, _icons.size()), 0.09 * sin(_clock * 2.6 + k * 1.7), lerpf(1.9, 1.0, on * (2.0 - on)), on)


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
