class_name Phases
extends ActorComponent
## A boss's phases (enemy AI AI7, docs/milestones/M2-enemy-ai.md, "The enemy's data"): the actor
## adds this component itself when its data has `phases` (`EnemyBase.phases`), so a boss is data,
## no scene of its own. It follows the body whoever drives it (a wizard possessing a boss still
## sees it change).
##
## Each step it checks the next phase's condition (`EnemyPhase.health_below`, a fraction of the
## most health, `after_seconds` since the body appeared, or `partner_falls`); the first that holds starts, once,
## in order. **Not during a possession** (boss plan OB7): a phase whose condition is met while the
## body is possessed starts when the possession ends, so the possessor never loses its staffs
## mid-cast. Starting one: its stats, when it names some, become the body's (`Stats.apply`; null
## keeps the last), the body is protected for its `transition` (`Health.protect`), its
## staffs are replaced (`Inventory.replace_hands`, items I8: the Caster's follow; each pool full), its look changes (the body's
## size here; the Face's style and glow and the sprite by whoever draws them, from `started`), and the
## controller hears it (`ActorController.phase_started`: an AI stands through the transition and
## takes the phase's profile).
##
## **Its adds** (boss plan OB13, `EnemyPhase.adds`, `EnemyAdds`): as a phase starts, each of its adds
## entries is asked for on the bus (`adds_requested`: the body's actor id, the entry, its `key` and
## not a wave), and an entry with waves is asked again every `every` seconds while the phase lasts
## (`wave` true; or `after_last` seconds after the last of them fell), counted by the body's own steps
## and not while it is possessed (whoever drives it calls nobody). Flow stands them (how many by the players in play, under the entry's cap) and lets
## them crumble when the body dies; the next phase's adds replace the last's waves. Flow tells it how
## many of each entry it still has (`count_adds`), so a phase may ask (`adds_left`, `adds_left_of`).
##
## **A phase that holds and dazes it** (graveyard GY12): the adds of its entries that hold
## (`EnemyAdds.holds`) keep the body unhurt (`Health.hold`) from the phase's start until none is left, or
## for `held_most` seconds, when they are let go (`adds_dismissed`: they crumble) with no daze. As the
## last add of its entries that daze (`EnemyAdds.dazes`) falls, Combat dazes the body
## (`Combat.daze`), each time a wave of them is broken. The next phase waits for both to end.
##
## **A phase whose health waits** (`EnemyPhase.health_waits`): the body's health stands at the phase's mark for so many
## seconds from its first attack on (`Health.wait_at`), and no hit takes it past the mark before the phase began. The
## next phase waits for the end of it.
##
## **A phase that sets props** (`EnemyPhase.props`, `PhaseProps`): as it starts each entry is asked for on the bus
## (`props_set_requested`); Flow sets the room's props, in the entry's order and time, while the phase lasts.
## It may call the room's waves too (`EnemyPhase.tides`, `tides_called`): the tide area runs them.
##
## **A phase that opens or shuts what the body carries before it** (`EnemyPhase.front`, `FrontGuard.take_phase`).
##
## **A phase that sets its charges** (`EnemyPhase.charges`, `SkyCall.take_phase`).
##
## **A phase that clears the air** (`EnemyPhase.clears_air`): before anything else of it, the body's live
## spells end (`Spells.clear_air`) and the adds of its earlier phases are let go.
##
## **A phase that throws off a daze** (`EnemyPhase.ends_daze`, `Combat.undaze`): whatever dazed the body ends.
##
## **A phase that bursts** (`EnemyPhase.bursts`: a mini boss shattering into smaller ones): the body
## stands its `transition` out, protected, as any phase's; then it asks for its burst
## (`burst_requested`): Flow stands its adds (not as the phase starts) and, if any stood, crumbles the
## body (its death told as any other, nobody's kill, its parts flying apart), so what it burst into
## rises where it fell; if none could stand, it lives on. Counted by the body's own steps, not while it
## is possessed, as the waves are.

## Its own signals. They are an object's that is no Node, so a step may send and connect them on the
## tick's thread, which the engine refuses of a Node in the tree (gameplay/actor/README.md, "A body's
## own signals"). Each is read through the property of its name below (`started.emit(...)`,
## `started.connect(...)`), never by name on the node; the script's own sends go to the object itself
## (`_signals.<name>.emit(...)`: no call of the getter).
class Signals extends RefCounted:
	## A phase began: its index in the data's `phases`, and the phase.
	signal started(index: int, phase: EnemyPhase)


## Not state: the object of its signals (core/sim/README.md).
const DERIVED: Array[StringName] = [&"_signals"]

## Not state: the object of its signals (`Signals`), made with it and kept for as long as it lives; a
## listener's connection is to that object.
var _signals: Signals = Signals.new()
var started: Signal:
	get:
		return _signals.started

## The phases, in order (from the data).
var list: Array[EnemyPhase] = []
## The index of the phase in play (-1: the data's own staffs, before the first).
var current: int = -1
## Seconds since the body appeared.
var elapsed: float = 0.0
## Seconds to the next wave of each adds entry of the phase in play (one a entry; 0 for none).
var wave_left: PackedFloat64Array = PackedFloat64Array()
## How many adds of each entry of the phase in play live or are still to come (`count_adds`).
var adds_up: PackedInt32Array = PackedInt32Array()
## Seconds until the phase in play bursts (`EnemyPhase.bursts`; below 0: none due).
var burst_left: float = -1.0
## True while adds of the phase in play hold the body unhurt, and for how many seconds more at the
## most (0 with `held`: no limit).
var held: bool = false
var held_left: float = 0.0
## True while adds that daze the body as the last of them falls are up.
var daze_armed: bool = false
## Seconds left of the daze the phase in play asked for.
var daze_left: float = 0.0

## Seconds the health still waits at the mark of the phase in play (`EnemyPhase.health_waits`).
var waits_left: float = 0.0

## Seconds until the phase in play's transition ends and its `done_cue` shows (below 0: none due).
var done_left: float = -1.0

## How many adds entries a phase may have: an entry's `key` is its phase's index times this, plus
## its own index.
const ADDS_MOST: int = 16


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	list = owner_actor.data.phases if owner_actor.data != null else ([] as Array[EnemyPhase])


## Move time on and start the next phase when its condition holds.
func step(delta: float) -> void:
	elapsed += delta
	_watch_holders(delta)
	_count_done(delta)
	_count_wait(delta)
	if actor.possessed_by == null:
		_count_waves(delta)
		_count_burst(delta)
	var next: int = current + 1
	if next >= list.size() or held or daze_left > 0.0 or waits_left > 0.0:
		return
	var phase: EnemyPhase = list[next]
	if phase == null or actor.possessed_by != null or not _holds(phase):
		return
	begin(next)


## Start phase `index` now, whatever its condition.
func begin(index: int) -> void:
	if index < 0 or index >= list.size() or list[index] == null:
		return
	current = index
	actor.view_due = true
	var phase: EnemyPhase = list[index]
	if actor.fade != null:
		# The phase shows itself: a fade that has not gone yet is called off.
		actor.fade.cancel()
	if actor.ambush != null:
		actor.ambush.cancel()
	if actor.snuffing != null:
		actor.snuffing.cancel()
	_let_go()
	waits_left = phase.health_waits
	_mark_health()
	if phase.ends_daze and actor.combat != null:
		actor.combat.undaze(actor)
	if phase.clears_air:
		_clear_air(index)
	# The stats first: the staffs below are built at their spell scale.
	var rescaled: bool = phase.stats != null and actor.stats != null and actor.stats.apply(phase.stats)
	if phase.transition > 0.0 and actor.health != null:
		actor.health.protect(phase.transition)
	if phase.heals_to > 0.0 and actor.health != null:
		actor.health.heal(actor.health.max_health * phase.heals_to - actor.health.health)
	done_left = maxf(phase.transition, 0.0) if phase.done_cue != &"" else -1.0
	if rescaled and phase.staffs.is_empty() and actor.caster != null:
		# The staffs it keeps are built again at the new size.
		actor.caster.rebuild()
	if not phase.staffs.is_empty() and actor.caster != null:
		var staffs: Array[StaffBase] = []
		var cards: Array = []
		var levels: Array = []
		var sigils: Array = []
		for entry: StaffCards in phase.staffs.slice(0, EnemyBase.MAX_STAFFS):
			staffs.append(entry.staff if entry != null else null)
			cards.append(entry.cards.duplicate() if entry != null else [])
			levels.append(entry.levels if entry != null else PackedInt32Array())
			sigils.append(entry.sigils if entry != null else [])
		# Through its inventory (every actor has one), so the staffs it holds stay its Caster's (items I8).
		actor.inventory.replace_hands(staffs, cards, levels, sigils)
	if actor.front_guard != null:
		actor.front_guard.take_phase(phase.front)
	if actor.sky_call != null:
		actor.sky_call.take_phase(phase.charges)
	if phase.look != null and phase.look.size > 0.0:
		# The body's size is the game's; the rest of its look is its looks' own, heard from `started`
		# after the tick's steps (the Face's style, glow and row, `Face._on_phase_started`; the
		# sprite, `CreatureLook`): a step calls nothing of a look (perf plan T4-11e).
		actor.set_size(phase.look.size)
	if actor.controller != null:
		actor.controller.phase_started(actor, phase)
	if phase.bursts:
		# Its adds come as it bursts, at its transition's end (`_count_burst`).
		wave_left.resize(0)
		adds_up.resize(0)
		burst_left = maxf(phase.transition, 0.0)
	else:
		_call_adds(index, phase)
	if actor.events != null:
		if not phase.tides.is_empty():
			actor.events.tides_called.emit(actor.id, phase.tides)
		if phase.breaks != null:
			actor.events.floor_break_requested.emit(actor.id, phase.breaks)
		for k in phase.props.size():
			if phase.props[k] != null:
				actor.events.props_set_requested.emit(actor.id, phase.props[k], index)
	_signals.started.emit(index, phase)
	if phase.bursts and burst_left <= 0.0:
		_burst()


## The wait of the health at the phase in play's mark, counted from its first attack on.
func _count_wait(delta: float) -> void:
	if waits_left > 0.0 and not (actor.controller != null and actor.controller.is_yet_to_attack()):
		waits_left = maxf(waits_left - delta, 0.0)
	_mark_health()


## The mark no hit takes the health past now: the phase in play's while it waits, else the next one's that will.
func _mark_health() -> void:
	if actor.health == null:
		return
	var mark: float = list[current].health_below if waits_left > 0.0 else 0.0
	var next: EnemyPhase = list[current + 1] if current + 1 < list.size() else null
	if next != null and next.health_waits > 0.0:
		mark = maxf(mark, next.health_below)
	actor.health.wait_at(mark, waits_left > 0.0)


## The end of the phase in play's transition, shown as it comes.
func _count_done(delta: float) -> void:
	if done_left < 0.0:
		return
	done_left -= delta
	if done_left <= 0.0:
		done_left = -1.0
		actor.show_cue(list[current].done_cue)


## Which adds entry `entry` of phase `phase` is, for Flow's count of those alive (`adds_requested`).
static func adds_key(phase: int, entry: int) -> int:
	return phase * ADDS_MOST + entry


## Flow says how many adds of the entry `key` live or are still to come, as one stands or falls (an
## entry of another phase is not counted).
func count_adds(key: int, many: int) -> void:
	var entry: int = key - adds_key(current, 0)
	if entry >= 0 and entry < adds_up.size():
		var phase: EnemyPhase = list[current]
		if held and many < adds_up[entry] and phase.adds[entry].holds:
			actor.show_cue(phase.holder_falls_cue)
		adds_up[entry] = many


## How many adds of its entry `entry` the phase in play still has, alive or to come.
func adds_left_of(entry: int) -> int:
	return adds_up[entry] if entry >= 0 and entry < adds_up.size() else 0


## How many adds the phase in play still has in all, alive or to come.
func adds_left() -> int:
	var many: int = 0
	for up: int in adds_up:
		many += up
	return many


## Nothing of the phase before holds the body or is to daze it.
func _let_go() -> void:
	_hold(false)
	daze_armed = false
	daze_left = 0.0


func _hold(on: bool) -> void:
	held = on
	if actor.health != null:
		actor.health.hold(on)


## The body's live spells end, and the adds of the phases before `index` are let go.
func _clear_air(index: int) -> void:
	# None of them is counted for the phase that starts.
	adds_up.resize(0)
	if actor.caster != null:
		actor.caster.forget_waits()
	if actor.spells != null:
		var look: PhaseLook = list[index].look
		actor.spells.clear_air(actor.id, look.shatter if look != null else null, actor.place())
	if actor.mover != null:
		actor.mover.hush()
	for at in index:
		if list[at] != null:
			for entry in mini(list[at].adds.size(), ADDS_MOST):
				_dismiss(adds_key(at, entry))


func _dismiss(key: int) -> void:
	if actor.events != null:
		actor.events.adds_dismissed.emit(actor.id, key)


## The adds that hold and daze the body, watched for a step of `delta`: free as none is left to hold
## it or their time is up, dazed as the last that dazes fell. Not stopped by a possession: the
## body is never held for good.
func _watch_holders(delta: float) -> void:
	daze_left = maxf(daze_left - delta, 0.0)
	if current < 0:
		return
	var phase: EnemyPhase = list[current]
	if held:
		var limited: bool = held_left > 0.0
		held_left = maxf(held_left - delta, 0.0)
		if _count_up(phase, true) == 0:
			_hold(false)
		elif limited and held_left == 0.0:
			_hold(false)
			for k in adds_up.size():
				if phase.adds[k] != null and phase.adds[k].holds:
					_dismiss(adds_key(current, k))
			# Those that are left, if any, still count.
			daze_armed = _count_up(phase, false) > 0
	var dazers: int = _count_up(phase, false)
	if daze_armed and dazers == 0:
		daze_left = phase.daze_seconds
		if actor.combat != null:
			actor.combat.daze(actor, phase.daze_seconds, phase.daze_takes)
		actor.show_cue(phase.daze_cue)
	daze_armed = dazers > 0


## How many adds of `phase`'s entries that hold the body (`holding`), or that daze it, are up.
func _count_up(phase: EnemyPhase, holding: bool) -> int:
	var many: int = 0
	for k in adds_up.size():
		if adds_up[k] > 0 and phase.adds[k] != null and (phase.adds[k].holds if holding else phase.adds[k].dazes):
			many += adds_up[k]
	return many


## The phase's burst of adds, and its waves' count started.
func _call_adds(index: int, phase: EnemyPhase) -> void:
	var entries: int = mini(phase.adds.size(), ADDS_MOST)
	wave_left.resize(entries)
	adds_up.resize(entries)
	adds_up.fill(0)
	for k in entries:
		var adds: EnemyAdds = phase.adds[k]
		wave_left[k] = adds.wave_wait() if adds != null and adds.has_waves() else 0.0
		if adds != null and adds.count + adds.per_player > 0:
			_ask(adds, adds_key(index, k), false)
	# Held only by adds that stood or are to come: a body Flow stands none for is as it was.
	if _count_up(phase, true) > 0:
		held_left = phase.held_most
		_hold(true)
	daze_armed = _count_up(phase, false) > 0


## The burst of the phase in play, when its time is up.
func _count_burst(delta: float) -> void:
	if burst_left < 0.0:
		return
	burst_left -= delta
	if burst_left <= 0.0:
		_burst()


## The body bursts: it asks Flow to stand its phase's pieces and crumble it (`burst_requested`); with
## no piece stood it lives on, and never bursts again.
func _burst() -> void:
	burst_left = -1.0
	if current < 0 or current >= list.size() or list[current] == null:
		return
	# No waves: the body that would call them bursts.
	wave_left.resize(0)
	if actor.events != null:
		actor.events.burst_requested.emit(actor.id, current)


## Each wave due of the phase in play.
func _count_waves(delta: float) -> void:
	if current < 0 or wave_left.is_empty():
		return
	var phase: EnemyPhase = list[current]
	# Asked once: a wave called below is up at once, and the others due with it still come.
	var any_up: int = adds_left()
	for k in wave_left.size():
		if wave_left[k] <= 0.0:
			continue
		var adds: EnemyAdds = phase.adds[k]
		if adds.after_last > 0.0 and (any_up if adds.after_all else adds_up[k]) > 0:
			# Its time runs from the last one's fall, of its own or of all.
			wave_left[k] = adds.after_last
			continue
		wave_left[k] -= delta
		if wave_left[k] <= 0.0:
			wave_left[k] += adds.wave_wait()
			_ask(adds, adds_key(current, k), true)


func _ask(adds: EnemyAdds, key: int, wave: bool) -> void:
	if actor.events != null:
		actor.events.adds_requested.emit(actor.id, adds, key, wave)


## True while a phase that begins by its health is still to come: until then Snip finishes nothing (`Combat._snipped`).
func health_to_come() -> bool:
	for index in range(current + 1, list.size()):
		if list[index].health_below > 0.0:
			return true
	return false


func _holds(phase: EnemyPhase) -> bool:
	if phase.health_below > 0.0 and actor.health != null and actor.health.max_health > 0.0:
		if actor.health.health <= actor.health.max_health * phase.health_below:
			return true
	if phase.partner_falls and actor.partners_fallen > 0:
		return true
	return phase.after_seconds > 0.0 and elapsed >= phase.after_seconds
