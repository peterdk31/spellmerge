class_name SpellStanding
extends Object
## Time standing still (core/spells/spells.gd): what the runtime keeps by its clock for casters whose time
## stands (`StoppedTime`: the Pocket Watch) is put off by each step that passes over it, and each carrier's
## rows of theirs are set aside for its step (`StandingRows`). What counts down asks `Runtime.stands` where
## it does. Methods working on the runtime (`rt`), whose members hold all of it (core/README.md, "The spell
## runtime").

const Runtime := preload("res://core/spells/spells.gd")

## Not state (core/sim/README.md): the runtime, its arrays (shared, linked by `link`) and scratch.
const DERIVED: Array[StringName] = [&"rt", &"rows", &"_wind_due", &"_pour_until", &"_pending", &"_penta_rings", &"_zappers", &"_rec_zapped_at", &"_rec_zapped_count", &"_rec_due_at", &"_rec_due_count"]
## The members that are this job's own, not the runtime's.
const OWN: Array[StringName] = [&"rt", &"rows"]

var rt: Runtime = null
var rows: StandingRows = StandingRows.new()
var _wind_due: PackedFloat64Array
var _pour_until: PackedFloat64Array
var _pending: Array[Runtime.PendingLaunch]
var _penta_rings: Dictionary
var _zappers: PackedInt32Array
var _rec_zapped_at: PackedFloat64Array
var _rec_zapped_count: PackedInt32Array
var _rec_due_at: PackedFloat64Array
var _rec_due_count: PackedInt32Array


## Takes the runtime's arrays, by the names in DERIVED (`SpellRuntime._link_jobs`).
func link(runtime: Runtime) -> void:
	rt = runtime
	for name: StringName in DERIVED:
		if not OWN.has(name):
			set(name, runtime.get(name))


## A step of `delta` begins, its clock moved on already: whose time stands still in it, and what is kept
## of the clock for them put off. Nothing but one comparison while no time stands.
func begin(delta: float) -> void:
	var table: Runtime.ActorsScript = rt._actor_table()
	if table == null or table.stopped.left <= 0.0:
		rows.stopped = null
		return
	rows.stopped = table.stopped
	rows.actors = table
	rows.delta = delta
	for index in rt._cooldown_rows:
		@warning_ignore("integer_division")
		if rows.holds(index / SpellLimits.STAFFS):
			_wind_due[index] += delta
			if _pour_until[index] >= 0.0:
				_pour_until[index] += delta
	for launch in _pending:
		if rows.holds(launch.actor):
			launch.due += delta
	for tag: int in _penta_rings:
		if rows.holds(SpellTag.caster_of(tag)):
			_penta_rings[tag] += Vector3(0.0, delta, 0.0)
	for i in rt._zapper_count:
		if rt.projectiles.stands_still(_zappers[i]):
			_put_off_zaps(_zappers[i], delta)
	rt._poses.stand(rows)
	rt._fences.stand(rows)


## The waiting zaps of the shot in `slot`, and those it made, `delta` later.
func _put_off_zaps(slot: int, delta: float) -> void:
	for n in _rec_due_count[slot]:
		_rec_due_at[slot * Runtime.ZAP_DUE + n] += delta
	for n in mini(_rec_zapped_count[slot], Runtime.ZAP_MEMORY):
		_rec_zapped_at[slot * Runtime.ZAP_MEMORY + n] += delta


## Steps `carrier` by `delta`, but for its rows whose casters stand still.
func step_carrier(carrier: Carrier, delta: float) -> void:
	if rows.stopped == null:
		carrier.step(delta)
		return
	carrier.stand(rows)
	carrier.step(delta)
	rows.unpark()
