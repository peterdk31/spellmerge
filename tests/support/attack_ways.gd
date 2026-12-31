extends RefCounted
## Whether an attack of a body's plans can be dodged by a player: played again and again from one spot (`WayThrough`), aimed
## as late as its aim can still follow (`AIProfile.aim_lock`), by walking or, where that is not enough, with one dash.
##
##     var ways := AttackWays.new(root, boss.stats.spell_scale)
##     ways.play(profile, plan, staffs)
##     ways.idle    # the staffs that struck nowhere, so the test would prove nothing of them
##     ways.unwalked    # the staffs whose cast alone cannot be walked out of, once warned
##     ways.lost    # the starts there is no way out from
##
## A move of the body itself (a plow on a dash) is not played, for no body is here: what it leaves behind is, and its lane is
## compared with how far a player walks out of it in time (`lane_missed`).
##
## The aim is one for the whole attack (along +x): this shows that a cast can be got out of, and that what an attack's staffs
## fill the hall with leaves room, not that whoever is aimed at anew by each cast gets out of every one.

const StaffKit := preload("res://tests/support/staff_kit.gd")
const AIFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const WayThrough := preload("res://tests/support/way_through.gd")
## A boss's hall round it, half its size (the least: 768x384, the boss near its middle).
const HALL := Vector2(320.0, 188.0)
## The Dash card (content/spells/carriers/dash), and a walking wizard, slower than the game's 90 a second.
const DASH: float = 80.0
const WALK: float = 80.0
const WALKS: PackedFloat32Array = [65.0, 90.0, 130.0, 170.0]
## What makes a cast a run of the body: a staff's cards up to and with its dash are not played, what is left of them is.
const RUN: StringName = &"dash"

var idle: PackedStringArray = PackedStringArray()
var lost: Array[Vector2] = []
## The staffs a player who only walks, from the first tick the aim stands, cannot get out of alone, with the starts; from
## `WALKS` off: who stands right on top of a boss may well be hit (the owner, 2026-12-29).
var unwalked: Dictionary[String, Array] = {}
## Whether it took the dash.
var dashed: bool = false
var _root: Node
var _scale: float


func _init(root: Node, spell_scale: float) -> void:
	_root = root
	_scale = spell_scale


func play(profile: AIProfile, plan: AttackPlan, staffs: Array[StaffCards]) -> void:
	idle.clear()
	lost.clear()
	unwalked.clear()
	dashed = false
	var played: Array[StaffCards] = []
	for at: int in plan.staffs:
		var entry: StaffCards = _left_of_a_run(staffs[at])
		if entry == null:
			continue
		played.append(entry)
		var one: WayThrough = _way(profile, plan, [entry] as Array[StaffCards], 0.0, WALKS)
		if not one.struck:
			idle.append(entry.staff.display_name)
		if not one.lost().is_empty():
			unwalked[entry.staff.display_name] = one.lost()
	if played.is_empty():
		return
	lost = _way(profile, plan, played, 0.0).lost()
	if not lost.is_empty():
		dashed = true
		lost = _way(profile, plan, played, DASH).lost()


## For each run of the body in it: how many pixels a player is short of walking out of its lane, `radius` to a side.
func lane_missed(profile: AIProfile, plan: AttackPlan, staffs: Array[StaffCards], radius: float) -> float:
	var worst: float = -INF
	for at: int in plan.staffs:
		if staffs[at].cards.has(RUN):
			worst = maxf(worst, radius + WayThrough.BODY - WALK * _late(profile, plan, staffs[at].staff))
	return worst


func _way(profile: AIProfile, plan: AttackPlan, played: Array[StaffCards], dash: float, ranges: PackedFloat32Array = WayThrough.RANGES) -> WayThrough:
	var fx := AIFixture.new(_root, 0)
	var way := WayThrough.new(fx.spells, fx.projectiles, HALL)
	way.arcs = true
	way.dash = dash
	way.ranges = ranges
	var compiled: Array[CompiledStaff] = []
	var waits := PackedFloat32Array()
	for entry in played:
		var staff := entry.staff.duplicate() as StaffBase
		staff.wind_up = _late(profile, plan, entry.staff)
		compiled.append(StaffKit.foes_staff(fx.spells, entry.cards, staff, _scale))
		# (One a plan casts once comes again only with the next attack.)
		waits.append(entry.staff.wind_up + entry.staff.cooldown if not plan.casts_once() else plan.seconds)
	way.play(compiled, waits, plan.seconds + 3.0, plan.gap)
	fx.free_all()
	return way


## How long before it strikes its aim stands.
static func _late(profile: AIProfile, plan: AttackPlan, staff: StaffBase) -> float:
	return minf(staff.wind_up, profile.aim_lock) if plan.follows and profile.aim_lock > 0.0 else staff.wind_up


## `entry` without the run of the body in it: the cards its end casts (null: none), or itself where it has no run.
static func _left_of_a_run(entry: StaffCards) -> StaffCards:
	var at: int = entry.cards.find(RUN)
	if at < 0:
		return entry
	var left: Array[StringName] = entry.cards.slice(at + 1)
	return StaffCards.make(entry.staff, left) if not left.is_empty() else null
