extends Sprite2D
## The wizard's shadow in one lit window's light on the castle gardens' lawn (docs/milestones/castle-gardens.md,
## "He is watching"; `window_watcher.gdshader`): he stands at the glass looking out, and now and then, seldom and
## slowly, he turns his head, leans closer, or walks off and leaves the window empty a while.
##
## Laid over the window's picture by `window_watchers.gd`, which steps it. Drawing only: its dice are its own, it
## reads nothing of the game and nothing reads it. **Smooth** (docs/STYLE.md, "Smooth"): each act eases in from
## how he stands and out to it again, and he comes back only from outside the frame.

const SHADER: Shader = preload("res://gameplay/feel/window_watcher.gdshader")

## What he does: nothing, looks aside, leans to the glass, or walks off and comes back.
enum Act { STAND, TURN, LEAN, LEAVE }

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
## A frame longer than this counts as this: a hitch is not a jump.
const LONGEST: float = 0.1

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

var _dice: RandomNumberGenerator = RandomNumberGenerator.new()
var _clock: float = 0.0
var _paint: ShaderMaterial = ShaderMaterial.new()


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


## Hands the shader how he stands.
func show_pose() -> void:
	_paint.set_shader_parameter(&"turn", turn)
	_paint.set_shader_parameter(&"lean", lean)
	_paint.set_shader_parameter(&"aside", aside)
	_paint.set_shader_parameter(&"breath", breath)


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
	begin(next, -1.0 if _dice.randf() < 0.5 else 1.0, _dice.randf_range(TIMES[next].y, TIMES[next].z))


func _rest(range_of: Vector2) -> void:
	begin(Act.STAND, 1.0, _dice.randf_range(range_of.x, range_of.y))
