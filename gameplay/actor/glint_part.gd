class_name GlintPart
extends BodyPart
## Small steel glints that run over the points of a body as it rings (`LyingPose.ringing`: a rake's tines after its
## blow): each flashes up in its turn and is gone. It has no art.
##
## Drawn only, as every part.

## The points, in px from its place, how big a glint is (px) and what colour.
@export var tips: PackedVector2Array = PackedVector2Array()
@export var big: float = 7.0
@export var colour: Color = Color(0.957, 0.945, 0.918)
## How often each flashes (a second).
@export var rate: float = 5.5

var _ringing: float = 0.0
var _time: float = 0.0


func show_pose(body: BodyPose) -> void:
	var ringing: float = body.lying.ringing() if body.lying != null else 0.0
	if ringing > 0.0 or _ringing > 0.0:
		queue_redraw()
	_ringing = ringing
	_time = body.time


func _draw() -> void:
	if _ringing <= 0.0:
		return
	for n in tips.size():
		# (No two at once: each its share of the beat on.)
		var beat: float = fposmod(_time * rate + float(n * 5 % tips.size()) / float(tips.size()), 1.0)
		var size: float = roundf(big * _ringing * sin(minf(beat * 2.5, 1.0) * PI) * 2.0) * 0.5
		if size < 1.0:
			continue
		draw_rect(Rect2(tips[n] - Vector2(size, 0.5), Vector2(size * 2.0, 1.0)), colour)
		draw_rect(Rect2(tips[n] - Vector2(0.5, size), Vector2(1.0, size * 2.0)), colour)
		draw_rect(Rect2(tips[n] - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), colour)
