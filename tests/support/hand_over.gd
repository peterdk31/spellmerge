extends RefCounted
## The views handed over now, as the tick's close does (perf plan T4-11h and T4-11i,
## docs/milestones/perf-t4-11.md; core/sim/README.md, "The hand-over"): for a test that writes the
## simulation by hand outside a tick (a body put somewhere with `Actor.set_place_of`, a body stepped
## with its `ticking` off, Combat hit between ticks) and then reads what a view shows. With the
## game's views detached (`SPELLMERGE_VIEWS_DETACHED=1`, tests/support/detached_views.gd) no close
## hands such writes over, so the test does it where a game's close would; attached it does nothing
## (the views read the simulation itself).
##
## It runs the Tick's own hand-over (`Tick.hand_views_now`: every area's, the bodies' rows, the actor
## table's), so it stays what the close does.

const TickScript := preload("res://core/sim/tick.gd")


## The game's views under `root` take the simulation as it is now, when they are detached.
static func now(root: Window) -> void:
	var tick: TickScript = root.get_node_or_null(^"Tick") as TickScript
	if tick != null and tick.views_detached:
		tick.hand_views_now()
