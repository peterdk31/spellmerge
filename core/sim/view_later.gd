class_name ViewLater
extends RefCounted
## The view's handlers of what the simulation tells, run after the tick's steps (perf plan change 4,
## T4-9: docs/milestones/perf-plan.md). Feel, the HUD, audio and the bodies' looks hear the
## simulation's events (casts, hits, rooms, items, statuses) to draw and sound them; a handler run
## inside the steps would, with the tick on its own thread, run off the main thread. So a view hears
## through here, not by connecting itself:
##
##     ViewLater.hear(events.room_built, _on_room_built)    # not events.room_built.connect(...)
##     ViewLater.hears(events.room_built, _on_room_built)   # not is_connected
##     ViewLater.unhear(events.room_built, _on_room_built)  # not disconnect
##
## While the Tick runs a tick (`holding`, set by the Tick alone; `held`) a call is kept, with its arguments
## (an Array, Dictionary or packed array among them copied, so a sender's later change is not seen), and made
## after the steps (`run`, core/sim/tick.gd), in the order the events were sent; outside a tick (a
## setting, a run's start, a snapshot restored, a test's own emit) it is made at once. The
## simulation's own listeners connect as before and hear an event as it is sent.
##
## A listener differing from another only by its binds counts as the same (Godot's bound callables
## compare equal whatever they bind): bind nothing, or hear each on its own signal.
##
## A relay outlives its listener's object (until the signal is next sent or heard), and a lambda
## whose object is gone answers from freed memory: asked whether it is valid or equal, it read a bad
## object slot now and then (found 2026-12-04: a panels' lambda after a test freed
## its HUD). So a listener that is not a plain method (a lambda, a bound method) is never touched once
## the object it was heard for is gone (`owner`, `_owners`): its relay lets go, its kept call is dropped.
##
## **A moment.** A view that reads what is true only as an event is sent (the cast leaving, the
## spell whose cue it is, where a body stands then: the steps move on before a kept call is made)
## hears it with a moment, a read of the simulation made as the event is sent:
##
##     ViewLater.hear_at(events.cast_left, _on_cast_left, _cast_left_moment)
##
## The moment is called with the event's arguments (one Array) and returns an Array of what it
## read; the listener is called with the event's arguments, then those. A moment is made in the
## steps, so it reads the simulation only (its services and the bodies' rows), never a view's
## nodes or state, and changes nothing.
##
## A moment that returns null leaves the event: its listener is not called, and nothing is kept or
## copied. For an event a view is shown another way (a hit the hit table tells as a row, read in the
## drawn frame: `HitTable.told`), or one that is not its listener's (an impact on a body, to a
## listener of the walls'); that can only be told as it is sent.
##
## **Told another way.** Some events a view hears are sent in hundreds a tick while a staff's triggers
## fire, and each call through a relay costs more than the work it does. Their sender says so while it
## sends one (`apart`) and tells the views itself: a hit's row of the hit table, the walls struck and
## the floor touched in one event after the steps (`Events.walls_struck`, `floors_touched`), a wall's
## end by its impact. A view that is told so hears the event itself with `hear_sent` (`hear_at` and
## this): only what is sent without the word, by hand or by another sender.
##
## Work on the main thread inside the steps (`TreeLater.on_main`: a world built or taken down) makes
## the kept calls first and its own at once, so a listener that reads what the work hands it (the
## layout `room_built` names, which Flow strips right after) reads it as it is sent.
##
## A kept call runs after the steps and before the tree's changes they asked for (`TreeLater.run`)
## and the bodies' places shown, so it meets the nodes as the steps left them. A call whose listener
## is gone by then is dropped. `tests/core/test_view_listeners.gd` holds each view area's listeners
## heard in the steps to a budget.

## What a moment returns to hand its listener nothing more than the event's own arguments (never
## changed: one for every moment).
const NOTHING: Array = []
## `holding_for` on one thread: the Tick's word holds for whoever asks.
const ANYONE: int = -1

## True while the Tick runs a tick (set by the Tick, and lifted by `TreeLater.on_main`): the Tick's
## word, which holds for the tick's thread in its steps and for anyone on one thread (`held`).
static var holding: bool = false
## The thread `holding` holds for (`OS.get_thread_caller_id`), or ANYONE: set by the Tick for the
## length of steps run on the tick's own thread (`Tick.run`), so a call relayed by another thread
## meanwhile (the main thread's) is made at once (perf plan T4-11d).
static var holding_for: int = ANYONE
## True while an event is sent whose views are told of it another way (the class doc): set by its
## sender around the send, put back after.
static var apart: bool = false
## Calls kept since the game began (tests read it; the game never does).
static var kept_total: int = 0
## The calls kept during the tick, in order: each listener and its arguments.
static var _calls: Array[Callable] = []
static var _args: Array[Array] = []
## Each kept call's listener's object, as `owner` (0: a plain method, asked itself).
static var _owners: PackedInt64Array = PackedInt64Array()
## The next kept call to make (`run`): a call that runs `run` again (work on the main thread,
## `TreeLater.on_main`) goes on from here, so every call is made once, in order.
static var _next: int = 0

## A connection's own relay: the listener it calls. Each view's connection has one (Godot's bound
## callables compare equal whatever they bind, so one relay for all could not tell them apart); the
## connection binds it, which keeps it alive while the connection lasts.
var listener: Callable = Callable()
## The object `listener` was heard for, when it is not a plain method (a lambda, a bound method):
## never asked once that object is gone (the class doc). 0 for a plain method.
var owner: int = 0
## The signal it relays, to let go of it once its listener is gone.
var heard: Signal = Signal()
## Its moment (`hear_at`): what is read of the simulation as the signal is sent, handed to the
## listener after the signal's arguments (null: the event is left). Invalid for none.
var moment: Callable = Callable()
## Whether it leaves an event sent `apart` (`hear_sent`).
var leaves_apart: bool = false


## `callable` hears `sig` as a view: after the tick's steps when sent in them, else at once. Hearing
## it twice changes nothing.
static func hear(sig: Signal, callable: Callable) -> void:
	hear_at(sig, callable, Callable())


## `callable` hears `sig` as `hear` makes it, and also takes what `moment` reads as it is sent
## (the header, "A moment"): `moment` is called with the signal's arguments as one Array and
## returns an Array, whose values follow them, or null to leave the event (`callable` is not
## called). Hearing it twice changes nothing.
static func hear_at(sig: Signal, callable: Callable, moment: Callable) -> void:
	_connect(sig, callable, moment, false)


## `hear_at`, but for what its sender tells the views another way (`apart`): left at once. `moment`
## may be an invalid Callable, for none.
static func hear_sent(sig: Signal, callable: Callable, moment: Callable) -> void:
	_connect(sig, callable, moment, true)


static func _connect(sig: Signal, callable: Callable, moment: Callable, leaves_apart: bool) -> void:
	if _connection_of(sig, callable, true).is_valid():
		return
	var relay := ViewLater.new()
	relay.listener = callable
	relay.owner = _owner_of(callable)
	relay.heard = sig
	relay.moment = moment
	relay.leaves_apart = leaves_apart
	sig.connect(relay.relay.bind(relay))


## True while `callable` hears `sig` through here.
static func hears(sig: Signal, callable: Callable) -> bool:
	return _connection_of(sig, callable, true).is_valid()


## `callable` hears `sig` no more (nothing when it did not).
static func unhear(sig: Signal, callable: Callable) -> void:
	var made: Callable = _connection_of(sig, callable, true)
	if made.is_valid():
		sig.disconnect(made)


## A view's own work asked by the simulation (`callable` with `args`), made as a heard event's is:
## kept while the caller's steps hold (`held`) and made after them, in order with the kept events,
## else at once. For a look's members a step would otherwise write beside the frame that reads
## them (`Face.glance`, a brain's call to a teammate: perf plan T4-11j). The arguments are taken
## as they are: pass values, never an array the caller changes after.
static func call_later(callable: Callable, args: Array) -> void:
	if not held():
		callable.callv(args)
		return
	_calls.append(callable)
	_args.append(args)
	_owners.append(_owner_of(callable))
	kept_total += 1


## True when `callable` (a connection's) is a view's, heard through here.
static func is_relayed(callable: Callable) -> bool:
	return callable.get_object() is ViewLater


## The listener behind a connection made through here (an invalid Callable for any other).
static func listener_of(callable: Callable) -> Callable:
	var relay := callable.get_object() as ViewLater
	return relay.listener if relay != null else Callable()


## How many calls wait for the steps' end.
static func waiting() -> int:
	return _calls.size()


## True when a call the caller relays now is kept: the Tick holds (`holding`), and, while the
## steps run on the tick's own thread, the caller is that thread (`holding_for`; perf plan T4-11d:
## an event the main thread sends meanwhile is heard at once, never appended to the tick's list,
## which the tick's thread appends to).
static func held() -> bool:
	return holding and (holding_for == ANYONE or OS.get_thread_caller_id() == holding_for)


## Makes every call kept during the tick, in order (the Tick's, after the steps); `holding` is
## lifted first, so a call that sends an event has it heard at once.
static func run() -> void:
	holding = false
	while _next < _calls.size():
		var at: int = _next
		_next += 1
		var callable: Callable = _calls[at]
		if _alive(_owners[at]) and callable.is_valid():
			callable.callv(_args[at])
	if not _calls.is_empty():
		_calls.clear()
		_args.clear()
		_owners.clear()
		_next = 0


## The signal's arguments, then this relay (bound, to keep it alive).
func relay(...args: Array) -> void:
	if apart and leaves_apart:
		return
	args.pop_back()
	if (owner != 0 and not is_instance_id_valid(owner)) or not listener.is_valid():
		# Its listener's object is gone: the relay lets go of its signal (Godot would have, had the
		# listener been connected itself).
		if not heard.is_null() and heard.is_connected(relay.bind(self)):
			heard.disconnect(relay.bind(self))
		return
	if moment.is_valid():
		var read: Variant = moment.call(args)
		if read == null:
			return
		args.append_array(read as Array)
	# `held`, written out (thousands a tick): the Tick's word, then whose it is. On one thread that
	# is one more member read; a call of `TickThread` here cost 0.14 us (perf plan T4-11d).
	if not holding or (holding_for != ANYONE and OS.get_thread_caller_id() != holding_for):
		listener.callv(args)
		return
	for at in args.size():
		var value: Variant = args[at]
		if value is Array:
			args[at] = (value as Array).duplicate()
		elif value is Dictionary:
			args[at] = (value as Dictionary).duplicate()
		elif typeof(value) >= TYPE_PACKED_BYTE_ARRAY and typeof(value) <= TYPE_PACKED_VECTOR4_ARRAY:
			# A packed array is shared too (a sender may clear its own after sending: Cover's
			# `cover_changed`).
			args[at] = value.duplicate()
	_calls.append(listener)
	_args.append(args)
	_owners.append(owner)
	kept_total += 1


## The connection through which `callable` hears `sig`, or an invalid Callable; `prune` also lets
## go of `sig`'s relayed connections whose listener is gone (a relay outlives its listener's object).
static func _connection_of(sig: Signal, callable: Callable, prune: bool) -> Callable:
	var found: Callable = Callable()
	for connection: Dictionary in sig.get_connections():
		var made: Callable = connection[&"callable"]
		var relay := made.get_object() as ViewLater
		if relay == null:
			continue
		if not _alive(relay.owner):
			# Gone with its object: never compared or asked (the class doc).
			if prune:
				sig.disconnect(made)
			continue
		if relay.listener == callable:
			found = made
		elif prune and not relay.listener.is_valid():
			sig.disconnect(made)
	return found


## The object a listener that is not a plain method was heard for (`owner`), 0 for a plain method.
static func _owner_of(callable: Callable) -> int:
	return callable.get_object_id() if callable.is_custom() else 0


## False once the object `owner` names is gone (0 names none: alive).
static func _alive(owner_id: int) -> bool:
	return owner_id == 0 or is_instance_id_valid(owner_id)
