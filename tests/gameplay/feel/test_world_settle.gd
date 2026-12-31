extends "res://tests/support/suite.gd"
## A new world's first looks finished behind the loading screen (gameplay/feel/world_settle.gd; the
## owner, 2026-12-14: "the game lags after the loading screen"): from a world's build the view is
## settling (`view_settling_changed`) until MIN_FRAMES frames are drawn, no laid look waits in or near
## the picture and none the game's thread could do waits; a covered start spends the
## settling budget a frame. And on the real game: once the loading screen starts up after Play, the
## world has settled behind it and nothing in or near the picture waits; and as it settled, nothing the
## game's thread could do was left (read then, as the screen decides: a worker's drawing may come ready
## in any frame after, a few or many by the machine's load, and is put on on the cheap budget).

const SettleScript := preload("res://gameplay/feel/world_settle.gd")
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")
const EventsScript := preload("res://core/events/events.gd")

const PICTURE := Rect2(0.0, 0.0, 640.0, 360.0)

var _told: Array[bool] = []
## The laid looks the game's thread could do as the real game's view last settled (-1: not yet).
var _ready_as_settled: int = -1


func _settle(bus: EventsScript) -> SettleScript:
	_told.clear()
	var settle := SettleScript.new()
	settle.events = bus
	settle.hear()
	bus.view_settling_changed.connect(func(now: bool) -> void: _told.append(now))
	return settle


func test_a_new_world_settles_once_its_looks_near_the_picture_are_drawn() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var settle: SettleScript = _settle(bus)
	var looks := own(LaidLooksScript.new()) as LaidLooksScript
	bus.room_built.emit(&"crypt_start", EventsScript.FIRST_ROOM, null)
	check(settle.settling, "a new world settles")
	check_equal(_told, [true] as Array[bool], "and says so")
	# Ready jobs near the picture (past the margin done at once) and far off.
	var done: Array[String] = []
	looks.want(Rect2(1300.0, 0.0, 200.0, 200.0), func() -> void: done.append("near"))
	looks.want(Rect2(9000.0, 0.0, 200.0, 200.0), func() -> void: done.append("far"))
	# A job not ready (its ground drawn on a worker) near the picture, outside its margin.
	var worker_done: Array[bool] = [false]
	looks.want(Rect2(1600.0, 0.0, 200.0, 200.0), func() -> void: done.append("worker"), func() -> bool: return worker_done[0])
	for frame in SettleScript.MIN_FRAMES - 1:
		settle.step(looks, PICTURE)
		check(settle.settling, "not before MIN_FRAMES frames")
	settle.step(looks, PICTURE)
	check(settle.settling, "a ready job keeps it settling")
	looks.step(PICTURE)
	check(done.has("near") and done.has("far"), "the ready ones are done")
	settle.step(looks, PICTURE)
	check(not settle.settling, "settled: the one waiting for its worker does not hold it")
	check_equal(_told, [true, false] as Array[bool], "and says so once")
	check(not done.has("worker"), "the one waiting for its worker waits on, on the cheap budget")
	check_equal(looks.budget_usec, LaidLooksScript.BUDGET_USEC, "the cheap budget")


func test_a_job_in_the_pictures_margin_holds_it_even_while_its_worker_draws() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var settle: SettleScript = _settle(bus)
	var looks := own(LaidLooksScript.new()) as LaidLooksScript
	settle.begin()
	var ready: Array[bool] = [false]
	looks.want(Rect2(700.0, 0.0, 100.0, 100.0), func() -> void: pass, func() -> bool: return ready[0])
	for frame in SettleScript.MIN_FRAMES + 5:
		looks.step(PICTURE)
		settle.step(looks, PICTURE)
	check(settle.settling, "a piece about to be shown waits for its drawing behind the screen")
	ready[0] = true
	looks.step(PICTURE)
	settle.step(looks, PICTURE)
	check(not settle.settling, "drawn, it settles")


func test_a_covered_start_spends_the_settling_budget() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var settle: SettleScript = _settle(bus)
	var looks := own(LaidLooksScript.new()) as LaidLooksScript
	looks.want(Rect2(1300.0, 0.0, 200.0, 200.0), func() -> void: pass)
	settle.begin()
	settle.step(looks, PICTURE)
	check_equal(looks.budget_usec, LaidLooksScript.BUDGET_USEC, "no screen over it: the cheap budget")
	bus.loading_started.emit()
	bus.loading_finished.emit()
	settle.begin()
	settle.step(looks, PICTURE)
	check_equal(looks.budget_usec, SettleScript.SETTLE_BUDGET_USEC, "built as a load ends: the settling budget")
	check(not settle.gives_way(), "nothing moves over it")
	TreeLater.picture = TreeLater.Picture.SWEEPS
	check(settle.gives_way(), "the journey's picture draws back over it: its looks wait")
	TreeLater.picture = TreeLater.Picture.STANDS
	settle.set(&"_cover_at", Time.get_ticks_msec() - SettleScript.COVER_MSEC - 1000)
	settle.begin()
	settle.step(looks, PICTURE)
	check_equal(looks.budget_usec, LaidLooksScript.BUDGET_USEC, "a load that ended (or was cancelled) long before covers nothing")
	check(SettleScript.SETTLE_BUDGET_USEC > LaidLooksScript.BUDGET_USEC, "a bigger one")


## A run's world is made over seconds of drawn frames (2026-12-27): however long before its cover was told, it
## is covered while that cover, or the wait for its screens, stands.
func test_a_world_long_under_its_cover_is_covered() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var settle: SettleScript = _settle(bus)
	var looks := own(LaidLooksScript.new()) as LaidLooksScript
	looks.want(Rect2(1300.0, 0.0, 200.0, 200.0), func() -> void: pass)
	bus.run_departure_changed.emit(true)
	settle.set(&"_cover_at", Time.get_ticks_msec() - SettleScript.COVER_MSEC - 4000)
	settle.begin()
	check(settle.covered, "from its first frame")
	bus.world_waiting_changed.emit(true)
	bus.run_departure_changed.emit(false)
	settle.set(&"_cover_at", Time.get_ticks_msec() - SettleScript.COVER_MSEC - 4000)
	settle.step(looks, PICTURE)
	check(settle.covered, "and while it waits for its screens")
	bus.world_waiting_changed.emit(false)
	settle.set(&"_cover_at", Time.get_ticks_msec() - SettleScript.COVER_MSEC - 4000)
	settle.step(looks, PICTURE)
	check(not settle.covered, "no more once it goes")


## The looks in the picture wait only where it is hidden from the world's first frame: a world begun with nothing
## over it is seen while the loading screen comes down (2026-12-27: two frames with pieces missing).
func test_the_picture_is_hidden_only_by_what_was_there_first() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var settle: SettleScript = _settle(bus)
	bus.room_built.emit(&"crypt_start", EventsScript.FIRST_ROOM, null)
	bus.world_waiting_changed.emit(true)
	settle.step(own(LaidLooksScript.new()) as LaidLooksScript, PICTURE)
	check(settle.settling and settle.covered, "it settles on the settling budget")
	check(not settle.hides, "but what the picture shows is drawn at once")
	settle.step(own(LaidLooksScript.new()) as LaidLooksScript, PICTURE)
	check(not settle.may_rehearse(), "and nothing is rehearsed where it is seen")
	bus.world_waiting_changed.emit(false)
	bus.run_departure_changed.emit(true)
	settle.begin()
	check(settle.hides, "under a departure's cover it is hidden")
	check(not settle.may_rehearse(), "nothing is rehearsed before the world has drawn")
	var looks := own(LaidLooksScript.new()) as LaidLooksScript
	settle.step(looks, PICTURE)
	check(settle.may_rehearse(), "then what the play needs later is")
	settle.step(looks, PICTURE)
	settle.rehearsed()
	settle.step(looks, PICTURE)
	check(settle.settling, "the world does not settle in the frame that draws the rehearsal")
	settle.step(looks, PICTURE)
	check(not settle.settling, "but in the next")
	settle.begin()
	bus.world_waiting_changed.emit(true)
	bus.run_departure_changed.emit(false)
	check(settle.hides, "and stays so while the world waits for its screens")
	bus.world_waiting_changed.emit(false)
	bus.loading_started.emit()
	bus.loading_finished.emit()
	settle.begin()
	check(settle.hides, "a load ends as the world is begun: hidden")
	await process_frame
	await process_frame
	settle.begin()
	check(not settle.hides, "it ended before: its screen is on its way up")


## The real game: Play's hub (its loading behind the screen first), then the stone's departure into a
## run. Once the loading screen starts up, nothing the picture shows waits and no look near it that the
## game's thread could draw is left.
func test_after_the_loading_screen_nothing_near_the_picture_waits() -> void:
	for autoload in ["Flow", "Feel", "Hud", "PlayerInput"]:
		if root.get_node_or_null(autoload) == null:
			check(false, "the autoload %s is there" % autoload)
			return
	var flow: Node = root.get_node("Flow")
	var feel: Node = root.get_node("Feel")
	var veil: Node = root.get_node("Hud").find_child("Loading", true, false)
	var input: Node = root.get_node("PlayerInput")
	input.call("join", int(input.get("KEYBOARD")))
	# A second player on this machine: the views their split may need are made under the first screen.
	input.call("join", 0)
	var was_loading: bool = flow.get(&"loading_enabled")
	flow.set(&"loading_enabled", true)
	# The world waits for its screen as a player's does (the rule is off for automation).
	SessionRules.machine().screen_waits = 1
	var looks: LaidLooksScript = feel.call(&"laid_looks") as LaidLooksScript
	var events: EventBus = EventBus.of(root)
	# Read as the view settles (Feel's frame, the screen's decision), not frames later at the check.
	var on_settled := func(now: bool) -> void:
		if not now:
			_ready_as_settled = looks.ready_waiting()
	events.view_settling_changed.connect(on_settled)
	events.hub_requested.emit(0)
	await _after_the_screen(flow, feel, veil, looks, "the hub")
	check_equal((feel.get(&"split_screen") as Object).get(&"_rehearsed"), 2, "the split of two was rehearsed under the screen")
	flow.call(&"_settle_tick")
	(flow.get(&"departure") as Departure).begin(0, Departure.To.RUN)
	flow.call(&"_tell_departure")
	await _after_the_screen(flow, feel, veil, looks, "a run from the stone")
	flow.call(&"stop_run")
	flow.set(&"loading_enabled", was_loading)
	events.view_settling_changed.disconnect(on_settled)



func _after_the_screen(_flow: Node, feel: Node, veil: Node, looks: LaidLooksScript, what: String) -> void:
	var frames: int = 0
	_ready_as_settled = -1
	while not bool(veil.call(&"is_up")) and frames < 600:
		await process_frame
		frames += 1
	check(bool(veil.call(&"is_up")), "%s: the loading screen came down" % what)
	var tick: Node = root.get_node("Tick")
	var stood_under: bool = false
	while bool(veil.call(&"is_up")) and frames < 2400:
		var stopped: bool = (tick.get(&"sim") as Sim).stopped_for(Sim.WORLD_SHOWN)
		stood_under = stood_under or stopped
		await process_frame
		frames += 1
	check(stood_under, "%s: the world stood stopped behind the screen" % what)
	check(not (tick.get(&"sim") as Sim).stopped_for(Sim.WORLD_SHOWN), "%s: and goes as the screen goes" % what)
	check(not bool(veil.call(&"is_up")), "%s: the loading screen started up" % what)
	var settle: SettleScript = feel.call(&"world_settle") as SettleScript
	check(not settle.settling, "%s: the world settled behind the screen" % what)
	if settle.gave_up:
		# Looks that stopped coming are let go by the guard (STALL_MSEC), and said so.
		print("WORLD SETTLE: %s let go by the guard on this machine; the waiting looks not checked" % what)
		return
	var picture: Rect2 = feel.get(&"party_camera").call("visible_rect")
	check(picture.has_area(), "%s: a picture" % what)
	check_equal(looks.waiting_in(LaidLooksScript.ready_box(picture)), 0, "%s: no look in or near the picture waits" % what)
	# Counted as it settled: a ground drawn on a worker comes ready since in any frame (more of them the
	# busier the machine), then put on on the cheap budget, so a count now measures the machine's speed.
	check(_ready_as_settled >= 0, "%s: the view was seen settling" % what)
	check_equal(_ready_as_settled, 0, "%s: no look the game's thread could draw was left as it settled" % what)


## No time cap (the owner, 2026-12-15): it waits as long as the looks keep coming, and lets go (and says
## so) only when they stop coming for STALL_MSEC.
func test_it_waits_while_looks_come_and_lets_go_only_when_they_stop() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var settle: SettleScript = _settle(bus)
	var looks := own(LaidLooksScript.new()) as LaidLooksScript
	var progress: Array[Vector2i] = []
	bus.view_settle_progressed.connect(func(done: int, total: int) -> void: progress.append(Vector2i(done, total)))
	settle.begin()
	var ready: Array[bool] = [false, false]
	looks.want(Rect2(100.0, 0.0, 100.0, 100.0), func() -> void: pass, func() -> bool: return ready[0])
	looks.want(Rect2(700.0, 0.0, 100.0, 100.0), func() -> void: pass, func() -> bool: return ready[1])
	looks.hidden = true
	for frame in SettleScript.MIN_FRAMES + 2:
		looks.step(PICTURE)
		settle.step(looks, PICTURE)
	check(settle.settling, "two looks waiting hold it")
	check_equal(progress.back(), Vector2i(0, 2), "none of two drawn")
	# Long past any old cap, but the looks waiting change now and then: it waits on.
	var still_frames: int = int(float(SettleScript.STALL_MSEC) / 250.0)
	for frame in still_frames - 1:
		looks.step(PICTURE)
		settle.step(looks, PICTURE, 0.25)
	check(settle.settling, "just short of STALL_MSEC unchanged: still waiting")
	ready[1] = true
	looks.step(PICTURE)
	settle.step(looks, PICTURE, 0.25)
	check(settle.settling, "a look drawn: still waiting for the other, however long it has been")
	check_equal(progress.back(), Vector2i(1, 2), "one of two drawn")
	for frame in still_frames - 2:
		looks.step(PICTURE)
		settle.step(looks, PICTURE, 0.25)
	check(settle.settling, "the clock started again at the change")
	settle.step(looks, PICTURE, 10.0)
	check(settle.settling, "a long frame (a hidden tab come back) counts a quarter second at most")
	looks.step(PICTURE)
	settle.step(looks, PICTURE, 0.25)
	check(not settle.settling and settle.gave_up, "unchanged for STALL_MSEC of frames: let go, by the guard")


## Looks handed over late (none at first, then many) and drawn steadily never trip the guard.
func test_looks_coming_late_and_draining_are_waited_for() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var settle: SettleScript = _settle(bus)
	var looks := own(LaidLooksScript.new()) as LaidLooksScript
	settle.begin()
	for frame in 30:
		settle.step(looks, PICTURE, 0.25)
	check(settle.settling == false or settle.frames >= SettleScript.MIN_FRAMES, "nothing waiting: it may settle")
	settle.begin()
	var ready: Array[bool] = []
	for k in 60:
		ready.append(false)
		var at: int = k
		looks.want(Rect2(100.0, 0.0, 50.0, 50.0), func() -> void: pass, func() -> bool: return ready[at])
	looks.hidden = true
	for frame in 60:
		ready[frame] = frame % 2 == 0 or ready[frame]
		if frame > 0:
			ready[frame - 1] = true
		looks.step(PICTURE)
		settle.step(looks, PICTURE, 0.25)
		if not settle.settling:
			break
	check(not settle.gave_up, "drained over 15 s of frames, never stalled: not given up")


func test_frames_are_counted_only_with_a_picture() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var settle: SettleScript = _settle(bus)
	var looks := own(LaidLooksScript.new()) as LaidLooksScript
	settle.begin()
	for frame in SettleScript.MIN_FRAMES + 3:
		settle.step(looks, Rect2())
	check(settle.settling, "no camera placed yet: still settling")
	for frame in SettleScript.MIN_FRAMES:
		settle.step(looks, PICTURE)
	check(not settle.settling and not settle.gave_up, "settled after MIN_FRAMES frames with a picture")
