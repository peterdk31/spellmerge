extends "res://gameplay/feel/trick_show.gd"
## The three hats in the Magician's show (docs/milestones/magician.md, "Three hats"; `HatsTrickBase`). A hat's
## place in a move is not eased but worked out from the move's clock (`hat_at`), as it is what the player
## follows: a hat going right passes in front, one going left behind. The clock never runs past the move the
## simulation has begun.

const RABBIT: Texture2D = preload("res://art/magician/rabbit@2x.png")

## How high a lifted hat floats, and how deep a hat swings in a move, a place it goes.
const LIFTED: float = 26.0
const SWING: float = 13.0
## When in HIDE the star is over its place and the hats come down, and how long a hat falls and is lifted.
const STAR_SECONDS: float = 0.9
const FALL_AT: float = 1.5
const FALL_SECONDS: float = 0.3
const LIFT_SECONDS: float = 0.45
## A hat's flight out of his own or back into it, and how long after the last the next one leaves.
const FLIGHT_SECONDS: float = 0.6
const FLIGHT_GAP: float = 0.35

var _hats: HatsTrickBase = null
## The hats his gloves push in the move drawn (by the place each began the round at), and that move.
var _held: Vector2i = Vector2i(0, 2)
var _held_move: int = -1
var _order: PackedInt32Array = PackedInt32Array([0, 1, 2])


func setup(rules: TrickBase, room: int, middle: Vector2) -> void:
	_hats = rules as HatsTrickBase
	super(rules, room, middle)


## The move being drawn, and its end in the phase's seconds.
func _move_now() -> int:
	return mini(floori(_time / _hats.move_seconds(_round)), _moves.size() - 1)


func _move_end() -> float:
	var each: float = _hats.move_seconds(_round)
	return minf((floorf(_before / each) + 1.0) * each - 0.0001, _moves.size() * each)


## Where the hat that began the round at `place` stands, z its height over the floor.
func hat_at(place: int) -> Vector3:
	var home: Vector2 = TrickLook.PLACES[place]
	match _phase:
		TrickLook.Phase.ROLL:
			var t: float = _flight(place)
			var from: Vector2 = _hat_mouth()
			var at: Vector2 = from.lerp(home, _smooth(t))
			return Vector3(at.x, at.y, lerpf(0.0, LIFTED, t) + sin(t * PI) * 34.0 + _bob(place) * t)
		TrickLook.Phase.HIDE:
			var fall: float = clampf((_time - FALL_AT) / FALL_SECONDS, 0.0, 1.0)
			return Vector3(home.x, home.y, (LIFTED + _bob(place) * (1.0 - fall)) * (1.0 - fall * fall))
		TrickLook.Phase.SHUFFLE:
			return _shuffled(place)
		TrickLook.Phase.PICK:
			var stands: Vector2 = TrickLook.PLACES[_place_now(place)]
			return Vector3(stands.x, stands.y, 0.0)
		TrickLook.Phase.REVEAL:
			var stands: Vector2 = TrickLook.PLACES[_place_now(place)]
			var up: float = _smooth(clampf((_time - 0.35 - 0.12 * _place_now(place)) / LIFT_SECONDS, 0.0, 1.0))
			return Vector3(stands.x, stands.y, up * (LIFTED + _bob(_place_now(place))))
		TrickLook.Phase.FINALE, TrickLook.Phase.OVER:
			var t: float = _smooth(_flight(place))
			var at: Vector2 = home.lerp(_hat_mouth(), t)
			return Vector3(at.x, at.y, lerpf(LIFTED + _bob(place), 0.0, t) + sin(t * PI) * 26.0)
	return Vector3(home.x, home.y, LIFTED)


func _shuffled(place: int) -> Vector3:
	if _moves.is_empty():
		return Vector3(TrickLook.PLACES[place].x, TrickLook.PLACES[place].y, 0.0)
	var move: int = _move_now()
	var from: int = TrickLook.place_after(place, _moves, move)
	var to: int = TrickLook.moved(from, _moves[move])
	var part: float = clampf((_time - move * _hats.move_seconds(_round)) / _hats.swap_seconds[_round], 0.0, 1.0)
	var turn: float = _smooth(part) * PI
	var a: Vector2 = TrickLook.PLACES[from]
	var b: Vector2 = TrickLook.PLACES[to]
	var deep: float = SWING * float(to - from)
	return Vector3(lerpf(a.x, b.x, (1.0 - cos(turn)) * 0.5), a.y + sin(turn) * deep, 0.0)


## Where that hat stands once the round's shuffle is over.
func _place_now(place: int) -> int:
	return TrickLook.place_after(place, _moves, _moves.size())


## The hat's flight out of his (ROLL) or back into it (OVER): 0 to 1.
func _flight(place: int) -> float:
	return clampf((_time - 0.35 - FLIGHT_GAP * place) / FLIGHT_SECONDS, 0.0, 1.0)


func _bob(place: int) -> float:
	return sin(_clock * 2.6 + place * 1.7) * 2.0


func _trick_star() -> Vector3:
	match _phase:
		TrickLook.Phase.HIDE:
			var t: float = _smooth(clampf((_time - 0.2) / STAR_SECONDS, 0.0, 1.0))
			var at: Vector2 = _star_from.lerp(TrickLook.PLACES[_star], t)
			return Vector3(at.x, at.y, STAR_UP + sin(t * PI) * 10.0)
		TrickLook.Phase.FINALE, TrickLook.Phase.OVER:
			var t: float = clampf((_time - 0.3) / 1.0, 0.0, 1.0)
			var top: Vector2 = _him + Vector2(0.0, -4.0)
			var at: Vector2 = _star_from.lerp(top, _smooth(t))
			return Vector3(at.x, at.y, lerpf(STAR_UP, 80.0, _smooth(t)))
	var under: Vector2 = TrickLook.PLACES[_place_now(_star)]
	return Vector3(under.x, under.y, STAR_UP)


func _trick_star_shown() -> float:
	match _phase:
		TrickLook.Phase.HIDE:
			return clampf(1.0 - (_time - FALL_AT) / FALL_SECONDS, 0.0, 1.0)
		TrickLook.Phase.REVEAL:
			return clampf((_time - 0.35) / STAR_FADE, 0.0, 1.0)
		TrickLook.Phase.FINALE, TrickLook.Phase.OVER:
			return clampf(1.0 - (_time - _rules.finale_seconds) / STAR_FADE, 0.0, 1.0)
	return 0.0


func _somebody_picked() -> bool:
	for place: int in _picks:
		if place != TrickLook.NONE:
			return true
	return false


func _nobody_right() -> bool:
	return not _picks.has(_place_now(_star))


## A lamp a round right. This round's is lit as its hat lifts, and one still to come is not, in a show that
## begins in the middle.
func _trick_lamps() -> int:
	return _hats.rounds()


func _trick_won(seat: int, _at_once: bool) -> int:
	var coming: bool = _phase == TrickLook.Phase.REVEAL and _time <= 0.5
	return _right[seat] - (1 if coming and _picks[seat] == _place_now(_star) else 0)


## The most rounds one player had right.
func _trick_success() -> int:
	var best: int = 0
	for count: int in _right:
		best = maxi(best, count)
	return best


func _trick_consoles(seat: int) -> bool:
	return _right[seat] == 0


func _trick_told(seconds: float) -> void:
	if _phase == TrickLook.Phase.SHUFFLE:
		_time = maxf(seconds, _time if _time < seconds + _hats.move_seconds(_round) else 0.0)


func _trick_phase_begun() -> void:
	_held_move = -1
	if _phase == TrickLook.Phase.REVEAL and _nobody_right() and _somebody_picked():
		_say(_rules.wrong, _round)


func _trick_until() -> float:
	return _move_end() if _phase == TrickLook.Phase.SHUFFLE else INF


func _trick_footlights() -> float:
	return FOOTLIGHTS * (1.0 - _time / _hats.pick_seconds) if _phase == TrickLook.Phase.PICK else float(FOOTLIGHTS)


func _trick_moments(near: bool) -> void:
	match _phase:
		TrickLook.Phase.HIDE:
			if _passes(FALL_AT + FALL_SECONDS):
				_sound(SOUND_TAP, TrickLook.PLACES[TrickLook.MIDDLE])
		TrickLook.Phase.REVEAL:
			if _passes(0.5):
				var right: bool = not _nobody_right()
				_sound(SOUND_WIN if right else SOUND_MISS, TrickLook.PLACES[_place_now(_star)])
				if right and near and confetti.is_valid():
					confetti.call(position + TrickLook.PLACES[_place_now(_star)], Vector2.UP, 24, 0.7)


func _trick_act(sway: float) -> void:
	match _phase:
		TrickLook.Phase.HIDE:
			var under: Vector2 = TrickLook.PLACES[_star] - _him
			_look = under.normalized()
			_to_lean += under.x * 0.0012
			if _time < FALL_AT - 0.15:
				_to_left = Vector2(-20.0, -40.0)
				_to_right = Vector2(20.0, -40.0)
				_to_shapes = Vector2i(Glove.SHOW, Glove.SHOW)
			else:
				# Both gloves come down on the hats and tap them.
				var tap: float = absf(sin(maxf(_time - FALL_AT - FALL_SECONDS, 0.0) * 9.0)) * 5.0
				_to_left = _crown(0) - _him - Vector2(0.0, tap)
				_to_right = _crown(2) - _him - Vector2(0.0, tap)
		TrickLook.Phase.SHUFFLE:
			_to_hold = true
			_take_hats()
			_to_left = _crown(_held.x) - _him
			_to_right = _crown(_held.y) - _him
			_look = Vector2.DOWN
			_to_lean += (_to_left.x + _to_right.x) * 0.0014
			_mood = Face.Mood.ANGRY if _round >= 2 else Face.Mood.NEUTRAL
		TrickLook.Phase.PICK:
			_to_left = Vector2(-22.0, -34.0 + sway * 2.0)
			_to_right = Vector2(22.0, -34.0 - sway * 2.0)
			_to_shapes = Vector2i(Glove.SHOW, Glove.SHOW)
			_mood = Face.Mood.RAISED
			_look = Vector2(signf(sin(_clock * 2.1)), 1.0)
		TrickLook.Phase.REVEAL:
			_look = (TrickLook.PLACES[_place_now(_star)] - _him).normalized()
			if _time < 0.8:
				_to_left = Vector2(-20.0, -48.0)
				_to_right = Vector2(20.0, -48.0)
				_to_shapes = Vector2i(Glove.WAVE, Glove.WAVE)
			elif _nobody_right():
				# Not that one: he shakes his head and points at the right one.
				_to_lean += sin(_time * 13.0) * 0.09
				_mood = Face.Mood.WORRIED
				var way: Vector2 = TrickLook.PLACES[_place_now(_star)] - (_him + HANDS)
				_to_right = Vector2(20.0, -24.0)
				_to_shapes.y = Glove.POINT
				_to_turns.y = clampf(way.angle(), -PI, PI)
			else:
				_mood = Face.Mood.RAISED
				_to_feet.y -= absf(sin(_time * 8.0)) * 4.0
				_clap(_time - 0.8)
				_to_left = _clap_left
				_to_right = _clap_right
				_to_shapes = Vector2i(Glove.SHOW, Glove.SHOW)


## The top of the hat that began the round at `place`: where a glove rests on it.
func _crown(place: int) -> Vector2:
	var at: Vector3 = hat_at(place)
	return Vector2(at.x, at.y - at.z - 23.0)


## His gloves take the hats of the move drawn as it begins: the two of a swap, or the outer two of a ring,
## each glove the one it is nearer to.
func _take_hats() -> void:
	if _moves.is_empty() or _held_move == _move_now():
		return
	_held_move = _move_now()
	_sound(SOUND_SLIDE, TrickLook.PLACES[TrickLook.MIDDLE], 0.0, 1.0 + 0.12 * _round)
	var pair: Vector2i = TrickLook.PAIRS[_moves[_held_move]] if _moves[_held_move] < TrickLook.PAIRS.size() else Vector2i(0, 2)
	for place in TrickLook.HATS:
		var stands: int = TrickLook.place_after(place, _moves, _held_move)
		if stands == pair.x:
			_held.x = place
		elif stands == pair.y:
			_held.y = place
	var a: Vector2 = _crown(_held.x)
	var b: Vector2 = _crown(_held.y)
	if _hands[0].distance_to(b) + _hands[1].distance_to(a) < _hands[0].distance_to(a) + _hands[1].distance_to(b):
		_held = Vector2i(_held.y, _held.x)


func _trick_lamp(lamp: int) -> Vector3:
	var at: Vector2 = TrickLook.PLACES[lamp]
	match _phase:
		TrickLook.Phase.SHUFFLE:
			var hat: Vector3 = hat_at(lamp)
			return Vector3(hat.x, hat.y, 0.8)
		TrickLook.Phase.PICK:
			# They show where to stand.
			at = TrickLook.pick_spot(lamp)
			return Vector3(at.x, at.y, 0.65)
		TrickLook.Phase.REVEAL:
			if _time > 0.45:
				at = TrickLook.PLACES[_place_now(_star)]
				return Vector3(at.x, at.y, 0.3)
	return Vector3(at.x, at.y, 0.7)


func _trick_draw_over(on: Node2D) -> void:
	if _hats_seen():
		_draw_rabbit(on)
		# The ones behind first.
		_sort_hats()
		for place: int in _order:
			_draw_hat(on, place)


## The hats in the order they are drawn, the one farthest up the picture first (kept: none is made a frame).
func _sort_hats() -> void:
	for at in range(1, _order.size()):
		var place: int = _order[at]
		var before: int = at - 1
		while before >= 0 and hat_at(_order[before]).y > hat_at(place).y:
			_order[before + 1] = _order[before]
			before -= 1
		_order[before + 1] = place


func _hats_seen() -> bool:
	return _phase != TrickLook.Phase.WAITING and not (_is_ending() and _flight(TrickLook.HATS - 1) >= 1.0)


func _draw_hat(on: Node2D, place: int) -> void:
	var at: Vector3 = hat_at(place)
	var size: float = 1.0
	var squash: float = 0.0
	match _phase:
		TrickLook.Phase.ROLL:
			size = clampf(_flight(place) * 2.5, 0.0, 1.0)
		TrickLook.Phase.FINALE, TrickLook.Phase.OVER:
			size = clampf((1.0 - _flight(place)) * 2.5, 0.0, 1.0)
		TrickLook.Phase.HIDE:
			var landed: float = _time - FALL_AT - FALL_SECONDS
			if landed > 0.0:
				squash = exp(-landed * 11.0) * cos(landed * 24.0) * 0.22
	if size <= 0.0:
		return
	var feet := Vector2(at.x, at.y)
	_shadow(on, feet, Vector2(12.0, 3.5) * size * lerpf(1.0, 0.7, clampf(at.z / 40.0, 0.0, 1.0)), 0.45)
	on.draw_set_transform(feet - Vector2(0.0, at.z), 0.0, Vector2(1.0 + squash, 1.0 - squash) * size)
	on.draw_texture_rect(HAT, Rect2(Vector2(-13.0, -20.0), HAT.get_size() * 0.5), false)
	on.draw_set_transform(Vector2.ZERO)


## Under the first wrong hat somebody stood at: the rabbit, up and away again.
func _draw_rabbit(on: Node2D) -> void:
	if _phase != TrickLook.Phase.REVEAL:
		return
	var star: int = _place_now(_star)
	var under: int = TrickLook.NONE
	for place: int in _picks:
		if place != TrickLook.NONE and place != star:
			under = place
			break
	if under == TrickLook.NONE:
		return
	var up: float = _smooth(clampf((_time - 0.45) / 0.25, 0.0, 1.0)) * _smooth(clampf((_hats.reveal_seconds - 0.15 - _time) / 0.25, 0.0, 1.0))
	if up <= 0.0:
		return
	var hop: float = absf(sin(_time * 7.0)) * 3.0
	var size: Vector2 = RABBIT.get_size() * 0.5
	on.draw_set_transform(TrickLook.PLACES[under] - Vector2(0.0, hop), 0.0, Vector2(1.0, up))
	on.draw_texture_rect(RABBIT, Rect2(Vector2(-size.x * 0.5, -size.y), size), false)
	on.draw_set_transform(Vector2.ZERO)
