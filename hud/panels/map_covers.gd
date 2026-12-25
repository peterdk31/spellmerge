extends RefCounted
## The open maps' cover over the prompts in the world's picture (made by `panels.gd`): a prompt whose
## words would stand over any seat's map (the peek or the large one, `map_frame_shown`) fades out, and
## in again as the map shuts or it moves off; one that first shows there starts hidden. A seat's own
## prompts are gone under its large map as under any menu; these are the other seats', whose picture the
## map covers, and its own under its peek. Their A does what it did all the same: nobody waits for
## another player's map.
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
## By prompt: how far it is faded in, and the frame (`_frame`) it was last asked about.
var _seen: Dictionary[Control, float] = {}
var _asked: Dictionary[Control, int] = {}
var _frame: int = 0


func bind(events: EventBus) -> void:
	if events != null:
		ViewLater.hear(events.map_frame_shown, _on_map_frame_shown)


## A frame of `delta` real seconds; `layer` turns the screen's pixels into the prompts' layer's.
func step(delta: float, layer: Transform2D) -> void:
	_delta = delta
	_frame += 1
	for seat in SEATS:
		_covers[seat] = layer * Rect2(_frames[seat]) if _frames[seat].has_area() else Rect2()


## How far `prompt` is seen this frame, 0 to 1, where it stands now. Asked once a frame for each prompt shown.
func seen(prompt: Control) -> float:
	var target: float = 0.0 if _is_covered(prompt.get_rect()) else 1.0
	# Not shown the frame before: it starts as it is to be, and never flashes over the map.
	var shows_on: bool = _asked.get(prompt, -1) >= _frame - 1
	var now: float = move_toward(_seen[prompt], target, _delta / FADE_SECONDS) if shows_on else target
	_seen[prompt] = now
	_asked[prompt] = _frame
	return now


## `prompt` starts anew where it is next shown: hidden at once under a map, never fading out over it.
func forget(prompt: Control) -> void:
	_asked.erase(prompt)


func _is_covered(at: Rect2) -> bool:
	for cover: Rect2 in _covers:
		if cover.has_area() and cover.intersects(at):
			return true
	return false


func _on_map_frame_shown(player: int, frame: Rect2i, _open: bool) -> void:
	if player >= 0 and player < SEATS:
		_frames[player] = frame
