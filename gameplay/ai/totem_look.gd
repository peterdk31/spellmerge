class_name TotemLook
extends CopyLook
## A totem's look (`Entities`, `Totem`; the owner, 2026-12-17: "A carved post with your staff"): a
## short post of carved wood, lit from the top-left in the palette's three Wood shades with an
## outline (docs/STYLE.md), its carved rune grooves glowing in its caster's colour, and on top of it a
## copy of its caster's staff in its own art (the totem's copy, `CopyLook`, whole, with no hat),
## turning to the way the totem aims. Drawn at 2x detail: an art pixel is half a world unit (docs/STYLE.md, "The picture and
## the art's detail").
##
## It never changes in one jump (docs/STYLE.md, "Smooth"): it rises out of its pieces over
## RISE_SECONDS as it is planted, and over its last CRUMBLE_SECONDS it crumbles back into them, pixel
## by pixel (`dissolve`), the post fading with it; broken early, its end cue covers it (`Totem.END_CUE`).
## A stand-in playing a swing or a slam the totem casts stands in for its staff copy (Feel's
## `stand_ins.gd`: `CopyLook.of` finds this look, and its copy gives way while the stand-in plays).
##
## Only drawing: Entities tells it how long its totem stands (`stand`); it counts down in its own
## step, as the looks are stepped.

const WOOD_DARK: Color = Color("#3d2a2e")
const WOOD_MID: Color = Color("#7a4a35")
const WOOD_LIGHT: Color = Color("#b27a4a")
const OUTLINE: Color = Color("#14121f")
## One art pixel at 2x detail, in world units.
const PX: float = 0.5
## The post's half width and height in art pixels, its feet at the look's origin.
const HALF_W: int = 7
const HEIGHT: int = 26
## Seconds it takes to rise as it is planted, and to crumble as its time runs out.
const RISE_SECONDS: float = 0.18
const CRUMBLE_SECONDS: float = 0.45

## The seconds its totem stands for (INF: until it is ended), and the seconds it has stood.
var _stands: float = INF
var _stood: float = 0.0
## How far it has fallen apart (0 whole, 1 gone), as last drawn.
var _apart: float = NAN
var _rune: Color = Color.WHITE
## The frames its copy goes on a hit it took and the seconds each stands (its caster's `CopyArt`; 0: its copy shows
## none), and how long the one on show has stood.
var _steps_a_hit: int = 0
var _step_seconds: float = 0.0
var _frame_for: float = 0.0


func _init() -> void:
	super()
	as_echo(true)


## Its totem stands `seconds` from now (Entities, as it places it): it rises now and crumbles at the end.
## `risen` (a totem standing again after a snapshot): it is whole at once, as it was.
func stand(seconds: float, risen: bool = false) -> void:
	_stands = seconds if seconds > 0.0 else INF
	_stood = RISE_SECONDS if risen else 0.0
	if is_finite(_stands):
		_stands += _stood
	_show(0.0 if risen else 1.0)


func tint(colour: Color) -> void:
	super(colour)
	_rune = colour
	queue_redraw()


func step(delta: float) -> void:
	super(delta)
	_stood += delta
	var rise: float = clampf(_stood / RISE_SECONDS, 0.0, 1.0)
	var crumble: float = clampf((_stands - _stood) / CRUMBLE_SECONDS, 0.0, 1.0) if is_finite(_stands) else 1.0
	_show(1.0 - minf(rise, crumble))
	_show_hits(delta)


## Its copy goes on, a frame at a time, to the one that shows the hits it took (each takes 1 of its health,
## `Health.per_hit`).
func _show_hits(delta: float) -> void:
	if _steps_a_hit <= 0:
		return
	_frame_for = minf(_frame_for + delta, _step_seconds)
	if sprite.frame < _frame_hit() and _frame_for >= _step_seconds:
		_frame_for = 0.0
		sprite.frame += 1


## The frame its copy rests at, by the hits it took.
func _frame_hit() -> int:
	return clampi(roundi(seen.max_health - seen.health) * _steps_a_hit, 0, sprite.hframes * sprite.vframes - 1)


## Fallen apart by `apart` (0 whole, 1 gone): the staff copy by its shader, the post by its fade.
func _show(apart: float) -> void:
	if apart == _apart:
		return
	_apart = apart
	dissolve(lerpf(CopyLook.DISSOLVE, 1.0, apart))
	modulate.a = 1.0 - apart * apart


## Its staff copy is the staff's own art, whole (an echo's, `CopyLook.as_echo`), held at the post's
## top (its body's hand, `Actor.hand_offset`, as the wizard's own staff is held), with no hat.
func _copy_look(body: Node2D) -> void:
	super(body)
	as_echo(true)
	var own: CopyArt = CopyArt.of(body.get_node_or_null(^"Sprite") as Sprite2D) if body != null and is_instance_valid(body) else null
	_steps_a_hit = own.steps_a_hit if own != null else 0
	_step_seconds = own.step_seconds if own != null else 0.0
	if own != null:
		# A body that says itself what its totem looks like: where it says, however the body leans as it casts.
		_copy(sprite, own)
	if _steps_a_hit > 0 and seen != null:
		# Standing again after a snapshot: as it was.
		sprite.frame = _frame_hit()
	queue_redraw()


## How far its staff copy has fallen apart, as a totem's look counts it (CopyLook.DISSOLVE as it
## stands, 1 gone: a stand-in's `_give_way`, its own rise and crumble): whole as it stands.
func dissolve(amount: float) -> void:
	super(clampf((amount - CopyLook.DISSOLVE) / (1.0 - CopyLook.DISSOLVE), 0.0, 1.0))


func _draw() -> void:
	var w: int = HALF_W * 2
	for y in HEIGHT:
		# Carved in tiers: a cap, two bands, notches between.
		var inset: int = 1 if y < 3 or (y > 11 and y < 14) else 0
		for x in w:
			if x < inset or x >= w - inset:
				continue
			var edge: bool = x == inset or x == w - inset - 1 or y == 0 or y == HEIGHT - 1
			var colour: Color = OUTLINE
			if not edge:
				var lit: float = float(x) / float(w)
				colour = WOOD_LIGHT if lit < 0.3 else (WOOD_MID if lit < 0.72 else WOOD_DARK)
				if y == 3 or y == 11 or y == 14:
					colour = WOOD_DARK
				# The carved grooves: two runes down its face, glowing in its caster's colour.
				if (x == 5 or x == 6) and (y >= 6 and y <= 9 and y != 8):
					colour = _rune
				if (x == 7 or x == 8) and (y >= 17 and y <= 21 and y % 2 == 1):
					colour = _rune
			draw_rect(Rect2(Vector2(float(x - HALF_W), float(y - HEIGHT)) * PX, Vector2(PX, PX)), colour)
