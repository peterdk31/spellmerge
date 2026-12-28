extends "res://tests/bots/wizard_fight.gd"
## Whether every attack of the wizard has a way out: a search for a walk through his fight in which nobody is hit once
## (no dash, no shield, no healing), in the real game. Not run in the build.
##
##     godot --headless --fixed-fps 60 --path . --script res://tests/bots/wizard_perfect.gd -- --phase=2 --seconds=25
##
## It plays the next AHEAD ticks and writes down every shot, blow and hit, goes back to the snapshot before them, plans
## a walk through what it saw (tests/support/way_planner.gd), plays that, and plans again while somebody is still hit;
## then a leg of LEG ticks of it stands. With no way through it goes back some legs and plans farther. The walk found is
## played once more from the start and its hits counted. `--turn=` how far from him they like to stand (a row of
## FARS), `--players=` how many walk; `--safe=` how many of them must stay unhit (else all): the others walk by the eye
## (`_way_by`) and may be hit, so it shows that each has a way in the middle of a full party; `--from=` the seconds of
## the phase that are played first, everybody walking by the eye, before it searches (a long phase of a full party is
## shown in stretches that overlap); `--limit=` the seconds after which it gives up. `--casts`: they cast at him all
## the while, so the Favourite (`--king`) has a spell of theirs to copy (alone: a group's own spells hit each other).

const ReaderScript := preload("res://tests/support/pattern_reader.gd")
const GrownScript := preload("res://bench/bots/grown_builds.gd")
## What they cast at him with `--casts`: the fighters' fan (bench/bots/bot_builds.gd), and its hand.
const FAN: Dictionary = {"name": "fan", "staffs": [[&"dash"], [&"homing", &"plus_two", &"bolt"]]}
const CASTS_WITH: int = 1
const POLICIES: int = 7
const PlannerScript := preload("res://tests/support/way_planner.gd")
const LEG: int = 32
const AHEAD: int = 104
const FAR_AHEAD: int = 168
## Plans tried from one place, and the legs it goes back when none of them holds: one more each time it is stopped
## before it came further (a corner it walked into long ago), up to so many, then few again.
const PLANS: int = 4
const BACK: int = 3
const FAR_BACK: int = 14
## How long past a leg nobody may be hit for it to be taken at once, and at all (ticks).
const SAFE: int = 60
const FAIR: int = 6
## How far from him they like to stand (least and most), by turns as it comes back to a place and tries anew.
const FARS: Array[Vector2] = [Vector2(100.0, 170.0), Vector2(60.0, 110.0), Vector2(150.0, 260.0), Vector2(30.0, 80.0)]
## What a hit that is no shot's marks on the plan: all of his reach round him for a blow that is aimed or goes round
## (it would follow whoever steps aside too early), else so far round where it struck; so many ticks round it.
const BLOW: float = 26.0
const ROUND_HIM: Array[StringName] = [&"katana", &"hammer", &"scythe"]
const BLOW_LASTS: int = 12
## How far past a blow's edge they walk (its own size with it), and how near him they walk round him.
const CLEAR_BY: float = 16.0
const KEEPS_OFF: float = 50.0
## A beam is marked on the plan as points so far apart.
const BEAM_STEP: float = 6.0


## A seat that walks a list of ways, one each `PlannerScript.STEP` ticks.
class Walk extends FrameSource:
	var ways := PackedInt32Array()
	var tick: int = 0
	## The boss its spell goes at, all the while (null: it casts nothing), and whose it is.
	var foe: Actor = null
	var wizard: Actor = null

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		frame.clear()
		@warning_ignore("integer_division")
		var step: int = tick / PlannerScript.STEP
		tick += 1
		if step < ways.size() and ways[step] < PlannerScript.WAYS:
			frame.set_move(Vector2.from_angle(TAU * ways[step] / PlannerScript.WAYS))
		if is_instance_valid(foe) and is_instance_valid(wizard):
			frame.set_aim((foe.place() - wizard.place()).normalized())
			frame.press(CASTS_WITH)


## A leg of the walk that stands: the game before it, and each wizard's ways through it.
class Leg extends RefCounted:
	var before: Snapshot = null
	var ways: Array[PackedInt32Array] = []


var _walks: Array[Walk] = []
var _reader := ReaderScript.new()
var _planner := PlannerScript.new()
var _limit: float = 75.0
## The policy the play under way walks by (-1: its ways), and the times it has gone back.
var _policy: int = -1
var _turn: int = 0
## The tick of the play under way, and its hits: seat, tick, where, whether a shot's.
var _at: int = 0
var _hits: Array[Array] = []
## So many of the seats must stay unhit (0: all).
var _safe: int = 0
## The seconds played before the search.
var _from: float = 0.0
## Blows that struck in the plays from the place it plans at now: x, y, how far round, and the tick.
var _blows: Array[Vector4] = []
## The hits since it last came further, in words, by the attack under way: what stops it.
var _by: Dictionary[String, int] = {}
## How far his widest blow without a hollow middle reaches.
var _all_round: float = 0.0
var _tick_node: Node = null
var _casts: bool = false
## How many holes the floor of the plan has of those that gave way, and how far off their edge it walks (px).
var _gone: int = -1
const EDGE: float = 2.0


func read_arg(name: String, value: String) -> void:
	super.read_arg(name, value)
	match name:
		"--limit": _limit = value.to_float()
		"--turn": _turn = value.to_int()
		"--casts": _casts = true
		"--safe": _safe = value.to_int()
		"--from": _from = value.to_float()


func play() -> void:
	_tick_node = root.get_node("Tick")
	_tick_node.call("go_one_thread")
	_safe = clampi(_safe, 1, _players) if _safe > 0 else _players
	for seat in _players:
		_walks.append(Walk.new())
		root.get_node("Frames").call("set_source", seat, _walks[seat])
		if _casts:
			_walks[seat].foe = _boss
			_walks[seat].wizard = _wizards[seat]
			if not GrownScript.grow(_wizards[seat], FAN, 0):
				fail("P%d has no build" % (seat + 1))
	EventBus.of(root).hit_landed.connect(_on_perfect_hit)
	_lay_floor()
	_tick_node.set_physics_process(false)
	for hand in _boss.caster.staff_count:
		var sense: CastSense = _boss.caster.next_cast_sense(hand)
		if sense != null and sense.strikes_from == 0.0 and sense.close_reach > 30.0 and sense.close_reach < 120.0 and sense.reach > 0.0:
			_all_round = maxf(_all_round, sense.close_reach)
	await _play_on(_from)
	var legs: int = ceili(_seconds * 60.0 / LEG)
	var walk: Array[Leg] = []
	var began: int = Time.get_ticks_msec()
	var deepest: int = 0
	var here: Snapshot = _take()
	var ahead: int = AHEAD
	var stopped: int = 0
	while walk.size() < legs and Time.get_ticks_msec() - began < _limit * 1000.0:
		await process_frame
		var leg: Leg = _find_leg(here, ahead)
		if leg != null:
			walk.append(leg)
			_run_ways(leg.ways, LEG, false)
			here = _take()
			if walk.size() > deepest:
				deepest = walk.size()
				ahead = AHEAD
				stopped = 0
				_by.clear()
			continue
		ahead = FAR_AHEAD
		_turn += 1
		var back: int = BACK + stopped % (FAR_BACK - BACK + 1)
		stopped += 1
		for i in mini(back, walk.size()):
			here = walk.pop_back().before
		if walk.is_empty() and deepest == 0:
			break
	var found: bool = walk.size() >= legs
	var seconds: float = deepest * LEG / 60.0
	print("%s: phase %d from %.0f s, %d of %d players, %.1f of %.1f s walked unhit, %.0f s searched" % ["FOUND" if found else "NOT FOUND, at best", _phase, _from, _safe, _players, seconds, _seconds, (Time.get_ticks_msec() - began) / 1000.0])
	if not found:
		print("ran into, past there: %s" % [_by])
	else:
		_restore(walk[0].before)
		var hits: int = 0
		var casts: Dictionary[String, int] = {}
		EventBus.of(root).cast_left.connect(func(actor: int, staff: int) -> void:
			if actor == _boss.id:
				var cast_from: StaffBase = _boss.caster.staff_of(staff)
				var named: String = "%d %s" % [_boss.phases.current + 1, cast_from.display_name]
				casts[named] = casts.get(named, 0) + 1)
		for leg in walk:
			_run_ways(leg.ways, LEG, false)
			hits += _hits.size()
		print("played again: %d hits; his health %.0f of %.0f; his casts, by phase: %s" % [hits, _boss.health.health, _boss.health.max_health, casts])
	_tick_node.set_physics_process(true)


## `seconds` of the fight with everybody walking by the eye, whatever hits them.
func _play_on(seconds: float) -> void:
	var must: int = _safe
	_safe = 0
	for leg in roundi(seconds * 60.0 / LEG):
		await process_frame
		_lay_floor()
		_planner.seen.clear()
		var ways: Array[PackedInt32Array] = []
		for seat in _players:
			ways.append(PackedInt32Array())
		_run_ways(ways, LEG, true)
	_safe = must
	_by.clear()


## A leg from `here` in which nobody is hit, and for as long after it as can be had; null: none was found. First
## planned walks, then the ways a person walks without a plan (`_way_by`).
func _find_leg(here: Snapshot, ahead: int) -> Leg:
	var ways: Array[PackedInt32Array] = []
	for seat in _players:
		ways.append(PackedInt32Array())
	_blows.clear()
	var best: Array[PackedInt32Array] = []
	var longest: int = LEG + FAIR
	for plan in PLANS + POLICIES:
		_restore(here)
		_lay_floor()
		var heart: Vector2 = _boss.place()
		var feet := PackedVector2Array()
		for wizard in _wizards:
			feet.append(wizard.place())
		_planner.seen.clear()
		_policy = plan - PLANS if plan >= PLANS else -1
		if _policy >= 0:
			for seat in _players:
				ways[seat] = PackedInt32Array()
		_run_ways(ways, ahead, true)
		_policy = -1
		var first: int = _hits[0][1] if not _hits.is_empty() else ahead
		if first >= longest:
			longest = first
			best = ways.duplicate(true)
		if first >= mini(LEG + SAFE, ahead) and plan > 0:
			break
		if plan >= PLANS - 1:
			continue
		_mark_blows()
		for seat in range(_safe, _players):
			ways[seat] = PackedInt32Array()
		for seat in _safe:
			var wizard: Actor = _wizards[seat]
			ways[seat] = _planner.plan(feet[seat], wizard.body_offset, wizard.hurtbox.outer_radius(), wizard.mover.speed / 60.0, heart, FARS[_turn % FARS.size()])
			ways[seat].remove_at(ways[seat].size() - 1)
	_restore(here)
	if best.is_empty():
		return null
	var leg := Leg.new()
	leg.before = here
	leg.ways = best
	return leg


## The floor as it can be walked on, without what is about to give way (`FloorBreaks`): read anew as that changes.
func _lay_floor() -> void:
	var breaks: FloorBreaks = (root.get_node("Flow") as Object).get("floor_breaks")
	var goes: Array[Rect2] = []
	var biome: BiomeWorld = (root.get_node("Flow") as Object).get("biome")
	for row in breaks.rooms.size():
		var how: FloorBreak = breaks.breaks[row]
		for n in how.holes.size():
			if how.falls_at[how.pieces[n]] - breaks.clocks[row] < FAR_AHEAD / 60.0:
				goes.append(Rect2(how.holes[n].position + biome.room_rect(breaks.rooms[row]).position, how.holes[n].size))
	if goes.size() == _gone and _planner.wide > 0:
		return
	_gone = goes.size()
	var grid: RoomGrid = _boss.projectiles.grid()
	_planner.lay(grid, grid.place_rect(grid.place_at(_boss.place())), _wizard.footprint.radius if _wizard.footprint != null else 6.0)
	for hole: Rect2 in goes:
		_planner.shut(hole.grow(EDGE))


## The blow he winds up now: from how near and how far it strikes (ZERO: none).
func _blow_now() -> Vector2:
	var brain: AIBrain = (_boss.controller as AIController).brain
	var plan: AttackPlan = AIAttackPlans.current(brain) if brain.state == AIBrain.State.ATTACK else null
	if plan == null:
		return Vector2.ZERO
	for hand in _boss.caster.staff_count:
		if not _boss.spells.is_winding(_boss.id, hand):
			continue
		var sense: CastSense = _boss.caster.next_cast_sense(hand)
		if sense != null and sense.close_reach > 30.0 and sense.close_reach < 120.0:
			return Vector2(sense.strikes_from, sense.close_reach)
	return Vector2.ZERO


## The way seat `seat` walks now by the policy: away from him, round him one way or the other, clear of what it sees; from
## the fifth on out of a blow he winds up (or in under one that lands farther out), else clear of what it sees, or round him.
func _way_by(seat: int) -> int:
	var wizard: Actor = _wizards[seat]
	var off: Vector2 = wizard.place() - _boss.place()
	var to: Vector2 = off.normalized()
	# (Beside those who must stay unhit, each its own.)
	var policy: int = _policy if _policy >= 0 else 3 + seat % 3
	match policy:
		1: to = to.rotated(PI * 0.4)
		2: to = to.rotated(-PI * 0.4)
		3: to = _reader.way_out(wizard, _boss.place(), _planner.box.grow(-40.0)) - wizard.place()
	if policy >= 4:
		var blow: Vector2 = _blow_now()
		var far: float = off.length()
		if blow != Vector2.ZERO and far < blow.y + CLEAR_BY and far > blow.x - CLEAR_BY:
			to = -off.normalized() if blow.x > CLEAR_BY and far - blow.x < blow.y - far else off.normalized()
		elif policy == 4 or far < KEEPS_OFF:
			to = _reader.way_out(wizard, _boss.place(), _planner.box.grow(-60.0)) - wizard.place()
		else:
			to = to.rotated(PI * (0.5 if policy == 5 else -0.5))
	if to.length() < 0.5:
		return PlannerScript.WAYS
	var way: int = posmod(roundi(to.angle() / TAU * PlannerScript.WAYS), PlannerScript.WAYS)
	# Along a wall or a hole's edge, not into it.
	for turn: int in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5]:
		var tried: int = posmod(way + turn, PlannerScript.WAYS)
		var cell: Vector2 = (wizard.place() + Vector2.from_angle(TAU * tried / PlannerScript.WAYS) * 14.0 - _planner.box.position) / PlannerScript.CELL
		if _planner.box.size.x > 0.0 and cell.x >= 0.0 and cell.y >= 0.0 and cell.x < _planner.wide and cell.y < _planner.high and _planner.free[int(cell.y) * _planner.wide + int(cell.x)] != 0:
			return tried
	return way


## The blows that struck anybody in any play from here, put into what the planner saw.
func _mark_blows() -> void:
	for blow in _blows:
		for look in range(maxi(int((blow.w - BLOW_LASTS) / PlannerScript.LOOK), 0), mini(int((blow.w + BLOW_LASTS) / PlannerScript.LOOK) + 1, _planner.seen.size())):
			_planner.seen[look].append_array([blow.x, blow.y, blow.z])


## Plays `ticks` with each seat walking its ways; `looks`: writing down the shots for the planner.
func _run_ways(ways: Array[PackedInt32Array], ticks: int, looks: bool) -> void:
	_hits.clear()
	for seat in _players:
		_walks[seat].ways = ways[seat]
		_walks[seat].tick = 0
	for i in ticks:
		_at = i
		if i % PlannerScript.STEP == 0 and (_policy >= 0 or looks):
			for seat in range(0 if _policy >= 0 else _safe, _players):
				ways[seat].append(_way_by(seat))
				_walks[seat].ways = ways[seat]
		_tick_node.call("run", 1.0 / 60.0)
		if looks and i % PlannerScript.LOOK == PlannerScript.LOOK - 1:
			_reader.look(_boss.projectiles, _boss.spells)
			var shots := PackedFloat32Array()
			for shot: Vector3 in _reader.shots.values():
				shots.append_array([shot.x, shot.y, shot.z])
			for mark: Vector4 in _reader.marks:
				if mark.w <= 4.0:
					shots.append_array([mark.x, mark.y, mark.z])
			for beam: PackedFloat32Array in _reader.beams.values():
				var from := Vector2(beam[0], beam[1])
				var to := Vector2(beam[2], beam[3])
				var points: int = ceili(from.distance_to(to) / BEAM_STEP)
				for point in points + 1:
					var on: Vector2 = from.lerp(to, float(point) / maxi(points, 1))
					shots.append_array([on.x, on.y, beam[4]])
			_planner.saw(shots)


func _take() -> Snapshot:
	return Snapshot.take(_tick_node.call("state_areas"), root)


func _restore(to: Snapshot) -> void:
	var wrong: PackedStringArray = to.restore(_tick_node.call("state_areas"), root)
	if not wrong.is_empty():
		fail("restored with problems: %s" % wrong[0])


func _on_perfect_hit(_by_whom: int, target: Node, amount: float, _where: Vector2, kind: StringName, _shot: int, card: StringName) -> void:
	var seat: int = _wizards.find(target)
	if seat < 0 or amount <= 0.0:
		return
	# Kept alive, so what comes after is seen too.
	var wizard: Actor = _wizards[seat]
	wizard.health.heal(1000.0)
	if seat >= _safe:
		return
	_hits.append([seat, _at])
	if kind != &"shot":
		var middle: Vector2 = wizard.place() + wizard.body_offset
		if ROUND_HIM.has(card):
			var him: Vector2 = _boss.place() + wizard.body_offset
			_blows.append(Vector4(him.x, him.y, maxf(him.distance_to(middle) + 6.0, _all_round), _at))
		else:
			_blows.append(Vector4(middle.x, middle.y, BLOW, _at))
	var what: String = "attack %d %s %s" % [(_boss.controller as AIController).brain.attack_next, kind, card]
	_by[what] = _by.get(what, 0) + 1


## The single hits are the search's own: nothing is printed for them.
func _on_hit(_by_whom: int, _target: Node, _amount: float, _where: Vector2, _kind: StringName, _shot: int, _card: StringName) -> void:
	pass
