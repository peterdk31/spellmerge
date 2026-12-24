extends RefCounted
## The ground where a body that went under it comes up (`BurrowMove`): the earth heaves there, higher as the time runs
## out, breaks as the body comes through it, and settles once it stands (`BrokenEarth`, as an enemy's that spawns out
## of the ground). Drawn from the body's state (`BodyView.stirs`), never from an event. A door shut in time leaves its
## earth to settle, and the next door has its own. The hole is the door's own art.
##
## `FadeLook` steps it. View only.

const VIEW_ONLY: bool = true
## The earth is this much wider each way than the body's foot (px), and up so far while the body is still under it.
const WIDER: float = 8.0
const UNDER: float = 0.8
## How many times as high as a spawning body's it is heaped: seen across the room.
const HEAPED: float = 2.6


## The earth where one body comes up.
class Stir:
	extends RefCounted
	var body: int = 0
	var at := Vector2.ZERO
	var earth: BrokenEarth = null


## The floor's shades (light, base, shadow): set by Feel as a room is drawn.
var shades: PackedColorArray = SpawnLook.NO_FLOOR
var _stirs: Array[Stir] = []


## `body`'s ground is stirred as its state says now.
func follow(body: Actor) -> void:
	var share: float = body.seen.stirs()
	if share <= 0.0:
		return
	var at: Vector2 = body.seen.place_seen()
	var stir: Stir = _stir_of(body, at)
	if stir == null:
		stir = Stir.new()
		stir.body = body.get_instance_id()
		stir.at = at
		stir.earth = BrokenEarth.new()
		stir.earth.wide = body.seen.wall_radius() + WIDER
		stir.earth.heaped = HEAPED
		var earth: StringName = body.seen.burrow_earth()
		stir.earth.shades = shades
		if earth != &"":
			# The palette's go from dark to light, a floor's from light to dark.
			stir.earth.shades = Palette.shades_of(earth)
			stir.earth.shades.reverse()
		body.get_parent().add_child(stir.earth)
		stir.earth.global_position = at + Vector2(0.0, 0.5)
		_stirs.append(stir)
	stir.earth.broken = smoothstep(0.0, 1.0, share) * (UNDER if body.seen.is_gone() else 1.0)
	stir.earth.stirred = share
	stir.earth.left = 1.0
	stir.earth.held = true


func step(delta: float) -> void:
	for at in range(_stirs.size() - 1, -1, -1):
		# Its world may have gone, and it with that.
		var earth: BrokenEarth = _stirs[at].earth if is_instance_valid(_stirs[at].earth) else null
		if earth != null and earth.step(delta):
			earth.held = false
			continue
		if earth != null:
			earth.queue_free()
		_stirs.remove_at(at)


## The earth stirred where `body` comes up now (null: none; tests).
func earth_of(body: Actor) -> BrokenEarth:
	var stir: Stir = _stir_of(body, body.seen.place_seen())
	return stir.earth if stir != null else null


func _stir_of(body: Actor, at: Vector2) -> Stir:
	for stir in _stirs:
		if stir.body == body.get_instance_id() and is_instance_valid(stir.earth) and stir.at.distance_squared_to(at) < 4.0:
			return stir
	return null
