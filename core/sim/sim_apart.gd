class_name SimApart
extends Sim
## A sim that is not the game's: one caller's own, on whatever thread it works, to roll what a run will
## roll before the run is there (`WorldAhead`, gameplay/run/world_ahead.gd). Nothing steps it, hashes it
## or hands it on, so rule R2 (core/sim/sim_doors.gd: the simulation is touched only with the tick's
## thread parked) has nothing to guard in it, and its rolls are no door. They are `Sim.bits`' to the bit.
##
## Never the Tick's sim, nor one an area holds: those are the simulation, whose rolls stay a door.


## A sim apart whose run's seed is `value`.
static func of_seed(value: int) -> SimApart:
	var made := SimApart.new()
	made.run_seed = value
	return made


## `Sim.bits` with no door.
func bits(purpose: StringName, key: int, counter: int) -> int:
	return hash(Vector4i(run_seed, (run_seed >> 32) ^ hash(purpose), key, counter))
