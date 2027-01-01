class_name SmithFigure
extends Node2D
## The Staffsmith himself, drawn beside his anvil (docs/milestones/staffsmith.md, "Who he is"; his strips:
## content/props/staffsmith, drawn by tools/staffsmith_art.py). `SmithLooks` stands him among the bodies of the world, so who is before
## him is over him, and tells him what to do: hold a staff (`hold`), hit it with his forehead (`strike`), show the card
## that went in (`show_card`), say a line (`say`).
##
## **Smooth** (docs/STYLE.md): each strip ends where the next begins: at rest he breathes and now and then rubs his
## plaster; he reaches for the staff laid before him and holds it; a knock or a blow starts and ends there, and a hard blow
## leaves him dazed a moment. The staff, the card's glow, the sparks and the words ease in and out. View only, stepped by Feel.

const VIEW_ONLY: bool = true
const DETAIL: float = 2.0
## A frame's size and his foot in it, in world units (tools/staffsmith_art.py: HIGH, GROUND, NARROW, WIDE).
const HIGH: float = 67.0
const GROUND: float = 2.0
const NARROW: Vector2 = Vector2(21.0, 19.0)
const WIDE: Vector2 = Vector2(53.0, 29.0)
## Where a staff lies on the anvil (its grip) and where his forehead comes down on it, from his foot.
const LAID: Vector2 = Vector2(-18.0, -26.0)
const HIT: Vector2 = Vector2(-35.0, -26.0)
const HEAD: Vector2 = Vector2(0.0, -58.0)
## A head sheet's frame (world units), the grip in it, and the column that points left (content/wizard/README.md).
const SHEET: float = 48.0
const GRIP: Vector2 = Vector2(24.0, 27.0)
const LEFT: int = 8
## How long a staff takes to be laid down or taken up, and from how high (seconds, world units).
const LAYS: float = 0.18
const LAID_FROM: float = 8.0
## Between two rubs of his plaster (seconds).
const RUBS_EVERY: float = 7.0
## The share of a slow strip's frame over which it cross-fades into the next.
const BLEND: float = 0.5
## The card that went in: how long it glows, how long until it is seen in the glow, how long it comes and goes, its side.
const GLOWS: float = 3.2
const CARD_AFTER: float = 0.45
const CARD_FADES: float = 0.4
## The card before it goes quicker; how fast the light comes (seconds), and the heat of the hit comes and cools.
const CARD_GIVES_WAY: float = 0.12
const LIGHT_COMES: float = 0.08
const HEAT_COMES: float = 0.05
const COOLS: float = 0.8
const CARD: float = 12.0
## The light round it: how wide, and of how many rings.
const LIGHT: float = 15.0
const RINGS: int = 12
const WARM: Color = Color("ffa23c")
const HOT: Color = Color("fff3a6")
## Sparks of a hit: how many of a blow and of a knock, how long they fly (seconds), how fast, and how they fall.
const SPARKS: int = 16
const KNOCK_SPARKS: int = 7
const SPARK_SECONDS: float = 0.55
const SPARK_SPEED: float = 95.0
const SPARK_FALL: float = 260.0
## The sparks that go round his head while he is dazed.
const STARS: int = 3
const STARS_ROUND: Vector2 = Vector2(13.0, 3.5)
## From the start of a blow until he is upright again (seconds): a line about it waits so long.
const BLOW_SECONDS: float = 1.0
## What he is in the middle of goes so much quicker when something is asked of him.
const HURRIES: float = 3.0
## How long the sparks round his head take to come and go (seconds).
const STARS_FADE: float = 0.2
const LINE_SECONDS: float = 3.2
const LINE_FADE: float = 0.15
const FONT_SIZE: int = 8
const BLOW_CUE: StringName = &"staffsmith_blow"
const KNOCK_CUE: StringName = &"staffsmith_knock"
const TALK_CUE: StringName = &"guide_talk"

enum Clip { REST, RUB, REACH, READY, KNOCK, BLOW, DAZE, LET_GO }


## One strip: its picture, how long each of its frames shows, and the frame with his forehead on the staff.
class Strip:
	var art: Texture2D
	var seconds: PackedFloat32Array
	var reach: Vector2
	var hits: int
	var flows: bool
	var backward: bool

	func _init(a: Texture2D, s: PackedFloat32Array, r: Vector2, h: int = -1, f: bool = false, b: bool = false) -> void:
		art = a
		seconds = s
		reach = r
		hits = h
		flows = f
		backward = b


## Plays a cue: (cue, at). Feel's.
var play_cue: Callable = Callable()
var _strips: Dictionary[Clip, Strip] = {}
var _clip: Clip = Clip.REST
var _frame: int = 0
var _frame_for: float = 0.0
var _rested: float = 0.0
## The staff to lie there (null: none), the one drawn, and how far it is down (0 to 1).
var _wanted: Texture2D = null
var _staff: Texture2D = null
var _down: float = 0.0
## A strike asked for and not begun: hard or not.
var _due: bool = false
var _due_hard: bool = false
## The card that is shown and the next one (null: none), and seconds since his last hit (-1: none that still glows).
var _card: Texture2D = null
var _next_card: Texture2D = null
var _since_hit: float = -1.0
## How far each has come, 0 to 1: the light where he hit, its heat, the card, and the sparks round his head.
var _light: float = 0.0
var _heat: float = 0.0
var _shown: float = 0.0
var _stars: float = 0.0
var _round: float = 0.0
var _sparks: int = 0
var _sparks_for: float = SPARK_SECONDS
var _line: String = ""
var _line_for: float = 0.0
## The line to come, and in how many seconds.
var _next_line: String = ""
var _next_in: float = 0.0
## Over the bodies: what glows, flies and is said.
var _over: Node2D = Node2D.new()


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_over.z_index = 1
	_over.draw.connect(_draw_over)
	add_child(_over)
	_strips = {
		Clip.REST: Strip.new(preload("res://content/props/staffsmith/rest@2x.png"), _even(8, 0.28), NARROW, -1, true),
		Clip.RUB: Strip.new(preload("res://content/props/staffsmith/scratch@2x.png"), [0.08, 0.09, 0.1, 0.13, 0.13, 0.2, 0.1, 0.09], NARROW),
		Clip.REACH: Strip.new(preload("res://content/props/staffsmith/reach@2x.png"), _even(4, 0.05), NARROW),
		Clip.READY: Strip.new(preload("res://content/props/staffsmith/ready@2x.png"), _even(8, 0.24), NARROW, -1, true),
		Clip.KNOCK: Strip.new(preload("res://content/props/staffsmith/tap@2x.png"), [0.06, 0.1, 0.04, 0.09, 0.06, 0.06, 0.06], WIDE, 3),
		Clip.BLOW: Strip.new(preload("res://content/props/staffsmith/blow@2x.png"), [0.07, 0.07, 0.08, 0.2, 0.035, 0.03, 0.11, 0.05, 0.12, 0.1, 0.09, 0.08], WIDE, 6),
		Clip.DAZE: Strip.new(preload("res://content/props/staffsmith/daze@2x.png"), _even(10, 0.13), NARROW, -1, true),
		Clip.LET_GO: Strip.new(preload("res://content/props/staffsmith/reach@2x.png"), _even(4, 0.05), NARROW, -1, false, true),
	}


static func _even(count: int, seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(count)
	out.fill(seconds)
	return out


## What he does now, the staff that lies there, the card shown and the line said (tests).
func clip() -> Clip:
	return _clip


func staff() -> Texture2D:
	return _staff


func card() -> Texture2D:
	return _card if _since_hit >= 0.0 else null


func line() -> String:
	return _line


## The staff whose head sheet is `head` lies before him (null: none).
func hold(head: Texture2D) -> void:
	_wanted = head


## He hits it with his forehead: lightly, or `hard` and is dazed by it. Asked again before the blow is over, he hits once more.
func strike(hard: bool) -> void:
	_due_hard = hard or (_due and _due_hard)
	_due = true


## What went in: it comes out of the glow of his next hit, or of the last one where he has hit already; the card before it
## gives way.
func show_card(icon: Texture2D) -> void:
	_next_card = icon


## He says `words`, `after` seconds from now, once what he is saying has faded.
func say(words: String, after: float = 0.0) -> void:
	_next_line = words
	_next_in = after


func step(delta: float) -> void:
	_step_staff(delta)
	_step_clip(delta)
	_step_glow(delta)
	_step_line(delta)
	_sparks_for = minf(_sparks_for + delta, SPARK_SECONDS)
	_stars = move_toward(_stars, 1.0 if _clip == Clip.DAZE and not _due else 0.0, delta / STARS_FADE)
	_round = fmod(_round + delta * 1.5, 1.0) if _stars > 0.0 else 0.0
	queue_redraw()
	_over.queue_redraw()


## Each of them eases to where it should be from where it is, so a hit on top of a hit never jumps.
func _step_glow(delta: float) -> void:
	if _since_hit >= 0.0:
		_since_hit += delta
	# The wood that glows goes with the staff.
	var glows: bool = _staff != null and _since_hit >= 0.0 and _since_hit < GLOWS - CARD_FADES
	_light = move_toward(_light, 1.0 if glows else 0.0, delta / (LIGHT_COMES if glows else CARD_FADES))
	var hot: bool = glows and _since_hit < 0.1
	_heat = move_toward(_heat, 1.0 if hot else 0.0, delta / (HEAT_COMES if hot else COOLS))
	if _next_card != null and _shown <= 0.0 and not _comes_down():
		_card = _next_card
		_next_card = null
	var shows: bool = glows and _card != null and _next_card == null and _since_hit >= CARD_AFTER
	_shown = move_toward(_shown, 1.0 if shows else 0.0, delta / (CARD_GIVES_WAY if _next_card != null else CARD_FADES))
	if _since_hit >= GLOWS and _shown <= 0.0 and _light <= 0.0:
		_since_hit = -1.0
		_card = null


func _step_line(delta: float) -> void:
	_line_for += delta
	if _line != "" and _line_for >= LINE_SECONDS:
		_line = ""
	if _next_line == "":
		return
	_next_in -= delta
	if _next_in > 0.0:
		return
	if _line != "":
		# Out the way it came: as far on as it is come in, or from where it stands whole.
		_line_for = maxf(_line_for, LINE_SECONDS - minf(_line_for, LINE_FADE))
		return
	_line = _next_line
	_next_line = ""
	_line_for = 0.0
	_cue(TALK_CUE, HEAD)


## A strike is asked for, or begun and his forehead not down yet.
func _comes_down() -> bool:
	return _due or (_strips[_clip].hits >= 0 and _frame < _strips[_clip].hits)


## One taken up before the next is laid down; none goes from under his forehead.
func _step_staff(delta: float) -> void:
	if _clip in [Clip.KNOCK, Clip.BLOW] or (_due and _wanted == null):
		return
	if _staff != _wanted:
		_down = move_toward(_down, 0.0, delta / LAYS)
		if _down <= 0.0:
			_staff = _wanted
	elif _staff != null:
		_down = move_toward(_down, 1.0, delta / LAYS)


func _step_clip(delta: float) -> void:
	_rested = _rested + delta if _clip == Clip.REST else 0.0
	var next: Clip = _interrupts()
	if next != _clip:
		_play(next)
		return
	_frame_for += delta * (HURRIES if _clip in [Clip.RUB, Clip.DAZE] and (_due or _wanted != null and _clip == Clip.RUB) else 1.0)
	while _frame_for >= _strips[_clip].seconds[_frame]:
		_frame_for -= _strips[_clip].seconds[_frame]
		_frame += 1
		if _frame >= _strips[_clip].seconds.size():
			var left: float = _frame_for
			_play(_after())
			_frame_for = left
		if _frame == _strips[_clip].hits:
			_land()


## What he leaves a slow strip for, at once. A rub and a daze he ends first, in a hurry.
func _interrupts() -> Clip:
	match _clip:
		Clip.REST:
			if _wanted != null or _due:
				return Clip.REACH
			if _rested >= RUBS_EVERY:
				return Clip.RUB
		Clip.READY:
			# The staff that was paid for is laid down first.
			if _due and (_wanted == null or (_staff == _wanted and _down >= 1.0)):
				var hard: bool = _due_hard
				_due = false
				_due_hard = false
				return Clip.BLOW if hard else Clip.KNOCK
			if not _due and _wanted == null:
				return Clip.LET_GO
	return _clip


func _after() -> Clip:
	match _clip:
		Clip.REACH, Clip.KNOCK, Clip.DAZE, Clip.READY:
			return Clip.READY
		Clip.BLOW:
			return Clip.DAZE
	return Clip.REST


func _play(next: Clip) -> void:
	_clip = next
	_frame = 0
	_frame_for = 0.0


func _land() -> void:
	var hard: bool = _clip == Clip.BLOW
	_since_hit = 0.0
	_sparks = SPARKS if hard else KNOCK_SPARKS
	_sparks_for = 0.0
	_cue(BLOW_CUE if hard else KNOCK_CUE, HIT)


func _cue(cue: StringName, at: Vector2) -> void:
	if play_cue.is_valid():
		play_cue.call(cue, position + at)


func _draw() -> void:
	if _staff != null and _down > 0.0:
		var on: float = smoothstep(0.0, 1.0, _down)
		var detail: float = float(ArtDetail.of(_staff))
		var box := Rect2(LAID - GRIP - Vector2(0.0, LAID_FROM * (1.0 - on)), Vector2(SHEET, SHEET))
		draw_texture_rect_region(_staff, box, Rect2(Vector2(LEFT, 0) * SHEET * detail, Vector2(SHEET, SHEET) * detail), Color(1.0, 1.0, 1.0, on))
	var strip: Strip = _strips[_clip]
	_draw_frame(strip, _frame, 1.0)
	if strip.flows:
		var gone: float = _frame_for / strip.seconds[_frame]
		if gone > 1.0 - BLEND:
			_draw_frame(strip, (_frame + 1) % strip.seconds.size(), smoothstep(1.0 - BLEND, 1.0, gone))


func _draw_frame(strip: Strip, frame: int, alpha: float) -> void:
	var size := Vector2(strip.reach.x + strip.reach.y, HIGH)
	var at: int = strip.seconds.size() - 1 - frame if strip.backward else frame
	draw_texture_rect_region(strip.art, Rect2(Vector2(-strip.reach.x, GROUND - HIGH), size), Rect2(Vector2(size.x * at, 0.0) * DETAIL, size * DETAIL), Color(1.0, 1.0, 1.0, alpha))


func _draw_over() -> void:
	if _light > 0.0 or _shown > 0.0:
		_draw_card()
	if _sparks_for < SPARK_SECONDS:
		_draw_sparks()
	if _stars > 0.0:
		_draw_stars()
	var fade: float = clampf(minf(_line_for, LINE_SECONDS - _line_for) / LINE_FADE, 0.0, 1.0)
	FolkSpeech.draw(_over, _line, HEAD + Vector2(0.0, -11.0), fade, FONT_SIZE)


## Where he hit, the wood glows; out of the glow comes the card's icon, which sinks back into it.
func _draw_card() -> void:
	var come: float = smoothstep(0.0, 1.0, _light)
	for ring in RINGS:
		# Each a little smaller over the last, so the light falls off evenly.
		var wide: float = LIGHT * (0.75 + 0.25 * _heat) * (1.0 - float(ring) / float(RINGS))
		_over.draw_circle(HIT, wide, Color(WARM.lerp(HOT, _heat * 0.7), 0.55 * come / float(RINGS)), true, -1.0, true)
	var shown: float = smoothstep(0.0, 1.0, _shown)
	if _card != null and shown > 0.0:
		var side: float = CARD * (0.6 + 0.4 * shown)
		var at: Vector2 = HIT - Vector2(0.0, 5.0 * shown + 0.7 * sin(_since_hit * 3.0) * shown)
		_over.draw_texture_rect(_card, Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), false, Color(1.0, 1.0, 1.0, shown))


func _draw_sparks() -> void:
	var t: float = _sparks_for
	var side: float = 1.5 * (1.0 - t / SPARK_SECONDS) + 0.5
	for spark in _sparks:
		# Each its own way out, up and to the sides, by its number.
		var angle: float = -PI * (float(spark) + 0.5) / float(_sparks)
		var speed: float = SPARK_SPEED * (0.55 + 0.45 * absf(sin(float(spark) * 2.4)))
		var at: Vector2 = HIT + Vector2(cos(angle), sin(angle)) * speed * t + Vector2(0.0, 0.5 * SPARK_FALL * t * t)
		_over.draw_rect(Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), Color(HOT if spark % 2 == 0 else WARM, 1.0 - t / SPARK_SECONDS))


func _draw_stars() -> void:
	var on: float = smoothstep(0.0, 1.0, _stars)
	for star in STARS:
		var angle: float = TAU * (_round + float(star) / float(STARS))
		var at: Vector2 = HEAD + Vector2(0.0, -5.0) + Vector2(cos(angle), sin(angle)) * STARS_ROUND
		_over.draw_rect(Rect2(at - Vector2(1.5, 0.5), Vector2(3.0, 1.0)), Color(HOT, on))
		_over.draw_rect(Rect2(at - Vector2(0.5, 1.5), Vector2(1.0, 3.0)), Color(HOT, on))
