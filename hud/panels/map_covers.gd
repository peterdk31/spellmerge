extends RefCounted
## The open maps' cover over the prompts in the world's picture (made by `panels.gd`): a prompt whose
## words would stand over any seat's map (the peek or the large one, `map_frame_shown`) fades out, and
## in again as the map shuts or it moves off. A seat's own prompts hide under its own map as under any
## menu; these are the other seats', whose picture the map covers. Their A does what it did all the
## same: nobody waits for another player's map.
##
##     covers.bind(events)
##     covers.step(delta, layer)          # every frame, before the prompts' own steps
##     prompt.modulate.a = covers.seen(prompt)    # once the prompt is placed

const SEATS: int = 4
## How long a prompt takes to fade fully out or in, in seconds.
const FADE_SECONDS: float = 0.15

## By seat: its map's frame (screen pixels; empty: shut), and in the prompts' layer's pixels.
var _frames: Array[Rect2i] = [Rect2i(), Rect2i(), Rect2i(), Rect2i()]
var _covers: Array[Rect2] = [Rect2(), Rect2(), Rect2(), Rect2()]
var _delta: float = 0.0
## By prompt: how far it is faded in (none kept: whole).
var _seen: Dictionary[Control, float] = {}


func bind(events: EventBus) -> void:
	if events != null:
		ViewLater.hear(events.map_frame_shown, _on_map_frame_shown)


## A frame of `delta` real seconds; `layer` turns the screen's pixels into the prompts' layer's.
func step(delta: float, layer: Transform2D) -> void:
	_delta = delta
	for seat in SEATS:
		_covers[seat] = layer * Rect2(_frames[seat]) if _frames[seat].has_area() else Rect2()


## How far `prompt` is seen this frame, 0 to 1, where it stands now. Asked once a frame for each prompt shown.
func seen(prompt: Control) -> float:
	var target: float = 0.0 if _is_covered(prompt.get_rect()) else 1.0
	var now: float = move_toward(_seen.get(prompt, 1.0), target, _delta / FADE_SECONDS)
	if now >= 1.0:
		_seen.erase(prompt)
	else:
		_seen[prompt] = now
	return now


func _is_covered(at: Rect2) -> bool:
	for cover: Rect2 in _covers:
		if cover.has_area() and cover.intersects(at):
			return true
	return false


func _on_map_frame_shown(player: int, frame: Rect2i, _open: bool) -> void:
	if player >= 0 and player < SEATS:
		_frames[player] = frame
