extends Node2D
## One of the Magician's rooms, drawn: his stage with its curtain and lights, him, his gloves, the
## three hats and the star (docs/milestones/magician.md, "How he plays to the room"). `TrickLooks` hands
## it what the bus tells (`tell`) and its clock (`advance`); its middle is the zone's middle, and every place
## here is from there.
##
## **He acts by his gloves.** Each frame says where he, his face and each glove should be (`_act`), and
## they ease there, so whatever is told he never jumps; a glove changes its shape by fading into the next.
## The hats' places in a move are not eased but worked out from the move's clock (`hat_at`), as they
## are what the player follows: a hat going right passes in front, one going left behind. The clock
## never runs past the move the simulation has begun.
##
## **Layers:** the stage and him under the bodies (STAGE_Z), the hats and his gloves over them (HATS_Z), so no
## body hides the shuffle, the light over all of it, added (LIGHT_Z), and his words over the room's light
## (WORDS_Z).
##
## **At rest it costs nothing:** with the curtain closed and still, or far from every view, nothing is
## drawn again. View only, on real time.

const SpectacleScript := preload("res://gameplay/feel/spectacle.gd")

const STAGE_Z: int = -1
const HATS_Z: int = 1
const LIGHT_Z: int = 2
## Over the room's light, so his words are read whatever it is.
const WORDS_Z: int = SpectacleScript.MOTE_Z + 1

const WAND: Texture2D = preload("res://art/magician/wand@2x.png")
const GLOVES: Texture2D = preload("res://art/magician/gloves@2x.png")
const HAT: Texture2D = preload("res://art/magician/hat@2x.png")
const HAT_UP: Texture2D = preload("res://art/magician/hat_up@2x.png")
const RABBIT: Texture2D = preload("res://art/magician/rabbit@2x.png")
const STAR: Texture2D = preload("res://art/magician/star@2x.png")
const STAGE: Texture2D = preload("res://art/magician/stage@2x.png")
const SWAGS: Texture2D = preload("res://art/magician/swags@2x.png")
const CURTAIN: Texture2D = preload("res://art/magician/curtain@2x.png")
const GLOW: GradientTexture2D = preload("res://gameplay/feel/wind_glow.tres")

const CONFETTI_COLOURS: Array[StringName] = [&"spark", &"bone", &"void", &"ice", &"fire"]

## The gloves' strip (tools/magician_art.py, `GLOVES`): each shape, our left one and then our right.
enum Glove { REST, WAVE, GRIP, SHOW, POINT }
const GLOVE_SIZE: Vector2 = Vector2(18.0, 18.0)
## The curtain's strip: its frames, one half's size and where the left one hangs in the stage's picture.
const CURTAIN_FRAMES: int = 12
const CURTAIN_SIZE: Vector2 = Vector2(94.0, 63.0)
const CURTAIN_AT: Vector2 = Vector2(10.0, 13.0)

const SOUND_CURTAIN: StringName = &"trick_curtain"
const SOUND_ROLL: StringName = &"trick_roll"
const SOUND_TAP: StringName = &"trick_tap"
const SOUND_SLIDE: StringName = &"trick_slide"
const SOUND_WIN: StringName = &"trick_win"
const SOUND_MISS: StringName = &"trick_miss"
const SOUND_CANNON: StringName = &"trick_cannon"
const SOUND_CLAP: StringName = &"trick_clap"
## Every one of them (the sound room's list).
const SOUNDS: Array[StringName] = [SOUND_CURTAIN, SOUND_ROLL, SOUND_TAP, SOUND_SLIDE, SOUND_WIN, SOUND_MISS, SOUND_CANNON, SOUND_CLAP]

## The seconds the curtain takes, and the drum roll's sound lasts before it is played again.
const CURTAIN_SECONDS: float = 1.1
const ROLL_REPEATS: float = 2.35
## Where he stands: behind the curtain, and at the boards' front.
const BEHIND: Vector2 = Vector2(0.0, -34.0)
const FRONT: Vector2 = Vector2(0.0, -8.0)
## Above this he is behind the curtain's line.
const CURTAIN_LINE: float = -30.0
## His middle and his face over his feet, and the gloves' easy place beside him.
const BODY: Vector2 = Vector2(0.0, -34.0)
const EYES: Vector2 = Vector2(0.0, -10.0)
const HANDS: Vector2 = Vector2(15.0, -26.0)
## How high a lifted hat floats and the star over its place; how deep a hat swings in a move, a place it goes.
const LIFTED: float = 26.0
const STAR_UP: float = 7.0
const STAR_WAITING: float = 1.25
## How long the star takes to be gone at the end, and its glow to come.
const STAR_FADE: float = 0.25
const SWING: float = 13.0
## When in HIDE the star is over its place and the hats come down, and how long a hat falls and is lifted.
const STAR_SECONDS: float = 0.9
const FALL_AT: float = 1.5
const FALL_SECONDS: float = 0.3
const LIFT_SECONDS: float = 0.45
## A hat's flight out of his own or back into it, and how long after the last the next one leaves.
const FLIGHT_SECONDS: float = 0.6
const FLIGHT_GAP: float = 0.35
const BOW_AT: float = 4.2
const BACK_AT: float = 5.6
const CLOSE_AT: float = 6.3
const OVER_AT: float = CLOSE_AT + CURTAIN_SECONDS + 0.2
## Each cannon's pieces a second and seconds, by how many rounds the best player had right.
const CANNON_SECONDS: PackedFloat32Array = [0.12, 0.25, 0.4, 0.67]
const CANNON_RATE: float = 360.0
## The seconds from one clap of his gloves to the next.
const CLAP_SECONDS: float = 0.36
## What the camera holds while he plays (from the zone's middle): the stage, room over it for the HUD, and the hats;
## and how far outside the zone one still watches.
const SCENE: Rect2 = Rect2(-110.0, -140.0, 220.0, 282.0)
const WATCH_REACH: float = 90.0
## The room's own light on the stage: three soft lights over the boards, each this far and strong.
const STAGE_LIGHTS: Array[Vector2] = [Vector2(-72.0, -14.0), Vector2(0.0, -10.0), Vector2(72.0, -14.0)]
const STAGE_LIGHT_TINT: Color = Color(1.0, 0.86, 0.55)
const STAGE_LIGHT_REACH: float = 130.0
const STAGE_LIGHT_STRENGTH: float = 1.0
## Where the stage's sounds come from.
const STAGE_MIDDLE: Vector2 = Vector2(0.0, -50.0)
## The stage's front corners, where the cannons stand.
const CANNON: Vector2 = Vector2(98.0, 8.0)
## His words: over his stage, their size, how long they stay and fade.
const WORDS_AT: Vector2 = Vector2(0.0, -114.0)
const FONT_SIZE: int = 8
const WORDS_SECONDS: float = 4.0
const WORDS_FADE: float = 0.25
## How fast he, his face and a glove ease to their places (a second), and a glove on a moving hat.
const EASE: float = 9.0
const EASE_HOLD: float = 55.0
const SHAPE_SECONDS: float = 0.1
## The limelights: where they hang, how wide their pool is on the floor, and how fast they follow.
const LAMPS: Array[Vector2] = [Vector2(-90.0, -100.0), Vector2(0.0, -104.0), Vector2(90.0, -100.0)]
const POOL: Vector2 = Vector2(46.0, 26.0)
const LAMP_EASE: float = 10.0
## The footlights along the boards' front (their middles), and a seat's lamps under them, one a round.
const FOOTLIGHTS: int = 8
const FOOTLIGHT_FIRST: Vector2 = Vector2(-84.0, -1.0)
const FOOTLIGHT_GAP: float = 24.0
const SCORE_AT: Vector2 = Vector2(-72.0, 7.5)
const SCORE_GAP: float = 48.0
const SCORE_PITCH: float = 12.0
const SCORE_SIZE: float = 5.0
## How high a lamp of the score jumps as it is won, how much bigger it is then, and for how long.
const JUMP: float = 16.0
const JUMP_SIZE: float = 0.7
const JUMP_SECONDS: float = 0.6
## The coin from behind his ear for who played and had nothing right: the seconds from the cannons to the
## first, from one to the next, of its flight and of its fade; and where it leaves his glove from.
const COINS_AT: float = 0.6
const COIN_GAP: float = 0.3
const COIN_SECONDS: float = 0.6
const COIN_FADE: float = 0.35
const COIN_GROWS: float = 0.1
const EAR: Vector2 = Vector2(7.0, -45.0)
const TOSS: Vector2 = Vector2(25.0, -46.0)
const COIN_COLOUR: StringName = &"spark"
const SEATS: int = 4
const PLAYER_COLOURS: Array[StringName] = [&"player_1", &"player_2", &"player_3", &"player_4"]
## How long a mark (a pick, a lamp of the score) takes to light.
const LIGHT_SECONDS: float = 0.18

var sound: Callable = Callable()
## Throws confetti (`TrickLooks.throw_confetti`: from where in the world, which way, how many, how fast).
var confetti: Callable = Callable()

var _rules: HatsTrickBase = null
var _room: int = -1
## As told.
var _phase: int = TrickLook.Phase.WAITING
var _round: int = 0
var _star: int = TrickLook.MIDDLE
var _moves: PackedByteArray = PackedByteArray()
var _picks: PackedInt32Array = PackedInt32Array()
var _right: PackedByteArray = PackedByteArray()
## By seat: 1 for who gets the coin at the end (it played, and had nothing right), set as the end
## begins; and where each coin left his glove.
var _consoled: PackedByteArray = PackedByteArray([0, 0, 0, 0])
var _tossed: PackedVector2Array = PackedVector2Array([FRONT + TOSS, FRONT + TOSS, FRONT + TOSS, FRONT + TOSS])
var _told: bool = false
## The seconds in the phase as drawn, and as the last step left them (a moment passed sounds once).
var _time: float = 0.0
var _before: float = 0.0
var _clock: float = 0.0
## The curtain: how far it is open, and what it goes to.
var _open: float = 0.0
var _open_goal: float = 0.0
var _greeted: bool = false
var _greeted_at: float = -100.0
## Him, eased: his feet, his lean, his squash, where he looks and his brows.
var _him: Vector2 = BEHIND
var _lean: float = 0.0
var _look: Vector2 = Vector2.ZERO
var _mood: int = Face.Mood.NEUTRAL
## The gloves, ours left then right: place, turn, shape, the shape before and how far it has faded.
var _hands: PackedVector2Array = PackedVector2Array([BEHIND - Vector2(15.0, 26.0), BEHIND + Vector2(15.0, -26.0)])
var _turns: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _shapes: PackedInt32Array = PackedInt32Array([Glove.REST, Glove.REST])
var _old_shapes: PackedInt32Array = PackedInt32Array([Glove.REST, Glove.REST])
var _shape_ages: PackedFloat32Array = PackedFloat32Array([1.0, 1.0])
## The hats his gloves push in the move drawn (by the place each began the round at), and that move.
var _held: Vector2i = Vector2i(0, 2)
var _held_move: int = -1
## How many footlights are lit, and the star's size (bigger while it waits on the floor).
var _footlit: float = FOOTLIGHTS
var _star_size: float = STAR_WAITING
## His own hat in his hand (0: none, 1: all of it).
var _hat_shown: float = 0.0
## The star's place as drawn, and where it was as the round's HIDE began.
var _star_at: Vector2 = TrickLook.PLACES[TrickLook.MIDDLE]
var _star_from: Vector2 = TrickLook.PLACES[TrickLook.MIDDLE]
## The limelights: where each one's pool lies, and how bright.
var _pools: PackedVector2Array = PackedVector2Array(TrickLook.PLACES)
var _bright: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
## By seat: its pick's mark (its place as drawn, how lit) and its lamps of the score (a round each).
var _marks: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _mark_lit: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _scores: PackedFloat32Array = PackedFloat32Array()
## How much of each lamp's jump is left (1: it begins).
var _jumps: PackedFloat32Array = PackedFloat32Array()
var _playing: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## The gloves' places in a clap, and a limelight's beam (kept, so none is made a frame).
var _clap_left: Vector2 = Vector2.ZERO
var _clap_right: Vector2 = Vector2.ZERO
var _beam: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _beam_colours: PackedColorArray = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _order: PackedInt32Array = PackedInt32Array([0, 1, 2])
## The colours drawn with: the lights' and by seat its own, three shades each.
var _warm: Color = Palette.shades_of(&"spark")[2]
var _seats: Array[PackedColorArray] = []
var _coin_shades: PackedColorArray = Palette.shades_of(COIN_COLOUR)
## What he says, and how long he has.
var _line: String = ""
var _line_age: float = 100.0
var _thrown: float = 0.0
var _still: bool = false

var _stage_art: Node2D = null
var _hats_art: Node2D = null
var _light_art: Node2D = null
var _words_art: Node2D = null


func _init() -> void:
	for colour: StringName in PLAYER_COLOURS:
		_seats.append(Palette.shades_of(colour))
	_stage_art = _layer("Stage", STAGE_Z, _draw_stage)
	_hats_art = _layer("Hats", HATS_Z, _draw_hats)
	_light_art = _layer("Light", LIGHT_Z, _draw_light)
	_light_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var added := CanvasItemMaterial.new()
	added.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light_art.material = added
	_words_art = _layer("Words", WORDS_Z, _draw_words)


func _layer(as_name: String, z: int, draw_it: Callable) -> Node2D:
	var node := Node2D.new()
	node.name = as_name
	node.z_index = z
	node.z_as_relative = false
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.draw.connect(draw_it)
	add_child(node)
	return node


func setup(rules: HatsTrickBase, room: int, middle: Vector2) -> void:
	_rules = rules
	_room = room
	position = middle
	_scores.resize(SEATS * rules.rounds())
	_scores.fill(0.0)
	_jumps.resize(_scores.size())
	_jumps.fill(0.0)
	for at: Vector2 in STAGE_LIGHTS:
		var light := Marker2D.new()
		light.position = at
		light.add_to_group(LightSpot.GROUP)
		light.set_meta(LightSpot.TINT, STAGE_LIGHT_TINT)
		light.set_meta(LightSpot.REACH, STAGE_LIGHT_REACH)
		light.set_meta(LightSpot.STRENGTH, STAGE_LIGHT_STRENGTH)
		light.set_meta(LightSpot.FLICKER, 0.0)
		add_child(light)


## The trick as the simulation has it now. The first time told it is drawn as it stands: one over
## with its curtain closed.
func tell(phase: int, seconds: float, round_number: int, star: int, moves: PackedByteArray, picks: PackedInt32Array, right: PackedByteArray, played: PackedByteArray) -> void:
	var fresh: bool = not _told
	var changed: bool = fresh or phase != _phase or round_number != _round
	_told = true
	_still = false
	_round = round_number
	_star = star
	_moves = moves
	_picks = picks
	_right = right
	if phase == TrickLook.Phase.OVER and _phase == TrickLook.Phase.FINALE:
		# One act to the view: it goes on where it is.
		_phase = phase
		_time = maxf(_time, _rules.finale_seconds - 0.001)
	elif changed:
		_phase = phase
		_time = seconds
		_before = seconds
		_star_from = _star_at
		_held_move = -1
		if phase == TrickLook.Phase.FINALE:
			for seat in SEATS:
				_consoled[seat] = 1 if played[seat] != 0 and right[seat] == 0 else 0
		if fresh:
			_light_won(played)
			_open = 1.0 if phase != TrickLook.Phase.WAITING and phase != TrickLook.Phase.OVER else 0.0
			_open_goal = _open
			_him = FRONT if _open > 0.0 else BEHIND
			if phase == TrickLook.Phase.OVER:
				_time = OVER_AT
		else:
			_begin_phase()
	elif _phase == TrickLook.Phase.SHUFFLE:
		_time = maxf(seconds, _time if _time < seconds + _rules.move_seconds(_round) else 0.0)
	if phase != TrickLook.Phase.WAITING and not _is_ending():
		_open_goal = 1.0


## A show that begins in the middle has the lamps won before lit, with no jump; this round's, while it is
## still to come, is not.
func _light_won(played: PackedByteArray) -> void:
	var rounds: int = _rules.rounds()
	var coming: bool = _phase == TrickLook.Phase.REVEAL and _time <= 0.5
	for seat in SEATS:
		if played[seat] != 0:
			_playing[seat] = 1.0
			_marks[seat] = TrickLook.PLACES[TrickLook.MIDDLE] + Vector2((seat - 1.5) * 10.0, 6.0)
		var won: int = _right[seat] - (1 if coming and _picks[seat] == _place_now(_star) else 0)
		for lamp in won:
			_scores[seat * rounds + lamp] = 1.0


func _begin_phase() -> void:
	match _phase:
		TrickLook.Phase.ROLL:
			_say(_rules.before, 0)
			_sound(SOUND_ROLL, Vector2.ZERO)
		TrickLook.Phase.REVEAL:
			if _nobody_right() and _somebody_picked():
				_say(_rules.wrong, _round)


## Somebody came in: the curtain opens, and he greets them the first time.
func open() -> void:
	if _is_ending() or _open_goal > 0.0:
		return
	_open_goal = 1.0
	_still = false
	_greeted_at = _clock
	_sound(SOUND_CURTAIN, STAGE_MIDDLE)
	if not _greeted:
		_greeted = true
		_say(_rules.greeting, 0)


## True once nothing of it moves: its curtain closed, his words gone.
func is_still() -> bool:
	return _still


func is_open() -> bool:
	return _open > 0.0


## What he is saying ("" for nothing).
func line() -> String:
	return _line if _line_age < WORDS_SECONDS else ""


## `seconds` on; drawn again only while `near` and not still.
func advance(seconds: float, near: bool) -> void:
	if not _told or _still:
		return
	_clock += seconds
	_before = _time
	_time += seconds
	if _phase == TrickLook.Phase.SHUFFLE:
		_time = minf(_time, _move_end())
	_line_age += seconds
	_open = move_toward(_open, _open_goal, seconds / CURTAIN_SECONDS)
	_moments(near)
	_act(seconds)
	_follow(seconds)
	if near:
		_stage_art.queue_redraw()
		_hats_art.queue_redraw()
		_light_art.queue_redraw()
		_words_art.queue_redraw()
		_still = _open <= 0.0 and _open_goal <= 0.0 and _line_age >= WORDS_SECONDS and _dark() and (_phase == TrickLook.Phase.WAITING or _time >= OVER_AT)


func _dark() -> bool:
	for lamp in _bright:
		if lamp > 0.005:
			return false
	return true


# --- What is where --------------------------------------------------------------------------------


## The move being drawn, and its end in the phase's seconds.
func _move_now() -> int:
	return mini(floori(_time / _rules.move_seconds(_round)), _moves.size() - 1)


func _move_end() -> float:
	var each: float = _rules.move_seconds(_round)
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
	var part: float = clampf((_time - move * _rules.move_seconds(_round)) / _rules.swap_seconds[_round], 0.0, 1.0)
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


## His own hat's mouth, held out by his right glove.
func _hat_mouth() -> Vector2:
	return _him + Vector2(24.0, -36.0)


func _bob(place: int) -> float:
	return sin(_clock * 2.6 + place * 1.7) * 2.0


static func _smooth(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


## Whether the star is in sight, and where it floats (its height over the floor in z).
func _star_place() -> Vector3:
	match _phase:
		TrickLook.Phase.WAITING:
			return Vector3(_star_from.x, _star_from.y, 0.0)
		TrickLook.Phase.ROLL:
			return Vector3(_star_from.x, _star_from.y, _smooth(clampf(_time / 0.6, 0.0, 1.0)) * (STAR_UP + sin(_clock * 3.0) * 1.5))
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


## The star is seen: under no hat, and until it bursts at the end.
func _star_seen() -> bool:
	match _phase:
		TrickLook.Phase.HIDE:
			return _time < FALL_AT + FALL_SECONDS
		TrickLook.Phase.SHUFFLE, TrickLook.Phase.PICK:
			return false
		TrickLook.Phase.REVEAL:
			return _time > 0.35
		TrickLook.Phase.FINALE, TrickLook.Phase.OVER:
			return _star_left() > 0.0
	return true


## What is left of the star as it bursts at the end (1: all of it).
func _star_left() -> float:
	return clampf(1.0 - (_time - _rules.finale_seconds) / STAR_FADE, 0.0, 1.0)


## How strongly the star glows: up with the curtain, out as the hats fall, back as they lift.
func _star_glow() -> float:
	var glow: float = clampf(_open * 2.0 - 1.0, 0.0, 1.0)
	if _phase == TrickLook.Phase.HIDE:
		glow *= clampf(1.0 - (_time - FALL_AT) / FALL_SECONDS, 0.0, 1.0)
	elif _phase == TrickLook.Phase.REVEAL:
		glow *= clampf((_time - 0.35) / STAR_FADE, 0.0, 1.0)
	elif _is_ending():
		glow *= _star_left()
	return glow


func _somebody_picked() -> bool:
	for place: int in _picks:
		if place != TrickLook.NONE:
			return true
	return false


func _nobody_right() -> bool:
	return not _picks.has(_place_now(_star))


## The trick's end: the hats gone home, then the cannons, his bow and the curtain.
func _is_ending() -> bool:
	return _phase == TrickLook.Phase.FINALE or _phase == TrickLook.Phase.OVER


## True while he plays, or waits to, and `at` (from the zone's middle) is before his stage.
func is_playing_to(at: Vector2) -> bool:
	return _open_goal > 0.0 and _is_before(at)


## The party is at `at`: before his stage, it opens as `open` does.
func come_near(at: Vector2) -> void:
	if _told and _phase == TrickLook.Phase.WAITING and _is_before(at):
		open()


func _is_before(at: Vector2) -> bool:
	return at.is_finite() and Rect2(TrickLook.ZONE_SIZE * -0.5, TrickLook.ZONE_SIZE).grow(WATCH_REACH).has_point(at)


## The most rounds one player had right.
func _best() -> int:
	var best: int = 0
	for count: int in _right:
		best = maxi(best, count)
	return best


# --- Acting ---------------------------------------------------------------------------------------


## True as the phase's clock passes `at` in this step.
func _passes(at: float) -> bool:
	return _before < at and _time >= at


## The moments of the phase that sound or throw something.
func _moments(near: bool) -> void:
	match _phase:
		TrickLook.Phase.ROLL:
			if floorf(_before / ROLL_REPEATS) != floorf(_time / ROLL_REPEATS):
				_sound(SOUND_ROLL, Vector2.ZERO)
		TrickLook.Phase.HIDE:
			if _passes(FALL_AT + FALL_SECONDS):
				_sound(SOUND_TAP, TrickLook.PLACES[TrickLook.MIDDLE])
		TrickLook.Phase.REVEAL:
			if _passes(0.5):
				var right: bool = not _nobody_right()
				_sound(SOUND_WIN if right else SOUND_MISS, TrickLook.PLACES[_place_now(_star)])
				if right and near and confetti.is_valid():
					confetti.call(position + TrickLook.PLACES[_place_now(_star)], Vector2.UP, 24, 0.7)
		TrickLook.Phase.FINALE, TrickLook.Phase.OVER:
			_finale(near)


## The end's: the cannons at both corners, the claps, his words and the curtain.
func _finale(near: bool) -> void:
	var best: int = mini(_best(), CANNON_SECONDS.size() - 1)
	if _passes(_rules.finale_seconds):
		_thrown = 0.0
		_sound(SOUND_CANNON, STAGE_MIDDLE, float(best) * 2.0 - 6.0)
		_sound(SOUND_WIN if best > 0 else SOUND_MISS, STAGE_MIDDLE)
	if _time >= _rules.finale_seconds and _before < _rules.finale_seconds + CANNON_SECONDS[best]:
		_thrown += minf(_time, _rules.finale_seconds + CANNON_SECONDS[best]) - maxf(_before, _rules.finale_seconds)
		var count: int = floori(_thrown * CANNON_RATE)
		_thrown -= count / CANNON_RATE
		if count > 0 and near and confetti.is_valid():
			for side: float in [-1.0, 1.0]:
				confetti.call(position + Vector2(CANNON.x * side, CANNON.y), Vector2(-side * 0.5, 0.9), count, 1.0)
	var coins: int = _coins()
	for number in coins:
		if _passes(_toss_at(number)):
			_tossed[number] = _hands[1]
			_sound(SOUND_TAP, _hands[1], -4.0, 1.9)
	for clap in 5:
		var at: float = _claps_from() + 0.02 + clap * CLAP_SECONDS
		if at < BOW_AT - 0.3 and _passes(at):
			_sound(SOUND_CLAP, _him + BODY, float(best) - 4.0)
	if _passes(_rules.finale_seconds + 0.6):
		_say(_rules.after, 0)
	if _passes(CLOSE_AT):
		_open_goal = 0.0
		_sound(SOUND_CURTAIN, STAGE_MIDDLE)


## Where he, his face and his gloves should be now, and each eased there.
func _act(delta: float) -> void:
	var sway: float = sin(_clock * 1.7)
	var feet: Vector2 = FRONT if _open > 0.55 and _open_goal > 0.0 else BEHIND
	var lean: float = sway * 0.025
	var look: Vector2 = Vector2.ZERO
	var mood: int = Face.Mood.NEUTRAL
	var hold: bool = false
	var hat: bool = false
	var left := Vector2(-HANDS.x, HANDS.y + sin(_clock * 1.7 + 0.6) * 1.2)
	var right := Vector2(HANDS.x, HANDS.y + sin(_clock * 1.7 + 1.4) * 1.2)
	var shapes := Vector2i(Glove.REST, Glove.REST)
	var turns := Vector2.ZERO
	match _phase:
		TrickLook.Phase.WAITING:
			var since: float = _clock - _greeted_at
			if since > 0.9 and since < 3.6:
				# He waves them in.
				right = Vector2(20.0, -50.0)
				shapes.y = Glove.WAVE
				turns.y = sin(_clock * 9.0) * 0.28
				lean += 0.05
				mood = Face.Mood.RAISED
			elif fmod(since, 7.0) > 4.4:
				# And shows them the star on the floor.
				left = Vector2(-18.0, -34.0)
				right = Vector2(17.0, -16.0 + absf(sin(_clock * 4.0)) * 3.0)
				shapes = Vector2i(Glove.SHOW, Glove.POINT)
				turns.y = PI * 0.5
				look = Vector2.DOWN
		TrickLook.Phase.ROLL:
			hat = true
			right = Vector2(30.0, -34.0)
			shapes = Vector2i(Glove.SHOW, Glove.GRIP)
			left = Vector2(-19.0, -38.0)
			look = Vector2(1.0, 0.0) if _time < 1.8 else Vector2.ZERO
			mood = Face.Mood.RAISED
			lean -= 0.05
		TrickLook.Phase.HIDE:
			var under: Vector2 = TrickLook.PLACES[_star] - _him
			look = under.normalized()
			lean += under.x * 0.0012
			if _time < FALL_AT - 0.15:
				left = Vector2(-20.0, -40.0)
				right = Vector2(20.0, -40.0)
				shapes = Vector2i(Glove.SHOW, Glove.SHOW)
			else:
				# Both gloves come down on the hats and tap them.
				var tap: float = absf(sin(maxf(_time - FALL_AT - FALL_SECONDS, 0.0) * 9.0)) * 5.0
				left = _crown(0) - _him - Vector2(0.0, tap)
				right = _crown(2) - _him - Vector2(0.0, tap)
		TrickLook.Phase.SHUFFLE:
			hold = true
			_take_hats()
			left = _crown(_held.x) - _him
			right = _crown(_held.y) - _him
			look = Vector2.DOWN
			lean += (left.x + right.x) * 0.0014
			mood = Face.Mood.ANGRY if _round >= 2 else Face.Mood.NEUTRAL
		TrickLook.Phase.PICK:
			left = Vector2(-22.0, -34.0 + sway * 2.0)
			right = Vector2(22.0, -34.0 - sway * 2.0)
			shapes = Vector2i(Glove.SHOW, Glove.SHOW)
			mood = Face.Mood.RAISED
			look = Vector2(signf(sin(_clock * 2.1)), 1.0)
		TrickLook.Phase.REVEAL:
			look = (TrickLook.PLACES[_place_now(_star)] - _him).normalized()
			if _time < 0.8:
				left = Vector2(-20.0, -48.0)
				right = Vector2(20.0, -48.0)
				shapes = Vector2i(Glove.WAVE, Glove.WAVE)
			elif _nobody_right():
				# Not that one: he shakes his head and points at the right one.
				lean += sin(_time * 13.0) * 0.09
				mood = Face.Mood.WORRIED
				var way: Vector2 = TrickLook.PLACES[_place_now(_star)] - (_him + HANDS)
				right = Vector2(20.0, -24.0)
				shapes.y = Glove.POINT
				turns.y = clampf(way.angle(), -PI, PI)
			else:
				mood = Face.Mood.RAISED
				feet.y -= absf(sin(_time * 8.0)) * 4.0
				_clap(_time - 0.8)
				left = _clap_left
				right = _clap_right
				shapes = Vector2i(Glove.SHOW, Glove.SHOW)
		TrickLook.Phase.FINALE, TrickLook.Phase.OVER:
			hat = _time < _rules.finale_seconds or (_time > BOW_AT - 0.3 and _time < BACK_AT)
			feet = BEHIND if _time > BACK_AT else FRONT
			if _time < _rules.finale_seconds:
				right = Vector2(30.0, -34.0)
				shapes = Vector2i(Glove.SHOW, Glove.GRIP)
				left = Vector2(-19.0, -36.0)
				look = Vector2(1.0, 0.0)
			elif _time < _rules.finale_seconds + 0.6:
				if _best() > 0:
					left = Vector2(-19.0, -58.0)
					right = Vector2(19.0, -58.0)
					shapes = Vector2i(Glove.WAVE, Glove.WAVE)
					turns = Vector2(-0.35, 0.35)
					look = Vector2.UP
					mood = Face.Mood.RAISED
					feet.y -= sin((_time - _rules.finale_seconds) / 0.6 * PI) * 9.0
				else:
					# Nobody right: he covers his eyes with one glove.
					left = Vector2(-21.0, -30.0)
					right = BODY + EYES + Vector2(2.0, 1.0)
					shapes = Vector2i(Glove.SHOW, Glove.WAVE)
					turns.y = -0.5
					mood = Face.Mood.WORRIED
					lean += 0.12
			elif _time < _claps_from():
				# From behind his ear, and out to who had nothing right.
				var flick: float = fmod(_time - _rules.finale_seconds - COINS_AT, COIN_GAP) / COIN_GAP
				right = EAR.lerp(TOSS, _smooth(clampf(flick * 1.7, 0.0, 1.0)))
				left = Vector2(-20.0, -34.0)
				shapes = Vector2i(Glove.SHOW, Glove.GRIP if flick < 0.4 else Glove.SHOW)
				look = Vector2(1.0, 0.0)
				mood = Face.Mood.RAISED
			elif _time < BOW_AT - 0.3:
				_clap(_time - _claps_from())
				left = _clap_left
				right = _clap_right
				shapes = Vector2i(Glove.SHOW, Glove.SHOW)
				mood = Face.Mood.RAISED if _best() > 0 else Face.Mood.WORRIED
			elif _time < BACK_AT:
				var deep: float = sin(clampf((_time - BOW_AT) / (BACK_AT - BOW_AT), 0.0, 1.0) * PI)
				lean = deep * 0.75
				left = Vector2(-20.0, -32.0)
				right = Vector2(30.0, -30.0 + deep * 12.0)
				shapes = Vector2i(Glove.SHOW, Glove.GRIP)
				turns = Vector2(0.25, 0.4) * deep
				look = Vector2.DOWN
	var ease_: float = 1.0 - exp(-delta * EASE)
	_him = _him.lerp(feet, ease_)
	_lean = lerpf(_lean, lean, ease_)
	_look = look
	_mood = mood
	_hat_shown = move_toward(_hat_shown, 1.0 if hat else 0.0, delta / 0.2)
	_hand(0, _him + left, turns.x, shapes.x, delta, hold)
	_hand(1, _him + right, turns.y, shapes.y, delta, hold)


## The gloves' places `since` seconds into a clap: together at each CLAP_SECONDS.
func _clap(since: float) -> void:
	var apart: float = absf(sin(since / CLAP_SECONDS * PI)) * 9.0
	_clap_left = Vector2(-4.0 - apart, -30.0)
	_clap_right = Vector2(4.0 + apart, -30.0)


func _hand(which: int, at: Vector2, turn: float, shape: int, delta: float, hold: bool) -> void:
	_hands[which] = _hands[which].lerp(at, 1.0 - exp(-delta * (EASE_HOLD if hold else EASE)))
	_turns[which] = lerp_angle(_turns[which], turn, 1.0 - exp(-delta * EASE * 1.6))
	_shape_ages[which] = minf(_shape_ages[which] + delta / SHAPE_SECONDS, 1.0)
	if shape != _shapes[which] and _shape_ages[which] >= 1.0:
		_old_shapes[which] = _shapes[which]
		_shapes[which] = shape
		_shape_ages[which] = 0.0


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


## The lights, the picks' marks and the score's lamps, each toward what they show.
func _follow(delta: float) -> void:
	_star_at = Vector2(_star_place().x, _star_place().y)
	var follow: float = 1.0 - exp(-delta * LAMP_EASE)
	var left: float = FOOTLIGHTS * (1.0 - _time / _rules.pick_seconds) if _phase == TrickLook.Phase.PICK else float(FOOTLIGHTS)
	_footlit = move_toward(_footlit, maxf(left, 0.0), delta * FOOTLIGHTS * 2.0)
	_star_size = lerpf(_star_size, STAR_WAITING if _phase == TrickLook.Phase.WAITING else 1.0, follow)
	for lamp in LAMPS.size():
		var at: Vector2 = TrickLook.PLACES[lamp]
		var bright: float = 0.7
		match _phase:
			TrickLook.Phase.WAITING:
				at = TrickLook.PLACES[TrickLook.MIDDLE] if lamp == 1 else _him + Vector2(0.0, -4.0)
				bright = 0.6 if lamp == 1 else 0.35
			TrickLook.Phase.ROLL:
				# They sweep over the floor.
				at = Vector2(sin(_clock * 2.2 + lamp * 2.1) * 76.0, 58.0 + sin(_clock * 4.4 + lamp * 1.3) * 16.0)
				bright = 0.55
			TrickLook.Phase.SHUFFLE, TrickLook.Phase.PICK:
				# In the pick they show where to stand.
				var hat: Vector3 = hat_at(lamp)
				at = Vector2(hat.x, hat.y) if _phase == TrickLook.Phase.SHUFFLE else TrickLook.pick_spot(lamp)
				bright = 0.8 if _phase == TrickLook.Phase.SHUFFLE else 0.65
			TrickLook.Phase.REVEAL:
				if _time > 0.45:
					at = TrickLook.PLACES[_place_now(_star)]
					bright = 0.3
			TrickLook.Phase.FINALE, TrickLook.Phase.OVER:
				at = _him + Vector2(0.0, -4.0)
				bright = 0.45 if _time < CLOSE_AT else 0.0
		if _open_goal <= 0.0:
			bright = 0.0
		_pools[lamp] = _pools[lamp].lerp(at, follow)
		_bright[lamp] = move_toward(_bright[lamp], bright, delta * 1.6)
	var star: int = _place_now(_star)
	for seat in SEATS:
		var place: int = _picks[seat] if seat < _picks.size() else TrickLook.NONE
		var lit: bool = place != TrickLook.NONE and (_phase == TrickLook.Phase.PICK or _phase == TrickLook.Phase.REVEAL or _phase == TrickLook.Phase.WAITING)
		if lit:
			var to: Vector2 = TrickLook.PLACES[place] + Vector2((seat - 1.5) * 10.0, 6.0)
			_marks[seat] = to if _mark_lit[seat] <= 0.0 else _marks[seat].lerp(to, follow)
		_mark_lit[seat] = move_toward(_mark_lit[seat], 1.0 if lit else 0.0, delta / LIGHT_SECONDS)
		var right: int = _right[seat] if seat < _right.size() else 0
		if (place != TrickLook.NONE and _phase != TrickLook.Phase.WAITING) or right > 0:
			_playing[seat] = move_toward(_playing[seat], 1.0, delta / LIGHT_SECONDS)
		var rounds: int = _rules.rounds()
		for lamp in rounds:
			var on: bool = lamp < right and (_phase != TrickLook.Phase.REVEAL or _time > 0.5 or place != star or lamp < right - 1)
			var index: int = seat * rounds + lamp
			if on and _scores[index] <= 0.0 and _phase == TrickLook.Phase.REVEAL:
				_jumps[index] = 1.0
			_jumps[index] = move_toward(_jumps[index], 0.0, delta / JUMP_SECONDS)
			_scores[index] = move_toward(_scores[index], 1.0 if on else 0.0, delta / LIGHT_SECONDS)


func _say(lines: Array[String], turn: int) -> void:
	if lines.is_empty():
		return
	_line = lines[(maxi(_room, 0) + turn) % lines.size()]
	_line_age = 0.0


func _sound(id: StringName, at: Vector2, volume: float = 0.0, pitch: float = 1.0) -> void:
	if sound.is_valid():
		sound.call(id, position + at, volume, pitch)


# --- Drawing --------------------------------------------------------------------------------------


func _draw_stage() -> void:
	var on: Node2D = _stage_art
	var corner: Vector2 = TrickLook.STAGE.position
	on.draw_texture_rect(STAGE, Rect2(corner, STAGE.get_size() * 0.5), false)
	var behind: bool = _him.y < CURTAIN_LINE
	if behind and _open > 0.0:
		_draw_him(on)
		_draw_gloves(on)
	_draw_curtain(on, corner)
	on.draw_texture_rect(SWAGS, Rect2(corner, SWAGS.get_size() * 0.5), false)
	if not behind:
		_draw_him(on)
	_draw_score(on)


func _draw_curtain(on: Node2D, corner: Vector2) -> void:
	# Between two frames the next one fades in over the last, so the cloth never steps.
	var along: float = _smooth(_open) * float(CURTAIN_FRAMES - 1)
	var frame: int = mini(floori(along), CURTAIN_FRAMES - 1)
	var part: float = along - frame
	_draw_halves(on, corner, frame, 1.0)
	if part > 0.01 and frame + 1 < CURTAIN_FRAMES:
		_draw_halves(on, corner, frame + 1, part)


func _draw_halves(on: Node2D, corner: Vector2, frame: int, alpha: float) -> void:
	var from := Rect2(Vector2(frame * CURTAIN_SIZE.x * 2.0, 0.0), CURTAIN_SIZE * 2.0)
	var tint := Color(1.0, 1.0, 1.0, alpha)
	on.draw_texture_rect_region(CURTAIN, Rect2(corner + CURTAIN_AT, CURTAIN_SIZE), from, tint)
	on.draw_set_transform(Vector2(-corner.x, corner.y), 0.0, Vector2(-1.0, 1.0))
	on.draw_texture_rect_region(CURTAIN, Rect2(CURTAIN_AT, CURTAIN_SIZE), from, tint)
	on.draw_set_transform(Vector2.ZERO)


func _draw_him(on: Node2D) -> void:
	_shadow(on, _him, Vector2(9.0, 3.0), 0.45)
	# He leans about his foot.
	var foot: Vector2 = _him + Vector2(0.0, -9.0)
	on.draw_set_transform(foot, _lean)
	var middle: Vector2 = BODY + Vector2(0.0, 9.0)
	on.draw_texture_rect(WAND, Rect2(middle - WAND.get_size() * 0.25, WAND.get_size() * 0.5), false)
	var column: int = (1 + _sign(_look.y)) * 3 + 1 + _sign(_look.x)
	if fmod(_clock, 3.1) < 0.14:
		column = Face.BLINK_COLUMN
	var frame := Vector2(Face.FRAME)
	var eyes: Vector2 = middle + EYES - Vector2(4.0, 2.0)
	on.draw_texture_rect_region(Face.EYES_SHEET, Rect2(eyes - Face.EYES_ORIGIN * 0.5, frame * 0.5), Rect2(Vector2(column, Face.Style.SLEEPY) * frame, frame))
	on.draw_texture_rect_region(Face.BROWS_SHEET, Rect2(eyes - Face.BROWS_ORIGIN * 0.5, frame * 0.5), Rect2(Vector2(_mood, 0.0) * frame, frame))
	on.draw_set_transform(Vector2.ZERO)


static func _sign(value: float) -> int:
	return 1 if value > Face.LOOK_LEAN else (-1 if value < -Face.LOOK_LEAN else 0)


## His own hat, mouth up, over his right glove; then the gloves.
func _draw_gloves(on: Node2D) -> void:
	if _hat_shown > 0.0:
		var bows: bool = _is_ending() and _time > BOW_AT - 0.3
		var picture: Texture2D = HAT if bows else HAT_UP
		on.draw_set_transform(_hands[1] + Vector2(-9.0, 2.0), _turns[1], Vector2.ONE * _smooth(_hat_shown))
		on.draw_texture_rect(picture, Rect2(-picture.get_size() * 0.25, picture.get_size() * 0.5), false)
	for which in 2:
		on.draw_set_transform(_hands[which], _turns[which])
		_draw_glove(on, which, _shapes[which], 1.0)
		if _shape_ages[which] < 1.0:
			_draw_glove(on, which, _old_shapes[which], 1.0 - _shape_ages[which])
	on.draw_set_transform(Vector2.ZERO)


func _draw_glove(on: Node2D, which: int, shape: int, alpha: float) -> void:
	on.draw_texture_rect_region(GLOVES, Rect2(-GLOVE_SIZE * 0.5, GLOVE_SIZE), Rect2(Vector2((shape * 2 + which) * GLOVE_SIZE.x * 2.0, 0.0), GLOVE_SIZE * 2.0), Color(1.0, 1.0, 1.0, alpha))


## Each player's lamps on the stage's front, a round each, once they have picked.
func _draw_score(on: Node2D) -> void:
	var rounds: int = _rules.rounds()
	for seat in SEATS:
		if _playing[seat] <= 0.0:
			continue
		var shades: PackedColorArray = _seat_shades(seat)
		for lamp in rounds:
			var at: Vector2 = lamp_at(seat, lamp)
			var size: float = _lamp_size(seat, lamp)
			on.draw_circle(at, size, Color(Palette.OUTLINE, _playing[seat]))
			on.draw_circle(at, size * 0.68, Color(shades[0].lerp(shades[2], _scores[seat * rounds + lamp]), _playing[seat]))


## Where lamp `lamp` of seat `seat`'s score is drawn and how big: it jumps as it is won.
func lamp_at(seat: int, lamp: int) -> Vector2:
	var rounds: int = _rules.rounds()
	return SCORE_AT + Vector2(seat * SCORE_GAP + (lamp - (rounds - 1) * 0.5) * SCORE_PITCH, -sin(_jumps[seat * rounds + lamp] * PI) * JUMP)


func _lamp_size(seat: int, lamp: int) -> float:
	return SCORE_SIZE * (1.0 + sin(_jumps[seat * _rules.rounds() + lamp] * PI) * JUMP_SIZE)


func _seat_shades(seat: int) -> PackedColorArray:
	return _seats[seat]


func _draw_hats() -> void:
	var on: Node2D = _hats_art
	if _star_seen() and _open > 0.0:
		_draw_star(on)
	for seat in SEATS:
		if _mark_lit[seat] > 0.0:
			on.draw_circle(_marks[seat], 3.2 * _mark_lit[seat], Palette.OUTLINE)
			on.draw_circle(_marks[seat], 2.2 * _mark_lit[seat], _seat_shades(seat)[1])
	if _hats_seen():
		_draw_rabbit(on)
		# The ones behind first.
		_sort_hats()
		for place: int in _order:
			_draw_hat(on, place)
	if _him.y >= CURTAIN_LINE:
		_draw_gloves(on)
	_draw_coins(on)


func _draw_words() -> void:
	if _line_age < WORDS_SECONDS:
		var fade: float = clampf(minf(_line_age, WORDS_SECONDS - _line_age) / WORDS_FADE, 0.0, 1.0)
		FolkSpeech.draw(_words_art, _line, WORDS_AT, fade, FONT_SIZE)


## How many coins he throws at the end.
func _coins() -> int:
	return _consoled.count(1)


## When the coins are thrown and he claps, in the ending's seconds.
func _claps_from() -> float:
	return _rules.finale_seconds + COINS_AT + _coins() * COIN_GAP


## When the `number`th coin leaves his glove, in the ending's seconds.
func _toss_at(number: int) -> float:
	return _rules.finale_seconds + COINS_AT + COIN_GAP * (number + 0.6)


## The coins in the air: each spins in an arc to where its player picked last, and is gone there.
func _draw_coins(on: Node2D) -> void:
	if not _is_ending():
		return
	var shades: PackedColorArray = _coin_shades
	var number: int = 0
	for seat in SEATS:
		if _consoled[seat] == 0:
			continue
		var since: float = _time - _toss_at(number)
		var from: Vector2 = _tossed[number]
		number += 1
		if since < 0.0 or since > COIN_SECONDS + COIN_FADE:
			continue
		var along: float = minf(since / COIN_SECONDS, 1.0)
		var to: Vector2 = _marks[seat] + Vector2(0.0, 24.0)
		var at: Vector2 = from.lerp(to, along) - Vector2(0.0, sin(along * PI) * 30.0)
		var alpha: float = 1.0 - clampf((since - COIN_SECONDS) / COIN_FADE, 0.0, 1.0)
		on.draw_set_transform(at, 0.0, Vector2(maxf(absf(cos(since * 14.0)), 0.2), 1.0) * clampf(since / COIN_GROWS, 0.0, 1.0))
		on.draw_circle(Vector2.ZERO, 4.5, Color(Palette.OUTLINE, alpha))
		on.draw_circle(Vector2.ZERO, 3.5, Color(shades[1], alpha))
		on.draw_circle(Vector2(-0.5, -0.5), 2.0, Color(shades[2], alpha))
		on.draw_set_transform(Vector2.ZERO)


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
	var up: float = _smooth(clampf((_time - 0.45) / 0.25, 0.0, 1.0)) * _smooth(clampf((_rules.reveal_seconds - 0.15 - _time) / 0.25, 0.0, 1.0))
	if up <= 0.0:
		return
	var hop: float = absf(sin(_time * 7.0)) * 3.0
	var size: Vector2 = RABBIT.get_size() * 0.5
	on.draw_set_transform(TrickLook.PLACES[under] - Vector2(0.0, hop), 0.0, Vector2(1.0, up))
	on.draw_texture_rect(RABBIT, Rect2(Vector2(-size.x * 0.5, -size.y), size), false)
	on.draw_set_transform(Vector2.ZERO)


func _draw_star(on: Node2D) -> void:
	var at: Vector3 = _star_place()
	var turn: float = 0.0
	var size: float = _smooth(clampf(_open * 2.0 - 1.0, 0.0, 1.0))
	if _phase == TrickLook.Phase.WAITING:
		size *= _star_size + sin(_clock * 3.0) * 0.08
	elif _is_ending():
		turn = _time * _time * 5.0
		size *= (1.0 + _time * 0.5) * _star_left()
	else:
		size *= _star_size
		turn = sin(_clock * 3.2) * 0.2
	_shadow(on, Vector2(at.x, at.y + 3.0), Vector2(6.0, 2.0) * size, 0.35)
	on.draw_set_transform(Vector2(at.x, at.y - at.z), turn, Vector2.ONE * size)
	on.draw_texture_rect(STAR, Rect2(-STAR.get_size() * 0.25, STAR.get_size() * 0.5), false)
	on.draw_set_transform(Vector2.ZERO)


func _shadow(on: Node2D, at: Vector2, half: Vector2, alpha: float) -> void:
	on.draw_set_transform(at, 0.0, half)
	on.draw_circle(Vector2.ZERO, 1.0, Color(Palette.OUTLINE, alpha))
	on.draw_set_transform(Vector2.ZERO)


func _draw_light() -> void:
	var on: Node2D = _light_art
	var warm: Color = _warm
	for lamp in LAMPS.size():
		if _bright[lamp] > 0.0:
			_draw_limelight(on, LAMPS[lamp], _pools[lamp], _bright[lamp], warm)
	_draw_footlights(on, warm)
	if _star_seen() and _open > 0.5:
		var at: Vector3 = _star_place()
		var burst: float = 1.0 + clampf(_time * 1.4, 0.0, 2.0) if _is_ending() else 1.0
		_glow(on, Vector2(at.x, at.y - at.z), 34.0 * burst, warm, (0.45 + sin(_clock * 3.0) * 0.08) * _star_glow())
	if _is_ending() and _time >= _rules.finale_seconds:
		# Where the star burst: a flash that spreads and is gone.
		var since: float = (_time - _rules.finale_seconds) / 0.5
		if since < 1.0 and _best() > 0:
			_glow(on, FRONT + Vector2(0.0, -84.0), 60.0 + since * 150.0, warm, (1.0 - since) * 0.9)
	var rounds: int = _rules.rounds()
	for seat in SEATS:
		var light: Color = _seat_shades(seat)[2]
		if _mark_lit[seat] > 0.0:
			_glow(on, _marks[seat], 20.0, light, _mark_lit[seat] * 0.6)
		for lamp in rounds:
			var lit: float = _scores[seat * rounds + lamp] * _open
			if lit > 0.0:
				_glow(on, lamp_at(seat, lamp), _lamp_size(seat, lamp) * 5.0, light, lit * 0.8)


## A limelight: its soft beam from where it hangs, and its pool on the floor.
func _draw_limelight(on: Node2D, from: Vector2, to: Vector2, bright: float, colour: Color) -> void:
	var side: Vector2 = (to - from).orthogonal().normalized()
	for layer in 2:
		var half: Vector2 = side * POOL.x * (0.42 if layer == 0 else 0.25)
		var near := Color(colour, bright * 0.2)
		var far := Color(colour, bright * 0.03)
		_beam[0] = from - side * 2.0
		_beam[1] = from + side * 2.0
		_beam[2] = to + half
		_beam[3] = to - half
		_beam_colours[0] = near
		_beam_colours[1] = near
		_beam_colours[2] = far
		_beam_colours[3] = far
		on.draw_polygon(_beam, _beam_colours)
	on.draw_texture_rect(GLOW, Rect2(to - POOL * 0.75, POOL * 1.5), false, Color(colour, bright * 0.5))
	_glow(on, from, 16.0, colour, bright)


## The footlights: lit while the curtain is open; as a pick runs they go out one by one, the time left.
func _draw_footlights(on: Node2D, colour: Color) -> void:
	if _open <= 0.0:
		return
	for shell in FOOTLIGHTS:
		var lit: float = clampf(_footlit - shell, 0.0, 1.0) * _open
		if lit > 0.0:
			_glow(on, FOOTLIGHT_FIRST + Vector2(shell * FOOTLIGHT_GAP, 0.0), 22.0, colour, lit * (0.5 + sin(_clock * 5.0 + shell * 2.0) * 0.05))


func _glow(on: Node2D, at: Vector2, size: float, colour: Color, strength: float) -> void:
	on.draw_texture_rect(GLOW, Rect2(at - Vector2(size, size) * 0.5, Vector2(size, size)), false, Color(colour, clampf(strength, 0.0, 1.0)))
