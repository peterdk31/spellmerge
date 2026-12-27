extends Node2D
## The sheep (`Polymorph`; the owner, 2026-12-27): every body near a view that is one has a `sheep_look.gd` of its
## own, made as it turns and freed once it is itself again. Drawn here, over the bodies: the tufts of wool that fly off
## one as it turns, as it turns back, and as it dies in its wool.
##
## Feel steps it once a frame, before the bodies are lifted (`LeapLook`: a sheep that hovers is lifted whole). View only.

const ActorsScript := preload("res://core/actors/actors.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const SheepLookScript := preload("res://gameplay/feel/sheep_look.gd")
const TUFTS_ART: Texture2D = preload("res://art/vfx/sheep/tufts@2x.png")

const VIEW_ONLY: bool = true

## A frame of the tufts' art (px), and how many there are.
const TUFT: float = 10.0
const TUFT_KINDS: int = 3
## Heard as a hurt makes one hop.
const HURT_CUE: StringName = &"sheep_bleat"
const TUFTS: int = 11
## A burst: its seconds, how far its tufts fly, and how far they sink after.
const BURST: float = 0.75
const REACH: float = 30.0
const SINKS: float = 16.0


## Tufts flying off one place.
class Burst:
	extends RefCounted
	var at: Vector2 = Vector2.ZERO
	var age: float = 0.0
	var size: float = 1.0
	var turn: float = 0.0


## How high a body hangs over the floor: (body: Actor) -> float px. Set by Feel (none: on it).
var lift_of: Callable = Callable()
## Plays a cue: (id, actor id, place, way, size). Set by Feel (none: silent).
var play_cue: Callable = Callable()
var _looks: Dictionary[int, SheepLookScript] = {}
## Where each sheep's wool was last seen, for one whose body is gone the next frame.
var _last_at: Dictionary[int, Vector2] = {}
var _bursts: Array[Burst] = []
var _over: PackedInt64Array = PackedInt64Array()
var _ids: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	top_level = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ids.resize(ActorsScript.ACTORS)
	SheepLookScript.warm()


## Every sheep of `actor_table` as it is now; with `near`, only its bodies. `delta`: the frame's seconds.
func step(actor_table: ActorsScript, near: NearBodiesScript = null, delta: float = 0.0) -> void:
	var table: ActorsView = actor_table.view if actor_table != null else null
	if table != null:
		var ids: PackedInt32Array = near.movers if near != null else _ids
		var count: int = near.mover_count if near != null else table.open_ids(_ids)
		for n in count:
			var body := table.node_of(ids[n]) as Actor
			if body == null or body.seen.sheep_left() <= 0.0 or not body.is_inside_tree() or _looks.has(body.get_instance_id()):
				continue
			var look := SheepLookScript.new()
			look.wear(body)
			_looks[body.get_instance_id()] = look
			if body.seen.sheep_age() < SheepLookScript.TURNS:
				_burst(look.wool_at(), 0.75)
	if not _looks.is_empty():
		_step_looks(delta)
	if not _bursts.is_empty():
		for at in range(_bursts.size() - 1, -1, -1):
			_bursts[at].age += delta
			if _bursts[at].age >= BURST:
				_bursts.remove_at(at)
		queue_redraw()


func _step_looks(delta: float) -> void:
	_over.clear()
	for key: int in _looks:
		var look: SheepLookScript = _looks[key]
		# (Freed with its body, or its body on its way out of the tree.)
		if not is_instance_valid(look) or not is_instance_valid(look.body) or not look.body.is_inside_tree():
			_over.append(key)
			continue
		var was: float = look.back_for
		look.step(delta, float(lift_of.call(look.body)) if lift_of.is_valid() else 0.0)
		if was < 0.0 and look.back_for >= 0.0:
			_burst(look.wool_at(), 1.0)
		if look.startled and play_cue.is_valid():
			play_cue.call(HURT_CUE, look.body.id, look.wool_at(), Vector2.ZERO, 1.0)
		_last_at[key] = look.wool_at()
		if look.is_over():
			_over.append(key)
	for key in _over:
		var look: SheepLookScript = _looks[key]
		if is_instance_valid(look) and is_instance_valid(look.body):
			look.let_go()
		elif _last_at.has(key):
			_burst(_last_at[key], 1.0)
		_looks.erase(key)
		_last_at.erase(key)


func _burst(at: Vector2, size: float) -> void:
	var burst := Burst.new()
	burst.at = at
	burst.size = size
	burst.turn = fposmod(at.x * 0.37 + at.y * 0.61, TAU)
	_bursts.append(burst)
	queue_redraw()


func _draw() -> void:
	var frame: float = TUFT * float(ArtDetail.of(TUFTS_ART))
	for burst in _bursts:
		var way: float = burst.age / BURST
		var out: float = 1.0 - pow(1.0 - way, 3.0)
		for n in TUFTS:
			# Its own way, pace and size, the same every time it is asked.
			var odd: float = fposmod(float(n) * 0.618 + burst.turn, 1.0)
			var angle: float = burst.turn + (float(n) + odd * 0.7) * TAU / float(TUFTS)
			var reach: float = (8.0 + REACH * (0.55 + 0.45 * odd) * out) * burst.size
			var place: Vector2 = burst.at + Vector2.from_angle(angle) * Vector2(reach, reach * 0.75) + Vector2(sin(way * 7.0 + odd * TAU) * 2.0, SINKS * way * way - 5.0 * out * odd)
			var size: float = TUFT * (1.0 - smoothstep(0.55, 1.0, way) * 0.6)
			draw_texture_rect_region(TUFTS_ART, Rect2(place - Vector2.ONE * size * 0.5, Vector2.ONE * size), Rect2(Vector2(frame * float(n % TUFT_KINDS), 0.0), Vector2.ONE * frame), Color(1.0, 1.0, 1.0, 1.0 - smoothstep(0.55, 1.0, way)))


## What it draws `body` as (null: as itself), and the bursts of wool in the air (tests).
func look_of(body: Actor) -> SheepLookScript:
	return _looks.get(body.get_instance_id())


func bursts() -> int:
	return _bursts.size()
