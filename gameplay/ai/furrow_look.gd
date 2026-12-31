class_name FurrowLook
extends ActorLook
## The furrows a body with tines scratches into the floor (`Furrows`; docs/milestones/mini-bosses.md, the Rake):
##
## - **As it winds up** the staff whose `wind_cue` is `combs`, one runs out along every way its shots will fly
##   (`SpellRuntime.carrier_ways`, read as the wind-up begins: side by side, by Broadside), from the share `from` of it
##   on: the warning. Its aim must stand still meanwhile (an attack plan's does, unless it `follows`).
## - **As it casts them**, a wave of turf runs along each with its shot (`Furrows.surge`), those of one cast after
##   another at once. A cast that is broken off lets its furrows go (`Furrows.spend`).
## - **As its blow lands** (`Ambush.Stage.WHIPS`) the lawn dents where its head was (`dents_at`).
## - **As it drags itself along the floor** (`LieInWait.creeps`) one behind each of its `tines`.
##
## A flower bed's border breaks a furrow off. Drawn only.

## A dragged furrow goes on in a new stretch once it is so far off its line, or so long (px).
const BENT: float = 1.5
const LONGEST: float = 40.0

@export var combs: StringName = &""
## The shares of the wind-up the furrows start at and are whole at.
@export_range(0.0, 1.0) var from: float = 0.35
@export_range(0.0, 1.0) var to: float = 0.95
## The parts that drag, and where the tip of each is in its own picture (px from its place).
@export var tines: Array[Sprite2D] = []
@export var tips: PackedVector2Array = PackedVector2Array()

## How far along the way it lies its blow lands, and how wide the dent is there (px; 0: none).
@export var dents_at: float = 0.0
@export var dent_wide: float = 40.0
## How wide a flower bed's border is, round its flowers (px).
@export var border: float = 21.0
## What the wave throws up (a cue), each so many px of its way, and what its shot tears loose over a flower bed, where
## the lawn does not rise: that it flies on is seen there too.
@export var turf_cue: StringName = &""
@export var bed_cue: StringName = &""
@export var turf_every: float = 44.0

## The waves of one cast: the furrows they run along, which way, how its shots fly, how long they have run with them, and
## how far each threw up turf last.
class Surge extends RefCounted:
	var rows: PackedInt32Array
	var way: Vector2
	var pace: Vector4
	var ease_power: float
	var runs: float = -BEHIND
	var thrown: PackedFloat32Array = PackedFloat32Array()


## The wave sets off so long after its shots (s): the lawn rises where they have passed.
const BEHIND: float = 0.07

var _furrows: Furrows = null
## The cast it scratches for (0: none), the ways its shots will fly (from, to, from...), and their furrows.
var _tag: int = 0
var _staff: int = -1
var _ways: PackedVector2Array = PackedVector2Array()
var _rows: PackedInt32Array = PackedInt32Array()
## How its shots fly (`SpellRuntime.carrier_pace`, `carrier_ease`), and whether these furrows still wait for them.
var _pace: Vector4 = Vector4.ZERO
var _ease: float = 1.0
var _waits: bool = false
## The casts whose waves still run, the oldest first.
var _surges: Array[Surge] = []
var _stage: int = Ambush.Stage.NONE
## The furrow behind each tine (-1: none).
var _dragged: PackedInt32Array = PackedInt32Array()


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	_dragged.resize(tines.size())
	_dragged.fill(-1)
	if _furrows == null:
		_furrows = Furrows.new()
		_furrows.name = "Furrows"
		add_child(_furrows)
	if actor.events != null and not ViewLater.hears(actor.events.cast_winding, _on_cast_winding):
		ViewLater.hear_at(actor.events.cast_winding, _on_cast_winding, _winding_moment)
		ViewLater.hear(actor.events.cast_left, _on_cast_left)
		ViewLater.hear_at(actor.events.boss_shown, _on_boss_shown, _shown_moment)


func furrows() -> Furrows:
	return _furrows


## The furrows on their own from here on (its body dies): whoever takes them steps and frees them. Null once taken.
func hand_over() -> Furrows:
	var going: Furrows = _furrows
	_furrows = null
	if going != null:
		remove_child(going)
	return going


func _know(beds: Array[Rect2]) -> void:
	_furrows.beds.clear()
	for bed in beds:
		_furrows.beds.append(bed.grow(border))


func step(delta: float) -> void:
	if _furrows == null:
		return
	_furrows.step(delta)
	_comb()
	_throw(delta)
	_drag()
	_dent()


## The flower beds there are as this body, a boss, is announced: null leaves the event.
func _shown_moment(sent: Array) -> Variant:
	return [actor.spells.flower_beds()] if actor != null and sent[0] == actor.id else null


func _on_boss_shown(_actor: int, _boss_name: String, _lore: String, _marks: PackedFloat32Array, _has_intro: bool, beds: Array[Rect2]) -> void:
	if _furrows != null:
		_know(beds)


## The ways of the cast that winds up, if it is this body's: null leaves the event.
func _winding_moment(sent: Array) -> Variant:
	if actor == null or sent[0] != actor.id:
		return null
	return [actor.spells.carrier_ways(sent[8], sent[3], sent[4]), actor.spells.carrier_pace(sent[8]), actor.spells.carrier_ease(sent[8]), actor.spells.flower_beds()]


func _on_cast_winding(_caster: int, staff: int, _card: StringName, _origin: Vector2, _direction: Vector2, _seconds: float, _tint: Color, _look: int, tag: int, cue: StringName, _look_cards: Array[StringName], _look_seconds: PackedFloat32Array, ways: PackedVector2Array, pace: Vector4, ease_power: float, beds: Array[Rect2]) -> void:
	if _furrows == null:
		return
	_know(beds)
	if cue != combs or combs == &"":
		return
	_let_go()
	_tag = tag
	_staff = staff
	_ways = ways
	_pace = pace
	_ease = ease_power
	_waits = true
	_rows.clear()


func _comb() -> void:
	if _tag == 0:
		return
	var view: SpellsView = SpellsView.of(actor.spells)
	if view == null or not view.is_winding(actor.id, _staff) or not seen.is_telegraphing():
		_tag = 0
		_let_go()
		return
	var share: float = smoothstep(from, to, seen.telegraph_progress())
	if share <= 0.0:
		return
	if _rows.is_empty():
		@warning_ignore("integer_division")
		for n in _ways.size() / 2:
			_rows.append(_furrows.begin(_ways[n * 2]))
	for n in _rows.size():
		_furrows.grow(_rows[n], _ways[n * 2].lerp(_ways[n * 2 + 1], share))


## The furrows of a cast that is over and never left: no shot comes along them any more. (One that is only told of late
## has them back as its wave sets off.)
func _let_go() -> void:
	if _waits:
		for row in _rows:
			_furrows.spend(row)


## A cast that was broken off never leaves, and no wave runs.
func _on_cast_left(caster: int, staff: int) -> void:
	if actor != null and caster == actor.id and staff == _staff and _waits and _furrows != null:
		_waits = false
		_surge()


## Its shots are off: a wave runs along each furrow under its own.
func _surge() -> void:
	if _rows.is_empty():
		return
	var surge := Surge.new()
	surge.rows = _rows.duplicate()
	surge.way = _ways[1] - _ways[0]
	surge.pace = _pace
	surge.ease_power = _ease
	surge.thrown.resize(surge.rows.size())
	_surges.append(surge)
	for row in surge.rows:
		_furrows.surge(row)


func _throw(delta: float) -> void:
	for n in range(_surges.size() - 1, -1, -1):
		if not _run_on(_surges[n], delta):
			_surges.remove_at(n)


## The waves of `surge` run on: whether any still does.
func _run_on(surge: Surge, delta: float) -> bool:
	surge.runs += delta
	if surge.runs < 0.0:
		return true
	var pace: Vector4 = surge.pace
	var far_on: float = pace.x * ProjectileMoves.speed_factor(pace.y, pace.z, surge.ease_power, clampf(1.0 - surge.runs / maxf(pace.w, 0.01), 0.0, 1.0)) * delta
	var runs: bool = false
	for n in surge.rows.size():
		var row: int = surge.rows[n]
		if not _furrows.is_surging(row):
			continue
		runs = true
		_furrows.run_on(row, far_on)
		var at: Vector2 = _furrows.front_of(row)
		if at == Vector2.INF:
			continue
		var far: float = at.distance_to(_furrows.start_of(row))
		if far - surge.thrown[n] >= turf_every * (0.7 + 0.1 * float(n % 4)):
			surge.thrown[n] = far
			LookCues.ask(bed_cue if _furrows.is_over_bed(row) else turf_cue, actor.id, at, surge.way)
	return runs


func _dent() -> void:
	var stage: int = seen.ambush_stage()
	if stage == Ambush.Stage.WHIPS and _stage != stage and dents_at > 0.0:
		_furrows.dent(BodyView.drawn_of(actor) + seen.ambush_way() * dents_at, dent_wide)
	_stage = stage


## Whether the floor from `from` to `to` is free of every bed it knows of (the world).
func is_free(from: Vector2, to: Vector2) -> bool:
	return _furrows == null or _furrows.is_free(from, to)


func _drag() -> void:
	var drags: bool = seen.ambush_stage() == Ambush.Stage.LIES and seen.velocity.length_squared() > 4.0
	for n in tines.size():
		if not drags:
			_dragged[n] = -1
			continue
		var at: Vector2 = tines[n].global_transform * tips[n]
		if _dragged[n] < 0 or _furrows.is_bent(_dragged[n], at, BENT, LONGEST):
			_dragged[n] = _furrows.begin(at)
		_furrows.grow(_dragged[n], at)
