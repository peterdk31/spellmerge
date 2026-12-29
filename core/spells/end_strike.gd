class_name EndStrike
extends RefCounted
## What a spell sets off apart from its caster strikes on the floor, for the mark that warns of it (`StrikeRings`): where its
## shot ends, at each beat of its timer, or where its caster's run ends. Filled in by `SpellsView`, which keeps one and hands
## it out again: read it at once, keep none.

## How wide it strikes (px; 0: it strikes nothing a mark can show) round a point `ahead` of where it is set off, along
## its way, and how much of the round to either side of that way (rad; `PI`: all of it).
var wide: float = 0.0
var ahead: float = 0.0
var half: float = PI
## How long after it is set off it strikes (s): its own wind-up.
var wait: float = 0.0
## True for one that comes down from the sky (`CarrierTraits.SKY`).
var from_sky: bool = false
## Set off at a timer's beat: the seconds between two beats (0: no timer).
var every: float = 0.0
## True for a timer's strike from the sky off a shot that flies straight: each has its own place, known before
## (`beat`: which one of the timer's it is, from 0; -1 for any other blow).
var falls: bool = false
var beat: int = -1
## Set off by its caster's run: how far that goes (px) and how long it takes (s).
var run: float = 0.0
var run_takes: float = 0.0
## Where the middle of the next blow is, its way there (rad), and the seconds until then: `StrikeRings.strike_of`'s to fill in.
var at: Vector2 = Vector2.ZERO
var way: float = 0.0
var left: float = 0.0


func clear() -> void:
	wide = 0.0
	ahead = 0.0
	half = PI
	wait = 0.0
	from_sky = false
	every = 0.0
	falls = false
	beat = -1
	run = 0.0
	run_takes = 0.0
	at = Vector2.ZERO
	way = 0.0
	left = 0.0


## Takes what `spell` strikes as its carrier `carrier` says (`Carrier.strike_round`), `after` seconds after it is set
## off, if that is wider than what it holds.
func widen(spell: CompiledSpell, carrier: Carrier, after: float) -> void:
	var round_it: Vector3 = carrier.strike_round(spell)
	if round_it.x <= wide:
		return
	wide = round_it.x
	ahead = round_it.y
	half = round_it.z
	wait = after
	from_sky = spell.has_trait(CarrierTraits.SKY)


## The seconds until the next blow of a timer's shot that left `age` seconds ago to fly `span` of them, `left` of its life
## left; -1 with none to come. (One due as its life ends may still be: counted.)
func next_beat(age: float, span: float, left: float) -> float:
	var first: float = SpellRuntime.first_tick(every, span) + wait
	var until: float = first - age if age < first else every - fposmod(age - first, every)
	return until if until - wait < left + 0.01 else -1.0
