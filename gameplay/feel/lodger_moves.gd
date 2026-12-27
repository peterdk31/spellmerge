extends RefCounted
## How a lodger of the castle's cup moves and what it says when (docs/milestones/wizards-castle.md, "Who lives in the
## cup"; content/lodgers): the one behaviour of all of them. Its room won, two eyes open in the dark of its home; it
## peeks over the rim; somebody near, it climbs out, greets, talks a while and gives; it ducks from a shot that passes, a
## blast, or somebody who comes running, and is back a moment later, wide-eyed; everybody gone, it says goodbye and sinks
## back to its rim. `lodger_show.gd` draws what this says.
##
## **Smooth:** all of it runs on springs and eased shares, from what is shown to what is wanted; nothing jumps.
##
## View only: nothing in the game reads it. What it says is picked by the run's own roll (`talk`), so every machine of a
## party hears the same; its idle glances are its own dice.

const VIEW_ONLY: bool = true

## Seconds after its room was won: its eyes open, it peeks, it may climb out.
const EYES_AT: float = 1.4
const PEEKS_AT: float = 2.5
const CLIMBS_AT: float = 3.3
## How far up it is (`rise`): down in the dark, ducked, over the rim, out.
const DOWN: float = 0.0
const DUCKED: float = 0.08
const PEEKS: float = 0.45
const OUT: float = 1.0
## How near somebody has to be for it to climb out, and how far to be gone again (world pixels, from its home's feet).
const NEAR: float = CupLodger.NEAR
const GONE: float = 128.0
## Seconds it stays ducked, and how much faster it ducks than it climbs.
const DUCKS_FOR: float = 0.85
const DUCKS_FASTER: float = 5.0
## Its spring: how hard it pulls and how much it is held back (a second).
const PULL: float = 26.0
const HELD: float = 7.6
## A line: seconds it takes to come and go, how long it stays (and more a letter), and the quiet after it.
const LINE_FADE: float = 0.25
const LINE_LEAST: float = 1.5
const LINE_A_LETTER: float = 0.05
const LINE_REST: float = 1.1
## How many lines of its talk it says before it waits longer for the next, and how long.
const TALKS_FIRST: int = 3
const TALKS_LATER: float = 9.0
## Every so many castles, one hears its hint, as the second thing it tells.
const HINT_EVERY: int = 3
const HINT_AFTER: int = 1
## Seconds between two blinks (least, most), how long one takes, and between two glances elsewhere and how long those are.
const BLINKS: Vector2 = Vector2(2.2, 6.0)
const BLINK: float = 0.22
const GLANCES: Vector2 = Vector2(5.0, 11.0)
const GLANCE: float = 0.9
const LOOKS_AT_RATE: float = 7.0

## Its own numbers (`LodgerBase`): how much and how fast it sways, how quick it is.
var lodger: LodgerBase = null
## The run's roll its lines are picked by.
var talk: int = 0
## Seconds since its room was won.
var time: float = 0.0
## As it is now: how far up (`rise`), how open its eyes are (0 to 1), where it looks (up to 1 long), how far it leans over
## (radians), how bent it is, how much longer it is stretched, and how startled (0 to 1).
var rise: float = DOWN
var open: float = 0.0
var look: Vector2 = Vector2(-0.6, 0.4)
var lean: float = 0.0
var bend: float = 0.0
var stretch: float = 0.0
var startle: float = 0.0
## The line it says (empty: none) and how much of it is seen (0 to 1).
var line: String = ""
var shown: float = 0.0
## Said once each: it speaks now, and it knocks against its home now. Its caller plays the sound and sets them back.
var speaks: bool = false
var knocks: bool = false

var _speed: float = 0.0
var _clock: float = 0.0
## Somebody stands where it would lean out: it stays at its rim and talks from there, so neither hides the other.
var _crowded: bool = false
var _near: bool = false
var _ducks: float = 0.0
var _greeted: bool = false
var _parted: bool = true
var _gives: int = 0
var _told: int = 0
var _hinted: bool = false
var _line_for: float = 0.0
var _rests: float = 0.0
var _queue: Array[String] = []
var _blinks_in: float = 2.0
var _blinked: float = 1.0
var _glances_in: float = 5.0
var _glanced: float = GLANCE
var _glance: Vector2 = Vector2.ZERO
var _was_up: float = DOWN
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(of: LodgerBase = null, its_talk: int = 0, seconds: float = 0.0) -> void:
	lodger = of if of != null else LodgerBase.new()
	talk = its_talk
	time = seconds
	if seconds >= CLIMBS_AT:
		# Restored long after: it is at its rim already.
		rise = PEEKS
		_was_up = PEEKS
		open = 1.0


## It gives somebody a gift: it says so, once for those who come together.
func give() -> void:
	if _gives > 0 and _queue.any(func(said: String) -> bool: return lodger.giving.has(said)):
		return
	if not _greeted:
		_greet()
	_queue.push_back(picked(lodger.giving, 2, _gives))
	_gives += 1
	_parted = false


## A frame `delta` long; `to`: the way from it to whoever is nearest (INF: nobody is); `alarmed`: something passes too near;
## `crowded`: somebody stands where it would lean out.
func step(delta: float, to: Vector2, alarmed: bool, crowded: bool = false) -> void:
	_crowded = crowded
	time += delta
	_clock += delta
	var far: float = to.length() if to.is_finite() else INF
	_near = far < (GONE if _near else NEAR)
	if alarmed and time > EYES_AT:
		_ducks = DUCKS_FOR
	_ducks = maxf(_ducks - delta, 0.0)
	_climb(delta)
	_look(delta, to, far)
	_talk(delta)


## `delta` seconds nobody sees it: it is as long awake as ever once somebody does.
func wait(delta: float) -> void:
	time += delta


## Its line `at` (counted on from the run's own) of `lines`; `kind` tells the kinds apart, so they do not go in step.
func picked(lines: Array[String], kind: int, at: int) -> String:
	return lines[posmod(hash(Vector2i(talk, kind)) + at, lines.size())] if not lines.is_empty() else ""


## Whether this castle's lodger drops its hint.
func has_hint() -> bool:
	return posmod(talk, HINT_EVERY) == 0


## Whether it is out and somebody is near.
func is_out() -> bool:
	return _near and rise > 0.8


func _climb(delta: float) -> void:
	var wants: float = DOWN
	if time > PEEKS_AT:
		# It stays out while it still has something to say.
		wants = OUT if time > CLIMBS_AT and not _crowded and (_near or line != "") else PEEKS
	var pull: float = PULL * lodger.quick
	if _ducks > 0.0:
		wants = DUCKED
		pull *= DUCKS_FASTER
	_speed += ((wants - rise) * pull - _speed * HELD * sqrt(pull / PULL)) * delta
	rise = clampf(rise + _speed * delta, DOWN, OUT + 0.12)
	knocks = knocks or (_was_up < 0.2) != (rise < 0.2) or (_was_up < 0.75) != (rise < 0.75)
	_was_up = rise
	startle = move_toward(startle, 1.0 if _ducks > 0.0 else 0.0, delta * (9.0 if _ducks > 0.0 else 1.1))
	var goes: float = _clock * 1.35 * lodger.sway_speed
	var says: float = shown * absf(sin(_clock * 11.0))
	bend = 0.055 * lodger.sways * sin(goes) - _speed * 0.05
	lean = 0.035 * lodger.sways * sin(goes * 0.63 + 1.0) + look.x * 0.05
	stretch = 0.012 * sin(goes * 1.9) + 0.03 * says + clampf(_speed * 0.03, -0.06, 0.08)


func _look(delta: float, to: Vector2, far: float) -> void:
	_blinks_in -= delta
	_glances_in -= delta
	_blinked += delta / BLINK
	_glanced += delta
	if _blinks_in <= 0.0:
		_blinks_in = _dice.randf_range(BLINKS.x, BLINKS.y)
		_blinked = 0.0
	if _glances_in <= 0.0:
		_glances_in = _dice.randf_range(GLANCES.x, GLANCES.y)
		_glanced = 0.0
		_glance = Vector2.from_angle(_dice.randf() * TAU) * 0.9
	var wants: Vector2 = to / maxf(far, 1.0) if far < INF else Vector2(-0.4, 0.3)
	if _glanced < GLANCE and _ducks <= 0.0:
		wants = _glance
	look = look.lerp(wants, 1.0 - exp(-LOOKS_AT_RATE * delta))
	var lids: float = clampf((time - EYES_AT) / 0.35, 0.0, 1.0)
	var blink: float = 1.0 - sin(clampf(_blinked, 0.0, 1.0) * PI)
	open = smoothstep(0.0, 1.0, lids) * lerpf(blink, 1.0, startle)


## What it says when: a line fades in, stays as long as it takes to read, and fades out; a duck takes the words from it.
func _talk(delta: float) -> void:
	if line != "":
		_line_for -= delta
		if _ducks > 0.0:
			_line_for = minf(_line_for, 0.0)
		shown = move_toward(shown, 1.0 if _line_for > 0.0 else 0.0, delta / LINE_FADE)
		if _line_for <= 0.0 and shown <= 0.0:
			line = ""
			_rests = LINE_REST if _told < TALKS_FIRST or not _queue.is_empty() else TALKS_LATER
		return
	_rests -= delta
	if _ducks > 0.0 or time < CLIMBS_AT or _near and rise < (PEEKS - 0.05 if _crowded else 0.8):
		return
	if _near and not _greeted:
		_greet()
	elif not _near and _greeted and not _parted:
		# Everybody has gone: one word after them, whatever it still wanted to say.
		_parted = true
		_queue.clear()
		_say(picked(lodger.parting, 3, 0))
		return
	if not _queue.is_empty() and _rests <= LINE_REST:
		_say(_queue.pop_front())
	elif _near and _rests <= 0.0:
		if has_hint() and not _hinted and _told >= HINT_AFTER:
			_hinted = true
			_say(picked(lodger.hint, 4, 0))
		elif _told < lodger.talk.size():
			_say(picked(lodger.talk, 1, _told))
			_told += 1


func _greet() -> void:
	_greeted = true
	_parted = false
	_queue.push_front(picked(lodger.greeting, 0, 0))


func _say(words: String) -> void:
	if words == "":
		return
	line = words
	shown = 0.0
	_line_for = LINE_LEAST + LINE_A_LETTER * words.length()
	speaks = true
