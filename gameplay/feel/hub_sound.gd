extends RefCounted
## The hub's sound through its dark and its awakening (hub awakening HA7, docs/milestones/
## hub-awakening.md, "Sound", "The wow, beat by beat"): made and stepped by `hub_dark.gd`, which says
## what is shown; Feel hands it how to play a sound, the room's bed and the music. Heard only: nothing in
## the game reads it.
##
## - **The dark's bed** (`hold`): while the hub is dark the room's ambience plays its `dark` bed (a low,
##   close hum, `amb_hub_dark`; `RoomAmbience.set_dark`); the hub's own comes back in as the reveal
##   starts.
## - **The music held** (`hold`): a room track `held_in_dark` (the hub's) waits, silent, through the
##   dark and the reveal until ring 3's front reaches the coast, then comes in over its fade
##   (`BodySounds.hold_room_music`).
## - **The blinks** (`step_blinks`, `guide_blinked`): in the dark each seat's wizard's blink is a tiny
##   soft tick (`eyes_blink`) at the seat's own pitch (SEAT_PITCH), from where it stands; the
##   Runekeeper's slit eyes answer on their own clock, lower (GUIDE_PITCH).
## - **The rune chimes** (`step_rings`): as the guide's ring (its widest, `PulseView`) crosses a
##   place's runes (`hub.shape.json`'s places, the rings of runes round each), one chime a place a
##   pulse, on the note of the first rune it reaches (FAMILY_PITCH, fire low to void high), from that
##   rune. `rune_chimes.gd` holds them to four at once, started a little apart. Walking and spells
##   play none, nor the motes.

const ActorsScript := preload("res://core/actors/actors.gd")
const RuneChimesScript := preload("res://gameplay/feel/rune_chimes.gd")
const RoomAmbienceScript := preload("res://gameplay/feel/room_ambience.gd")
const BodySoundsScript := preload("res://gameplay/feel/body_sounds.gd")
const HubFieldScript := preload("res://gameplay/feel/hub_field.gd")
## The hub's places and the rings of runes round each (tools/magic_field.py reads the same).
const HubShape := preload("res://content/rooms/hub/hub.shape.json")

## The blink's sound, how loud on top of its own, each seat's pitch (E, F sharp, G sharp, B: a
## pentatonic step a seat) and the Runekeeper's (a fourth under the first seat's).
const BLINK_SOUND: StringName = &"eyes_blink"
const BLINK_VOLUME: float = 0.0
const SEAT_PITCH: PackedFloat32Array = [1.0, 1.1225, 1.2599, 1.4983]
const GUIDE_PITCH: float = 0.7492
## Each family's note (FieldLook.FAMILIES: fire, spark, arc, ice, void), times the chime's E: the
## pentatonic E, F sharp, G sharp, B, C sharp, fire low to void high.
const FAMILY_PITCH: PackedFloat32Array = [1.0, 1.1225, 1.2599, 1.4983, 1.6818]
## A pulse whose ring is not seen within this many frames is over (the motes off, a ring cut short).
const LOST_FRAMES: int = 6
## The step along a ring of runes as its first rune is looked for (world units: an art pixel at 2x).
const SEARCH_STEP: float = 0.5

## How a sound is played (`func(id: StringName, at: Vector2, volume: float, pitch: float) -> int`,
## Feel's `_play`), the room's bed and the music (Feel's, `setup`; null in a test that has none), and
## the magic field whose mask says where the runes are.
var play: Callable = Callable()
var ambience: RoomAmbienceScript = null
var music: BodySoundsScript = null
var field: HubFieldScript = null
## The chimes (for tests).
var chimes: RuneChimesScript = RuneChimesScript.new()
## Blinks heard (for tests).
var blinks: int = 0
## Whether the dark's bed plays and the music is held now. Read only.
var bed_dark: bool = false
var music_held: bool = false

var _guide: int = ActorsScript.NONE
## Each place's middle, its first ring's radius; the gap between its rings and how many.
var _place_at: PackedVector2Array = PackedVector2Array()
var _place_inner: PackedFloat32Array = PackedFloat32Array()
var _ring_gap: float = 0.0
var _ring_count: int = 0
## The pulse whose ring is heard (0: none), its frames, whether its ring was seen.
var _pulse: int = 0
var _pulse_frames: int = 0
var _ring_seen: bool = false
## Each place's first rune from the rings' origin (where, its family: -1 none) and its distance, and
## whether this pulse chimed it; the origin they were found from (INF: not yet).
var _first: PackedVector2Array = PackedVector2Array()
var _family: PackedInt32Array = PackedInt32Array()
var _reach: PackedFloat32Array = PackedFloat32Array()
var _chimed: PackedByteArray = PackedByteArray()
var _found_from: Vector2 = Vector2.INF
## The floor and the mask they were found on (`HubField.floor_rect`, `detail`).
var _found_on: Rect2 = Rect2()
var _found_detail: int = 0
## Each seat's wizard's face last frame (instance id) and whether its eyes were shut.
var _face: PackedInt64Array = PackedInt64Array()
var _shut: PackedByteArray = PackedByteArray()


## Feel's ways to play a sound, its room's bed and the music (any may be unset or null).
func setup(play_sound: Callable, room_ambience: RoomAmbienceScript, body_sounds: BodySoundsScript) -> void:
	play = play_sound
	chimes.play = play_sound
	ambience = room_ambience
	music = body_sounds


func _init() -> void:
	var shape: Dictionary = HubShape.data if HubShape.data is Dictionary else {}
	var spec: Dictionary = shape.get("field", {})
	_ring_gap = float(spec.get("ring_gap", 0.0))
	_ring_count = int(spec.get("rings", 0))
	for place: Dictionary in shape.get("places", []):
		var at: Array = place["at"]
		_place_at.append(Vector2(float(at[0]), float(at[1])))
		_place_inner.append(float(place["inner"]))
	_first.resize(_place_at.size())
	_family.resize(_place_at.size())
	_family.fill(-1)
	_reach.resize(_place_at.size())
	_chimed.resize(_place_at.size())
	_face.resize(ActorsScript.SEATS)
	_shut.resize(ActorsScript.SEATS)


## How many places have rings of runes.
func place_count() -> int:
	return _place_at.size()


## The guide (its actor id; NONE: the hub left, so nothing waits or rings on).
func guide_placed(actor: int) -> void:
	_guide = actor
	if actor == ActorsScript.NONE:
		_pulse = 0
		chimes.clear()


## The guide's pulse `level` cast: its ring's crossings chime afresh.
func pulsed(level: int) -> void:
	_pulse = level
	_pulse_frames = 0
	_ring_seen = false
	_chimed.fill(0)


## The island told at a level with no ring (a restore, a landing): nothing rings.
func level_told() -> void:
	_pulse = 0
	chimes.clear()


## The dark's bed plays (`dark`) and the room's music waits (`held`), or not.
func hold(dark: bool, held: bool) -> void:
	bed_dark = dark
	music_held = held
	if ambience != null:
		ambience.set_dark(dark)
	if music != null:
		music.hold_room_music(held)


## Each seat's wizard's blink this frame: heard while `heard` (the hub dark, its eyes drawn over it).
func step_blinks(view: ActorsView, heard: bool) -> void:
	for seat in ActorsScript.SEATS:
		var body := view.node_of(view.shown_of_seat(seat)) as Actor if view != null else null
		var face: Face = body.face() if body != null and body.is_inside_tree() else null
		var id: int = face.get_instance_id() if face != null else 0
		var shut: int = 1 if face != null and face.is_shut() else 0
		if heard and shut == 1 and _shut[seat] == 0 and id == _face[seat]:
			_blink(view.place_of(body), SEAT_PITCH[seat])
		_face[seat] = id
		_shut[seat] = shut


## The Runekeeper's eyes shut at `at` (its feet) in the dark.
func guide_blinked(at: Vector2) -> void:
	_blink(at, GUIDE_PITCH)


func _blink(at: Vector2, pitch: float) -> void:
	blinks += 1
	if play.is_valid():
		play.call(BLINK_SOUND, at, BLINK_VOLUME, pitch)


## A frame, `delta` seconds on: the guide's ring (its widest in `pulses`) chimes each place whose first
## rune it has reached this pulse; the chimes step.
func step_rings(delta: float, pulses: PulseView) -> void:
	if _pulse > 0:
		_pulse_frames += 1
		var radius: float = 0.0
		var centre: Vector2 = Vector2.ZERO
		if pulses != null and _guide != ActorsScript.NONE:
			for r in pulses.rings:
				if pulses.caster[r] == _guide and pulses.radius[r] > radius:
					radius = pulses.radius[r]
					centre = pulses.centre[r]
		if radius > 0.0:
			if not _ring_seen:
				_ring_seen = true
				find_first_runes(centre)
			for p in _place_at.size():
				if _chimed[p] == 0 and _family[p] >= 0 and _reach[p] <= radius:
					_chimed[p] = 1
					chimes.want(_first[p], FAMILY_PITCH[_family[p]])
		elif _ring_seen or _pulse_frames >= LOST_FRAMES:
			_pulse = 0
	chimes.step(delta)


## Each place's rune nearest `origin` (the rings' centre: the guide's hand), on any of its rings, read
## from the field's mask; once for an origin and a floor, so once for every landing in the same hub (the
## guide never moves). Asked as the guide first stands (`hub_dark.gd`), behind the loading screen: the mask's
## picture is fetched back from the graphics card, some 80 ms in a browser. A place with no rune drawn chimes
## nothing; with the field not yet fitted to its room (a landing's first frame) nothing is looked for.
func find_first_runes(origin: Vector2) -> void:
	if field == null or not field.is_fitted():
		return
	if origin.distance_to(_found_from) < SEARCH_STEP and field.floor_rect == _found_on and field.detail == _found_detail:
		return
	_found_from = origin
	_found_on = field.floor_rect
	_found_detail = field.detail
	for p in _place_at.size():
		_family[p] = -1
		_reach[p] = INF
		var toward: Vector2 = origin - _place_at[p]
		var from_angle: float = toward.angle() if toward.length() > 0.0 else 0.0
		for k in _ring_count:
			var r: float = _place_inner[p] + _ring_gap * float(k)
			var step: float = SEARCH_STEP / r
			# Out from the side nearest the origin, both ways, until a rune is met on this ring.
			for i in ceili(PI / step) + 1:
				var hit: Vector3 = _rune_at(p, r, from_angle + step * float(i))
				if hit.z < 0.0 and i > 0:
					hit = _rune_at(p, r, from_angle - step * float(i))
				if hit.z < 0.0:
					continue
				var at := Vector2(hit.x, hit.y)
				var d: float = at.distance_to(origin)
				if d < _reach[p]:
					_reach[p] = d
					_first[p] = at
					_family[p] = int(hit.z)
				break
	field.let_mask_go()


func _rune_at(p: int, r: float, angle: float) -> Vector3:
	return field.rune_near(_place_at[p] + Vector2(cos(angle), sin(angle)) * r)


## Place `p`'s first rune from the origin last looked from: where, its family (-1: none) and distance
## (for tests).
func first_rune(p: int) -> Vector3:
	return Vector3(_first[p].x, _first[p].y, float(_family[p])) if _family[p] >= 0 else Vector3(0.0, 0.0, -1.0)


func reach_of(p: int) -> float:
	return _reach[p]
