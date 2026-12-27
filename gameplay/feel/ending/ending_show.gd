extends Node
## The run's ending as it is seen (docs/milestones/wizards-castle.md, "The ending"): what Flow's `EndingHold` counts, drawn.
## Feel's, stepped by it each drawn frame. It hears the ending's events through its own clock (`EndingClock`) and hands each
## picture to what draws it: his room (`ending_room.gd`: the shadow, the hand, the Favourite patted, one of them lifted, the
## Favourite dropped) and the near ones over the whole screen (`ending_stage.gd`: his face, the shaft, its bottom). It
## After the wizard's own fall it is the farewell instead (`EndingClock.farewell`): the party goes down the hole by itself
## (`ending_leaps.gd`), and the shaft and its bottom are the same. It
## asks the cameras for one picture of what happens (`view`), as big as a wizard's own, which every split view of this
## machine joins. Its sounds and music are `ending_sounds.gd`'s.
##
## Nothing in the game reads it: a machine that draws none of it ends the run on the same tick. View only.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const RemnantsScript := preload("res://gameplay/feel/remnants.gd")
const PlaceScript := preload("res://gameplay/feel/ending/ending_place.gd")
const LeapsScript := preload("res://gameplay/feel/ending/ending_leaps.gd")
const RoomScript := preload("res://gameplay/feel/ending/ending_room.gd")
const StageScript := preload("res://gameplay/feel/ending/ending_stage.gd")
const ArtScript := preload("res://gameplay/feel/ending/ending_art.gd")
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")
const SoundsScript := preload("res://gameplay/feel/ending/ending_sounds.gd")
const HandScript := preload("res://gameplay/feel/ending/wizard_hand.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")

const VIEW_ONLY: bool = true

const SEATS: int = 4
## The node of a room's ground whose shapes are the holes in it (content/rooms/castle/wizards_room).
const HOLES: NodePath = ^"Floor/Holes"
## The room it plays in: its pictures load once this is as near the picture as a room's looks are readied from.
const HIS_ROOM: StringName = &"wizards_room"

var clock: EndingClock = EndingClock.new()
## What is played in his room: his hand (`room`), or the farewell (`leaps`); the other is null, and both are as nothing is.
var place: PlaceScript = null
## The bodies put away in it (`EndingPlace.away`), the same table through every ending.
var away: Dictionary[int, bool] = {}
var room: RoomScript = null
var leaps: LeapsScript = null
var stage: StageScript = null
var sounds: SoundsScript = SoundsScript.new()
var art: ArtScript = ArtScript.new()
## Feel's remnants, where the Favourite lies.
var remnants: RemnantsScript = null

## The opening drawn (`EndingClock.openings`), and whether its close was seen.
var _drawn: int = 0
var _on: bool = false
## How many staffs come down at its end.
var _coming: int = 0
## The Favourite was taken up from where it lay (or laid, where it was gone).
var _laid: bool = false
## Whom he takes, as it was last cast (-1: not yet).
var _cast_seat: int = -1
var _table: ActorsScript = null
## The holes of the rooms laid (`HOLES`).
var _holes: Array[Node2D] = []
## His room as it is laid now (null: it is not), and whether the pictures are on.
var _his_room: Node2D = null
var _worn: bool = false
var _played_in: Node2D = null
## Another boss comes after the last one, and the farewell after him (`last_foe_told`).
var _foe_follows: bool = false


func _init() -> void:
	ShaderWarmupScript.want(HandScript.SHADER, ShaderWarmupScript.RECT)
	stage = StageScript.new()
	stage.name = "Stage"
	add_child(stage)


func bind(events: EventsScript) -> void:
	clock.bind(events)
	if events != null:
		ViewLater.hear(events.room_built, _on_room_built)
		ViewLater.hear(events.piece_laid, _on_piece_laid)
		ViewLater.hear(events.last_foe_told, _on_last_foe_told)
		ViewLater.hear(events.main_menu_requested, _on_main_menu_requested)


## Whether anything of it is drawn.
func is_showing() -> bool:
	return _on or not stage.is_shut_down()


## The part of the world the cameras are asked to show, one picture for all of this machine (no area: they are their own).
func view() -> Rect2:
	if not _on or place == null or place.sees == Vector2.ZERO:
		return Rect2()
	return Rect2(place.looks_at - place.sees * 0.5, place.sees)


## Whether the marks over the world are drawn (aims, names, edge markers): not from the hand's shadow to the end.
func markers_shown() -> bool:
	return not is_staged()


## From the hand's shadow until the lid opens again the picture and its music are the ending's.
func is_staged() -> bool:
	return _on and clock.beat() >= EndingBeats.SHADOW or stage.is_closing()


func music() -> MusicTrack:
	return SoundsScript.music_now(clock) if _on else null


## Whether the near pictures hide the world.
func covers() -> bool:
	return stage.covers(clock)


## A drawn frame, `delta` seconds on: the bodies are in `table`, `picture` is the part of the world on the screen.
func step(delta: float, table: ActorsScript, picture: Rect2) -> void:
	_table = table
	_step_art(picture)
	if clock.open and _drawn != clock.openings:
		_drawn = clock.openings
		_open()
	if _on and not clock.open:
		_close()
	if _on:
		_wear_art()
		if clock.seat != _cast_seat:
			_cast()
		clock.step(delta)
		sounds.step(clock, _coming)
		if room != null and not _laid:
			_lay_fallen()
		place.step(clock, table, delta)
		if room != null and clock.beat() >= EndingBeats.CREDITS and room.fallen != null:
			stage.let_fall(room.let_fallen_go())
	elif place != null and stage.is_shut():
		# Skipped, or over: his room stands as it stood until the lid is over it.
		_leave_room()
	stage.step(clock, _on_screen(room.hand.pinch() if room != null else Vector2.ZERO, picture), _on_screen(place.hole if place != null else Vector2.ZERO, picture), delta)


## The ending's pictures: asked for as his room comes near, put on once they are here (at the latest as the hand's shadow
## comes, loaded then if need be), and let go when nothing of it is drawn any more.
func _step_art(picture: Rect2) -> void:
	if not art.is_wanted() and not _foe_follows and is_instance_valid(_his_room) and _his_room.is_inside_tree() and picture.grow(LaidLooksScript.AHEAD_REACH).has_point(_his_room.global_position):
		art.want()
	if clock.open:
		art.want(ArtScript.SHAFT if clock.farewell else ArtScript.ALL)
	art.step()
	if _worn and not clock.open and not is_showing() and place == null:
		_put_art_away()


func _wear_art() -> void:
	if _worn or not (art.is_ready() or clock.beat() > EndingBeats.first_of(clock.farewell)):
		return
	_worn = true
	_played_in = _his_room
	stage.wear(art)
	if room != null:
		room.hand.wear(art)


## (His room stays known only where it is another world's by now: the one it played in would ask for them again.)
func _put_art_away() -> void:
	if _his_room == _played_in:
		_his_room = null
	_played_in = null
	_worn = false
	stage.wear(null)
	art.let_go()


func _open() -> void:
	_leave_room()
	if clock.farewell:
		leaps = LeapsScript.new()
		place = leaps
	else:
		room = RoomScript.new()
		place = room
	place.name = "Room"
	place.away = away
	place.hole = _hole()
	place.looks_at = clock.fell_at
	add_child(place)
	if _worn and room != null:
		room.hand.wear(art)
	_on = true
	_laid = false
	sounds.open(clock.seconds)
	stage.open()
	_cast()


## Who is in it, whom he takes last: as it opens, and again when that one left and he turned to another.
func _cast() -> void:
	var fresh: bool = _cast_seat < 0 or clock.beat() < EndingBeats.LIFTS
	_cast_seat = clock.seat
	if leaps != null and not leaps.order.is_empty() and clock.since(EndingBeats.FAREWELL) > LeapsScript.FIRST_LEAPS - LeapsScript.GATHERS:
		# They are on their way: whoever leaves the game now is still seen to go.
		return
	var coming := PackedInt32Array()
	var ramps := PackedInt32Array([0, 1, 2, 3])
	var bodies: Array[Actor] = [null, null, null, null]
	for seat in SEATS:
		bodies[seat] = RoomScript.body_of(_table, seat)
		if bodies[seat] != null and seat != clock.seat:
			coming.append(seat)
	if clock.seat >= 0:
		coming.append(clock.seat)
	_coming = coming.size()
	stage.cast(coming, ramps, bodies)
	if leaps != null:
		leaps.cast(coming, _table)
	# The one already seen in his hand, near, stays who it was.
	if fresh and clock.seat >= 0:
		stage.take(bodies[clock.seat])


func _close() -> void:
	_on = false
	_cast_seat = -1
	if clock.seconds < EndingBeats.whole() - 0.5:
		sounds.stop()
	stage.close()


func _leave_room() -> void:
	if place == null:
		return
	place.clear(_table)
	away.clear()
	place.queue_free()
	place = null
	room = null
	leaps = null


## Out to the main menu: gone at once, with no lid over the menu.
func _on_main_menu_requested(_player: int) -> void:
	clock.open = false
	if _on:
		sounds.stop()
	_on = false
	_cast_seat = -1
	_leave_room()
	stage.drop()
	_put_art_away()
	_his_room = null


## The Favourite is taken up once it lies still (at the latest as the hand's shadow comes).
func _lay_fallen() -> void:
	var left: PartToppling = remnants.take_lying(clock.beat() > EndingBeats.FALLS) if remnants != null else null
	if left != null or clock.beat() > EndingBeats.FALLS:
		room.lay_fallen(left, clock.fell_at)
		_laid = true


func _on_room_built(room_id: StringName, number: int, layout: Node) -> void:
	if number == EventsScript.FIRST_ROOM and not _on and not _worn:
		# A new world.
		art.let_go()
		_his_room = null
	_on_piece_laid(room_id, number, layout)


## Who meets the party after the run's last boss: the ending does not follow him, so its pictures are not loaded as his room comes near. (The farewell
## asks for its three as it opens.)
func _on_last_foe_told(who: StringName) -> void:
	_foe_follows = who != &""


func _on_piece_laid(room_id: StringName, _number: int, layout: Node) -> void:
	if room_id == HIS_ROOM:
		_his_room = layout as Node2D
	var holes: Node2D = layout.get_node_or_null(HOLES) as Node2D if layout != null else null
	if holes != null and not _holes.has(holes):
		_holes = _holes.filter(func(one: Variant) -> bool: return is_instance_valid(one))
		_holes.append(holes)


## The middle of the hole nearest where the last boss fell (that place itself in a room without one).
func _hole() -> Vector2:
	var best: Vector2 = clock.fell_at
	var nearest: float = INF
	for holes: Variant in _holes:
		if not is_instance_valid(holes):
			continue
		var box := Rect2()
		for child in (holes as Node2D).get_children():
			var shape := child as CollisionShape2D
			if shape == null or shape.shape == null:
				continue
			var one: Rect2 = shape.global_transform * shape.shape.get_rect()
			box = box.merge(one) if box.has_area() else one
		var far: float = box.get_center().distance_to(clock.fell_at)
		if box.has_area() and far < nearest:
			nearest = far
			best = box.get_center()
	return best


static func _on_screen(at: Vector2, picture: Rect2) -> Vector2:
	if not picture.has_area():
		return Vector2(320.0, 180.0)
	return (at - picture.position) / picture.size * Vector2(640.0, 360.0)
