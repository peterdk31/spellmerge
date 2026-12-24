extends "res://gameplay/feel/trick_show.gd"
## The Magician's card trick as the view draws it (docs/milestones/magician.md, "A card in the hat"): the board
## of six pictures on its easel at one side of the stage, his hat on its small table at the other, and
## each card given (`tell_card`): it flies from its player into the hat, a light runs over the six pictures and
## stops at the one rolled, and that comes out: the rabbit, licking its lips, or a card or two that fly to the
## player with a little confetti. One after the other, each in the trick's `show_seconds`, however
## many give at once; a player's lamp lights when theirs has been seen, not before.
##
## The board and the table grow out of the boards as the drum roll ends and go as the end begins. The
## footlights go out one by one as the time for the next card runs out, the last as he takes no more.

const BOARD: Texture2D = preload("res://art/magician/board@2x.png")
const TABLE: Texture2D = preload("res://art/magician/table@2x.png")
const RABBIT: Texture2D = preload("res://art/magician/rabbit@2x.png")

## The foot of the board's easel; its pictures (the first one's middle from the board's corner, and the step to
## the next).
const BOARD_AT: Vector2 = Vector2(-56.0, -5.0)
const PICTURE: Vector2 = Vector2(8.5, 9.5)
const PICTURE_STEP: Vector2 = Vector2(12.5, 14.5)
const PICTURE_SIZE: Vector2 = Vector2(12.0, 14.0)
## The hat's middle over its table's foot, and its mouth over that.
const HAT_OVER: Vector2 = Vector2(0.0, -28.0)
const MOUTH: Vector2 = Vector2(0.0, -8.0)
const PROPS_SECONDS: float = 0.4
const PROPS_BEFORE: float = 0.8
const STAR_FLIES: float = 0.7
## One card's moments, as shares of `show_seconds`: in the hat, the light at its picture, out of the hat (up, held
## to be seen), and at its player. And how many pictures the light runs over, at least.
const IN_AT: float = 0.2
const LANDS_AT: float = 0.55
const OUT_AT: float = 0.62
const HELD_UNTIL: float = 0.82
const RUNS: int = 12
const CARD_SIZE: Vector2 = Vector2(13.0, 16.0)
const ICON_SIZE: float = 10.0
## How far over the hat's mouth what came out is held, and how far two cards are apart.
const HELD: float = 20.0
const APART: float = 8.0


class Reveal:
	extends RefCounted
	var seat: int = 0
	var card: Texture2D = null
	var level: int = 1
	var way: int = 0
	var got: Texture2D = null
	var got_level: int = 0
	var count: int = 0
	## Where its player stood (from the zone's middle), the show's clock it begins at, and how far it is (0 to 1).
	var from: Vector2 = Vector2.ZERO
	var begins: float = 0.0
	var along: float = 0.0


var _card: CardTrickBase = null
## The cards given and not yet done showing, in the order they are shown.
var _reveals: Array[Reveal] = []
var _props: float = 0.0
## By picture: how lit it is.
var _lit: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
## The phase's second from which the time for the next card runs.
var _since: float = 0.0
var _paper: PackedColorArray = Palette.shades_of(&"bone")


func setup(rules: TrickBase, room: int, middle: Vector2) -> void:
	_card = rules as CardTrickBase
	super(rules, room, middle)
	_hat_rest = TrickLook.HAT + HAT_OVER


func tell(phase: int, seconds: float, round_number: int, star: int, moves: PackedByteArray, picks: PackedInt32Array, right: PackedByteArray, played: PackedByteArray) -> void:
	var fresh: bool = not _told
	super(phase, seconds, round_number, star, moves, picks, right, played)
	if fresh and _phase == TrickLook.Phase.CARD:
		_since = _time if _round > 0 else 0.0
		_props = 1.0
		_hat_free = 1.0
		_hat_shown = 1.0


## Seat `seat` gave a card (its `icon` and `level`) from `at` (world pixels), and `way` came of it: `count` of
## the card `got` at `got_level`.
func tell_card(seat: int, icon: Texture2D, level: int, way: int, got: Texture2D, got_level: int, count: int, at: Vector2) -> void:
	_still = false
	var one := Reveal.new()
	one.seat = seat
	one.card = icon
	one.level = level
	one.way = way
	one.got = got
	one.got_level = got_level
	one.count = count
	one.from = at - position
	one.begins = maxf(_clock, _reveals[-1].begins + _card.show_seconds if not _reveals.is_empty() else 0.0)
	_reveals.append(one)


## The card being shown (null: none), and how far it is (tests).
func showing() -> Reveal:
	return _reveals[0] if not _reveals.is_empty() and _reveals[0].begins <= _clock else null


## How lit picture `way` of the board is (tests).
func picture_lit(way: int) -> float:
	return _lit[way]


# --- What the show gives --------------------------------------------------------------------------


## One lamp a player: lit once what came out for them, and was not the rabbit, has been seen.
func _trick_won(seat: int, _at_once: bool) -> int:
	return 1 if _right[seat] > 0 and not _is_waited_for(seat) else 0


func _is_waited_for(seat: int) -> bool:
	for one in _reveals:
		if one.seat == seat:
			return true
	return false


func _trick_success() -> int:
	var turns: int = _took_part.count(1)
	var good: int = _right.count(1)
	if good == 0:
		return 0
	return 3 if good == turns else 2


func _trick_phase_begun() -> void:
	if _phase == TrickLook.Phase.CARD:
		_since = _time


func _trick_footlights() -> float:
	if _phase != TrickLook.Phase.CARD or not _reveals.is_empty():
		return FOOTLIGHTS
	# The last one stays lit while he still takes a card: who stands at the hat has a little longer.
	return maxf(FOOTLIGHTS * (1.0 - (_time - _since) / _card.wait_seconds), 1.0)


## One limelight on the floor before the hat, where one stands to give a card; one on the board, one on him.
func _trick_lamp(lamp: int) -> Vector3:
	match lamp:
		0:
			return Vector3(BOARD_AT.x, BOARD_AT.y, 0.35)
		1:
			return Vector3(FRONT.x, FRONT.y, 0.3)
	var before: Vector2 = TrickLook.HAT_AREA.get_center()
	return Vector3(before.x, before.y, 0.7)


## The star goes into the hat.
func _trick_star() -> Vector3:
	var t: float = _smooth(clampf(_time / STAR_FLIES, 0.0, 1.0)) if _phase == TrickLook.Phase.CARD else 1.0
	var at: Vector2 = _star_from.lerp(_hat_rest + MOUTH, t)
	return Vector3(at.x, at.y, STAR_UP * (1.0 - t) + sin(t * PI) * 24.0)


func _trick_star_shown() -> float:
	return clampf((STAR_FLIES - _time) / STAR_FADE, 0.0, 1.0) if _phase == TrickLook.Phase.CARD else 0.0


## The card being shown a step on, and what sounds and is thrown as it comes to its moments; done, it gives way to
## the next. In every phase, so the last is not cut as the end begins.
func _step_reveal() -> void:
	var one: Reveal = showing()
	if one == null:
		return
	var was: float = one.along
	one.along = (_clock - one.begins) / _card.show_seconds
	if was < IN_AT and one.along >= IN_AT:
		_sound(SOUND_TAP, _hat_rest, 0.0, 0.8)
	if one.along >= IN_AT and was < LANDS_AT and _run_at(was) != _run_at(one.along):
		_sound(SOUND_TAP, BOARD_AT, -8.0, 1.4 + 0.05 * (_run_at(one.along) % 3))
	if was < OUT_AT and one.along >= OUT_AT:
		_comes_out(one)
	if one.along >= 1.0:
		_reveals.remove_at(0)


func _comes_out(one: Reveal) -> void:
	if one.way == TrickLook.Way.RABBIT:
		_say(_rules.wrong, 0)
		_sound(SOUND_MISS, _hat_rest)
		return
	_sound(SOUND_WIN, _hat_rest, -4.0)
	if _open > 0.0 and confetti.is_valid():
		confetti.call(position + TrickLook.HAT, Vector2.DOWN, 24, 0.5)


## How many pictures the light has run past, `along` a card's show: fewer and fewer a second.
func _run_at(along: float) -> int:
	var t: float = clampf((along - IN_AT) / (LANDS_AT - IN_AT), 0.0, 1.0)
	return floori((1.0 - (1.0 - t) * (1.0 - t)) * RUNS)


## The picture the light is at `along` the show of `one` (-1: none): it ends at the one that came.
func picture_at(one: Reveal, along: float) -> int:
	if along < IN_AT:
		return -1
	return posmod(one.way - RUNS + _run_at(along), TrickLook.WAYS)


## His gloves offer the hat and the board; as a card goes in he taps the hat, and he looks where it happens.
func _trick_act(sway: float) -> void:
	_to_hat = true
	_to_left = Vector2(-24.0, -30.0 + sway * 1.5)
	_to_right = Vector2(24.0, -30.0 - sway * 1.5)
	_to_shapes = Vector2i(Glove.SHOW, Glove.SHOW)
	_look = Vector2(1.0, 1.0) if fmod(_clock, 5.0) < 2.5 else Vector2.ZERO
	var one: Reveal = showing()
	if one == null:
		return
	if one.along < IN_AT:
		_look = Vector2(1.0, 1.0)
		_mood = Face.Mood.RAISED
	elif one.along < LANDS_AT:
		_to_left = Vector2(-27.0, -36.0)
		_to_shapes.x = Glove.POINT
		_to_turns.x = PI
		_look = Vector2(-1.0, 0.0)
	elif one.way == TrickLook.Way.RABBIT:
		_to_left = Vector2(-20.0, -44.0)
		_to_shapes = Vector2i(Glove.WAVE, Glove.WAVE)
		_look = Vector2(1.0, 0.0)
		_mood = Face.Mood.WORRIED
	else:
		_to_left = Vector2(-19.0, -54.0)
		_to_shapes.x = Glove.WAVE
		_look = Vector2(1.0, -1.0) if one.along < HELD_UNTIL else Vector2(1.0, 1.0)
		_mood = Face.Mood.RAISED


func _trick_follow(delta: float, _follow: float) -> void:
	_step_reveal()
	var stands: bool = _phase == TrickLook.Phase.CARD or (_phase == TrickLook.Phase.ROLL and _time > _card.roll_seconds - PROPS_BEFORE)
	_props = move_toward(_props, 1.0 if stands else 0.0, delta / PROPS_SECONDS)
	_hat_free = move_toward(_hat_free, 1.0 if stands else 0.0, delta / PROPS_SECONDS)
	var one: Reveal = showing()
	var at: int = picture_at(one, one.along) if one != null else -1
	for way in _lit.size():
		_lit[way] = move_toward(_lit[way], 1.0 if way == at else 0.0, delta / (0.06 if way == at else 0.22))
	for seat in SEATS:
		if _took_part[seat] != 0:
			# The rabbit's too: a lamp of theirs that stays dark.
			_playing[seat] = move_toward(_playing[seat], 1.0, delta / LIGHT_SECONDS)


# --- Drawing --------------------------------------------------------------------------------------


func _trick_draw_floor(on: Node2D) -> void:
	if _props <= 0.0:
		return
	var grown: float = _smooth(_props) + sin(_props * PI) * 0.12
	_draw_prop(on, BOARD, BOARD_AT, grown)
	_draw_prop(on, TABLE, TrickLook.HAT, grown)


func _draw_prop(on: Node2D, picture: Texture2D, foot: Vector2, grown: float) -> void:
	var size: Vector2 = picture.get_size() * 0.5
	_shadow(on, foot, Vector2(size.x * 0.45, 2.5) * _props, 0.35)
	on.draw_set_transform(foot, 0.0, Vector2(_props, grown))
	on.draw_texture_rect(picture, Rect2(-size.x * 0.5, -size.y, size.x, size.y), false)
	on.draw_set_transform(Vector2.ZERO)


## What goes into the hat and comes out of it, behind his gloves.
func _trick_draw_over(on: Node2D) -> void:
	var one: Reveal = showing()
	if one == null:
		return
	var mouth: Vector2 = _hat_rest + MOUTH
	if one.along < IN_AT:
		var t: float = _smooth(one.along / IN_AT)
		var at: Vector2 = (one.from + Vector2(0.0, -10.0)).lerp(mouth, t) - Vector2(0.0, sin(t * PI) * 34.0)
		_draw_card(on, one.card, one.level, at, t * TAU, minf(one.along * 20.0, 1.0) * (1.0 - t * t * t))
	elif one.along >= OUT_AT:
		_draw_out(on, one, mouth)


func _draw_out(on: Node2D, one: Reveal, mouth: Vector2) -> void:
	var up: float = _smooth(clampf((one.along - OUT_AT) / 0.08, 0.0, 1.0))
	if one.way == TrickLook.Way.RABBIT:
		# Up out of the hat, chewing, and down again.
		up *= 1.0 - _smooth(clampf((one.along - 0.9) / 0.1, 0.0, 1.0))
		var size: Vector2 = RABBIT.get_size() * 0.5
		var chew: float = 1.0 + sin(_clock * 22.0) * 0.05
		on.draw_set_transform(mouth + Vector2(0.0, 1.0), 0.0, Vector2(1.0 / chew, up * chew))
		on.draw_texture_rect(RABBIT, Rect2(Vector2(-size.x * 0.5, -size.y), size), false)
		on.draw_set_transform(Vector2.ZERO)
		return
	var home: float = _smooth(clampf((one.along - HELD_UNTIL) / (1.0 - HELD_UNTIL), 0.0, 1.0))
	for copy in one.count:
		var beside: float = (copy - (one.count - 1) * 0.5) * APART * 2.0
		var held: Vector2 = mouth + Vector2(beside * up, -HELD * up + sin(_clock * 4.0 + copy) * 1.0)
		var at: Vector2 = held.lerp(one.from + Vector2(beside * 0.3, -10.0), home) - Vector2(0.0, sin(home * PI) * 16.0)
		_draw_card(on, one.got, one.got_level, at, 0.0, up * (1.0 - clampf((home - 0.8) / 0.2, 0.0, 1.0)))


func _draw_card(on: Node2D, icon: Texture2D, level: int, at: Vector2, turn: float, size: float) -> void:
	if size <= 0.0:
		return
	on.draw_set_transform(at, turn, Vector2.ONE * size)
	var paper := Rect2(CARD_SIZE * -0.5, CARD_SIZE)
	on.draw_rect(paper.grow(0.5), Palette.OUTLINE)
	on.draw_rect(paper, _paper[1])
	on.draw_rect(Rect2(paper.position, Vector2(CARD_SIZE.x, 0.5)), _paper[2])
	on.draw_rect(Rect2(paper.position, Vector2(0.5, CARD_SIZE.y)), _paper[2])
	# A dark face, as an icon's tile has, so every icon reads.
	on.draw_rect(Rect2(Vector2(-ICON_SIZE, -ICON_SIZE) * 0.5 - Vector2(0.5, 0.5), Vector2(ICON_SIZE + 1.0, ICON_SIZE + 1.0)), Palette.OUTLINE)
	if icon != null:
		on.draw_texture_rect(icon, Rect2(Vector2(-ICON_SIZE, -ICON_SIZE) * 0.5, Vector2(ICON_SIZE, ICON_SIZE)), false)
	if level > CardLevels.FIRST:
		# Its level: a gold pip each, along the bottom.
		for pip in level:
			var spot := Rect2(Vector2((pip - level * 0.5) * 3.0 + 0.5, CARD_SIZE.y * 0.5 - 2.5), Vector2(2.0, 2.0))
			on.draw_rect(spot.grow(0.5), Palette.OUTLINE)
			on.draw_rect(spot, _warm)
	on.draw_set_transform(Vector2.ZERO)


## The board's picture the light is at, and the hat as something comes out of it.
func _trick_draw_light(on: Node2D) -> void:
	var corner: Vector2 = BOARD_AT - Vector2(BOARD.get_size().x * 0.25, BOARD.get_size().y * 0.5)
	for way in _lit.size():
		if _lit[way] > 0.0:
			@warning_ignore("integer_division")
			var at: Vector2 = corner + PICTURE + PICTURE_STEP * Vector2(way % 3, way / 3)
			on.draw_rect(Rect2(at - PICTURE_SIZE * 0.5, PICTURE_SIZE), Color(_warm, _lit[way] * 0.3 * _props))
			_glow(on, at, 26.0, _warm, _lit[way] * 0.55 * _props)
	var one: Reveal = showing()
	if one != null and one.way != TrickLook.Way.RABBIT and one.along >= OUT_AT:
		var since: float = (one.along - OUT_AT) / (1.0 - OUT_AT)
		_glow(on, _hat_rest + MOUTH + Vector2(0.0, -HELD * 0.5), 40.0 + 30.0 * since, _seat_shades(one.seat)[2], sin(clampf(since * 2.0, 0.0, 1.0) * PI) * 0.8)
