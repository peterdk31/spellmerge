class_name BossNight
extends RefCounted
## The night a boss brings into its room (`PhaseLook.night`; docs/milestones/wizard-boss.md, "Phase 3, the night"): the
## room's own light goes down, eased, and its lamps go out one by one, the nearest to it first (`Spectacle.set_night`,
## `Spectacle.hush`). It stays while the boss is on its way out for good (`Burials`), and then the light comes back.
##
## Drawn only, and read off the bodies as they are, so a machine that joins in the middle has it too.

const PickedBodies := preload("res://gameplay/feel/picked_bodies.gd")
const VIEW_ONLY: bool = true

## Shares a second it falls and lifts by, how far from the boss the lamps go out as it is whole (px), and how
## much of one is left.
const FALLS: float = 0.22
const LIFTS: float = 0.14
const FAR: float = 1400.0
const LAMPS: float = 0.85

## How far it has fallen (0 to 1), and round where.
var night: float = 0.0
var at: Vector2 = Vector2.ZERO

var _phased: PickedBodies = PickedBodies.new(_has_phases)


## `delta` seconds on, for the bodies in `table` and those of `burials` on their way out.
func step(table: ActorsView, burials: Burials, delta: float) -> void:
	var asked: float = 0.0
	if table != null:
		for id: int in _phased.gather(table):
			var body := table.node_of(id) as Actor
			if body == null or body.seen.is_dying():
				continue
			var its: float = of(body)
			if its > asked:
				asked = its
				at = BodyView.drawn_of(body)
	if asked <= 0.0 and burials != null and not burials.going.is_empty():
		asked = night
	night = move_toward(night, asked, (FALLS if asked > night else LIFTS) * delta)


static func _has_phases(body: Actor) -> bool:
	return body.seen.has_phases


## How far the lamps are out round `at` (px).
func reach() -> float:
	return FAR * night


func clear() -> void:
	night = 0.0


## The night of `body`'s phases: the latest that says one.
static func of(body: Actor) -> float:
	var phases: Array[EnemyPhase] = body.data.phases if body.data != null else ([] as Array[EnemyPhase])
	for n in range(mini(body.seen.phase, phases.size() - 1), -1, -1):
		var look: PhaseLook = phases[n].look if phases[n] != null else null
		if look != null and look.night >= 0.0:
			return look.night
	return 0.0
