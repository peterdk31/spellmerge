extends Node2D
## A dark hall's picture (`RoomBase.dark_hall`; docs/milestones/wizards-castle.md, "Your light"): a room so
## dark that nothing shows but in light. What a player must always see there is drawn over the dark:
##
## - **Eyes** (`Face.lift_eyes`): a foe's in its glow, a wizard's white; none behind something solid that
##   stands in front of the body (the light's own blockers, `LightBlockers.column_of`), fading there and
##   back over HIDE_SECONDS.
## - **The players' rings:** a small one at the feet of each body a seat drives, in the seat's hat colour,
##   open at the back, where its body stands.
## - **Warnings on the floor:** `Lanes` asks `holds` as a lane opens; the looks in `warnings` are drawn
##   over the dark (WARNING_Z) while a wizard of this machine stands in a dark hall, else where they were.
##
## A shot is over the light in every room, so it needs nothing. Which part of a world is such a hall is by
## the room it is nearest to, as its light is (`NearestRooms`), read once as a world is laid: a world with
## none has nothing to do each frame (`any`). With the spell light off there is no dark, so nothing is
## lifted then either.
##
## View only: it reads the actor table's view and the light's blockers; nothing in the game reads the dark.

const ActorsScript := preload("res://core/actors/actors.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const LightBlockersScript := preload("res://gameplay/feel/light_blockers.gd")
const NearestRoomsScript := preload("res://gameplay/feel/nearest_rooms.gd")
const RoomHearingScript := preload("res://gameplay/feel/room_hearing.gd")
const SpectacleScript := preload("res://gameplay/feel/spectacle.gd")
const RING: Texture2D = preload("res://art/vfx/seat_ring@2x.png")

const VIEW_ONLY: bool = true

## Over the light and the motes: the rings and the warnings, then the eyes.
const WARNING_Z: int = SpectacleScript.MOTE_Z + 1
const EYES_Z: int = SpectacleScript.MOTE_Z + 2
## Seconds a pair of eyes takes to go behind a pillar and to come out.
const HIDE_SECONDS: float = 0.12
## A body's eyes are looked for behind something once in so many frames, the bodies in turn.
const LOOK_EVERY: int = 4
## World units one of the ring's art pixels is (2x detail).
const ART_PIXEL: float = 0.5

## Whether the world has a dark hall, and how many pairs of eyes are lifted now. Read only.
var any: bool = false
var lifted: int = 0
## The looks that warn of something from the floor.
var warnings: Array[CanvasItem] = []
## The rooms' templates by place (Feel's room hearing).
var pieces: RoomHearingScript = null

var _warnings_z: PackedInt32Array = PackedInt32Array()
var _warnings_up: bool = false
var _nearest: NearestRoomsScript = null
var _laid_places: int = -1
var _laid_world: int = -1
var _on: bool = false
var _ids: PackedInt32Array = PackedInt32Array()
## Each actor id's lifted face (its instance; 0: none), how much of its eyes shows and is to show.
var _face: PackedInt64Array = PackedInt64Array()
var _shown: PackedFloat32Array = PackedFloat32Array()
var _want: PackedFloat32Array = PackedFloat32Array()
## The ids with a lifted face, the first `lifted` of them.
var _up: PackedInt32Array = PackedInt32Array()
var _turn: int = 0
## Each seat's ring: where it is drawn now (INF: none) and its colour.
var _ring_at: PackedVector2Array = PackedVector2Array()
var _ring_colour: PackedColorArray = PackedColorArray()


func _init() -> void:
	name = "DarkHalls"
	top_level = true
	z_as_relative = false
	z_index = WARNING_Z
	_ids.resize(ActorsScript.ACTORS)
	_face.resize(ActorsScript.ACTORS)
	_shown.resize(ActorsScript.ACTORS)
	_want.resize(ActorsScript.ACTORS)
	_up.resize(ActorsScript.ACTORS)
	_ring_at.resize(ActorsScript.SEATS)
	_ring_at.fill(Vector2.INF)
	_ring_colour.resize(ActorsScript.SEATS)


## Whether world point `at` lies in a dark hall whose dark is drawn.
func holds(at: Vector2) -> bool:
	return _on and at.is_finite() and _nearest.at(at) == 1


## Once a frame, `delta` real seconds on: `grid` is the world's (null: none), `table` the actor table's
## view, `seats_here` this machine's seats (bits; 0: every seat), `light` whether the spell light is drawn
## and `blockers` what stands in its way (null: the "Shadows" setting off, and nothing hides eyes).
func step(delta: float, grid: RoomGrid, table: ActorsView, seats_here: int, light: bool, blockers: LightBlockersScript) -> void:
	_lay(grid)
	var was: bool = _on
	_on = any and light and table != null
	if not _on and not was:
		return
	var up: bool = false
	if _on:
		_lift_eyes(delta, table, blockers)
		up = _lay_rings(table, seats_here)
	else:
		_lower_all()
		_ring_at.fill(Vector2.INF)
	_raise_warnings(up)
	queue_redraw()


## The world's dark halls, read again for a new world (a run's, a restore's).
func _lay(grid: RoomGrid) -> void:
	var places: int = grid.places() if grid != null else 0
	var world: int = pieces.world() if pieces != null else 0
	if places == _laid_places and world == _laid_world:
		return
	_laid_places = places
	_laid_world = world
	any = false
	var rects: Array[Rect2] = []
	var is_dark := PackedInt32Array()
	for place in places if pieces != null else 0:
		var room: RoomBase = pieces.room_of(place)
		if room == null or room.walkway:
			continue
		rects.append(grid.place_rect(place))
		is_dark.append(1 if room.dark_hall else 0)
		any = any or room.dark_hall
	_nearest = NearestRoomsScript.new(rects, is_dark) if any else null


func _lift_eyes(delta: float, table: ActorsView, blockers: LightBlockersScript) -> void:
	# A body gone took its face along, or its id was closed with the body kept (a remnant).
	for i in range(lifted - 1, -1, -1):
		if not table.is_open(_up[i]):
			_lower(i)
	_turn = (_turn + 1) % LOOK_EVERY
	var count: int = table.open_ids(_ids)
	for i in count:
		var id: int = _ids[i]
		var body := table.node_of(id) as Actor
		var face: Face = body.face() if body != null and body.is_inside_tree() else null
		var at: Vector2 = body.seen.place_seen() if face != null else Vector2.INF
		if not holds(at):
			if _face[id] != 0:
				_lower(_up.find(id))
			continue
		var held: int = face.get_instance_id()
		var is_new: bool = _face[id] != held
		if is_new or id % LOOK_EVERY == _turn:
			_want[id] = 0.0 if _is_behind(face.global_position + face.anchor + face.middle_drawn(), at.y, blockers) else 1.0
		if is_new:
			if _face[id] != 0:
				_lower(_up.find(id))
			_face[id] = held
			_shown[id] = _want[id]
			_up[lifted] = id
			lifted += 1
		_shown[id] = move_toward(_shown[id], _want[id], delta / HIDE_SECONDS)
		face.lift_eyes(EYES_Z, Color(face.glow, face.glow.a * _shown[id]))


## Whether something solid stands before the eyes at `eyes` of a body whose feet are at the height `feet`.
static func _is_behind(eyes: Vector2, feet: float, blockers: LightBlockersScript) -> bool:
	if blockers == null:
		return false
	var box: int = LightBlockersScript.column_of(eyes, blockers.boxes, blockers.bodies, blockers.count)
	return box >= 0 and blockers.boxes[box].w > feet


## The eyes of the id at `i` of `_up` back on its body; the last id takes its place.
func _lower(i: int) -> void:
	var id: int = _up[i]
	var face := instance_from_id(_face[id]) as Face
	if face != null:
		face.lower_eyes()
	_face[id] = 0
	lifted -= 1
	_up[i] = _up[lifted]


func _lower_all() -> void:
	while lifted > 0:
		_lower(lifted - 1)


## Each seat's ring at the feet of the body it drives. True while one of this machine's seats' stands in a
## dark hall.
func _lay_rings(table: ActorsView, seats_here: int) -> bool:
	var here: bool = false
	for seat in ActorsScript.SEATS:
		_ring_at[seat] = Vector2.INF
		var id: int = table.shown_of_seat(seat)
		var body := (table.node_of(id) if id != ActorsScript.NONE else null) as Actor
		if body == null or not body.is_visible_in_tree():
			continue
		var at: Vector2 = body.seen.place_seen()
		if not holds(at):
			continue
		here = here or seats_here == 0 or seats_here & (1 << seat) != 0
		_ring_at[seat] = (at / ART_PIXEL).round() * ART_PIXEL
		_ring_colour[seat] = Color(ProjectileManagerScript.ramp_light(table.ramp_of(table.home_of_seat(seat))), 1.0 - body.seen.fall_share())
	return here


## The looks in `warnings` over the dark (`up`), or each back at the z it had.
func _raise_warnings(up: bool) -> void:
	if up == _warnings_up:
		return
	_warnings_up = up
	if up:
		_warnings_z.clear()
	for i in warnings.size():
		if up:
			_warnings_z.append(warnings[i].z_index)
		warnings[i].z_index = WARNING_Z if up else _warnings_z[i]


func _draw() -> void:
	var size: Vector2 = RING.get_size() * ART_PIXEL
	for seat in ActorsScript.SEATS:
		if _ring_at[seat].is_finite():
			draw_texture_rect(RING, Rect2(_ring_at[seat] - size * 0.5, size), false, _ring_colour[seat])
