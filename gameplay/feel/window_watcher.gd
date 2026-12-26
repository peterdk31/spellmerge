extends Sprite2D
## The wizard's shadow in one lit window's light on the castle gardens' lawn (docs/milestones/castle-gardens.md,
## "He is watching"; `window_watcher.gdshader`): he stands at the glass looking out, and now and then, seldom and
## slowly, he turns his head, leans closer, or walks off and leaves the window empty a while.
##
## **A boss's fight in his room** (`heed`): he comes to the glass as its boss wakes and stays to watch it, looking aside
## or leaning closer but never strolling off; while its boss lies hidden he is gone, and his window empty. In a
## window he only `comes_to_fights` in, he is not there before the first.
##
## Laid over the window's picture by `window_watchers.gd`, which steps it and tells him of the fight. Drawing only:
## its dice are its own, it reads nothing of the game and nothing reads it. **Smooth** (docs/STYLE.md, "Smooth"):
## each act eases in from how he stands and out to it again, he comes back only from outside the frame, and a call
## takes him from however he stands just then, at the speed he has (`_walk`).

const SHADER: Shader = preload("res://gameplay/feel/window_watcher.gdshader")

## What he does: nothing, looks aside, leans to the glass, or walks off and comes back.
enum Act { STAND, TURN, LEAN, LEAVE }
## What a boss in his room does: there is none, it fights, or it lies hidden.
enum Fight { NONE, ON, HIDDEN }

## How long an act takes to begin (x), how long it lasts at the least (y) and the most (z), and how long it takes to
## end (w; seconds).
const TIMES: Dictionary[Act, Vector4] = {
	Act.TURN: Vector4(1.8, 2.5, 6.0, 2.2),
	Act.LEAN: Vector4(3.6, 3.0, 5.0, 3.0),
	Act.LEAVE: Vector4(5.5, 14.0, 28.0, 6.0),
}
## How often each is what he does next (shares of 1).
const SHARES: Dictionary[Act, float] = {Act.TURN: 0.5, Act.LEAN: 0.28, Act.LEAVE: 0.22}
## How long he stands before his first act, and between two (seconds, least and most).
const FIRST: Vector2 = Vector2(7.0, 18.0)
const BETWEEN: Vector2 = Vector2(12.0, 28.0)
## How far he walks to be out of the window, staff and all (the great window's units).
const OUT: float = 132.0
## How long he takes to look the way he is about to walk, and to look back out once he has come (seconds).
const LOOK: float = 1.4
## His breath: how far (the great window's units) and how fast (radians a second).
const BREATH: float = 0.7
const BREATH_RATE: float = 0.55
## Called to a fight or away from it, how quickly he walks out, walks in, and turns or straightens up (a second: the
## rate his way to where he is going dies away at; out of sight in about 1.2 s, at the glass in about 2).
const WALKS: float = 2.2
const TURNS: float = 2.4
## How long his window stays empty once the boss lies hidden no more (seconds).
const LINGERS: float = 0.7
## Nearer the middle than this (the great window's units) he looks out again, not where he walks.
const ARRIVES: float = 30.0
## He has come once he is so near to how he stands: a share of a turn or a lean, and the great window's units. What
## is left then dies away as he goes on (`_left`), and is nothing under NOTHING.
const THERE: float = 0.15
const THERE_ASIDE: float = 8.0
const NOTHING: float = 0.001
## A frame longer than this counts as this: a hitch is not a jump.
const LONGEST: float = 0.1
## The fastest his own acts change how he stands (turn, lean, aside a second).
const FASTEST: Vector3 = Vector3(1.5, 1.5, OUT)

## What he does now, how far into it he is, how long it lasts at its height (seconds), and which way (-1 west,
## 1 east; walking back, the side he comes from).
var act: Act = Act.STAND
var into: float = 0.0
var held: float = 0.0
var way: float = 1.0
## How he stands: what the shader is given.
var turn: float = 0.0
var lean: float = 0.0
var aside: float = 0.0
var breath: float = 0.0
## The fight he heeds.
var fight: Fight = Fight.NONE

var _dice: RandomNumberGenerator = RandomNumberGenerator.new()
var _clock: float = 0.0
var _paint: ShaderMaterial = ShaderMaterial.new()
## Called: he walks (`_walk`), not his acts. Whether he is to be out of the window, on which side, and for how much
## longer once nothing hides.
var _called: bool = false
var _out: bool = false
var _side: float = 1.0
var _lingers: float = 0.0
## How fast his turn, his lean and his way aside change (a second), so a call takes them over as they are.
var _pace: Vector3 = Vector3.ZERO
## What was left of his way as he came (turn, lean, aside), and how fast it changes: it dies away under his acts.
var _left: Vector3 = Vector3.ZERO
var _left_pace: Vector3 = Vector3.ZERO


func _init() -> void:
	_paint.shader = SHADER
	material = _paint
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	held = _dice.randf_range(FIRST.x, FIRST.y)


## Stands in the light of `window`, over its picture.
func stand_in(window: Sprite2D) -> void:
	texture = window.texture
	position = window.position
	scale = window.scale
	_paint.set_shader_parameter(&"picture", texture.get_size())


## The same nights again (a test, a film).
func begin_again(dice_seed: int) -> void:
	_dice.seed = dice_seed
	_rest(FIRST)


## He only comes to this window for a fight: he is out of it until the first starts.
func comes_to_fights() -> void:
	_call(true)
	aside = _side * OUT
	_pace = Vector3.ZERO


## Whether he has yet to come for his first fight.
func awaits_fight() -> bool:
	return _called and _out and fight == Fight.NONE and _lingers <= 0.0


## The boss of his room does `next` now.
func heed(next: Fight) -> void:
	if next == fight:
		return
	var was: Fight = fight
	fight = next
	if next == Fight.HIDDEN:
		_call(true)
	elif was == Fight.HIDDEN:
		_lingers = LINGERS
	elif next == Fight.ON:
		_call(false)


## Whether nothing of him is to be seen in the window.
func is_out() -> bool:
	return absf(aside) > OUT * 0.76


## Does `next` now, `side` (-1 west, 1 east), `lasting` seconds at its height.
func begin(next: Act, side: float, lasting: float) -> void:
	act = next
	way = side
	held = lasting
	into = 0.0


## `delta` seconds on.
func step(delta: float) -> void:
	delta = minf(delta, LONGEST)
	_clock += delta
	into += delta
	breath = BREATH * sin(_clock * BREATH_RATE)
	if _called:
		_walk(delta)
		return
	var was := Vector3(turn, lean, aside)
	turn = 0.0
	lean = 0.0
	aside = 0.0
	if act == Act.STAND:
		if into >= held:
			_choose()
	elif into >= TIMES[act].x + held + TIMES[act].w:
		_rest(BETWEEN)
	else:
		_pose()
	if _left != Vector3.ZERO:
		_settle(delta)
	if delta > 0.0:
		_pace = (Vector3(turn, lean, aside) - was) / delta
		# (Out of sight he may change sides in one frame, and look the other way: that is no speed.)
		_pace = _pace.clamp(-FASTEST, FASTEST)


## Hands the shader how he stands.
func show_pose() -> void:
	_paint.set_shader_parameter(&"turn", turn)
	_paint.set_shader_parameter(&"lean", lean)
	_paint.set_shader_parameter(&"aside", aside)
	_paint.set_shader_parameter(&"breath", breath)


## Called out of the window, or to it.
func _call(out: bool) -> void:
	_called = true
	_out = out
	_lingers = 0.0
	_left = Vector3.ZERO
	# Half out already, he goes on the way he was going.
	if absf(aside) > ARRIVES:
		_side = signf(aside)
	elif out:
		_side = -1.0 if _dice.randf() < 0.5 else 1.0


## `delta` seconds of his way out of the window or back to the glass, from wherever he is.
func _walk(delta: float) -> void:
	if _lingers > 0.0:
		_lingers -= delta
		if _lingers <= 0.0:
			_out = false
			if is_out() and _dice.randf() < 0.5:
				# He comes back by the other side; nobody sees him cross.
				aside = -aside
				_pace.z = -_pace.z
	var looks: float = 0.0
	if _out:
		looks = _side
	elif absf(aside) > ARRIVES:
		looks = -signf(aside)
	var turned: Vector2 = _eased(turn, _pace.x, looks, TURNS, delta)
	var leant: Vector2 = _eased(lean, _pace.y, 0.0, TURNS, delta)
	var walked: Vector2 = _eased(aside, _pace.z, _side * OUT if _out else 0.0, WALKS, delta)
	turn = turned.x
	lean = leant.x
	aside = walked.x
	_pace = Vector3(turned.y, leant.y, walked.y)
	if not _out and absf(turn) < THERE and absf(lean) < THERE and absf(aside) < THERE_ASIDE:
		_arrive()


## At the glass: to a fight he leans closer first, else he stands there as ever.
func _arrive() -> void:
	_called = false
	_left = Vector3(turn, lean, aside)
	_left_pace = _pace
	if fight == Fight.ON:
		begin(Act.LEAN, 1.0, _dice.randf_range(TIMES[Act.LEAN].y, TIMES[Act.LEAN].z))
	else:
		_rest(BETWEEN)


## What is left of his way dies away, `delta` seconds on, on top of what he does.
func _settle(delta: float) -> void:
	var turned: Vector2 = _eased(_left.x, _left_pace.x, 0.0, TURNS, delta)
	var leant: Vector2 = _eased(_left.y, _left_pace.y, 0.0, TURNS, delta)
	var walked: Vector2 = _eased(_left.z, _left_pace.z, 0.0, WALKS, delta)
	_left = Vector3(turned.x, leant.x, walked.x)
	_left_pace = Vector3(turned.y, leant.y, walked.y)
	if _left.length_squared() < NOTHING * NOTHING:
		_left = Vector3.ZERO
	turn += _left.x
	lean += _left.y
	aside += _left.z


## `value`, changing by `pace` a second, `delta` seconds on its way to `goal`, and its pace then: it sets off gently,
## arrives gently at the rate `quick`, and never swings past (a critically damped spring).
static func _eased(value: float, pace: float, goal: float, quick: float, delta: float) -> Vector2:
	var off: float = value - goal
	var push: float = (pace + quick * off) * delta
	var left: float = exp(-quick * delta)
	return Vector2(goal + (off + push) * left, (pace - quick * push) * left)


## How he stands `into` his act.
func _pose() -> void:
	var begins: float = TIMES[act].x
	var ends: float = TIMES[act].w
	var left: float = begins + held + ends - into
	var share: float = minf(smoothstep(0.0, begins, into), smoothstep(0.0, ends, left))
	match act:
		Act.TURN:
			turn = way * share
		Act.LEAN:
			lean = share
		Act.LEAVE:
			if into < begins + held * 0.5:
				aside = way * OUT * smoothstep(LOOK * 0.5, begins, into)
				turn = way * smoothstep(0.0, LOOK, into)
			else:
				# Back from either side, looking where he goes until he stands.
				var from: float = way * _back()
				aside = from * OUT * smoothstep(LOOK * 0.5, ends, left)
				turn = -signf(from) * smoothstep(0.0, LOOK, left)


## Whether he comes back from the side he left by (1) or the other (-1): by how long he is away, so it is
## settled as he goes.
func _back() -> float:
	return 1.0 if fmod(held, 1.0) < 0.5 else -1.0


func _choose() -> void:
	var roll: float = _dice.randf()
	var next: Act = Act.TURN
	for each: Act in SHARES:
		next = each
		roll -= SHARES[each]
		if roll < 0.0:
			break
	if next == Act.LEAVE and fight != Fight.NONE:
		# (An empty window in a fight means one thing.)
		next = Act.LEAN
	begin(next, -1.0 if _dice.randf() < 0.5 else 1.0, _dice.randf_range(TIMES[next].y, TIMES[next].z))


func _rest(range_of: Vector2) -> void:
	begin(Act.STAND, 1.0, _dice.randf_range(range_of.x, range_of.y))
