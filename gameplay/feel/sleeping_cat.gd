extends "res://gameplay/feel/room_creature.gd"
## The cat asleep on the library's top shelf (docs/milestones/wizards-castle.md, CS4b): it breathes, its tail hangs down
## and swings, and an ear twitches: now and then by itself, and whenever it gets loud. It does not wake: after a blast one eye opens, sees nobody worth it, and shuts. Its art is the
## room's (content/rooms/castle/decals/sleeping_cat.tscn): `Body`, `Eye`, `Ear`, `EarFar` and a `Tail` of links, each hung from
## the one before. View only: its dice are its own.

## The group its scene's root is in, and its parts.
const GROUP: StringName = &"sleeping_cat"
const BODY: NodePath = ^"Body"
const EARS: Array[NodePath] = [^"Ear", ^"EarFar"]
const EYE: NodePath = ^"Eye"
const TAIL: NodePath = ^"Tail"
## Seconds a breath takes, and how much higher it lies when it is in.
const BREATH: float = 3.8
const RISES: float = 0.035
## The tail's swing: seconds, how far each link turns against the one before (radians), how much later, how it curls up
## toward its tip, and how much faster it swings while it is cross about a noise.
const SWING: float = 5.2
const TURNS: float = 0.075
const LATER: float = 0.45
const CURLS: float = 0.06
const CROSS: float = 1.2
## Seconds between two twitches of an ear by itself (least, most), how long one takes, how far it turns (radians), and how
## loud it has to get (0 to 1).
const TWITCHES: Vector2 = Vector2(5.0, 13.0)
const TWITCH: float = 0.42
const FLICKS: float = 0.5
const LOUD: float = 0.12
## Its eye after a noise: seconds before it opens, how long it stays open, and how long it takes to open or shut.
const OPENS_IN: float = 0.35
const LOOKS_FOR: float = 1.8
const LID: float = 0.3

## Its sounds: it purrs with every so many breaths, and says what it thinks of a noise: as its eye opens, or
## as soon after as the noise lets it be heard, while it still looks.
const PURR: StringName = &"amb_castle_purr"
const PURRS_EVERY: int = 3
const GRUMBLE: StringName = &"amb_castle_mrr"

## How far through its twitch each ear is (0 to 1; 1: still).
var twitched: PackedFloat32Array = [1.0, 1.0]

var _body: Node2D = null
var _eye: Node2D = null
var _eye_high: float = 1.0
var _eye_rest: float = 0.0
## Seconds since the noise its eye opens for.
var _woken: float = INF
var _ears: Array[Node2D] = []
var _ear_turns: PackedFloat32Array = PackedFloat32Array()
var _ear_rests: PackedVector2Array = PackedVector2Array()
var _links: Array[Node2D] = []
var _high: float = 1.0
var _clock: float = 0.0
var _swung: float = 0.0
var _crossness: float = 0.0
var _twitches_in: float = 0.0
var _heard: bool = false
var _grumbles: bool = false
var _breaths: int = 0
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()


## Takes hold of the art under `node`; false when a part is missing.
func take(node: Node2D) -> bool:
	_body = node.get_node_or_null(BODY) as Node2D
	_eye = node.get_node_or_null(EYE) as Node2D
	if _body == null or _eye == null or not node.has_node(TAIL):
		return false
	_high = _body.scale.y
	_eye_high = _eye.scale.y
	_eye_rest = _eye.position.y
	for path in EARS:
		var ear := node.get_node_or_null(path) as Node2D
		if ear == null:
			return false
		_ears.append(ear)
		_ear_turns.append(ear.rotation)
		_ear_rests.append(ear.position)
	var link: Node = node.get_node(TAIL)
	while link.get_child_count() > 0:
		link = link.get_child(0)
		_links.append(link as Node2D)
	_twitches_in = _dice.randf_range(TWITCHES.x, TWITCHES.y)
	return true


## `delta` seconds on; `loud`: how loud it is where it lies (0 to 1).
func step(delta: float, loud: float) -> void:
	delta = clampf(delta, 0.0, LONGEST)
	_clock += delta
	_purr()
	_twitches_in -= delta
	_woken += delta
	var hears: bool = loud > LOUD
	if hears and not _heard:
		_twitch(0)
		_twitch(1)
		_crossness = 1.0
		if _woken > OPENS_IN + LOOKS_FOR + LID:
			_woken = 0.0
			_grumbles = true
	elif _twitches_in <= 0.0:
		_twitch(_dice.randi_range(0, 1))
	_heard = hears
	if _grumbles and _woken >= OPENS_IN:
		_grumbles = not _say(GRUMBLE, _body) and _woken < OPENS_IN + LOOKS_FOR
	_crossness = move_toward(_crossness, 0.0, delta / 6.0)
	_breathe()
	for i in _ears.size():
		twitched[i] = minf(twitched[i] + delta / TWITCH, 1.0)
		var flick: float = sin(twitched[i] * PI * 3.0) * (1.0 - twitched[i])
		_ears[i].rotation = _ear_turns[i] + flick * FLICKS * (1.0 if i == 0 else -1.0)
	# It swings faster for a while when it is cross, never from one place to another at once.
	_swung += delta / SWING * (1.0 + _crossness * CROSS)
	for i in _links.size():
		var wave: float = sin(_swung * TAU - i * LATER)
		_links[i].rotation = wave * TURNS * (0.5 + 0.12 * i) + CURLS * maxf(0.0, i - 5.0)


## With every PURRS_EVERYth breath in; not while it is cross.
func _purr() -> void:
	var breaths: int = floori(_clock / BREATH)
	if breaths != _breaths:
		_breaths = breaths
		if breaths % PURRS_EVERY == 0 and _crossness == 0.0:
			_say(PURR, _body)


## An ear flicks, unless it does already.
func _twitch(ear: int) -> void:
	_twitches_in = _dice.randf_range(TWITCHES.x, TWITCHES.y)
	if twitched[ear] >= 1.0:
		twitched[ear] = 0.0


## Its back rises and sinks; its ears go with its head.
func _breathe() -> void:
	var breath: float = 0.5 - 0.5 * cos(_clock * TAU / BREATH)
	_body.scale.y = _high * (1.0 + RISES * breath)
	for i in _ears.size():
		_ears[i].position.y = _ear_rests[i].y * (1.0 + RISES * breath)
	_eye.position.y = _eye_rest * (1.0 + RISES * breath)
	var open: float = open_after(_woken)
	_eye.scale.y = _eye_high * open
	# (A node takes no scale of nothing.)
	_eye.visible = open > 0.0


## How far open its eye is `since` seconds after a noise (0: shut, to 1).
static func open_after(since: float) -> float:
	return smoothstep(0.0, 1.0, clampf(minf(since - OPENS_IN, OPENS_IN + LOOKS_FOR + LID - since) / LID, 0.0, 1.0))
