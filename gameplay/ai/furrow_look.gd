class_name FurrowLook
extends ActorLook
## The furrows a body with tines scratches into the floor (`Furrows`; docs/milestones/mini-bosses.md, the Rake):
##
## - **As it winds up** the staff whose `wind_cue` is `combs`, one runs out along every way its shots will fly
##   (`SpellRuntime.carrier_ways`, read as the wind-up begins: side by side, by Broadside), from the share `from` of it
##   on: the warning. Its aim must stand still meanwhile (an attack plan's does, unless it `follows`).
## - **As it casts them**, a wave of turf runs along each with its shot (`Furrows.surge`).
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

## The wave sets off so long after its shots (s): the lawn rises where they have passed.
const BEHIND: float = 0.07

var _furrows: Furrows = null
## The cast it scratches for (0: none), the ways its shots will fly (from, to, from...), and their furrows.
var _tag: int = 0
var _staff: int = -1
var _ways: PackedVector2Array = PackedVector2Array()
var _rows: PackedInt32Array = PackedInt32Array()
## How its shots fly: their speed at first and at last (px a second), how that eases, and how long (s); how long the
## wave has run with them; and whether these furrows still wait for it.
var _pace: Vector4 = Vector4.ZERO
var _runs: float = 0.0
var _waits: bool = false
## The furrows a wave runs along, and how far each wave threw up turf last.
var _surging: PackedInt32Array = PackedInt32Array()
var _thrown: PackedFloat32Array = PackedFloat32Array()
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
	var spell: CompiledSpell = actor.spells.profile(sent[8])
	var pace := Vector4.ZERO
	if spell != null:
		pace = Vector4(spell.speed * spell.speed_start, spell.speed * spell.speed_end, spell.speed_ease, spell.lifetime)
	return [actor.spells.carrier_ways(sent[8], sent[3], sent[4]), pace, actor.spells.flower_beds()]


func _on_cast_winding(_caster: int, staff: int, _card: StringName, _origin: Vector2, _direction: Vector2, _seconds: float, _tint: Color, _look: int, tag: int, cue: StringName, _look_cards: Array[StringName], _look_seconds: PackedFloat32Array, ways: PackedVector2Array, pace: Vector4, beds: Array[Rect2]) -> void:
	if _furrows == null:
		return
	_know(beds)
	if cue != combs or combs == &"":
		return
	_tag = tag
	_staff = staff
	_ways = ways
	_pace = pace
	_waits = true
	_rows.clear()


func _comb() -> void:
	if _tag == 0:
		return
	var view: SpellsView = SpellsView.of(actor.spells)
	if view == null or not view.is_winding(actor.id, _staff) or not seen.is_telegraphing():
		_tag = 0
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


## A cast that was broken off never leaves, and no wave runs.
func _on_cast_left(caster: int, staff: int) -> void:
	if actor != null and caster == actor.id and staff == _staff and _waits and _furrows != null:
		_waits = false
		_surge()


## Its shots are off: a wave runs along each furrow under its own.
func _surge() -> void:
	_surging = _rows.duplicate()
	_thrown.resize(_surging.size())
	_thrown.fill(0.0)
	for row in _surging:
		_furrows.surge(row)
	_runs = -BEHIND


func _throw(delta: float) -> void:
	if _surging.is_empty():
		return
	# (As the shots' own speed goes, `ProjectileManager.set_speed_curve`.)
	_runs += delta
	if _runs < 0.0:
		return
	var far_on: float = lerpf(_pace.x, _pace.y, pow(clampf(_runs / maxf(_pace.w, 0.01), 0.0, 1.0), _pace.z)) * delta
	var runs: bool = false
	for n in _surging.size():
		if not _furrows.is_surging(_surging[n]):
			continue
		runs = true
		_furrows.run_on(_surging[n], far_on)
		var at: Vector2 = _furrows.front_of(_surging[n])
		if at == Vector2.INF:
			continue
		var far: float = at.distance_to(_furrows.start_of(_surging[n]))
		if far - _thrown[n] >= turf_every * (0.7 + 0.1 * float(n % 4)):
			_thrown[n] = far
			LookCues.ask(bed_cue if _furrows.is_over_bed(_surging[n]) else turf_cue, actor.id, at, _ways[1] - _ways[0])
	if not runs:
		_surging.clear()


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
