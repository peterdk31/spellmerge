extends Node2D
## Who waits on the map's road: one of the bosses, or the stray that stands for a mini boss. Not yet met it is a blot of
## ink with eyes, which blink and follow the party; beaten it is drawn from life, lying where it fell with a plaster on,
## stars going round its head. Its origin is its place on the road.

const PartsScript := preload("res://hud/panels/journey/ink/ink_parts.gd")

const BLINK_TIME: float = 0.16
const BREATH: float = 0.035
## How far its eyes go after the party, px.
const LOOKS: Vector2 = Vector2(2.0, 1.0)
const STARS: int = 3
const STARS_ROUND: Vector2 = Vector2(17.0, 5.0)

var _parts: PartsScript = null
var _figure: StringName = &""
var _beaten: bool = false
## Its own beat, so that no two do anything together.
var _beat: float = 0.0
var _time: float = 0.0
var _lids: float = 0.0
var _gaze: Vector2 = Vector2.ZERO


func stand(parts: PartsScript, figure: StringName, at: Vector2, beaten: bool, index: int) -> void:
	_parts = parts
	_figure = figure
	_beaten = beaten
	_beat = float(index) * 1.31
	position = (at + Vector2(0.0, 3.0)).round()


## As it is at `time`, the party's middle at `party`.
func show_at(time: float, party: Vector2, delta: float) -> void:
	_time = time
	var blink: float = fposmod(time + _beat, 3.1 + fposmod(_beat, 1.7)) / BLINK_TIME
	_lids = sin(PI * blink) if blink < 1.0 else 0.0
	_gaze = _gaze.lerp((party - position).normalized() * LOOKS, minf(delta * 4.0, 1.0))
	var breath: float = sin(time * 1.5 + _beat)
	# The beaten heave a sigh now and then; a blot swells and sinks.
	scale = Vector2(1.0 - BREATH * 0.4 * breath, 1.0 + BREATH * (maxf(breath, 0.0) if _beaten else breath))
	queue_redraw()


func _draw() -> void:
	if _beaten:
		_parts.draw(self, StringName(String(_figure) + "_beaten"), Vector2.ZERO)
		var middle: Vector2 = _parts.stars_of(_figure)
		for index in STARS:
			var angle: float = _time * 2.2 + _beat + TAU * float(index) / float(STARS)
			_parts.draw(self, &"star", middle + Vector2(cos(angle), sin(angle)) * STARS_ROUND, 0.0, Vector2.ONE * (0.85 + 0.2 * sin(angle)))
		return
	_parts.draw(self, StringName(String(_figure) + "_blot"), Vector2.ZERO)
	var eyes := StringName(String(_figure) + "_eyes")
	# Shut towards the eyes' own middle, not towards the foot.
	var up: float = _parts.middle_of(eyes).y
	_parts.draw(self, eyes, _gaze + Vector2(0.0, up * _lids), 0.0, Vector2(1.0, 1.0 - _lids))
