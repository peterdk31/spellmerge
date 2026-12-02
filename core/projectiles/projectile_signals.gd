class_name ProjectileSignals
extends RefCounted
## The projectile manager's two signals that are sent in the tick's steps, on an object that is no
## Node (perf plan T4-11, docs/milestones/perf-t4-11-signals.md): the engine refuses `emit`,
## `connect`, `disconnect` and `is_connected` on a Node in the tree from any thread but the main
## one, and the tick is to run on its own. The manager keeps one and hands each signal by a property
## of the same name, so `manager.shot_ended.connect(...)` and `.emit(...)` are written as ever.
## Listeners are called in the order they connected. The holder keeps no reference to the manager:
## do not connect a lambda that captures the holder to its own signal (a cycle, never freed).

## A shot with a non-zero tag ended (see the manager's "Ends").
@warning_ignore("unused_signal")
signal shot_ended(tag: int)
## Something met a wall and was not over (the manager's `wall_met`).
@warning_ignore("unused_signal")
signal wall_met(caster: int, position: Vector2, heading: Vector2, tag: int, shot: int)
