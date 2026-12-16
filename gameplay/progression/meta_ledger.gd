class_name MetaLedger
extends RefCounted
## The hub's ledger (docs/milestones/meta-progression.md, "Architecture": Progression owns the hub's
## meta; meta progression MP5): the meta progression the hub plays by now. Until something changes it,
## that is the run's start's (`Sim.meta`: the save's, by the header, or what was held for a circle
## run), and the ledger holds nothing of its own, so a run's state is the same whatever meta it plays
## by. The first change in a run's life copies it (`changing`), and only Progression changes it, in the
## steps (MP6 on: a rank built, a pact toggled, an islet raised), so it is the same on every machine.
## Progression's state (hashed, saved in snapshots), renewed at every run's start, apart from the run's
## facts (`RunFacts`): one area, two lifetimes.
##
## **Held for the next run** (`Frames.hold_meta`): after a tick that changed it (`hold_if_due`, at
## Progression's step), so a run started from the circle takes what was bought a moment ago; and again
## after a snapshot is restored (`hold_again`, Progression's `rebuild_derived`), the frames service
## keeping no snapshot of it. A ledger never changed holds nothing: the next run takes the header's
## meta, as before meta progression. It writes nothing: the save is the save keeper's
## (hud/panels/save_keeper.gd), from the events Progression sends.

const FramesScript := preload("res://core/sim/frames.gd")

## The hub's meta as changed since the run's start; null: unchanged (the run's start's).
var meta: RunMeta = null
## Whether a change of this tick is not held yet.
var due: bool = false


## The hub's meta now: the changed one, else `start` (the run's start's, `Sim.meta`).
func now(start: RunMeta) -> RunMeta:
	return meta if meta != null else start


## Whether it changed since the run's start.
func changed() -> bool:
	return meta != null


## The hub's meta to change now (a copy of `start` at the first change), the change held at the
## tick's step. Only Progression calls it, in the steps.
func changing(start: RunMeta) -> RunMeta:
	if meta == null:
		meta = start.copy() if start != null else RunMeta.new()
	due = true
	return meta


## The hub's meta is `changed` now (a row's act applied to a copy of `now`, MP6): kept, the change
## held at the tick's step. Only Progression calls it, in the steps.
func take(changed: RunMeta) -> void:
	if changed == null:
		return
	meta = changed
	due = true


## A change of this tick held on `frames` for the next run (Progression's step).
func hold_if_due(frames: FramesScript) -> void:
	if not due:
		return
	due = false
	if frames != null and meta != null:
		frames.hold_meta(meta)


## After a restore: a ledger changed since the run's start holds again (the frames service keeps none).
func hold_again(frames: FramesScript) -> void:
	if meta != null and frames != null:
		frames.hold_meta(meta)
