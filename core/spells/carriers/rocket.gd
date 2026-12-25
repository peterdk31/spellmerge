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

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")

## Its speed over life, as factors of its speed (`ProjectileManager.set_speed_curve`): it leaves at
## START times it and speeds up to END times it as its life runs out, most of the change late (EASE
## below 1). Picked, as every shot's (SpellLimits.SHOT_SPEED_*), so it goes as far as its speed x life
## says: START + (END - START) x EASE / (EASE + 1) = 1.
const START: float = 0.2
const END: float = 2.6
const EASE: float = 0.5
## Its own burst's reach in pixels (a blast's strength; a Blast card's is 40).
const BURST: float = 44.0
## Its look's size at zoom 1, in art pixels (ArtDetail.DETAIL a world pixel), each times its zoom
## (`ProjectileManager.look_zoom`, its hit radius's): from its middle to its nose (and as far to its
## fins), its body's half-width, its nose's taper, its fins' reach past its body and its flame's
## length. Its head shader (content/spells/carriers/rocket/rocket.gdshader) draws it by these same
## numbers, so a rocket grows as many times as it hits, whatever its cards (the owner, 2026-12-18:
## a four-Bigger rocket hit far wider than it was drawn, its look grown by a fixed part and a little
## a zoom).
const LOOK_LONG: float = 5.5
const LOOK_WIDE: float = 1.5
const LOOK_NOSE: float = 2.5
const LOOK_FIN: float = 2.0
const LOOK_FLAME: float = 2.5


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


## How far its look reaches from its middle to its nose (x) and either side of it (y), in world
## pixels, for a rocket of hit radius `radius`: what its head shader draws, its flame and its fins'
## reach left out.
static func drawn_reach(radius: float) -> Vector2:
	var zoom: float = float(ProjectilesScript.look_zoom(radius))
	return Vector2(LOOK_LONG, LOOK_WIDE) * zoom / ArtDetail.DETAIL
