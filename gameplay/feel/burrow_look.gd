extends RefCounted
## The ground where a body that went under it comes up (`BurrowMove`): the earth heaves there, higher as the time runs
## out, breaks as the body comes through it, and settles once it stands (`BrokenEarth`, as an enemy's that spawns out
## of the ground). Drawn from the body's state (`BodyView.stirs`), never from an event. A door shut in time leaves its
## earth to settle, and the next door has its own. The hole is the door's own art.
##
## One a card steers there (`BodyView.tunnels`; the owner, 2026-12-24) is seen all its way: the earth it went in by
## settles, a heap with a light, dusty crest goes over it as it goes, with sparks of its own colour (a friend sees where it is), a ridge is left
## behind (`burrow_trail.gd`), and it bursts out of the heap. Its holes are drawn here.
##
## `FadeLook` steps it. View only.

const VIEW_ONLY: bool = true
## The earth is this much wider each way than the body's foot (px), and up so far while the body is still under it.
const WIDER: float = 8.0
const UNDER: float = 0.8
## How many times as high as a spawning body's it is heaped: seen across the room.
const HEAPED: float = 2.6
## The same of one a card steers, and the sparks over it, how high they hop (px).
const TUNNEL_WIDER: float = 5.0
const TUNNEL_HEAPED: float = 1.7
const SPARKS: int = 5
const SPARK_HOP: float = 7.0

const BurrowTrailScript := preload("res://gameplay/feel/burrow_trail.gd")


## The earth where one body comes up.
class Stir:
	extends RefCounted
	var body: int = 0
	var at := Vector2.ZERO
	var earth: BrokenEarth = null
	## How far open its hole is (none under a door, which has its own); `goes`: it goes along with the body.
	var hole: float = 0.0
	var goes: bool = false
	var trail: BurrowTrailScript = null
	var tint: Color = Color.WHITE
	var sparks: float = 0.0
	## A card steers its body.
	var steered: bool = false

	func earth_is_there() -> bool:
		return is_instance_valid(earth)


## The floor's shades (light, base, shadow): set by Feel as a room is drawn.
var shades: PackedColorArray = SpawnLook.NO_FLOOR
var slabs: bool = false
## Where the holes and the ridges are drawn, under every body.
var ground := Node2D.new()
var _stirs: Array[Stir] = []
## The ridges whose bodies are up, settling.
var _trails: Array[BurrowTrailScript] = []
var _clock: float = 0.0


func _init() -> void:
	ground.name = "BurrowGround"
	ground.z_as_relative = false
	ground.draw.connect(_draw_ground)


## The room's floor: its shades (light, base, shadow), and whether it is laid in slabs.
func use_floor(floor_shades: PackedColorArray, in_slabs: bool) -> void:
	shades = floor_shades
	slabs = in_slabs
	_trails.clear()
	for stir in _stirs:
		if stir.earth_is_there():
			stir.earth.queue_free()
	_stirs.clear()


## `body`'s ground is stirred as its state says now; `tint`: its spells' light.
func follow(body: Actor, tint: Color = Color.WHITE) -> void:
	var goer: Stir = _goer_of(body)
	if body.seen.tunnels() or goer != null:
		_follow_goer(body, goer, tint)
		return
	var share: float = body.seen.stirs()
	if share <= 0.0:
		return
	var at: Vector2 = body.seen.place_seen()
	var stir: Stir = _stir_of(body, at)
	if stir == null:
		stir = _new_stir(body, at, WIDER, HEAPED)
	stir.earth.broken = smoothstep(0.0, 1.0, share) * (UNDER if body.seen.is_gone() else 1.0)
	stir.earth.stirred = share
	stir.earth.left = 1.0
	stir.earth.held = true


## The earth of a body a card steers, wherever that is now.
func _follow_goer(body: Actor, goer: Stir, tint: Color) -> void:
	var at: Vector2 = body.seen.place_seen()
	var shown: float = body.seen.fade_shown()
	var gone: bool = body.seen.is_gone()
	if goer != null and gone and not goer.goes and goer.trail == null:
		# It sets off: what it went in by stays and settles, and a heap as high goes on with it.
		goer.body = 0
		goer = null
	if goer == null:
		goer = _new_stir(body, at, TUNNEL_WIDER, TUNNEL_HEAPED)
		goer.tint = tint
		if gone or not body.seen.tunnels():
			goer.goes = true
			goer.trail = BurrowTrailScript.new()
			goer.trail.shades = goer.earth.shades
			goer.trail.slabs = slabs and body.seen.burrow_earth() == &""
			goer.trail.tint = tint
	var up: float = smoothstep(0.0, 1.0, shown)
	if gone:
		goer.at = at
		goer.earth.global_position = at + Vector2(0.0, 0.5)
		goer.trail.pass_under(at)
	goer.earth.broken = UNDER if gone else (lerpf(UNDER, 1.0, up) if goer.goes else UNDER * (1.0 - up))
	goer.earth.stirred = 1.0 if gone else (1.0 - up if not goer.goes else 1.0)
	goer.hole = 0.0 if gone else (up if goer.goes else 1.0 - up)
	goer.sparks = 1.0 if gone else (1.0 - up)
	goer.earth.crest = goer.sparks
	if not gone and goer.earth.thrown < 0.0:
		# Clods fly as it digs in, and as it bursts out.
		goer.earth.thrown = 0.0
	goer.earth.left = 1.0
	goer.earth.held = true


func _goer_of(body: Actor) -> Stir:
	for stir in _stirs:
		if stir.body == body.get_instance_id() and stir.earth_is_there() and stir.steered:
			return stir
	return null


func _new_stir(body: Actor, at: Vector2, wider: float, heaped: float) -> Stir:
	var stir := Stir.new()
	stir.body = body.get_instance_id()
	stir.at = at
	stir.steered = heaped == TUNNEL_HEAPED
	stir.earth = BrokenEarth.new()
	stir.earth.wide = body.seen.wall_radius() + wider
	stir.earth.heaped = heaped
	var earth: StringName = body.seen.burrow_earth()
	stir.earth.shades = shades
	if earth != &"":
		# The palette's go from dark to light, a floor's from light to dark.
		stir.earth.shades = Palette.shades_of(earth)
		stir.earth.shades.reverse()
	body.get_parent().add_child(stir.earth)
	stir.earth.global_position = at + Vector2(0.0, 0.5)
	_stirs.append(stir)
	return stir


## Whether anything of it is drawn on the ground now.
func is_drawn() -> bool:
	return not _stirs.is_empty() or not _trails.is_empty()


func _draw_ground() -> void:
	for trail in _trails:
		trail.draw_on(ground)
	for stir in _stirs:
		if stir.trail != null:
			stir.trail.draw_on(ground)
	for stir in _stirs:
		if stir.hole > 0.0 and stir.earth_is_there():
			stir.earth.draw_back(ground, stir.hole)


## The crest and the sparks of the heap of each body on its way, on `on` (over the room's dark).
func draw_lights(on: CanvasItem) -> void:
	for stir in _stirs:
		if stir.sparks <= 0.0 or not stir.earth_is_there():
			continue
		stir.earth.draw_crest(on)
		for n in SPARKS:
			var beat: float = fposmod(_clock * lerpf(1.6, 2.4, EntranceLook.roll(n, 21)) + EntranceLook.roll(n, 22), 1.0)
			var out: float = (EntranceLook.roll(n, 23) * 2.0 - 1.0) * stir.earth.wide * 0.8
			var at: Vector2 = ((stir.earth.global_position + Vector2(out, -BrokenEarth.HIGH - SPARK_HOP * sin(beat * PI))) * 2.0).round() * 0.5
			on.draw_rect(Rect2(at.x - 0.5, at.y - 0.5, 1.5, 1.5), Color(stir.tint, stir.sparks * sin(beat * PI)))


func step(delta: float) -> void:
	_clock = fposmod(_clock + delta, 1000.0)
	if is_drawn():
		ground.queue_redraw()
	for t in range(_trails.size() - 1, -1, -1):
		if not _trails[t].step(delta):
			_trails.remove_at(t)
	for at in range(_stirs.size() - 1, -1, -1):
		# Its world may have gone, and it with that.
		var earth: BrokenEarth = _stirs[at].earth if is_instance_valid(_stirs[at].earth) else null
		var trail: BurrowTrailScript = _stirs[at].trail
		if trail != null:
			trail.step(delta)
		if earth != null and earth.step(delta):
			if not earth.held:
				_stirs[at].sparks = 0.0
				_stirs[at].body = 0 if _stirs[at].steered else _stirs[at].body
			earth.held = false
			continue
		if trail != null and trail.heaves() > 0:
			_trails.append(trail)
		if earth != null:
			earth.queue_free()
		_stirs.remove_at(at)


## The earth stirred where `body` comes up now (null: none; tests).
func earth_of(body: Actor) -> BrokenEarth:
	var stir: Stir = _stir_of(body, body.seen.place_seen())
	return stir.earth if stir != null else null


func _stir_of(body: Actor, at: Vector2) -> Stir:
	for stir in _stirs:
		if stir.body == body.get_instance_id() and stir.earth_is_there() and not stir.steered and stir.at.distance_squared_to(at) < 4.0:
			return stir
	return null
