class_name CarrierRocket
extends CarrierAtom
## A rocket (`&"rocket"`; the owner, 2026-12-17): a flying shot of the projectile manager, as the atom's
## (every shot card runs on it through the shot path, and its tags are the atom's), with three things
## of its own, each the engine's own way of doing it, so the shot loop and its native kernel are
## untouched:
##
## - **Its flight** starts slow and speeds up hard (`speed_curve`: its own curve in place of every
##   shot's burst-and-drift, `START`, `END`, `EASE`), so it goes as far as its speed x life says, most
##   of it late: a player leads it from range.
## - **Its burst** where it ends (on a body, a wall, or its life's end): a blast of its own
##   (`own_blast`, `BURST` pixels round), which hurts all near it, its caster too (the owner,
##   2026-11-06), and goes off with its card's `end_cue`. A blast card adds to it.
## - **Its look**: its card's head shader draws a rocket that wobbles about its way (drawing only:
##   where it hits is its shot's place), and a smoke plume naming its card
##   (`content/plumes/rocket_trail.tres`, Feel's `plumes.gd`) is its smoke trail.
##
## While it fires its staff turns into a bazooka (its card's `staff_form`, `StaffBazooka`), by its
## card's staff animation.

## Its speed over life, as factors of its speed (`ProjectileManager.set_speed_curve`): it leaves at
## START times it and speeds up to END times it as its life runs out, most of the change late (EASE
## below 1). Picked, as every shot's (SpellLimits.SHOT_SPEED_*), so it goes as far as its speed x life
## says: START + (END - START) x EASE / (EASE + 1) = 1.
const START: float = 0.2
const END: float = 2.6
const EASE: float = 0.5
## Its own burst's reach in pixels (a blast's strength; a Blast card's is 40).
const BURST: float = 44.0


func id() -> StringName:
	return &"rocket"


## Its own curve, times its cards' share of every shot's (as a black hole's): a card that shapes a
## flight shapes a rocket's the same way.
func speed_curve(spell: CompiledSpell) -> Vector3:
	return Vector3(START * spell.speed_start / SpellLimits.SHOT_SPEED_START, END * spell.speed_end / SpellLimits.SHOT_SPEED_END, EASE * spell.speed_ease / SpellLimits.SHOT_SPEED_EASE)


func own_blast() -> float:
	return BURST


func required_fields() -> Dictionary:
	return {
		"speed": "A rocket needs a `speed` above 0.",
	}
