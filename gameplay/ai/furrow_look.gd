class_name FurrowLook
extends ActorLook
## The furrows a body with tines scratches into the floor (`Furrows`; docs/milestones/mini-bosses.md, the Rake):
##
## - **As it winds up** the staff whose `wind_cue` is `combs`, one runs out along every way its shots will fly
##   (`SpellRuntime.carrier_ways`, read as the wind-up begins: side by side, by Broadside), from the share `from` of it
##   on: the warning. Its aim must stand still meanwhile (an attack plan's does, unless it `follows`).
## - **As it drags itself along the floor** (`LieInWait.creeps`) one behind each of its `tines`.
##
## Drawn only.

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

var _furrows: Furrows = null
## The cast it scratches for (0: none), the ways its shots will fly (from, to, from...), and their furrows.
var _tag: int = 0
var _staff: int = -1
var _ways: PackedVector2Array = PackedVector2Array()
var _rows: PackedInt32Array = PackedInt32Array()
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


func furrows() -> Furrows:
	return _furrows


func step(delta: float) -> void:
	_furrows.step(delta)
	_comb()
	_drag()


## The ways of the cast that winds up, if it is this body's to scratch for: null leaves the event.
func _winding_moment(sent: Array) -> Variant:
	if actor == null or sent[0] != actor.id or sent[9] != combs or combs == &"":
		return null
	return [actor.spells.carrier_ways(sent[8], sent[3], sent[4])]


func _on_cast_winding(_caster: int, staff: int, _card: StringName, _origin: Vector2, _direction: Vector2, _seconds: float, _tint: Color, _look: int, tag: int, _cue: StringName, _look_cards: Array[StringName], _look_seconds: PackedFloat32Array, ways: PackedVector2Array) -> void:
	_tag = tag
	_staff = staff
	_ways = ways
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
